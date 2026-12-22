package org.everykurdishvoice.core

import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.commands.CommandResult
import org.everykurdishvoice.core.commands.asWritten
import org.everykurdishvoice.core.commands.leavesSomething
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.callingFirst
import org.everykurdishvoice.core.commands.commandsFirst
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.ZonedDateTime

/**
 * What to do with one final sentence: say [reply], then dial, run [action] or show [app].
 * [cancelled]: Clear or a newer sentence stopped it; say and do nothing.
 * [hint]: nothing understood a sentence that sounds like a request; [reply] is the hint, and the screen shows «چی بڵێم؟».
 */
data class Outcome(
    val reply: String,
    val history: HistoryAction,
    val dial: Dial? = null,
    val action: Action? = null,
    val app: VoiceCommands.AppAction? = null,
    val cancelled: Boolean = false,
    val hint: Boolean = false,
    /** «ئەمە ڕاستە» or a correction of text that already ran: [reply] is said, nothing is done and nothing goes to History. */
    val again: Boolean = false,
    /** Said aloud before [reply]: the reminder from before a correction still rings. The screen shows [Router.stillThere]. */
    val sayFirst: String = "",
)

/**
 * Routes a final transcript: Help, the fixed commands, calling, then reminders, then fixed answers (the iOS order).
 * Calling is skipped for a reminder ("remind me to phone mum") or a fixed question such as prayer time («بانگی ئێوارە»).
 * Shared by the screen and the wake-word service so a «بەڵێ» reaches whichever asked.
 */
class Router(
    val calls: CallConversation,
    val reminders: ReminderConversation,
    val answers: QuickAnswer,
    val commands: VoiceCommands,
    private val whatsAppAllowed: () -> Boolean = { false },
    private val clock: () -> ZonedDateTime = { ZonedDateTime.now() },
    /** The interface is Kurmanji (or Badini): for what is said without a sentence to follow, such as the hint. */
    private val interfaceKurmanji: () -> Boolean = { false },
) {
    val waiting get() = otherQuestion || commands.waiting
    val confirming get() = calls.confirming || reminders.confirming || commands.confirming
    private val otherQuestion get() = calls.waiting || reminders.waiting
    /** The yes and no buttons, in the language of the open question. */
    val yesNo: List<String> get() = when {
        calls.waiting -> calls.yesNo
        reminders.waiting -> reminders.yesNo
        else -> commands.yesNo
    }

    /** The last sentence that was only written down, for "copy" and "share". */
    private var transcript = ""
    /** The last number handed to the phone, for "call again". */
    private var lastDialled: String? = null

    /** The text on the result screen: whether «ئەمە ڕاستە» or a correction still has something to do. */
    private var reviewed = ReviewedText()
    /** Saved from the text before the person corrected it. */
    var firstReminders = emptyList<Reminder>(); private set
    /** Said for as long as it is true. */
    val stillThere get() = reminders.stillThere(firstReminders)

    /** The text being corrected, from when the person began to type: another sentence may take the screen meanwhile. */
    class Edited internal constructor(internal val reviewed: ReviewedText, internal val first: List<Reminder>, internal val settled: String?)

    fun edited() = Edited(reviewed, (firstReminders + reminders.recent).distinctBy { it.id }, reminders.message.takeIf { reminders.settled })

    /** A plain yes or no to the open question: no new text on the result screen. */
    fun isAnswer(text: String) = waiting && CallMatcher.answer(text) != null

    /** The last reply is followed by a call: saying it again would drop the call. */
    private var dialling = false

    /**
     * One microphone user at a time, so each recording comes here once: iOS passes a recording id, Android needs none.
     * [tapped]: a yes, no or number button, as if said, but no new text on the result screen.
     */
    suspend fun handle(said: String, tapped: Boolean = false): Outcome {
        val answers = tapped || isAnswer(said)
        if (!answers) {
            reviewed = ReviewedText().apply { run(said) }
            firstReminders = emptyList()
            reminders.recent = emptyList()
        }
        val outcome = route(said, confirmed = false)
        if (!outcome.cancelled) reviewed.answered = answers || understood(outcome)
        dialling = outcome.dial != null
        return outcome
    }

    /** Whether «ئەمە ڕاستە» would do anything for [text], the text on the result screen. */
    fun offers(text: String) = reviewed.offers(text, commands.waiting)

    /**
     * «ئەمە ڕاستە», or a saved correction: routed like speech, but as a new request, never the answer to an open question,
     * which it cancels. Number repair only if the text isn't understood as written. [shown]: the reply on the screen.
     * [from]: the text being corrected, when that isn't the one on the screen any more; unchanged, nothing happens (null).
     * Unchanged text or a second tap runs nothing ([Outcome.again]): [shown] is said again. Port of iOS `DictationSession.confirm`.
     */
    suspend fun correct(text: String, shown: String, from: Edited? = null): Outcome? {
        if (text.isBlank()) return null
        val before = from ?: edited()
        val step = before.reviewed.step(text)
        if (step == ReviewedText.Step.SayAgain && before.reviewed !== reviewed) return null
        if (step == ReviewedText.Step.SayAgain && shown.isNotBlank()) return Outcome(if (dialling) "" else shown, HistoryAction.NONE, again = true)
        clear()
        reviewed = before.reviewed
        before.settled?.let(reviewed::keep)
        firstReminders = before.first
        reminders.recent = before.first
        val kurmanji = interfaceKurmanji()
        if (step is ReviewedText.Step.Done) {
            reviewed.run(text)
            return remember(Outcome(CorrectionTexts.earlier(kurmanji, step.reply), HistoryAction.NONE, again = true))
        }
        val earlier = reviewed.takeEarlier()
        val still = stillThere
        reviewed.run(text)
        val outcome = route(text, confirmed = true)
        if (!outcome.cancelled) reviewed.answered = understood(outcome) || !commands.waiting
        dialling = outcome.dial != null
        if (still != null && !outcome.cancelled) return outcome.copy(sayFirst = still)
        // Undo nothing, but say what the misheard text did.
        if (earlier == null || outcome.cancelled) return outcome
        return outcome.copy(reply = listOf(CorrectionTexts.earlier(kurmanji, earlier), outcome.reply).filter { it.isNotBlank() }.joinToString("\n\n"))
    }

    /** «کامیان؟» is only a guess. */
    private fun understood(outcome: Outcome) = outcome.history != HistoryAction.NONE && commands.choices.isEmpty()

    /** [confirmed]: typed or confirmed text (see [correct]). */
    private suspend fun route(said: String, confirmed: Boolean): Outcome {
        var text = if (confirmed) said else SpokenTime.repair(said) // misheard «بیرم بخەرەوە», «تایمەر» and lengths of time
        if (CallMatcher.asksForHelp(text)) { // drops every other question; calling keeps or replaces its own
            reminders.clear()
            commands.clear()
        }
        var found = commands.find(text)
        if (confirmed) asWritten(text, found, clock()).takeIf { it != text }?.let { text = it; found = commands.find(it) }
        var dropped = ""
        val cry = calls.askingHelp && CallMatcher.isCry(text) // «دڵم دێشێت» never opens an app over the Help question
        if (!cry && commandsFirst(text, found, commands.waiting, otherQuestion, clock()) { answers.peek(it, clock()) != null }) {
            calls.clear()
            reminders.clear()
            val agreed = commands.confirming && CallMatcher.answer(text) == true
            val outcome = commands.receive(text, context())
            if (outcome != VoiceCommands.Outcome.NotMine) {
                if (outcome != VoiceCommands.Outcome.Cancelled && !commands.waiting && (agreed || leavesSomething(found))) reviewed.keep(commands.message)
                return finish(outcome)
            }
            dropped = commands.message
        }
        return olderCode(text, said, dropped, confirmed)
    }

    /** A tap on one of the people a call could go to. It still asks «بەڵێ». null: the question is gone. */
    fun pickCall(person: Person): Outcome? = calls.pick(person)?.let { Outcome(it.message, HistoryAction.CALL) }

    /** The red Help button: drops every other question and asks «بەڵێ» first. */
    fun askForHelp(): Outcome {
        clear()
        return remember(Outcome(calls.tappedHelp().message, HistoryAction.CALL))
    }

    /** A tap on one of the shown commands. null: the question is gone (Clear, or older than 60 s). */
    suspend fun pick(match: CommandMatch): Outcome? {
        if (!commands.waiting) return null
        val outcome = commands.pick(match, context())
        if (outcome != VoiceCommands.Outcome.Cancelled) {
            reviewed.answered = true
            if (leavesSomething(CommandResult.Run(match)) && !commands.waiting) reviewed.keep(commands.message)
        }
        return finish(outcome)
    }

    /** A tap on one of the people a message could go to. It still asks «بەڵێ». */
    suspend fun pick(person: Person): Outcome? = if (commands.waiting) finish(commands.pick(person)) else null

    private fun context() = VoiceCommands.Context(calls.book, transcript, lastDialled, reminders.items(), whatsAppAllowed())

    private suspend fun finish(outcome: VoiceCommands.Outcome): Outcome = when (outcome) {
        VoiceCommands.Outcome.Cancelled -> Outcome("", HistoryAction.NONE, cancelled = true)
        // A choice with a `canonical` sentence belongs to the older code.
        is VoiceCommands.Outcome.Reroute -> olderCode(outcome.sentence, outcome.sentence, "")
        is VoiceCommands.Outcome.Call -> calls.confirmed(outcome.person).let { dialled(Outcome(it.message, HistoryAction.ANSWER, dial = it.dial)) }
        is VoiceCommands.Outcome.App -> remember(Outcome(commands.message, HistoryAction.ANSWER, app = outcome.action))
        else -> remember(Outcome(commands.message, HistoryAction.ANSWER))
    }

    /** [note]: a dropped command question, said only if nothing here answers the sentence. */
    private suspend fun olderCode(text: String, said: String, note: String, confirmed: Boolean = false): Outcome {
        // A yes/no question that gets another reply is dropped and the sentence routed anew.
        val callAsked = calls.waiting
        val asked = otherQuestion
        val call = if (callingFirst(text, calls.waiting, clock()) { answers.peek(it, clock()) != null }) calls.receive(text) else null
        if (call?.handled == true) {
            reminders.clear()
            return dialled(Outcome(call.message, HistoryAction.CALL, dial = call.dial))
        }
        val dropped = if (callAsked) call?.message.orEmpty() else note
        if (reminders.receive(text)) {
            if (KEPT.any { reminders.message == it.text(reminders.dialect) }) reviewed.keep(reminders.message)
            return remember(Outcome(reminders.message, HistoryAction.REMINDER))
        }
        val answer = answers.answer(text, clock())
        if (answer == null) {
            transcript = said
            // Nothing else understood it either: say the question was dropped.
            val reply = dropped.ifEmpty { if (asked) Phrase.NOTHING_CHANGED.text(reminders.dialect) else "" }
            if (reply.isEmpty() && confirmed) return remember(Outcome(CorrectionTexts.saved(interfaceKurmanji()), HistoryAction.NONE, hint = true))
            if (reply.isEmpty() && Hints.looksLikeRequest(text)) return remember(Outcome(Hints.text(interfaceKurmanji()), HistoryAction.NONE, hint = true))
            return remember(Outcome(reply, HistoryAction.NONE))
        }
        if (answer.action == Action.Stop) return Outcome("", HistoryAction.ANSWER, action = Action.Stop)
        return Outcome(answer.text, HistoryAction.ANSWER, action = answer.action)
    }

    fun clear() {
        calls.clear()
        reminders.clear()
        commands.clear()
    }

    private fun dialled(outcome: Outcome): Outcome {
        outcome.dial?.let { if (!it.whatsApp) lastDialled = it.number }
        return remember(outcome)
    }

    /** So «دووبارە» repeats any reply, not only fixed answers. */
    private fun remember(outcome: Outcome): Outcome {
        // «سەرەتا مۆبایلەکە بکەرەوە» is not worth repeating: «دووبارە» after unlocking repeats the reply before it.
        if (outcome.reply.isNotBlank() && Dialect.entries.none { outcome.reply == Phrase.UNLOCK_FIRST.text(it) }) answers.lastReply = outcome.reply
        return outcome
    }

    /** "Delete all my data": what the conversations keep, with notes, health notes, timers, alarms and reminders. False when something is still there. */
    fun deleteAll(): Boolean {
        clear()
        transcript = ""
        lastDialled = null
        reviewed = ReviewedText()
        firstReminders = emptyList()
        answers.lastReply = null
        calls.book = FamilyBook()
        return listOf(commands.deleteAll(), reminders.deleteAll()).all { it }
    }

    private companion object {
        /** Reminder replies after something changed that stays. */
        val KEPT = listOf(Phrase.SCHEDULED, Phrase.CANCELLED, Phrase.CANCELLED_ALL)
    }
}
