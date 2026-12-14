package org.everykurdishvoice.core

import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.ReminderCommand
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.ReminderParser
import java.time.ZonedDateTime

/** What to do with one final sentence: say [reply], then dial or run [action]. */
data class Outcome(
    val reply: String,
    val history: HistoryAction,
    val dial: Dial? = null,
    val action: Action? = null,
)

/**
 * Routes a final transcript: calling, then reminders, then fixed answers (the iOS order). Calling is skipped
 * for a reminder ("remind me to phone mum") or a fixed question such as prayer time («بانگی ئێوارە»).
 * Shared by the screen and the wake-word service so a «بەڵێ» reaches whichever asked.
 */
class Router(
    val calls: CallConversation,
    val reminders: ReminderConversation,
    val answers: QuickAnswer,
    private val clock: () -> ZonedDateTime = { ZonedDateTime.now() },
) {
    val waiting get() = calls.waiting || reminders.waiting
    val confirming get() = calls.confirming || reminders.confirming

    suspend fun handle(text: String): Outcome {
        // A yes/no question that gets another reply is dropped and the sentence routed anew.
        val callAsked = calls.waiting
        val asked = callAsked || reminders.waiting
        val call = if (callingFirst(text)) calls.receive(text) else null
        if (call?.handled == true) {
            reminders.clear()
            return remember(Outcome(call.message, HistoryAction.CALL, dial = call.dial))
        }
        val dropped = if (callAsked) call?.message.orEmpty() else ""
        if (reminders.receive(text)) {
            return remember(Outcome(reminders.message, HistoryAction.REMINDER))
        }
        val answer = answers.answer(text, clock())
        if (answer == null) {
            // Nothing else understood it either: say the question was dropped.
            val note = if (!asked) "" else dropped.ifEmpty { Phrase.NOTHING_CHANGED.text(reminders.dialect) }
            return remember(Outcome(note, HistoryAction.NONE))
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
    }

    /** So «دووبارە» repeats any reply, not only fixed answers. */
    private fun remember(outcome: Outcome): Outcome {
        if (outcome.reply.isNotBlank()) answers.lastReply = outcome.reply
        return outcome
    }
}
