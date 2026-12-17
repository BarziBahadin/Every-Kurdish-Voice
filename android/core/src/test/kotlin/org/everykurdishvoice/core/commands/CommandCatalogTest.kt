package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.commands.CommandId.*
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

/** The real words: copied from .scratch/voice-commands/{catalog,real}/main.swift. Each sentence's result is in [IosParityTest]. */
class CommandCatalogTest {
    private val all = CommandCatalog.all
    private val matcher = CommandMatcher(all)
    private fun ran(text: String) = (matcher.match(text) as? CommandResult.Run)?.match

    @Test fun `every command is in the list once and its title runs it`() {
        assertEquals(100, CommandId.entries.size)
        for (id in CommandId.entries) assertEquals(1, all.count { it.id == id }, id.key)
        assertEquals(20, all.count { it.canonical != null })
        for (spec in all) {
            assertTrue((spec.id == null) == (spec.canonical != null), spec.title)
            assertEquals(spec, ran(spec.title)?.spec, spec.title)
            assertTrue((listOf(spec.title) + spec.slots.flatten()).all(KurdishText::canWrite), spec.title)
        }
    }

    @Test fun `contacting and deleting need a closer match`() {
        val careful = setOf(CallAgain, VideoCall, ShareText, DeleteNote, ClearList, Undo, TookMedicine)
        for (spec in all) spec.id?.let { assertEquals(it.key.startsWith("send") || it in careful, spec.careful, it.key) }
    }

    @Test fun `a question about a dose is never logged`() {
        for (text in listOf("ئایا دەرمانەکەم خواردووە", "دەرمانەکانم خواردووە ئەمڕۆ", "Ma min dermanê xwe xwar?")) assertNotEquals(TookMedicine, ran(text)?.spec?.id, text)
    }

    private val now = ZonedDateTime.of(2026, 12, 17, 13, 20, 0, 0, ZoneId.of("Asia/Baghdad"))

    @Test fun `reminders the model really wrote are understood`() {
        for ((text, title) in listOf(
            "بیرم بخەرۆ درمانەکەم خۆم دە دەقیتر" to "درمانەکەم", "بیرم پخەرەوە دەدەقەیتر نان بخۆم" to "نان بخۆم",
            "بیرم بخەرەوە دە دەقەی تر نان بخۆم" to "نان بخۆم", "بیرم بخەرەوە دوای دە خولەک نان بخۆم" to "نان بخۆم",
        )) {
            val request = ReminderParser.parse(SpokenTime.repair(text), now)
            assertEquals(now.plusMinutes(10).toInstant(), request?.date, text)
            assertTrue(title in request!!.title, request.title)
        }
    }

    @Test fun `timers the model really wrote are understood`() {
        for (text in listOf("پایمەر وە دەخولەک دەبنێ", "فایمەر بوە دە خووڵە ک دابنیە", "تایمەرێکم بەو دەنێ وە دەخولەک")) {
            val fixed = SpokenTime.repair(text)
            assertEquals(600.0, KurdishNumbers.seconds(fixed), fixed)
            assertEquals(SetTimer, ran(fixed)?.spec?.id, fixed)
        }
        for (text in listOf("تایمەری دە خولەک بوەستێنە", "تایمەر دە خولەک دامەنێ")) assertNotEquals(SetTimer, ran(SpokenTime.repair(text))?.spec?.id, text)
    }

    @Test fun `other sentences stay as said`() {
        for (text in listOf("بیرم مەخەرەوە دە خولەکی تر", "بیرم لە ماڵەکەمان کردەوە", "دە خولەک چاوەڕێم کرد و ئەو نەهات", "ئێمە دەخولەک لەوێ بووین", "کامێرا بکەرەوە", "سەرم بخەوە"))
            assertEquals(text, SpokenTime.repair(text))
    }
}
