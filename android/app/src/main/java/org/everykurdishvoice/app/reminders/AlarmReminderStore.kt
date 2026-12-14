package org.everykurdishvoice.app.reminders

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.everykurdishvoice.core.reminders.FileReminderStore
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderStore
import java.io.File
import java.time.ZonedDateTime

/** Reminders saved in a local file, each with an alarm. Alarms do not survive a reboot: [BootReceiver] re-adds them. */
class AlarmReminderStore(private val context: Context, file: File) : ReminderStore {
    private val file = FileReminderStore(file)
    private val alarms = context.getSystemService(AlarmManager::class.java)

    override fun all() = file.all()

    override fun save(reminder: Reminder) {
        file.save(reminder)
        schedule(reminder)
    }

    override fun remove(ids: Collection<String>) {
        file.remove(ids)
        ids.forEach { alarms.cancel(intent(it)) }
    }

    fun scheduleAll() = all().forEach(::schedule)

    /** Rings at the next time; a one-off in the past is dropped. */
    fun schedule(reminder: Reminder) {
        val next = reminder.next(ZonedDateTime.now()) ?: return remove(listOf(reminder.id))
        val at = next.toInstant().toEpochMilli()
        // Exact when the user allowed it; otherwise Android may ring a few minutes late in deep sleep.
        if (alarms.canScheduleExactAlarmsCompat()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent(reminder.id))
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent(reminder.id))
        }
    }

    fun find(id: String) = all().firstOrNull { it.id == id }

    private fun intent(id: String): PendingIntent = PendingIntent.getBroadcast(
        context, id.hashCode(),
        Intent(context, ReminderReceiver::class.java).putExtra(ReminderReceiver.EXTRA_ID, id),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun AlarmManager.canScheduleExactAlarmsCompat() =
        android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.S || canScheduleExactAlarms()
}
