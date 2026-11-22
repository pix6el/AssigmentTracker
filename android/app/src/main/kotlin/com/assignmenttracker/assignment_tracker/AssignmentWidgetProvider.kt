package com.assignmenttracker.assignment_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

class AssignmentWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private const val PREFS_NAME = "assignment_tracker_widget_prefs"
        private const val KEY_TITLE = "title"
        private const val KEY_STYLE = "style"
        private const val KEY_COUNT_LABEL = "count_label"
        private const val KEY_EMPTY_TEXT = "empty_text"
        private const val KEY_MORE_TEXT = "more_text"
        private const val KEY_ITEMS_JSON = "items_json"

        private val ROW_IDS = intArrayOf(
            R.id.row_1,
            R.id.row_2,
            R.id.row_3,
            R.id.row_4,
            R.id.row_5,
            R.id.row_6,
            R.id.row_7
        )
        private val TITLE_IDS = intArrayOf(
            R.id.row_1_title,
            R.id.row_2_title,
            R.id.row_3_title,
            R.id.row_4_title,
            R.id.row_5_title,
            R.id.row_6_title,
            R.id.row_7_title
        )
        private val META_IDS = intArrayOf(
            R.id.row_1_meta,
            R.id.row_2_meta,
            R.id.row_3_meta,
            R.id.row_4_meta,
            R.id.row_5_meta,
            R.id.row_6_meta,
            R.id.row_7_meta
        )

        fun saveAndRefresh(
            context: Context,
            title: String,
            style: String,
            countLabel: String,
            emptyText: String,
            moreText: String,
            itemsJson: String
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString(KEY_TITLE, title)
                .putString(KEY_STYLE, style)
                .putString(KEY_COUNT_LABEL, countLabel)
                .putString(KEY_EMPTY_TEXT, emptyText)
                .putString(KEY_MORE_TEXT, moreText)
                .putString(KEY_ITEMS_JSON, itemsJson)
                .apply()

            updateAllWidgets(context)
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, AssignmentWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString(KEY_TITLE, "Upcoming Tasks") ?: "Upcoming Tasks"
            val style = prefs.getString(KEY_STYLE, "light") ?: "light"
            val countLabel = prefs.getString(KEY_COUNT_LABEL, "") ?: ""
            val emptyText = prefs.getString(KEY_EMPTY_TEXT, "All caught up! Tap to open.")
                ?: "All caught up! Tap to open."
            val moreText = prefs.getString(KEY_MORE_TEXT, "") ?: ""
            val itemsJson = prefs.getString(KEY_ITEMS_JSON, "[]") ?: "[]"

            val views = RemoteViews(context.packageName, R.layout.widget_assignment_tracker)

            // Apply theme colors & background
            val bgRes: Int
            val headerColor: Int
            val primaryTextColor: Int
            val secondaryTextColor: Int
            val accentColor: Int
            val overdueColor: Int

            when (style) {
                "dark" -> {
                    bgRes = R.drawable.widget_bg_dark
                    headerColor = Color.parseColor("#F3F4F6")
                    primaryTextColor = Color.parseColor("#F9FAFB")
                    secondaryTextColor = Color.parseColor("#9CA3AF")
                    accentColor = Color.parseColor("#8C9EFF")
                    overdueColor = Color.parseColor("#FF8A80")
                }
                "indigo" -> {
                    bgRes = R.drawable.widget_bg_indigo
                    headerColor = Color.parseColor("#FFFFFF")
                    primaryTextColor = Color.parseColor("#F8FAFC")
                    secondaryTextColor = Color.parseColor("#C7D2FE")
                    accentColor = Color.parseColor("#A5B4FC")
                    overdueColor = Color.parseColor("#FCA5A5")
                }
                "transparent" -> {
                    bgRes = R.drawable.widget_bg_transparent
                    headerColor = Color.parseColor("#FFFFFF")
                    primaryTextColor = Color.parseColor("#FFFFFF")
                    secondaryTextColor = Color.parseColor("#E2E8F0")
                    accentColor = Color.parseColor("#C7D2FE")
                    overdueColor = Color.parseColor("#FCA5A5")
                }
                else -> {
                    bgRes = R.drawable.widget_bg_light
                    headerColor = Color.parseColor("#111827")
                    primaryTextColor = Color.parseColor("#1F2937")
                    secondaryTextColor = Color.parseColor("#6B7280")
                    accentColor = Color.parseColor("#3F51B5")
                    overdueColor = Color.parseColor("#DC2626")
                }
            }

            views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextColor(R.id.widget_title, headerColor)
            views.setTextViewText(R.id.widget_count, countLabel)
            views.setTextColor(R.id.widget_count, accentColor)
            views.setTextColor(R.id.widget_empty, secondaryTextColor)
            views.setTextColor(R.id.widget_more, accentColor)

            // Parse items
            val items = try {
                JSONArray(itemsJson)
            } catch (_: Exception) {
                JSONArray()
            }

            val itemCount = minOf(items.length(), ROW_IDS.size)
            if (itemCount == 0) {
                views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
                views.setTextViewText(R.id.widget_empty, emptyText)
            } else {
                views.setViewVisibility(R.id.widget_empty, View.GONE)
            }

            for (i in ROW_IDS.indices) {
                if (i < itemCount) {
                    val obj = items.optJSONObject(i)
                    val itemTitle = obj?.optString("title", "") ?: ""
                    val itemMeta = obj?.optString("meta", "") ?: ""
                    val isOverdue = obj?.optBoolean("isOverdue", false) ?: false
                    val isCompleted = obj?.optBoolean("isCompleted", false) ?: false

                    val prefix = if (isCompleted) "✓ " else "• "
                    views.setViewVisibility(ROW_IDS[i], View.VISIBLE)
                    views.setTextViewText(TITLE_IDS[i], "$prefix$itemTitle")
                    views.setTextColor(
                        TITLE_IDS[i],
                        if (isCompleted) secondaryTextColor else primaryTextColor
                    )

                    if (itemMeta.isNotEmpty()) {
                        views.setViewVisibility(META_IDS[i], View.VISIBLE)
                        views.setTextViewText(META_IDS[i], itemMeta)
                        views.setTextColor(
                            META_IDS[i],
                            if (isOverdue && !isCompleted) overdueColor else secondaryTextColor
                        )
                    } else {
                        views.setViewVisibility(META_IDS[i], View.GONE)
                    }
                } else {
                    views.setViewVisibility(ROW_IDS[i], View.GONE)
                }
            }

            if (moreText.isNotEmpty()) {
                views.setViewVisibility(R.id.widget_more, View.VISIBLE)
                views.setTextViewText(R.id.widget_more, moreText)
            } else {
                views.setViewVisibility(R.id.widget_more, View.GONE)
            }

            // Open app when tapping the widget
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                pendingFlags
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
