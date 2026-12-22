package org.everykurdishvoice.app.reminders

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.everykurdishvoice.core.reminders.FileReminderStore
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderStore
import java.io.File
import java.time.ZoneId
import java.time.ZonedDateTime

/** Reminders saved in a local file, each with an alarm. Alarms do not survive a reboot: [BootReceiver] re-adds them. */
class AlarmReminderStore(private val context: Context, file: File) : ReminderStore {
    private val file = FileReminderStore(file)
    private val alarms = context.getSystemService(AlarmManager::class.java)

    override fun all() = file.all()

    override fun save(reminder: Reminder) {
        val kept = reminder.kept(ZoneId.systemDefault())
        file.save(kept)
        schedule(kept)
    }

    override fun remove(ids: Collection<String>) {
        file.remove(ids)
        ids.forEach { alarms.cancel(intent(it)) }
    }

    /** Each alarm first, then the file and its damaged copies. */
    override fun deleteAll(): Boolean {
        all().forEach { alarms.cancel(intent(it.id)) }
        return file.deleteAll()
    }

    /** After a restart, an update, a new time zone or clock: the same clock time, and a one-off missed meanwhile is shown late. */
    fun scheduleAll() {
        val now = ZonedDateTime.now()
        // Each on its own: a file that can't be written (a full phone) must not leave the others, or the timers, without an alarm.
        all().forEach { saved ->
            val reminder = saved.kept(now.zone).also { if (it != saved) runCatching { file.save(it) } }
            if (reminder.missed(now)) {
                ReminderReceiver.show(context, reminder, reminder.at)
                // shortcut: not removed from a full phone, it is shown late again at the next start; fine while that is rare.
                runCatching { remove(listOf(reminder.id)) }
            } else {
                runCatching { schedule(reminder) }
            }
        }
    }

    /** Rings at the next time; a one-off in the past or ended repeats are dropped. */
    fun schedule(reminder: Reminder) {
        val next = reminder.next(ZonedDateTime.now()) ?: return remove(listOf(reminder.id))
        val at = next.toInstant().toEpochMilli()
        // Exact when the user allowed it; otherwise Android may ring a few minutes late in deep sleep.
        if (alarms.canScheduleExactAlarmsCompat()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent(reminder.id, at))
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent(reminder.id, at))
        }
    }

    fun find(id: String) = all().firstOrNull { it.id == id }

    /** [at]: when it is due, for the notification. Not part of the match, so cancel finds it without. */
    private fun intent(id: String, at: Long = 0): PendingIntent = PendingIntent.getBroadcast(
        context, id.hashCode(),
        Intent(context, ReminderReceiver::class.java).putExtra(ReminderReceiver.EXTRA_ID, id).putExtra(ReminderReceiver.EXTRA_AT, at),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
}

internal fun AlarmManager.canScheduleExactAlarmsCompat() =
    android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.S || canScheduleExactAlarms()
