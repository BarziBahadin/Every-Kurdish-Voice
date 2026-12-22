package org.everykurdishvoice.app.commands

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.text.format.DateUtils
import androidx.core.app.NotificationCompat
import org.everykurdishvoice.app.Locales
import org.everykurdishvoice.app.MainActivity
import org.everykurdishvoice.app.Notifications
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.container
import org.everykurdishvoice.app.reminders.canScheduleExactAlarmsCompat
import org.everykurdishvoice.core.commands.CommandStore.Alarm

/**
 * The spoken timer and wake-up alarm. Android rings at the exact time, also in deep sleep; the notification then
 * repeats the alarm sound until «بوەستێنە» is tapped or said. Alarms don't survive a reboot: BootReceiver sets them again.
 */
class Alarms(private val context: Context) {
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)

    /** "Alarms and reminders" in the phone's settings, and notifications: without both it would not ring on time, or at all. */
    val exactAllowed get() = alarms.canScheduleExactAlarmsCompat()
    val canNotify get() = notifications.areNotificationsEnabled()

    fun schedule(alarm: Alarm): Boolean {
        if (!exactAllowed) return false
        alarms.setAlarmClock(AlarmManager.AlarmClockInfo(alarm.end, openApp()), broadcast(RING, alarm.id, alarm.title))
        return true
    }

    /** Also silences it while it rings. */
    fun cancel(id: String) {
        alarms.cancel(broadcast(RING, id))
        notifications.cancel(id, NOTIFICATION)
    }

    /** Silences every alarm that rings now. Android can't list the ones still to come: the known ones are cancelled by id. */
    fun stopRinging() = notifications.activeNotifications.filter { it.id == NOTIFICATION }.forEach { notifications.cancel(it.tag, it.id) }

    fun isRinging(id: String) = notifications.activeNotifications.any { it.id == NOTIFICATION && it.tag == id }

    internal fun ring(id: String, title: String) {
        val words = Locales.wrap(context)
        val notification = NotificationCompat.Builder(words, Notifications.ALARM_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_listen)
            .setContentTitle(title)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(openApp())
            .setOngoing(true)
            .setTimeoutAfter(5 * DateUtils.MINUTE_IN_MILLIS)
            .addAction(0, words.getString(R.string.stop_alarm), broadcast(STOP, id))
            .build()
        notification.flags = notification.flags or Notification.FLAG_INSISTENT // repeats the sound
        notifications.notify(id, NOTIFICATION, notification)
    }

    private fun openApp() = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)

    /** The id is part of the address, so two alarms never share one intent. */
    private fun broadcast(action: String, id: String, title: String? = null): PendingIntent = PendingIntent.getBroadcast(
        context, 0, Intent(action, Uri.fromParts("alarm", id, null), context, AlarmReceiver::class.java).putExtra(TITLE, title),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    internal companion object {
        const val RING = "ring"
        const val STOP = "stop"
        const val TITLE = "title"
        private const val NOTIFICATION = 2
    }
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.schemeSpecificPart ?: return
        val alarms = context.container.alarms
        if (intent.action == Alarms.STOP) alarms.cancel(id) else alarms.ring(id, intent.getStringExtra(Alarms.TITLE).orEmpty())
    }
}
