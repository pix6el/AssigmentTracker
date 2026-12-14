package com.assignmenttracker.assignment_tracker

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.CalendarContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.assignmenttracker/calendar"
        private const val WIDGET_CHANNEL = "com.assignmenttracker/widget"
        private const val NOTIFICATION_CHANNEL = "com.assignmenttracker/notifications"
        private const val BACKUP_CHANNEL = "com.assignmenttracker/backup"
        private const val CALENDAR_PERMISSION_REQUEST_CODE = 1042
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1043
        private const val BACKUP_EXPORT_REQUEST_CODE = 1044
        private const val BACKUP_IMPORT_REQUEST_CODE = 1045
        private const val CALENDAR_READ_PERMISSION_REQUEST_CODE = 1046
    }

    private var pendingCall: MethodCall? = null
    private var pendingResult: MethodChannel.Result? = null
    private var pendingReadCalendarCall: MethodCall? = null
    private var pendingReadCalendarResult: MethodChannel.Result? = null
    private var pendingNotificationResult: MethodChannel.Result? = null
    private var pendingTestNotification: Boolean = false
    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingBackupContent: String? = null
    private var pendingBackupFileName: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "upsertEvent" -> handleUpsertEvent(call, result)
                    "deleteEvent" -> handleDeleteEvent(call, result)
                    "openCalendarInsert" -> handleOpenCalendarInsert(call, result)
                    "getCalendarApps" -> handleGetCalendarApps(result)
                    "getWritableCalendars" -> handleGetWritableCalendars(call, result)
                    "getReadableCalendars" -> handleGetReadableCalendars(call, result)
                    "getCalendarEvents" -> handleGetCalendarEvents(call, result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidget" -> handleUpdateWidget(call, result)
                    "requestPinWidget" -> handleRequestPinWidget(result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncNotifications" -> handleSyncNotifications(call, result)
                    "requestPermission" -> handleRequestNotificationPermission(result, sendTest = false)
                    "sendTestNotification" -> handleRequestNotificationPermission(result, sendTest = true)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BACKUP_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveBackupFile" -> handleSaveBackupFile(call, result)
                    "pickBackupFile" -> handlePickBackupFile(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun handleSaveBackupFile(call: MethodCall, result: MethodChannel.Result) {
        if (pendingBackupResult != null) {
            result.error("BACKUP_BUSY", "Another backup operation is already in progress.", null)
            return
        }
        val fileName = call.argument<String>("fileName") ?: "assignment_tracker_backup.json"
        val content = call.argument<String>("content") ?: "{}"
        try {
            pendingBackupResult = result
            pendingBackupContent = content
            pendingBackupFileName = fileName
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/json"
                putExtra(Intent.EXTRA_TITLE, fileName)
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, BACKUP_EXPORT_REQUEST_CODE)
        } catch (e: Exception) {
            pendingBackupResult = null
            pendingBackupContent = null
            pendingBackupFileName = null
            result.error("BACKUP_EXPORT_ERROR", e.message ?: "Could not open save dialog", null)
        }
    }

    private fun handlePickBackupFile(result: MethodChannel.Result) {
        if (pendingBackupResult != null) {
            result.error("BACKUP_BUSY", "Another backup operation is already in progress.", null)
            return
        }
        try {
            pendingBackupResult = result
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
                putExtra(
                    Intent.EXTRA_MIME_TYPES,
                    arrayOf("application/json", "text/plain", "application/octet-stream")
                )
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, BACKUP_IMPORT_REQUEST_CODE)
        } catch (e: Exception) {
            pendingBackupResult = null
            result.error("BACKUP_IMPORT_ERROR", e.message ?: "Could not open file picker", null)
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) cursor.getString(idx) else null
                    } else null
                }
        } catch (_: Exception) {
            null
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == BACKUP_EXPORT_REQUEST_CODE) {
            val result = pendingBackupResult
            val content = pendingBackupContent
            val fallbackName = pendingBackupFileName
            pendingBackupResult = null
            pendingBackupContent = null
            pendingBackupFileName = null

            if (result == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || content == null) {
                result.success(mapOf("status" to "cancelled"))
                return
            }
            try {
                contentResolver.openOutputStream(uri, "wt")?.use { out ->
                    out.write(content.toByteArray(Charsets.UTF_8))
                    out.flush()
                } ?: throw IllegalStateException("Unable to open output stream for selected file.")
                val savedName = resolveDisplayName(uri) ?: fallbackName ?: "backup.json"
                result.success(mapOf("status" to "saved", "fileName" to savedName))
            } catch (e: Exception) {
                result.error("BACKUP_WRITE_ERROR", e.message ?: "Failed to write backup file", null)
            }
            return
        }

        if (requestCode == BACKUP_IMPORT_REQUEST_CODE) {
            val result = pendingBackupResult
            pendingBackupResult = null

            if (result == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(mapOf("status" to "cancelled"))
                return
            }
            try {
                val content = contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use {
                    it.readText()
                } ?: throw IllegalStateException("Unable to open selected file.")
                val pickedName = resolveDisplayName(uri) ?: "backup.json"
                result.success(
                    mapOf(
                        "status" to "loaded",
                        "content" to content,
                        "fileName" to pickedName
                    )
                )
            } catch (e: Exception) {
                result.error("BACKUP_READ_ERROR", e.message ?: "Failed to read backup file", null)
            }
            return
        }

        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun handleSyncNotifications(call: MethodCall, result: MethodChannel.Result) {
        try {
            val json = call.argument<String>("notificationsJson") ?: "[]"
            DeadlineNotificationReceiver.scheduleAll(applicationContext, json)
            result.success(true)
        } catch (e: Exception) {
            result.error("NOTIFICATION_ERROR", e.message ?: "Failed to schedule notifications", null)
        }
    }

    private fun handleRequestNotificationPermission(
        result: MethodChannel.Result,
        sendTest: Boolean
    ) {
        if (hasNotificationPermission()) {
            if (sendTest) {
                DeadlineNotificationReceiver.showNotification(
                    applicationContext,
                    999999,
                    "Assignment Tracker Reminder",
                    "Notifications are working! You'll be reminded before your deadlines."
                )
            }
            result.success(true)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pendingNotificationResult = result
            pendingTestNotification = sendTest
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST_CODE
            )
        } else {
            result.success(true)
        }
    }

    private fun handleUpdateWidget(call: MethodCall, result: MethodChannel.Result) {
        try {
            val title = call.argument<String>("title") ?: "Upcoming Tasks"
            val style = call.argument<String>("style") ?: "light"
            val countLabel = call.argument<String>("countLabel") ?: ""
            val emptyText = call.argument<String>("emptyText") ?: "All caught up! Tap to open."
            val moreText = call.argument<String>("moreText") ?: ""
            val itemsJson = call.argument<String>("itemsJson") ?: "[]"

            AssignmentWidgetProvider.saveAndRefresh(
                applicationContext,
                title = title,
                style = style,
                countLabel = countLabel,
                emptyText = emptyText,
                moreText = moreText,
                itemsJson = itemsJson
            )
            result.success(true)
        } catch (e: Exception) {
            result.error("WIDGET_ERROR", e.message ?: "Failed to update home widget", null)
        }
    }

    private fun handleRequestPinWidget(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val appWidgetManager = AppWidgetManager.getInstance(applicationContext)
            if (appWidgetManager.isRequestPinAppWidgetSupported) {
                val provider = ComponentName(applicationContext, AssignmentWidgetProvider::class.java)
                val requested = appWidgetManager.requestPinAppWidget(provider, null, null)
                result.success(requested)
                return
            }
        }
        result.success(false)
    }

    private fun hasReadCalendarPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(Manifest.permission.READ_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestReadCalendarPermission(call: MethodCall, result: MethodChannel.Result) {
        pendingReadCalendarCall = call
        pendingReadCalendarResult = result
        requestPermissions(
            arrayOf(Manifest.permission.READ_CALENDAR),
            CALENDAR_READ_PERMISSION_REQUEST_CODE
        )
    }

    private fun hasCalendarPermissions(): Boolean {
        val readGranted = checkSelfPermission(Manifest.permission.READ_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED
        val writeGranted = checkSelfPermission(Manifest.permission.WRITE_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED
        return readGranted && writeGranted
    }

    private fun requestCalendarPermissions(call: MethodCall, result: MethodChannel.Result) {
        pendingCall = call
        pendingResult = result
        requestPermissions(
            arrayOf(
                Manifest.permission.READ_CALENDAR,
                Manifest.permission.WRITE_CALENDAR
            ),
            CALENDAR_PERMISSION_REQUEST_CODE
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST_CODE) {
            val notifResult = pendingNotificationResult
            val sendTest = pendingTestNotification
            pendingNotificationResult = null
            pendingTestNotification = false
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (granted && sendTest) {
                DeadlineNotificationReceiver.showNotification(
                    applicationContext,
                    999999,
                    "Assignment Tracker Reminder",
                    "Notifications are working! You'll be reminded before your deadlines."
                )
            }
            notifResult?.success(granted)
            return
        }
        if (requestCode == CALENDAR_READ_PERMISSION_REQUEST_CODE) {
            val call = pendingReadCalendarCall
            val result = pendingReadCalendarResult
            pendingReadCalendarCall = null
            pendingReadCalendarResult = null

            if (call != null && result != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                when (call.method) {
                    "getReadableCalendars" -> {
                        if (granted) {
                            performGetReadableCalendars(result)
                        } else {
                            result.success(
                                mapOf(
                                    "status" to "permission_denied",
                                    "calendars" to emptyList<Map<String, Any>>()
                                )
                            )
                        }
                    }
                    "getCalendarEvents" -> {
                        if (granted) {
                            performGetCalendarEvents(call, result)
                        } else {
                            result.success(
                                mapOf(
                                    "status" to "permission_denied",
                                    "events" to emptyList<Map<String, Any>>()
                                )
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
            return
        }
        if (requestCode == CALENDAR_PERMISSION_REQUEST_CODE) {
            val call = pendingCall
            val result = pendingResult
            pendingCall = null
            pendingResult = null

            if (call != null && result != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults.all { it == PackageManager.PERMISSION_GRANTED }
                when (call.method) {
                    "upsertEvent" -> {
                        if (granted) {
                            performUpsertEvent(call, result)
                        } else {
                            // Fallback to Calendar app insert intent when permission is denied
                            openCalendarAppIntent(call, result)
                        }
                    }
                    "deleteEvent" -> {
                        if (granted) {
                            performDeleteEvent(call, result)
                        } else {
                            result.success(false)
                        }
                    }
                    "getWritableCalendars" -> {
                        if (granted) {
                            result.success(queryWritableCalendars())
                        } else {
                            result.success(emptyList<Map<String, Any>>())
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun handleGetCalendarApps(result: MethodChannel.Result) {
        try {
            val intent = Intent(Intent.ACTION_INSERT).apply {
                data = CalendarContract.Events.CONTENT_URI
            }
            val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryIntentActivities(
                    intent,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
            }

            val seenPackages = mutableSetOf<String>()
            val apps = mutableListOf<Map<String, String>>()
            for (info in resolveInfos) {
                val pkg = info.activityInfo?.packageName ?: continue
                if (seenPackages.add(pkg)) {
                    val label = info.loadLabel(packageManager)?.toString()?.trim()
                    apps.add(
                        mapOf(
                            "packageName" to pkg,
                            "label" to (if (!label.isNullOrEmpty()) label else pkg)
                        )
                    )
                }
            }
            apps.sortBy { it["label"]?.lowercase() }
            result.success(apps)
        } catch (e: Exception) {
            result.error("CALENDAR_APPS_ERROR", e.message ?: "Failed to list calendar apps", null)
        }
    }

    private fun handleGetWritableCalendars(call: MethodCall, result: MethodChannel.Result) {
        val requestPermission = call.argument<Boolean>("requestPermission") ?: false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasCalendarPermissions()) {
            if (requestPermission) {
                requestCalendarPermissions(call, result)
            } else {
                result.success(emptyList<Map<String, Any>>())
            }
            return
        }
        try {
            result.success(queryWritableCalendars())
        } catch (e: Exception) {
            result.error("CALENDARS_ERROR", e.message ?: "Failed to query calendars", null)
        }
    }

    private fun queryWritableCalendars(): List<Map<String, Any>> {
        val calendars = mutableListOf<Map<String, Any>>()
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.VISIBLE
        )
        val selection = "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ?"
        val selectionArgs = arrayOf(
            CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString()
        )

        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(CalendarContract.Calendars._ID)
            val nameIdx = cursor.getColumnIndex(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
            val accountIdx = cursor.getColumnIndex(CalendarContract.Calendars.ACCOUNT_NAME)
            val primaryIdx = cursor.getColumnIndex(CalendarContract.Calendars.IS_PRIMARY)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIdx)
                val displayName = if (nameIdx >= 0) cursor.getString(nameIdx) ?: "Calendar" else "Calendar"
                val accountName = if (accountIdx >= 0) cursor.getString(accountIdx) ?: "" else ""
                val isPrimary = if (primaryIdx >= 0) cursor.getInt(primaryIdx) == 1 else false

                calendars.add(
                    mapOf(
                        "id" to id.toString(),
                        "displayName" to displayName,
                        "accountName" to accountName,
                        "isPrimary" to isPrimary
                    )
                )
            }
        }
        return calendars
    }

    private fun handleGetReadableCalendars(call: MethodCall, result: MethodChannel.Result) {
        val requestPermission = call.argument<Boolean>("requestPermission") ?: true
        if (!hasReadCalendarPermission()) {
            if (requestPermission) {
                requestReadCalendarPermission(call, result)
            } else {
                result.success(
                    mapOf(
                        "status" to "permission_denied",
                        "calendars" to emptyList<Map<String, Any>>()
                    )
                )
            }
            return
        }
        performGetReadableCalendars(result)
    }

    private fun performGetReadableCalendars(result: MethodChannel.Result) {
        try {
            val calendars = mutableListOf<Map<String, Any>>()
            val projection = arrayOf(
                CalendarContract.Calendars._ID,
                CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
                CalendarContract.Calendars.NAME,
                CalendarContract.Calendars.ACCOUNT_NAME,
                CalendarContract.Calendars.ACCOUNT_TYPE,
                CalendarContract.Calendars.OWNER_ACCOUNT,
                CalendarContract.Calendars.CALENDAR_COLOR,
                CalendarContract.Calendars.VISIBLE,
                CalendarContract.Calendars.IS_PRIMARY
            )
            val selection = "${CalendarContract.Calendars.DELETED} = 0"

            contentResolver.query(
                CalendarContract.Calendars.CONTENT_URI,
                projection,
                selection,
                null,
                null
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndex(CalendarContract.Calendars._ID)
                val displayNameIdx = cursor.getColumnIndex(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
                val nameIdx = cursor.getColumnIndex(CalendarContract.Calendars.NAME)
                val accountIdx = cursor.getColumnIndex(CalendarContract.Calendars.ACCOUNT_NAME)
                val ownerIdx = cursor.getColumnIndex(CalendarContract.Calendars.OWNER_ACCOUNT)
                val colorIdx = cursor.getColumnIndex(CalendarContract.Calendars.CALENDAR_COLOR)
                val visibleIdx = cursor.getColumnIndex(CalendarContract.Calendars.VISIBLE)

                while (cursor.moveToNext()) {
                    if (idIdx < 0) continue
                    val id = cursor.getLong(idIdx)
                    val displayName = if (displayNameIdx >= 0) {
                        cursor.getString(displayNameIdx) ?: "Calendar"
                    } else {
                        "Calendar"
                    }
                    val calendarName = if (nameIdx >= 0) cursor.getString(nameIdx) ?: "" else ""
                    val accountName = if (accountIdx >= 0) cursor.getString(accountIdx) ?: "" else ""
                    val ownerAccount = if (ownerIdx >= 0) cursor.getString(ownerIdx) ?: "" else ""
                    val color = if (colorIdx >= 0 && !cursor.isNull(colorIdx)) {
                        cursor.getInt(colorIdx)
                    } else {
                        0
                    }
                    val isVisible = if (visibleIdx >= 0) cursor.getInt(visibleIdx) == 1 else true

                    val ownerLower = ownerAccount.lowercase()
                    val nameLower = calendarName.lowercase()
                    val isClassroom =
                        (ownerLower.contains("classroom") && ownerLower.endsWith("@group.calendar.google.com")) ||
                        (nameLower.contains("classroom") && nameLower.endsWith("@group.calendar.google.com"))

                    calendars.add(
                        mapOf(
                            "id" to id.toString(),
                            "displayName" to displayName,
                            "accountName" to accountName,
                            "ownerAccount" to ownerAccount,
                            "color" to color,
                            "isClassroom" to isClassroom,
                            "isVisible" to isVisible
                        )
                    )
                }
            }

            calendars.sortWith(
                compareByDescending<Map<String, Any>> { it["isClassroom"] as Boolean }
                    .thenBy { (it["displayName"] as String).lowercase() }
            )

            result.success(
                mapOf(
                    "status" to "ok",
                    "calendars" to calendars
                )
            )
        } catch (_: SecurityException) {
            result.success(
                mapOf(
                    "status" to "permission_denied",
                    "calendars" to emptyList<Map<String, Any>>()
                )
            )
        } catch (e: Exception) {
            result.error("CALENDARS_READ_ERROR", e.message ?: "Failed to read calendars", null)
        }
    }

    private fun handleGetCalendarEvents(call: MethodCall, result: MethodChannel.Result) {
        val requestPermission = call.argument<Boolean>("requestPermission") ?: true
        if (!hasReadCalendarPermission()) {
            if (requestPermission) {
                requestReadCalendarPermission(call, result)
            } else {
                result.success(
                    mapOf(
                        "status" to "permission_denied",
                        "events" to emptyList<Map<String, Any>>()
                    )
                )
            }
            return
        }
        performGetCalendarEvents(call, result)
    }

    private fun performGetCalendarEvents(call: MethodCall, result: MethodChannel.Result) {
        try {
            val rawIds = call.argument<List<*>>("calendarIds") ?: emptyList<Any>()
            val numericIds = rawIds.mapNotNull { it?.toString()?.toLongOrNull() }.distinct()
            if (numericIds.isEmpty()) {
                result.success(
                    mapOf(
                        "status" to "ok",
                        "events" to emptyList<Map<String, Any>>()
                    )
                )
                return
            }

            val now = System.currentTimeMillis()
            val startMillis = call.argument<Number>("startMillis")?.toLong()
                ?: (now - 7L * 24 * 60 * 60 * 1000)
            val endMillis = call.argument<Number>("endMillis")?.toLong()
                ?: (now + 180L * 24 * 60 * 60 * 1000)

            val uriBuilder = CalendarContract.Instances.CONTENT_URI.buildUpon()
            ContentUris.appendId(uriBuilder, startMillis)
            ContentUris.appendId(uriBuilder, endMillis)

            val projection = arrayOf(
                CalendarContract.Instances.EVENT_ID,
                CalendarContract.Instances.CALENDAR_ID,
                CalendarContract.Instances.TITLE,
                CalendarContract.Instances.DESCRIPTION,
                CalendarContract.Instances.BEGIN,
                CalendarContract.Instances.END,
                CalendarContract.Instances.ALL_DAY,
                CalendarContract.Instances.CALENDAR_DISPLAY_NAME,
                CalendarContract.Instances.CALENDAR_COLOR,
                CalendarContract.Instances.STATUS
            )
            val placeholders = numericIds.joinToString(",") { "?" }
            val selection = "${CalendarContract.Instances.CALENDAR_ID} IN ($placeholders)"
            val selectionArgs = numericIds.map { it.toString() }.toTypedArray()
            val sortOrder = "${CalendarContract.Instances.BEGIN} ASC"

            val events = mutableListOf<Map<String, Any>>()
            contentResolver.query(
                uriBuilder.build(),
                projection,
                selection,
                selectionArgs,
                sortOrder
            )?.use { cursor ->
                val eventIdIdx = cursor.getColumnIndex(CalendarContract.Instances.EVENT_ID)
                val calIdIdx = cursor.getColumnIndex(CalendarContract.Instances.CALENDAR_ID)
                val titleIdx = cursor.getColumnIndex(CalendarContract.Instances.TITLE)
                val descIdx = cursor.getColumnIndex(CalendarContract.Instances.DESCRIPTION)
                val beginIdx = cursor.getColumnIndex(CalendarContract.Instances.BEGIN)
                val endIdx = cursor.getColumnIndex(CalendarContract.Instances.END)
                val allDayIdx = cursor.getColumnIndex(CalendarContract.Instances.ALL_DAY)
                val calNameIdx = cursor.getColumnIndex(CalendarContract.Instances.CALENDAR_DISPLAY_NAME)
                val calColorIdx = cursor.getColumnIndex(CalendarContract.Instances.CALENDAR_COLOR)
                val statusIdx = cursor.getColumnIndex(CalendarContract.Instances.STATUS)

                while (cursor.moveToNext()) {
                    val status = if (statusIdx >= 0 && !cursor.isNull(statusIdx)) {
                        cursor.getInt(statusIdx)
                    } else {
                        CalendarContract.Events.STATUS_CONFIRMED
                    }
                    if (status == CalendarContract.Events.STATUS_CANCELED) continue

                    val title = if (titleIdx >= 0) cursor.getString(titleIdx)?.trim() ?: "" else ""
                    if (title.isBlank()) continue

                    if (eventIdIdx < 0 || calIdIdx < 0 || beginIdx < 0) continue
                    val eventId = cursor.getLong(eventIdIdx)
                    val calendarId = cursor.getLong(calIdIdx)
                    val description = if (descIdx >= 0) cursor.getString(descIdx) ?: "" else ""
                    val beginMillis = cursor.getLong(beginIdx)
                    val endEventMillis = if (endIdx >= 0 && !cursor.isNull(endIdx)) {
                        cursor.getLong(endIdx)
                    } else {
                        beginMillis
                    }
                    val allDay = if (allDayIdx >= 0) cursor.getInt(allDayIdx) == 1 else false
                    val calendarName = if (calNameIdx >= 0) {
                        cursor.getString(calNameIdx) ?: "Calendar"
                    } else {
                        "Calendar"
                    }
                    val calendarColor = if (calColorIdx >= 0 && !cursor.isNull(calColorIdx)) {
                        cursor.getInt(calColorIdx)
                    } else {
                        0
                    }

                    events.add(
                        mapOf(
                            "eventId" to eventId.toString(),
                            "calendarId" to calendarId.toString(),
                            "calendarName" to calendarName,
                            "calendarColor" to calendarColor,
                            "title" to title,
                            "description" to description,
                            "beginMillis" to beginMillis,
                            "endMillis" to endEventMillis,
                            "allDay" to allDay
                        )
                    )
                }
            }

            result.success(
                mapOf(
                    "status" to "ok",
                    "events" to events
                )
            )
        } catch (_: SecurityException) {
            result.success(
                mapOf(
                    "status" to "permission_denied",
                    "events" to emptyList<Map<String, Any>>()
                )
            )
        } catch (e: Exception) {
            result.error("CALENDAR_EVENTS_ERROR", e.message ?: "Failed to read calendar events", null)
        }
    }

    private fun handleUpsertEvent(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasCalendarPermissions()) {
            requestCalendarPermissions(call, result)
            return
        }
        performUpsertEvent(call, result)
    }

    private fun performUpsertEvent(call: MethodCall, result: MethodChannel.Result) {
        try {
            val existingEventId = call.argument<String>("eventId")?.toLongOrNull()
            val preferredCalendarId = call.argument<String>("calendarId")?.toLongOrNull()
            val title = call.argument<String>("title") ?: "Assignment Deadline"
            val description = call.argument<String>("description") ?: ""
            val startMillis = call.argument<Number>("startMillis")?.toLong()
                ?: System.currentTimeMillis()
            val endMillis = call.argument<Number>("endMillis")?.toLong()
                ?: (startMillis + 60 * 60 * 1000L)

            val calendarId = findWritableCalendarId(preferredCalendarId)
            if (calendarId == null) {
                // No writable calendar found on device; fall back to opening Calendar app
                openCalendarAppIntent(call, result)
                return
            }

            val timeZone = TimeZone.getDefault().id
            val values = ContentValues().apply {
                put(CalendarContract.Events.TITLE, title)
                put(CalendarContract.Events.DESCRIPTION, description)
                put(CalendarContract.Events.DTSTART, startMillis)
                put(CalendarContract.Events.DTEND, endMillis)
                put(CalendarContract.Events.EVENT_TIMEZONE, timeZone)
            }

            if (existingEventId != null) {
                val updateUri = ContentUris.withAppendedId(
                    CalendarContract.Events.CONTENT_URI,
                    existingEventId
                )
                val rowsUpdated = contentResolver.update(updateUri, values, null, null)
                if (rowsUpdated > 0) {
                    result.success(
                        mapOf(
                            "status" to "synced",
                            "eventId" to existingEventId.toString()
                        )
                    )
                    return
                }
            }

            values.put(CalendarContract.Events.CALENDAR_ID, calendarId)
            val insertedUri = contentResolver.insert(CalendarContract.Events.CONTENT_URI, values)
            val newEventId = insertedUri?.lastPathSegment?.toLongOrNull()

            if (newEventId != null) {
                // Add a 60-minute reminder before the deadline
                try {
                    val reminderValues = ContentValues().apply {
                        put(CalendarContract.Reminders.EVENT_ID, newEventId)
                        put(CalendarContract.Reminders.MINUTES, 60)
                        put(
                            CalendarContract.Reminders.METHOD,
                            CalendarContract.Reminders.METHOD_ALERT
                        )
                    }
                    contentResolver.insert(CalendarContract.Reminders.CONTENT_URI, reminderValues)
                } catch (_: Exception) {
                    // Ignore reminder failure if provider doesn't support it
                }

                result.success(
                    mapOf(
                        "status" to "synced",
                        "eventId" to newEventId.toString()
                    )
                )
            } else {
                openCalendarAppIntent(call, result)
            }
        } catch (_: SecurityException) {
            openCalendarAppIntent(call, result)
        } catch (e: Exception) {
            result.error("CALENDAR_ERROR", e.message ?: "Failed to sync calendar event", null)
        }
    }

    private fun handleDeleteEvent(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasCalendarPermissions()) {
            // Don't prompt on delete if user previously denied; just skip silently
            result.success(false)
            return
        }
        performDeleteEvent(call, result)
    }

    private fun performDeleteEvent(call: MethodCall, result: MethodChannel.Result) {
        try {
            val eventId = call.argument<String>("eventId")?.toLongOrNull()
            if (eventId == null) {
                result.success(false)
                return
            }
            val deleteUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
            val rowsDeleted = contentResolver.delete(deleteUri, null, null)
            result.success(rowsDeleted > 0)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleOpenCalendarInsert(call: MethodCall, result: MethodChannel.Result) {
        openCalendarAppIntent(call, result)
    }

    private fun openCalendarAppIntent(call: MethodCall, result: MethodChannel.Result) {
        try {
            val title = call.argument<String>("title") ?: "Assignment Deadline"
            val description = call.argument<String>("description") ?: ""
            val startMillis = call.argument<Number>("startMillis")?.toLong()
                ?: System.currentTimeMillis()
            val endMillis = call.argument<Number>("endMillis")?.toLong()
                ?: (startMillis + 60 * 60 * 1000L)
            val packageName = call.argument<String>("packageName")
            val alwaysAsk = call.argument<Boolean>("alwaysAsk") ?: false

            val intent = Intent(Intent.ACTION_INSERT).apply {
                data = CalendarContract.Events.CONTENT_URI
                putExtra(CalendarContract.Events.TITLE, title)
                putExtra(CalendarContract.Events.DESCRIPTION, description)
                putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMillis)
                putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMillis)
            }

            if (alwaysAsk) {
                if (intent.resolveActivity(packageManager) != null) {
                    val chooser = Intent.createChooser(intent, "Choose Calendar App")
                    startActivity(chooser)
                    result.success(mapOf("status" to "intent_opened"))
                } else {
                    result.success(mapOf("status" to "no_calendar_app"))
                }
                return
            }

            if (!packageName.isNullOrBlank()) {
                intent.setPackage(packageName)
                if (intent.resolveActivity(packageManager) != null) {
                    startActivity(intent)
                    result.success(mapOf("status" to "intent_opened"))
                    return
                }
                // Selected app no longer installed; fall back to any available calendar app
                intent.setPackage(null)
            }

            if (intent.resolveActivity(packageManager) != null) {
                startActivity(intent)
                result.success(mapOf("status" to "intent_opened"))
            } else {
                result.success(mapOf("status" to "no_calendar_app"))
            }
        } catch (e: Exception) {
            result.error("CALENDAR_INTENT_ERROR", e.message ?: "Could not open calendar app", null)
        }
    }

    private fun findWritableCalendarId(preferredId: Long? = null): Long? {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.VISIBLE
        )
        val selection = "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ?"
        val selectionArgs = arrayOf(
            CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString()
        )

        var primaryId: Long? = null
        var fallbackId: Long? = null
        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(CalendarContract.Calendars._ID)
            val primaryIdx = cursor.getColumnIndex(CalendarContract.Calendars.IS_PRIMARY)
            val visibleIdx = cursor.getColumnIndex(CalendarContract.Calendars.VISIBLE)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIdx)
                val isPrimary = if (primaryIdx >= 0) cursor.getInt(primaryIdx) == 1 else false
                val isVisible = if (visibleIdx >= 0) cursor.getInt(visibleIdx) == 1 else true

                if (preferredId != null && id == preferredId) {
                    return id
                }
                if (primaryId == null && isPrimary && isVisible) {
                    primaryId = id
                }
                if (fallbackId == null && isVisible) {
                    fallbackId = id
                } else if (fallbackId == null) {
                    fallbackId = id
                }
            }
        }
        return primaryId ?: fallbackId
    }
}
