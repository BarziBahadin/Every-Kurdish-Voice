package org.everykurdishvoice.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.content.Intent
import android.provider.Settings
import org.everykurdishvoice.core.reminders.ReminderDelivery

object Notifications {
    const val WAKE_CHANNEL = "wake"
    const val REMINDER_CHANNEL = "reminders"
    const val ALARM_CHANNEL = "alarms"
    const val WAKE_ID = 1

    /** Notifications on can still mean the reminder channel is off or silent. */
    fun reminderDelivery(context: Context): ReminderDelivery {
        val manager = context.getSystemService(NotificationManager::class.java)
        return ReminderDelivery.of(manager.areNotificationsEnabled(), manager.getNotificationChannel(REMINDER_CHANNEL)?.importance)
    }

    /** The page that fixes [reminderDelivery]: the app's notifications when all are off, else the reminder channel. */
    fun settingsIntent(context: Context): Intent =
        if (!context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
        } else {
            Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_CHANNEL_ID, REMINDER_CHANNEL)
        }.putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)

    fun createChannels(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(WAKE_CHANNEL, context.getString(R.string.wake_channel), NotificationManager.IMPORTANCE_LOW),
        )
        manager.createNotificationChannel(
            NotificationChannel(REMINDER_CHANNEL, context.getString(R.string.reminder_channel), NotificationManager.IMPORTANCE_HIGH).apply {
                enableVibration(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            },
        )
        // Timers and the wake-up alarm: the phone's alarm sound, at the alarm volume.
        manager.createNotificationChannel(
            NotificationChannel(ALARM_CHANNEL, context.getString(R.string.alarm_channel), NotificationManager.IMPORTANCE_HIGH).apply {
                enableVibration(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                setSound(
                    Settings.System.DEFAULT_ALARM_ALERT_URI,
                    AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
                )
            },
        )
    }
}
