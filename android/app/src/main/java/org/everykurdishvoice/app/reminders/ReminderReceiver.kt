package org.everykurdishvoice.app.reminders

import android.Manifest
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.everykurdishvoice.app.Locales
import org.everykurdishvoice.app.MainActivity
import org.everykurdishvoice.app.Notifications
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.container
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.Frequency
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.Reminder

/** An alarm went off: a normal notification on the reminder channel (its sound once), then the next one is set or a one-off dropped. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val store = context.container.reminderStore
        val reminder = intent.getStringExtra(EXTRA_ID)?.let(store::find) ?: return
        show(context, reminder, intent.getLongExtra(EXTRA_AT, 0).takeIf { it > 0 } ?: System.currentTimeMillis())
        if (reminder.frequency == Frequency.ONCE) store.remove(listOf(reminder.id)) else store.schedule(reminder)
    }

    companion object {
        const val EXTRA_ID = "reminder"
        /** When it was due, in epoch milliseconds. */
        const val EXTRA_AT = "at"
        /** On the tap: the reminder's words, for MainActivity. */
        const val EXTRA_TITLE = "reminderTitle"

        /** [at] shows on the notification, so one shown late after a restart says when it was due. */
        fun show(context: Context, reminder: Reminder, at: Long) {
            val dialect = Dialect.of(reminder.title) ?: Dialect.SORANI
            val open = PendingIntent.getActivity(
                context, reminder.id.hashCode(),
                Intent(context, MainActivity::class.java).putExtra(EXTRA_TITLE, reminder.title).putExtra(EXTRA_AT, at),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val notification = NotificationCompat.Builder(Locales.wrap(context), Notifications.REMINDER_CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_listen)
                .setContentTitle(Phrase.NOTIFICATION_TITLE.text(dialect))
                .setContentText(reminder.title)
                .setStyle(NotificationCompat.BigTextStyle().bigText(reminder.title))
                .setWhen(at)
                .setShowWhen(true)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED ||
                android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.TIRAMISU
            ) {
                NotificationManagerCompat.from(context).notify(reminder.id.hashCode(), notification)
            }
        }
    }
}

/** Alarms are forgotten on reboot and app update, and a new time zone or clock moves «at 5»: set them again. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        context.container.reminderStore.scheduleAll()
        context.container.commands.alarms().forEach(context.container.alarms::schedule)
    }
}
