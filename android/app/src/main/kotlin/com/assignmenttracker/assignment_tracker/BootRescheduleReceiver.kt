package com.assignmenttracker.assignment_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootRescheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            DeadlineNotificationReceiver.rescheduleFromPrefs(context)
        }
    }
}
