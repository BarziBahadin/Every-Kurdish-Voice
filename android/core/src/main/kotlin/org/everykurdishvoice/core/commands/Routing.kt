package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.reminders.ReminderCommand
import org.everykurdishvoice.core.reminders.ReminderParser
import java.time.ZonedDateTime

/**
 * The 100 fixed commands are asked before calling, reminders and answers, whose loose word checks would take
 * some of them («پەیوەندی ڤیدیۆیی…» as a plain call). What the older code understands exactly stays with it:
 * the matcher then only offers a guess, or the same request in other words (`canonical`). Port of iOS `Routing.commandsFirst`.
 *
 * [waiting]: the commands have a question open. [otherQuestion]: a call or reminder waits for its answer.
 * [answered]: a fixed answer exists for the sentence.
 */
fun commandsFirst(
    text: String, found: CommandResult, waiting: Boolean, otherQuestion: Boolean = false, now: ZonedDateTime, answered: (String) -> Boolean,
): Boolean {
    if (waiting) return true
    if (ReminderParser.parse(text, now) != null || ReminderCommand.parse(text) != null) return false
    val clear = found is CommandResult.Run && found.match.spec.canonical == null
    // While a call or reminder waits for its answer, only a clear new command gets past it.
    if (clear || otherQuestion || found == CommandResult.None) return clear
    return !CallMatcher.isCall(text) && !CallMatcher.isHelp(text) && !answered(text)
}
