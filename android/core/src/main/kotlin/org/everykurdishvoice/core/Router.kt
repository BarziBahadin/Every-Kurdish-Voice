package org.everykurdishvoice.core

import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.ReminderConversation
import java.time.ZonedDateTime

/** What to do with one final sentence: say [reply], then dial or run [action]. */
data class Outcome(
    val reply: String,
    val history: HistoryAction,
    val dial: Dial? = null,
    val action: Action? = null,
)

/**
 * Routes a final transcript: calling, then reminders, then fixed answers (the iOS order).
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
        val call = calls.receive(text)
        if (call.handled) {
            reminders.clear()
            return remember(Outcome(call.message, HistoryAction.CALL, dial = call.dial))
        }
        val wasWaiting = reminders.waiting
        if (reminders.receive(text) || wasWaiting) {
            return remember(Outcome(reminders.message, HistoryAction.REMINDER))
        }
        val answer = answers.answer(text, clock()) ?: return Outcome("", HistoryAction.NONE)
        if (answer.action == Action.Stop) return Outcome("", HistoryAction.ANSWER, action = Action.Stop)
        return Outcome(answer.text, HistoryAction.ANSWER, action = answer.action)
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
