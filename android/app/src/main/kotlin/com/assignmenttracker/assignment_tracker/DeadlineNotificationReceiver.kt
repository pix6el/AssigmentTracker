package com.assignmenttracker.assignment_tracker

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray

class DeadlineNotificationReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 1000)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Assignment Reminder"
        val body = intent.getStringExtra(EXTRA_BODY) ?: "You have an upcoming deadline."
        showNotification(context, id, title, body)
    }

    companion object {
        const val CHANNEL_ID = "assignment_deadlines"
        private const val CHANNEL_NAME = "Assignment Deadlines"
        private const val PREFS_NAME = "assignment_tracker_notification_prefs"
        private const val KEY_SCHEDULED_JSON = "scheduled_json"
        private const val KEY_ACTIVE_IDS = "active_ids"

        private const val EXTRA_ID = "notification_id"
        private const val EXTRA_TITLE = "notification_title"
        private const val EXTRA_BODY = "notification_body"

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val existing = manager.getNotificationChannel(CHANNEL_ID)
                if (existing == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        CHANNEL_NAME,
                        NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        description = "Reminders for upcoming assignment deadlines"
                        enableVibration(true)
                    }
                    manager.createNotificationChannel(channel)
                }
            }
        }

        fun showNotification(context: Context, id: Int, title: String, body: String) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val granted = context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                if (!granted) return
            }

            ensureChannel(context)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val contentIntent = PendingIntent.getActivity(context, id, launchIntent, pendingFlags)

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                android.app.Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                android.app.Notification.Builder(context)
            }

            val notification = builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(android.app.Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .build()

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(id, notification)
        }

        fun scheduleAll(context: Context, notificationsJson: String) {
            ensureChannel(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

            // Cancel previously scheduled alarms
            val previousIds = prefs.getStringSet(KEY_ACTIVE_IDS, emptySet()) ?: emptySet()
            for (idStr in previousIds) {
                val id = idStr.toIntOrNull() ?: continue
                val cancelIntent = Intent(context, DeadlineNotificationReceiver::class.java)
                val pi = buildBroadcastPendingIntent(context, id, cancelIntent)
                alarmManager.cancel(pi)
                pi.cancel()
            }

            // Save latest JSON for boot reschedule
            prefs.edit().putString(KEY_SCHEDULED_JSON, notificationsJson).apply()

            val now = System.currentTimeMillis()
            val newIds = mutableSetOf<String>()

            val array = try {
                JSONArray(notificationsJson)
            } catch (_: Exception) {
                JSONArray()
            }

            for (i in 0 until array.length()) {
                val obj = array.optJSONObject(i) ?: continue
                val id = obj.optInt("id", 1000 + i)
                val title = obj.optString("title", "Assignment Reminder")
                val body = obj.optString("body", "Upcoming deadline")
                val triggerAtMillis = obj.optLong("triggerAtMillis", 0L)

                if (triggerAtMillis <= now) continue

                val intent = Intent(context, DeadlineNotificationReceiver::class.java).apply {
                    putExtra(EXTRA_ID, id)
                    putExtra(EXTRA_TITLE, title)
                    putExtra(EXTRA_BODY, body)
                }
                val pi = buildBroadcastPendingIntent(context, id, intent)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                }
                newIds.add(id.toString())
            }

            prefs.edit().putStringSet(KEY_ACTIVE_IDS, newIds).apply()
        }

        fun rescheduleFromPrefs(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val savedJson = prefs.getString(KEY_SCHEDULED_JSON, null) ?: return
            scheduleAll(context, savedJson)
        }

        private fun buildBroadcastPendingIntent(
            context: Context,
            requestCode: Int,
            intent: Intent
        ): PendingIntent {
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }
    }
}
