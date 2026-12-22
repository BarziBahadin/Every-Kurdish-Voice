package org.everykurdishvoice.core.reminders

import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import org.everykurdishvoice.core.PrivateFile
import java.io.IOException
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit
import java.util.UUID

enum class Frequency { ONCE, DAILY, WEEKLY }

/** One reminder. [at] is the first time, in epoch milliseconds; repeats keep its clock time (and weekday). */
@Serializable
data class Reminder(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val at: Long,
    val frequency: Frequency,
    /** For "every day for a week": repeats stop before this time (epoch milliseconds). */
    val end: Long? = null,
    /** The phone's time zone when it was saved: the alarm follows the clock on the wall, so a new zone keeps «at 8». Null: saved before this. */
    val zone: String? = null,
) {
    /** The same clock time in [to]. One saved without a zone only gets [to]: its clock time is unknown. */
    fun kept(to: ZoneId): Reminder {
        val from = zone?.let(ZoneId::of) ?: return copy(zone = to.id)
        if (from == to) return this
        fun move(ms: Long) = Instant.ofEpochMilli(ms).atZone(from).toLocalDateTime().atZone(to).toInstant().toEpochMilli()
        return copy(at = move(at), end = end?.let(::move), zone = to.id)
    }

    /** A one-off whose time passed without it ringing, as when the phone was off: shown late, not dropped. */
    fun missed(now: ZonedDateTime) = frequency == Frequency.ONCE && next(now) == null

    /** The next time it rings after [now], or null when a one-off is in the past or the repeats have ended. Seconds are dropped. */
    fun next(now: ZonedDateTime): ZonedDateTime? {
        val first = Instant.ofEpochMilli(at).atZone(now.zone).truncatedTo(ChronoUnit.MINUTES)
        val from = if (first.isAfter(now)) first.minusMinutes(1) else now // a repeat never rings before its first time
        val next = when (frequency) {
            Frequency.ONCE -> first.takeIf { it.isAfter(now) }
            Frequency.DAILY -> Clock.next(from, first.hour, first.minute, null)
            Frequency.WEEKLY -> Clock.next(from, first.hour, first.minute, first.dayOfWeek.value % 7 + 1)
        }
        return next?.takeIf { end == null || it.toInstant().toEpochMilli() < end }
    }

    /** Same words, same repeat, same clock time (and weekday when weekly): saying it twice shouldn't make two. */
    fun isSame(other: Reminder, zone: ZoneId = ZoneId.systemDefault()): Boolean {
        val a = Instant.ofEpochMilli(at).atZone(zone)
        val b = Instant.ofEpochMilli(other.at).atZone(zone)
        val sameTime = a.hour == b.hour && a.minute == b.minute && when (frequency) {
            Frequency.ONCE -> a.toLocalDate() == b.toLocalDate()
            Frequency.DAILY -> true
            Frequency.WEEKLY -> a.dayOfWeek == b.dayOfWeek
        }
        return frequency == other.frequency && sameTime && ReminderParser.words(title).keys == ReminderParser.words(other.title).keys
    }

    /** Every time a repeat with an end rings; null means repeat forever or once. Unlike iOS there is no cap: the alarm rings until the end. */
    fun occurrences(zone: ZoneId = ZoneId.systemDefault()): List<Instant>? {
        val end = end ?: return null
        if (frequency == Frequency.ONCE) return null
        val step = if (frequency == Frequency.DAILY) 1L else 7L
        return generateSequence(Instant.ofEpochMilli(at).atZone(zone)) { it.plusDays(step) }
            .map { it.toInstant() }.takeWhile { it.toEpochMilli() < end }.toList()
    }

    fun summary(dialect: Dialect, now: ZonedDateTime): String {
        val whenText = next(now)?.let { KurdishTime.`when`(it, frequency, dialect, now) } ?: Phrase.PAST_TIME.text(dialect)
        val dates = occurrences(now.zone)
        val last = dates?.lastOrNull()
        if (dates == null || last == null || end == null) return "«$title»، $whenText"
        // How long it really runs: how many times, until when.
        val times = KurdishTime.digits("${dates.count { it.isAfter(now.toInstant()) }}", dialect)
        val until = KurdishTime.fullDate(last.atZone(now.zone), dialect)
        return "«$title»، $whenText" + when (dialect) {
            Dialect.SORANI -> "، $times جار، تا $until"
            Dialect.KURMANJI -> ", $times caran, heta $until"
            Dialect.BADINI -> "، $times جاران، هەتا $until"
        }
    }
}

/** What the phone's settings let a reminder do. Android says notifications are on even with the reminder channel off or silent. */
data class ReminderDelivery(val allowed: Boolean = true, val heard: Boolean = true) {
    val warning get() = if (!allowed) Phrase.ALLOW_NOTIFICATIONS else if (!heard) Phrase.QUIET else null

    companion object {
        /** [importance]: the reminder channel's (NotificationManager: 0 off, 1 min, 2 low = silent, 3 default); null when unknown. */
        fun of(enabled: Boolean, importance: Int?) = ReminderDelivery(enabled, importance == null || importance >= 3)
    }
}

/** Where reminders live. The Android app adds alarms on top of this. */
interface ReminderStore {
    fun all(): List<Reminder>
    fun save(reminder: Reminder)
    fun remove(ids: Collection<String>)
    /** False when one is still there. */
    fun deleteAll(): Boolean {
        remove(all().map { it.id })
        return all().isEmpty()
    }
}

/** Reminders in one JSON file on the phone. Never sent anywhere. */
class FileReminderStore(file: File) : ReminderStore {
    private val file = PrivateFile(file)
    private val serializer = ListSerializer(Reminder.serializer())

    @Synchronized
    override fun all(): List<Reminder> = runCatching { saved() }.getOrDefault(emptyList())

    @Synchronized
    override fun save(reminder: Reminder) = write(saved().filter { it.id != reminder.id } + reminder)

    @Synchronized
    override fun remove(ids: Collection<String>) = write(saved().filter { it.id !in ids })

    /** Damaged copies too. */
    @Synchronized
    override fun deleteAll() = file.delete()

    /** Throws when the file can't be read yet, so it is never overwritten. A damaged one is kept aside. */
    private fun saved(): List<Reminder> = when (val content = file.read(serializer)) {
        is PrivateFile.Content.Value -> content.value
        PrivateFile.Content.None -> emptyList()
        PrivateFile.Content.NotYet -> throw IOException("reminders can't be read yet")
    }

    private fun write(items: List<Reminder>) {
        if (!file.write(serializer, items)) throw IOException("reminders not saved")
    }
}

/** Calendar maths shared by the parser and [Reminder]. Weekday follows Apple's numbering: 1 = Sunday. */
internal object Clock {
    fun next(after: ZonedDateTime, hour: Int, minute: Int, weekday: Int?): ZonedDateTime {
        var day = after.toLocalDate()
        while (true) {
            val candidate = ZonedDateTime.of(day, java.time.LocalTime.of(hour, minute), after.zone)
            if (candidate.isAfter(after) && (weekday == null || candidate.dayOfWeek.value % 7 + 1 == weekday)) return candidate
            day = day.plusDays(1)
        }
    }
}
