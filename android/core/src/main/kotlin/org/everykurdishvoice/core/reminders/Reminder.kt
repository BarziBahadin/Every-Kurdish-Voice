package org.everykurdishvoice.core.reminders

import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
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
) {
    /** The next time it rings after [now], or null when a one-off is in the past or the repeats have ended. Seconds are dropped. */
    fun next(now: ZonedDateTime): ZonedDateTime? {
        val first = Instant.ofEpochMilli(at).atZone(now.zone).truncatedTo(ChronoUnit.MINUTES)
        val next = when (frequency) {
            Frequency.ONCE -> first.takeIf { it.isAfter(now) }
            Frequency.DAILY -> Clock.next(now, first.hour, first.minute, null)
            Frequency.WEEKLY -> Clock.next(now, first.hour, first.minute, first.dayOfWeek.value % 7 + 1)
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

    /** One-off times that replace an endless repeat when there's an end (at most 30); null means repeat forever or once. */
    fun occurrences(zone: ZoneId = ZoneId.systemDefault()): List<Instant>? {
        val end = end ?: return null
        if (frequency == Frequency.ONCE) return null
        val step = if (frequency == Frequency.DAILY) 1L else 7L
        return generateSequence(Instant.ofEpochMilli(at).atZone(zone)) { it.plusDays(step) }
            .map { it.toInstant() }.takeWhile { it.toEpochMilli() < end }.take(30).toList()
    }

    fun summary(dialect: Dialect, now: ZonedDateTime): String {
        val whenText = next(now)?.let { KurdishTime.`when`(it, frequency, dialect, now) } ?: Phrase.PAST_TIME.text(dialect)
        val count = occurrences(now.zone)?.size ?: return "«$title»، $whenText"
        val times = KurdishTime.digits("$count", dialect)
        return "«$title»، $whenText" + when (dialect) {
            Dialect.SORANI -> "، $times جار"
            Dialect.KURMANJI -> ", $times caran"
            Dialect.BADINI -> "، $times جاران"
        }
    }
}

/** Where reminders live. The Android app adds alarms on top of this. */
interface ReminderStore {
    fun all(): List<Reminder>
    fun save(reminder: Reminder)
    fun remove(ids: Collection<String>)
}

/** Reminders in one JSON file on the phone. Never sent anywhere. */
class FileReminderStore(private val file: File) : ReminderStore {
    private val json = Json { ignoreUnknownKeys = true }
    private val serializer = ListSerializer(Reminder.serializer())

    @Synchronized
    override fun all(): List<Reminder> =
        if (file.exists()) runCatching { json.decodeFromString(serializer, file.readText()) }.getOrDefault(emptyList()) else emptyList()

    @Synchronized
    override fun save(reminder: Reminder) = write(all().filter { it.id != reminder.id } + reminder)

    @Synchronized
    override fun remove(ids: Collection<String>) = write(all().filter { it.id !in ids })

    private fun write(items: List<Reminder>) {
        file.parentFile?.mkdirs()
        val temp = File(file.path + ".tmp")
        temp.writeText(json.encodeToString(serializer, items))
        if (!temp.renameTo(file)) { file.delete(); temp.renameTo(file) }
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
