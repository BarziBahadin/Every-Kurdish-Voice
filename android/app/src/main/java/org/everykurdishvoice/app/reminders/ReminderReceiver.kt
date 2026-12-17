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

/** An alarm went off: show the reminder (sound, lock screen), then set the next one or drop a one-off. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val store = context.container.reminderStore
        val reminder = intent.getStringExtra(EXTRA_ID)?.let(store::find) ?: return
        val dialect = Dialect.of(reminder.title) ?: Dialect.SORANI
        val open = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(Locales.wrap(context), Notifications.REMINDER_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_listen)
            .setContentTitle(Phrase.NOTIFICATION_TITLE.text(dialect))
            .setContentText(reminder.title)
            .setStyle(NotificationCompat.BigTextStyle().bigText(reminder.title))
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
        if (reminder.frequency == Frequency.ONCE) store.remove(listOf(reminder.id)) else store.schedule(reminder)
    }

    companion object {
        const val EXTRA_ID = "reminder"
    }
}

/** Alarms are forgotten on reboot and app update: set them again. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        context.container.reminderStore.scheduleAll()
        context.container.commands.alarms().forEach(context.container.alarms::schedule)
    }
}
