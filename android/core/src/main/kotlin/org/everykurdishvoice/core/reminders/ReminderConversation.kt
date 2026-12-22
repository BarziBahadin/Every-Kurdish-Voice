package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.calling.CallMatcher
import java.time.Instant
import java.time.ZonedDateTime
import java.util.UUID

/**
 * The spoken reminder flow: a sentence → a proposal → «بەڵێ» → saved. Port of iOS `Reminders.receive`
 * without notifications: [store] saves, the app schedules alarms. [delivery] reads the phone's notification settings.
 * [unlocked] is false when the phone is locked: saved reminders are then not read aloud, but new ones can still be set.
 * shortcut: of the old "ئۆڤانیا …" command mode only "next reminder" is ported; "morning or evening?" and the rest are not.
 */
class ReminderConversation(
    private val store: ReminderStore,
    private val delivery: () -> ReminderDelivery = { ReminderDelivery() },
    private val clock: () -> ZonedDateTime = { ZonedDateTime.now() },
    private val unlocked: () -> Boolean = { true },
    /** The interface is Kurmanji (or Badini): replies before any sentence. */
    private val interfaceKurmanji: () -> Boolean = { false },
) {
    private sealed interface FollowUp {
        /** [to]: the new time, when it was said together with the change. */
        data class Choose(val matches: List<Reminder>, val remove: Boolean, val to: String) : FollowUp
        data class Edit(val item: Reminder) : FollowUp
        data class Confirm(val items: List<Reminder>, val remove: Boolean) : FollowUp
        data class CancelAll(val all: List<Reminder>) : FollowUp
    }

    private var followUp: FollowUp? = null
    private var deadline: Instant = Instant.MIN

    var message = ""; private set
    /** A reminder whose time wasn't clear, for the editor: what was understood is filled in. */
    var draft: Reminder? = null; private set
    /** Replies follow the dialect of the last sentence that showed one; a lone «بەڵێ» keeps it. Before any, the interface's. */
    val dialect get() = spoken ?: if (interfaceKurmanji()) Dialect.KURMANJI else Dialect.SORANI
    private var spoken: Dialect? = null
    /** The reminder last read by "next reminder", for «دواتر». */
    private var lastReminder: String? = null
    /** What the phone's settings would do to reminders, when last looked. */
    private var warning: Phrase? = null

    /** [shown] ends with something only the phone's settings can fix: show the settings button. */
    fun needsSettings(shown: String) = warning?.let { shown.endsWith(it.text(dialect)) } ?: false

    /** When the app opens: the warning to show if reminders are waiting but the phone would hide or mute them. */
    fun checkDelivery(): String? {
        warning = if (store.all().isEmpty()) null else delivery().warning
        return warning?.text(dialect)
    }

    /** Reminders whose notification was tapped, one a line, until they were seen. [clear], a question or a new sentence leaves them. */
    var tapped: String? = null; private set

    /** A tapped notification is gone, so the app says what it was. */
    fun opened(title: String, at: ZonedDateTime) {
        val said = Phrase.NOTIFICATION_TITLE.text(dialect) + ": «$title»، " + KurdishTime.`when`(at, Frequency.ONCE, dialect, clock())
        tapped = (tapped?.lines().orEmpty() + said).distinct().joinToString("\n")
    }

    /** [tapped] left the screen after [shownFor] milliseconds. Shorter than 2 s doesn't count: a question may have come up at once. */
    fun leftTapped(shownFor: Long) { if (shownFor >= 2_000) tapped = null }

    private var new = emptyList<Reminder>()
    private var changed = false
    /** [message] says that a reminder was just saved, changed or deleted. */
    val settled get() = changed && message.isNotEmpty()
    /** Just saved as new: Undo can delete these again. */
    val added get() = if (settled) remaining(new) else emptyList()
    /** New reminders since the last sentence that wasn't an answer; the [org.everykurdishvoice.core.Router] empties it. */
    var recent = emptyList<Reminder>()

    /** Which of [first], saved before the person corrected the sentence, still ring. A corrected dose must not become two. */
    fun stillThere(first: List<Reminder>): String? =
        remaining(first).ifEmpty { null }?.let { Phrase.STILL_THERE.text(dialect) + " " + summary(it) }

    fun remaining(some: List<Reminder>): List<Reminder> {
        if (some.isEmpty()) return some
        val saved = store.all().map { it.id }
        return some.filter { it.id in saved }
    }

    /** The one that rings first from now on, for Home: «دەرمان بخۆم، سەعات ٥ی ئێوارە». Today needs no day. */
    fun nextOne(): String? {
        val now = clock()
        val (item, at) = store.all().mapNotNull { r -> r.next(now)?.let { r to it } }.minByOrNull { it.second.toInstant() } ?: return null
        val time = if (at.toLocalDate() == now.toLocalDate()) KurdishTime.clock(at, dialect) else KurdishTime.`when`(at, Frequency.ONCE, dialect, now)
        return item.title + (if (dialect == Dialect.KURMANJI) ", " else "، ") + time
    }

    val waiting get() = followUp != null
    val confirming get() = followUp is FollowUp.Confirm || followUp is FollowUp.CancelAll

    /** The answers to the open question that can be tapped instead of said. */
    val answers: List<String>
        get() = when (val step = followUp) {
            is FollowUp.Confirm, is FollowUp.CancelAll -> yesNo
            is FollowUp.Choose -> step.matches.indices.map { KurdishTime.digits("${it + 1}", dialect) }
            else -> emptyList()
        }

    /** The yes and no buttons, in the dialect of the question. */
    val yesNo: List<String>
        get() = when (dialect) {
            Dialect.SORANI -> CallMatcher.yesNo(kurmanji = false)
            Dialect.KURMANJI -> CallMatcher.yesNo(kurmanji = true)
            Dialect.BADINI -> listOf("ئەرێ", "نەخێر")
        }

    fun items(): List<Reminder> {
        val now = clock()
        return store.all().sortedBy { it.next(now)?.toInstant() ?: Instant.MAX }
    }

    /** "Delete all my data": every reminder and the open question. False when one is still there. */
    fun deleteAll(): Boolean {
        clear()
        tapped = null
        new = emptyList()
        recent = emptyList()
        return runCatching { store.deleteAll() }.getOrDefault(false)
    }

    fun clear() {
        followUp = null
        draft = null
        message = ""
        changed = false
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
        Dialect.of(text)?.let { spoken = it }
        changed = false
        val words = Text.words(text.lowercase()) { it == ':' }
        followUp?.let { step ->
            clear()
            message = Phrase.NOTHING_CHANGED.text(dialect)
            val answer = CallMatcher.answer(text)
            val first = words.firstOrNull()
            if (!clock().toInstant().isBefore(deadline) || first == null || answer == false) return true
            when (step) {
                is FollowUp.Choose -> {
                    val index = ReminderParser.number(first)
                    if (words.size == 1 && index != null && index in 1..step.matches.size) {
                        select(step.matches[index - 1], step.remove, step.to)
                        return true
                    }
                }
                is FollowUp.Edit -> { edit(step.item, text, words); return true }
                is FollowUp.Confirm -> if (answer == true) { message = ""; commit(step.items, step.remove); return true }
                is FollowUp.CancelAll -> if (answer == true) {
                    store.remove(step.all.map { it.id })
                    message = Phrase.CANCELLED_ALL.text(dialect)
                    settle(emptyList())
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
                ReminderCommand.List -> message = when {
                    !unlocked() -> Phrase.UNLOCK_FIRST.text(dialect)
                    items.isEmpty() -> Phrase.NO_REMINDERS.text(dialect)
                    else -> (listOf(Phrase.YOUR_REMINDERS.text(dialect)) + items.mapIndexed { i, r ->
                        KurdishTime.digits("${i + 1}", dialect) + ". " + r.summary(dialect, clock())
                    }).joinToString("\n")
                }
                ReminderCommand.CancelAll -> if (items.isEmpty()) message = Phrase.NO_REMINDERS.text(dialect)
                else ask(FollowUp.CancelAll(items), Phrase.CONFIRM_CANCEL_ALL.text(dialect, KurdishTime.digits("${items.size}", dialect)))
                is ReminderCommand.Cancel -> pick(command.query, ReminderCommand.matches(command.query, items), remove = true)
                is ReminderCommand.Change ->
                    pick(command.query, if (command.query.isEmpty()) items else ReminderCommand.matches(command.query, items), remove = false, to = command.to)
            }
            return true
        }
        val request = ReminderParser.parse(text, clock()) ?: return next(words)
        val item = Reminder(title = request.title, at = clock().plusHours(1).toInstant().toEpochMilli(), frequency = request.frequency, end = request.end?.toEpochMilli())
        val date = request.date
        if (date == null) { openEditor(item, request.known); return true }
        val saved = store.all()
        val new = (listOf(date) + request.others).map { time ->
            // each time of a course ends after the same number of days
            item.copy(id = UUID.randomUUID().toString(), at = time.toEpochMilli(), end = request.end?.let { it.toEpochMilli() + time.toEpochMilli() - date.toEpochMilli() })
        }.filter { item -> saved.none { it.isSame(item, clock().zone) } }
        if (new.isEmpty()) message = Phrase.DUPLICATE.text(dialect) else propose(new)
        return true
    }

    /** «ئۆڤانیا بیرخستنەوەی داهاتوو» ("next reminder"), then «دواتر» for the one after. Never on a locked phone. */
    private fun next(words: List<String>): Boolean {
        val said = words.joinToString(" ")
        val command = when {
            lastReminder != null && said in listOf("next", "دواتر") -> said
            words.size > 1 && words[0] in listOf("ئۆڤانیا", "ovanya") -> words.drop(1).joinToString(" ")
            words.size > 3 && words.take(3) == listOf("every", "kurdish", "voice") -> words.drop(3).joinToString(" ")
            else -> return false
        }
        val followUp = command in listOf("next", "دواتر")
        if (!followUp && command !in listOf("next reminder", "بیرخستنەوەی داهاتوو")) return false
        if (!unlocked()) { message = Phrase.UNLOCK_FIRST.text(dialect); return true }
        val items = items()
        val next = if (followUp) {
            val index = items.indexOfFirst { it.id == lastReminder }
            if (index < 0) return false
            items.getOrNull(index + 1)
        } else items.firstOrNull()
        lastReminder = next?.id
        message = next?.summary(dialect, clock()) ?: Phrase.NO_MORE.text(dialect)
        return true
    }

    /** Asks «بەڵێ» before saving, changing or removing [item]. Also used by the reminder list's buttons and the editor. */
    fun propose(item: Reminder, remove: Boolean = false) = propose(listOf(item), remove)

    fun propose(new: List<Reminder>, remove: Boolean = false) {
        val saved = store.all().map { it.id }
        val phrase = when {
            remove -> Phrase.CONFIRM_CANCEL
            new.any { it.id in saved } -> Phrase.CONFIRM_UPDATE
            else -> Phrase.CONFIRM_SAVE
        }
        ask(FollowUp.Confirm(new, remove), phrase.text(dialect, summary(new)))
    }

    /** Several times of one reminder are read back together. */
    private fun summary(items: List<Reminder>) =
        items.joinToString(if (dialect == Dialect.KURMANJI) " û " else " و ") { it.summary(dialect, clock()) }

    /** The time wasn't clear: keep what was understood in [draft] and ask again. */
    private fun openEditor(item: Reminder, known: Instant? = null) {
        draft = known?.let { item.copy(at = it.toEpochMilli()) } ?: item
        // iOS opens its editor and says «set it here»; Android has no editor screen yet. Locked: an example that works.
        message = (if (unlocked()) Phrase.TIME_UNCLEAR else Phrase.SAY_TIME).text(dialect)
    }

    /** A locked phone doesn't tell what is saved, even when it is named. */
    private fun pick(query: String, matches: List<Reminder>, remove: Boolean, to: String = "") {
        when {
            !unlocked() -> message = Phrase.UNLOCK_FIRST.text(dialect)
            matches.isEmpty() -> message = Phrase.NO_MATCH.text(dialect)
            matches.size == 1 -> select(matches[0], remove, to)
            else -> ask(FollowUp.Choose(matches, remove, to), choices(matches))
        }
    }

    private fun select(item: Reminder, remove: Boolean, to: String = "") {
        if (remove) propose(item, remove = true)
        else if (to.isNotEmpty()) ReminderParser.changed(item, to, clock())?.let { propose(it) } ?: openEditor(item)
        else ask(FollowUp.Edit(item), item.summary(dialect, clock()) + "\n" + Phrase.EDIT_HELP.text(dialect))
    }

    private fun edit(item: Reminder, text: String, words: List<String>) {
        val next = item.next(clock())
        val updated = when {
            words.size > 1 && words[0] in listOf("rename", "ناو", "nav", "ناڤ") -> item.copy(title = words.drop(1).joinToString(" "))
            words == listOf("جارێک") && next != null -> item.copy(at = next.toInstant().toEpochMilli(), frequency = Frequency.ONCE, end = null)
            else -> ReminderParser.changed(item, text, clock())
        }
        if (updated == null) message = Phrase.TIME_UNCLEAR.text(dialect) else propose(updated)
    }

    private fun commit(items: List<Reminder>, remove: Boolean) {
        if (remove) {
            store.remove(items.map { it.id })
            message = Phrase.CANCELLED.text(dialect)
            settle(emptyList())
        } else save(items)
    }

    private fun settle(added: List<Reminder>) {
        new = added
        recent = recent + added
        changed = true
    }

    /** All of them or none. A changed reminder is saved under a new id first; only then the old one goes. */
    private fun save(items: List<Reminder>) {
        warning = delivery().warning
        if (warning == Phrase.ALLOW_NOTIFICATIONS && !unlocked()) { // as iOS: kept as the question, for a yes after unlocking
            propose(items)
            message = Phrase.UNLOCK_FIRST.text(dialect) + " " + message
            return
        }
        if (warning == Phrase.ALLOW_NOTIFICATIONS) { message = Phrase.NOTHING_CHANGED.text(dialect) + " " + Phrase.ALLOW_NOTIFICATIONS.text(dialect); return }
        if (items.any { it.next(clock()) == null }) { message = Phrase.FUTURE_TIME.text(dialect); return }
        val old = store.all().map { it.id }.filter { id -> items.any { it.id == id } }
        val fresh = items.map { if (it.id in old) it.copy(id = UUID.randomUUID().toString()) else it }
        try {
            fresh.forEach(store::save)
        } catch (e: Exception) {
            runCatching { store.remove(fresh.map { it.id }) }
            message = Phrase.FAILED.text(dialect)
            return
        }
        if (old.isNotEmpty()) runCatching { store.remove(old) } // the new one is saved: a leftover old one is better than a crash
        settle(fresh.filter { it in items }) // a changed one got a new id, and isn't a second reminder
        message = listOfNotNull(Phrase.SCHEDULED.text(dialect), summary(fresh), warning?.text(dialect)).joinToString(" ")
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
}
