package org.everykurdishvoice.core

import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.commandsFirst
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.ReminderCommand
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.ZonedDateTime

/**
 * What to do with one final sentence: say [reply], then dial, run [action] or show [app].
 * [cancelled]: Clear or a newer sentence stopped it; say and do nothing.
 */
data class Outcome(
    val reply: String,
    val history: HistoryAction,
    val dial: Dial? = null,
    val action: Action? = null,
    val app: VoiceCommands.AppAction? = null,
    val cancelled: Boolean = false,
)

/**
 * Routes a final transcript: the fixed commands, calling, then reminders, then fixed answers (the iOS order).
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
) {
    val waiting get() = otherQuestion || commands.waiting
    val confirming get() = calls.confirming || reminders.confirming || commands.confirming
    private val otherQuestion get() = calls.waiting || reminders.waiting

    /** The last sentence that was only written down, for "copy" and "share". */
    private var transcript = ""
    /** The last number handed to the phone, for "call again". */
    private var lastDialled: String? = null

    suspend fun handle(said: String): Outcome {
        val text = SpokenTime.repair(said) // misheard «بیرم بخەرەوە», «تایمەر» and lengths of time
        var dropped = ""
        if (commandsFirst(text, commands.find(text), commands.waiting, otherQuestion, clock()) { answers.peek(it, clock()) != null }) {
            calls.clear()
            reminders.clear()
            val outcome = commands.receive(text, context())
            if (outcome != VoiceCommands.Outcome.NotMine) return finish(outcome)
            dropped = commands.message
        }
        return olderCode(text, said, dropped)
    }

    /** A tap on one of the shown commands. null: the question is gone (Clear, or older than 60 s). */
    suspend fun pick(match: CommandMatch): Outcome? = if (commands.waiting) finish(commands.pick(match, context())) else null

    /** A tap on one of the people a message could go to. It still asks «بەڵێ». */
    suspend fun pick(person: Person): Outcome? = if (commands.waiting) finish(commands.pick(person)) else null

    private fun context() = VoiceCommands.Context(calls.book, transcript, lastDialled, reminders.items(), whatsAppAllowed())

    private suspend fun finish(outcome: VoiceCommands.Outcome): Outcome = when (outcome) {
        VoiceCommands.Outcome.Cancelled -> Outcome("", HistoryAction.NONE, cancelled = true)
        // A choice with a `canonical` sentence belongs to the older code.
        is VoiceCommands.Outcome.Reroute -> olderCode(outcome.sentence, outcome.sentence, "")
        is VoiceCommands.Outcome.Call -> dialled(Outcome(commands.message, HistoryAction.ANSWER, dial = Dial(outcome.person.phone, whatsApp = false)))
        is VoiceCommands.Outcome.App -> remember(Outcome(commands.message, HistoryAction.ANSWER, app = outcome.action))
        else -> remember(Outcome(commands.message, HistoryAction.ANSWER))
    }

    /** [note]: a dropped command question, said only if nothing here answers the sentence. */
    private suspend fun olderCode(text: String, said: String, note: String): Outcome {
        // A yes/no question that gets another reply is dropped and the sentence routed anew.
        val callAsked = calls.waiting
        val asked = otherQuestion
        val call = if (callingFirst(text)) calls.receive(text) else null
        if (call?.handled == true) {
            reminders.clear()
            return dialled(Outcome(call.message, HistoryAction.CALL, dial = call.dial))
        }
        val dropped = if (callAsked) call?.message.orEmpty() else note
        if (reminders.receive(text)) {
            return remember(Outcome(reminders.message, HistoryAction.REMINDER))
        }
        val answer = answers.answer(text, clock())
        if (answer == null) {
            transcript = said
            // Nothing else understood it either: say the question was dropped.
            val reply = dropped.ifEmpty { if (asked) Phrase.NOTHING_CHANGED.text(reminders.dialect) else "" }
            return remember(Outcome(reply, HistoryAction.NONE))
        }
        if (answer.action == Action.Stop) return Outcome("", HistoryAction.ANSWER, action = Action.Stop)
        return Outcome(answer.text, HistoryAction.ANSWER, action = answer.action)
    }

    /** Port of iOS `Routing.callingFirst`. */
    private fun callingFirst(text: String): Boolean {
        if (calls.waiting) return true
        if (ReminderParser.parse(text, clock()) != null || ReminderCommand.parse(text) != null) return false
        val callTarget = CallMatcher.role(text) != null || CallMatcher.number(text) != null || CallMatcher.isHelp(text)
        return callTarget || answers.peek(text, clock()) == null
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
        if (outcome.reply.isNotBlank()) answers.lastReply = outcome.reply
        return outcome
    }
}
