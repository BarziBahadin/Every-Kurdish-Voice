package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.reminders.ReminderCommand
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.ZonedDateTime

/**
 * Help never goes to a command, whatever question is open. Otherwise
 * the 100 fixed commands are asked before calling, reminders and answers, whose loose word checks would take
 * some of them («پەیوەندی ڤیدیۆیی…» as a plain call). What the older code understands exactly stays with it:
 * the matcher then only offers a guess, or the same request in other words (`canonical`). Port of iOS `Routing.commandsFirst`.
 *
 * [waiting]: the commands have a question open. [otherQuestion]: a call or reminder waits for its answer.
 * [answered]: a fixed answer exists for the sentence.
 */
fun commandsFirst(
    text: String, found: CommandResult, waiting: Boolean, otherQuestion: Boolean = false, now: ZonedDateTime, answered: (String) -> Boolean,
): Boolean {
    if (CallMatcher.asksForHelp(text)) return false
    if (waiting) return true
    if (ReminderCommand.parse(text) != null) return false
    val clear = found is CommandResult.Run && found.match.spec.canonical == null
    if (ReminderParser.parse(text, now) != null) return clear && !otherQuestion && remindsOfAnswer(text)
    // While a call or reminder waits for its answer, only a clear new command gets past it.
    if (clear || otherQuestion || found == CommandResult.None) return clear
    return !CallMatcher.isCall(text) && !CallMatcher.isHelp(text) && !answered(text)
}

/** "Remind me what is on my list": a question right after "remind me", with at most a day between. Port of iOS `Routing.remindsOfAnswer`. */
private fun remindsOfAnswer(text: String): Boolean {
    val asking = setOf("چی", "چیم", "چیمان", "چ", "چەند", "کەی", "کام", "ci", "çi", "cend", "çend", "kengi", "kijan")
    val opening = setOf(
        "بیرم", "یادم", "ئاگادارم", "بخەرەوە", "بخەوە", "بێنەوە", "بێنەرەوە", "بهێنەوە", "بهێنەرەوە", "بکەرەوە", "بینە", "بیرا", "من", "bine", "bira", "min",
        "تکایە", "کە", "ku", "ئەمرۆ", "سبەی", "سبەینێ", "iro", "sibe",
    )
    return CallMatcher.words(text).map(CallMatcher::loose).firstOrNull { it !in opening } in asking
}

/**
 * Calling is asked first unless the sentence is a reminder ("remind me to phone mum") or a fixed question such as
 * prayer time («بانگی ئێوارە»), which share words with call requests. Help always goes to calling. Port of iOS `Routing.callingFirst`.
 */
fun callingFirst(text: String, callWaiting: Boolean, now: ZonedDateTime, answered: (String) -> Boolean): Boolean {
    if (callWaiting || CallMatcher.asksForHelp(text)) return true
    if (ReminderParser.parse(text, now) != null || ReminderCommand.parse(text) != null) return false
    val callTarget = CallMatcher.role(text) != null || CallMatcher.number(text) != null || CallMatcher.isHelp(text)
    return callTarget || !answered(text)
}

/** Commands that change something a second time when they run again. Port of iOS `Routing.leavesSomething`. */
private val changing = setOf(
    CommandId.SetTimer, CommandId.StopTimer, CommandId.Stopwatch, CommandId.WakeMe, CommandId.TookMedicine, CommandId.WriteNote, CommandId.AddToList,
    CommandId.WritePressure, CommandId.WriteSugar, CommandId.DrankWater, CommandId.BiggerText, CommandId.SmallerText, CommandId.Undo,
)

fun leavesSomething(found: CommandResult) = found is CommandResult.Run && found.match.spec.id in changing

/** Text the person typed or confirmed. A request the app understands as written stays so; only what is still misheard is repaired. Port of iOS `Routing.asWritten`. */
fun asWritten(text: String, found: CommandResult, now: ZonedDateTime): String {
    val repaired = SpokenTime.repair(text)
    val request = ReminderParser.parse(text, now)
    // «بیرم بەخەرۆ … تەلەفۆن بۆ دایکم بکەم» looks like a call until "remind me" is written right.
    if (found is CommandResult.Run && (request != null || ReminderParser.parse(repaired, now) == null)) return text
    if (ReminderCommand.parse(text) != null) return text
    if (request != null && (request.date != null || ReminderParser.parse(repaired, now)?.date == null)) return text
    return repaired
}
