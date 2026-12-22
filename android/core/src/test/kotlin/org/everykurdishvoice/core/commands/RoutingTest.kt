package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallMatcher
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.Test
import kotlin.test.assertTrue

/** New cases of `.scratch/voice-commands/routing/main.swift` (iOS 915fe98, 2026-12-22), with the real matcher. */
class RoutingTest {
    private val matcher = CommandMatcher(CommandCatalog.all)
    private val answers = QuickAnswer(battery = { 50 })
    private val now = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, ZoneId.of("Asia/Baghdad"))
    private val answered = { s: String -> answers.peek(s, now) != null }
    private fun first(s: String, found: CommandResult = matcher.match(s)) = commandsFirst(s, found, waiting = false, now = now, answered = answered)

    @Test
    fun `WhatsApp opens the app, and is a call only when someone is to be called`() {
        for (s in listOf("واتساپ بکەرەوە", "واتساپم بۆ بکەرەوە", "WhatsAppê veke", "واتساپێ ڤەکە")) {
            val found = matcher.match(s)
            assertTrue(first(s) && found is CommandResult.Run && found.match.spec.id == CommandId.OpenWhatsApp, "opens WhatsApp «$s»: $found")
        }
        // The older code never takes these, even when no command matched.
        for (s in listOf("دەمەوێت بچمە ناو واتساپ", "li WhatsAppê binêre")) assertTrue(!CallMatcher.isCall(s) && !answered(s), "no call «$s»")
        for (s in listOf("پەیوەندی بە کوڕەکەم بکە لە واتساپ", "bi WhatsAppê telefonî kurê min bike")) {
            assertTrue(!first(s) && callingFirst(s, callWaiting = false, now = now, answered = answered), "calls on WhatsApp «$s»")
        }
    }

    @Test
    fun `remind me straight before a question asks for something the app knows`() {
        val today = CommandCatalog.all.first { it.id == CommandId.Today }
        val asked = CommandResult.Run(CommandMatch(today, "", 1.0))
        for (s in listOf("بیرم بخەرەوە چی لە لیستەکەمدایە", "بیرم بخەرەوە سبەی چیم هەیە", "bîne bîra min çi di lîsteya min de heye")) {
            assertTrue(first(s, asked), "a question, not a reminder «$s»")
        }
        for (s in listOf("بیرم بخەرەوە سەعات پێنج بپرسم چی دەوێت", "بیرم بخەرەوە دەرمانەکەم بخۆم", "بیرم بخەرەوە سبەی سەعات ٩ چی بکڕم")) {
            assertTrue(!first(s, asked), "still a reminder «$s»")
        }
    }
}
