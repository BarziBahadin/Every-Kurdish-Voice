package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.Text
import java.time.Instant
import java.time.ZonedDateTime

/**
 * The spoken reminder flow: a sentence → a proposal → «بەڵێ» → saved. Port of iOS `Reminders.receive`
 * without notifications: [store] saves, the app schedules alarms. [canNotify] is false without permission.
 * shortcut: the old "ئۆڤانیا …" command mode and the "morning or evening?" follow-up are not ported.
 */
class ReminderConversation(
    private val store: ReminderStore,
    private val canNotify: () -> Boolean = { true },
    private val clock: () -> ZonedDateTime = { ZonedDateTime.now() },
) {
    private sealed interface FollowUp {
        data class Choose(val matches: List<Reminder>, val remove: Boolean) : FollowUp
        data class Edit(val item: Reminder) : FollowUp
        data class Confirm(val item: Reminder, val remove: Boolean) : FollowUp
        data class CancelAll(val all: List<Reminder>) : FollowUp
    }

    private var followUp: FollowUp? = null
    private var deadline: Instant = Instant.MIN

    var message = ""; private set
    /** A reminder heard without a time, for the editor. */
    var draft: Reminder? = null; private set
    /** Replies follow the dialect of the last sentence that showed one; a lone «بەڵێ» keeps it. */
    var dialect = Dialect.SORANI; private set

    val waiting get() = followUp != null
    val confirming get() = followUp is FollowUp.Confirm || followUp is FollowUp.CancelAll

    fun items(): List<Reminder> {
        val now = clock()
        return store.all().sortedBy { it.next(now)?.toInstant() ?: Instant.MAX }
    }

    fun clear() {
        followUp = null
        draft = null
        message = ""
    }

    /** Call about once a second: after 60 s an unanswered question is dropped with a short note. */
    fun expireIfDue() {
        if (followUp != null && clock().toInstant().isAfter(deadline)) {
            clear()
            message = Phrase.EXPIRED.text(dialect)
        }
    }

    /** Returns true when the text was a reminder request, a reminder command or a reply to one. */
    fun receive(text: String): Boolean {
        Dialect.of(text)?.let { dialect = it }
        val words = Text.words(text.lowercase()) { it == ':' }
        followUp?.let { step ->
            clear()
            message = Phrase.NOTHING_CHANGED.text(dialect)
            val first = words.firstOrNull()
            if (!clock().toInstant().isBefore(deadline) || first == null || first in noWords) return true
            when (step) {
                is FollowUp.Choose -> {
                    val index = ReminderParser.number(first)
                    if (words.size == 1 && index != null && index in 1..step.matches.size) {
                        select(step.matches[index - 1], step.remove)
                        return true
                    }
                }
                is FollowUp.Edit -> { edit(step.item, text, words); return true }
                is FollowUp.Confirm -> if (words.size <= 2 && first in yes) { commit(step.item, step.remove); return true }
                is FollowUp.CancelAll -> if (words.size <= 2 && first in yes) {
                    store.remove(step.all.map { it.id })
                    message = Phrase.CANCELLED_ALL.text(dialect)
                    return true
                }
            }
            // Not an answer: the question is dropped and the sentence is handled as a new request.
            // The Router says «nothing changed» only if nothing else answers it.
        }
        message = ""
        ReminderCommand.parse(text)?.let { command ->
            val items = items()
            when (command) {
                ReminderCommand.List -> message = if (items.isEmpty()) Phrase.NO_REMINDERS.text(dialect)
                else (listOf(Phrase.YOUR_REMINDERS.text(dialect)) + items.mapIndexed { i, r ->
                    KurdishTime.digits("${i + 1}", dialect) + ". " + r.summary(dialect, clock())
                }).joinToString("\n")
                ReminderCommand.CancelAll -> if (items.isEmpty()) message = Phrase.NO_REMINDERS.text(dialect)
                else ask(FollowUp.CancelAll(items), Phrase.CONFIRM_CANCEL_ALL.text(dialect, KurdishTime.digits("${items.size}", dialect)))
                is ReminderCommand.Cancel -> {
                    val matches = ReminderCommand.matches(command.query, items)
                    when (matches.size) {
                        0 -> message = Phrase.NO_MATCH.text(dialect)
                        1 -> propose(matches[0], remove = true)
                        else -> ask(FollowUp.Choose(matches, remove = true), choices(matches))
                    }
                }
            }
            return true
        }
        val request = ReminderParser.parse(text, clock()) ?: return false
        val date = request.date
        if (date == null) {
            draft = Reminder(title = request.title, at = clock().plusHours(1).toInstant().toEpochMilli(), frequency = request.frequency, end = request.end?.toEpochMilli())
            message = Phrase.TIME_UNCLEAR.text(dialect)
            return true
        }
        val item = Reminder(title = request.title, at = date.toEpochMilli(), frequency = request.frequency, end = request.end?.toEpochMilli())
        if (store.all().any { it.isSame(item, clock().zone) }) {
            message = Phrase.DUPLICATE.text(dialect)
            return true
        }
        propose(item)
        return true
    }

    /** Asks «بەڵێ» before saving, changing or removing [item]. Also used by the reminder list's buttons. */
    fun propose(item: Reminder, remove: Boolean = false) {
        val phrase = when {
            remove -> Phrase.CONFIRM_CANCEL
            store.all().any { it.id == item.id } -> Phrase.CONFIRM_UPDATE
            else -> Phrase.CONFIRM_SAVE
        }
        ask(FollowUp.Confirm(item, remove), phrase.text(dialect, item.summary(dialect, clock())))
    }

    private fun select(item: Reminder, remove: Boolean) {
        if (remove) propose(item, remove = true)
        else ask(FollowUp.Edit(item), item.summary(dialect, clock()) + "\n" + Phrase.EDIT_HELP.text(dialect))
    }

    private fun edit(item: Reminder, text: String, words: List<String>) {
        val request = ReminderParser.parse("بیرخستنەوە $text", clock())
        val date = request?.date
        when {
            request != null && date != null ->
                propose(item.copy(at = date.toEpochMilli(), frequency = if (request.frequency != Frequency.ONCE) request.frequency else item.frequency))
            words.size > 1 && words[0] in listOf("rename", "ناو", "nav", "ناڤ") -> propose(item.copy(title = words.drop(1).joinToString(" ")))
            words.size == 1 && words[0] in frequencies -> {
                val next = item.next(clock())?.toInstant()?.toEpochMilli() ?: item.at
                propose(item.copy(at = next, frequency = frequencies.getValue(words[0])))
            }
            else -> message = Phrase.TIME_UNCLEAR.text(dialect)
        }
    }

    private fun commit(item: Reminder, remove: Boolean) {
        if (remove) {
            store.remove(listOf(item.id))
            message = Phrase.CANCELLED.text(dialect)
            return
        }
        if (!canNotify()) { message = Phrase.ALLOW_NOTIFICATIONS.text(dialect); return }
        if (item.next(clock()) == null) { message = Phrase.FUTURE_TIME.text(dialect); return }
        store.save(item)
        message = Phrase.SCHEDULED.text(dialect) + " " + item.summary(dialect, clock())
    }

    private fun ask(next: FollowUp, prompt: String) {
        clear()
        followUp = next
        message = prompt
        deadline = clock().toInstant().plusSeconds(60)
    }

    private fun choices(matches: List<Reminder>) = Phrase.WHICH_NUMBER.text(dialect) + "\n" + matches.mapIndexed { i, r ->
        KurdishTime.digits("${i + 1}", dialect) + ". " + r.summary(dialect, clock())
    }.joinToString("\n")

    private companion object {
        val yes = setOf("yes", "بەڵێ", "بەڵی", "erê", "ere", "ئەرێ", "ئا", "a", "باشە", "belê", "bele")
        val noWords = setOf("no", "نەخێر", "نا", "cancel")
        val frequencies = mapOf(
            "once" to Frequency.ONCE, "جارێک" to Frequency.ONCE, "daily" to Frequency.DAILY, "ڕۆژانە" to Frequency.DAILY,
            "weekly" to Frequency.WEEKLY, "هەفتانە" to Frequency.WEEKLY,
        )
    }
}
