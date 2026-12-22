package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.commands.CommandId.*
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.system.measureNanoTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The real words: copied from .scratch/voice-commands/{catalog,real}/main.swift. Each sentence's result is in [IosCommandParityTest]. */
class CommandCatalogTest {
    private val all = CommandCatalog.all
    private val matcher = CommandMatcher(all)
    private fun ran(text: String) = (matcher.match(text) as? CommandResult.Run)?.match

    private val listed = CommandCatalog.groups.flatMap { it.specs }
    private fun name(spec: CommandSpec) = spec.id?.key ?: spec.canonical!!

    @Test fun `every command is in the list once and its title runs it, in both scripts`() {
        assertEquals(213, CommandId.entries.size)
        for (id in CommandId.entries) assertEquals(1, listed.count { it.id == id }, id.key)
        assertEquals(20, listed.count { it.canonical != null })
        assertEquals(12, CommandCatalog.useful.size)
        for (kurmanji in listOf(false, true)) assertEquals(listed.size, listed.map { it.title(kurmanji) }.toSet().size)
        assertEquals(setOf("کەشوهەوا چۆنە؟"), all.filterNot { it.here }.map { it.title }.toSet(), "only the iPhone can do it")
        for (spec in all.filter { it.here }) {
            assertTrue((spec.id == null) == (spec.canonical != null), spec.title)
            assertTrue(listed.any { name(it) == name(spec) && it.careful == spec.careful }, "${name(spec)}: another way of saying a command that isn't listed")
            assertTrue((listOf(spec.title) + spec.slots.flatten()).all(KurdishText::canWrite), spec.title)
            assertEquals(name(spec), ran(spec.title)?.spec?.let(::name), spec.title)
            val title = spec.title(kurmanji = true)
            assertTrue(KurdishText.isKurmanji(title), "${spec.title}: $title")
            if (spec.id != null) assertEquals(name(spec), ran(title)?.spec?.let(::name), title)
        }
    }

    @Test fun `every group of the list has a name in both languages`() {
        for (group in CommandCatalog.groups) assertTrue(group.specs.isNotEmpty() && KurdishText.isKurmanji(group.title(true)) && !KurdishText.isKurmanji(group.title(false)))
    }

    /** From the spec, not from the code. */
    @Test fun `contacting and deleting need a closer match`() {
        val careful = setOf(
            CallAgain, VideoCall, ShareText, DeleteNote, ClearList, Undo, TookMedicine, SaveHome, CancelWake,
            ShareHealth, RemoveFromList, ShareList, ShareNote, ClearNotes, DeleteDebt, DeleteSpending,
        )
        for (spec in all) spec.id?.let { assertEquals(it.key.startsWith("send") || it in careful, spec.careful, it.key) }
    }

    @Test fun `ordinary speech runs nothing`() {
        for (text in listOf(
            "ئەمڕۆ لەگەڵ براکەم چووین بۆ بازاڕ و نانمان خوارد", "دوێنێ باران زۆر باری و کەس نەچووە دەرەوە", "ئەو وێنەیەم زۆر پێ جوانە",
            "ئاوەکە زۆر ساردە", "چۆنی دایە گیان", "هەوا زۆر سارد بوو و باران دەباری", "من دەرمانخانەکەم نەدۆزییەوە دوێنێ", "Ez îro bi birayê xwe re çûm bazarê",
        )) assertNull(ran(text), text)
        for (text in listOf("دەرگاکە دابخە", "پەنجەرەکە ڤەکە", "ئاوەکە زۆر ساردە")) assertEquals(CommandResult.None, matcher.match(text), text)
        // A strange dream last night once offered to send the person's place.
        for (text in listOf("دوێنێ شەو خەوێکی سەیرم بینی", "شوێنێکی خۆشم بینی", "باشە منیش بینیم")) assertEquals(CommandResult.None, matcher.match(text), text)
    }

    @Test fun `home time is not a foreign clock`() {
        for (text in listOf("ئێستا سەعات چەندە", "سەعات چەندە ئێستا", "Niha saet çend e")) assertNotEquals(TimeAbroad, ran(text)?.spec?.id, text)
        assertNotEquals(Age, ran("ساڵی چەندە")?.spec?.id)
    }

    @Test fun `the free words are kept`() {
        for ((text, want) in listOf(
            "لە ئەڵمانیا سەعات چەندە" to "ئەڵمانیا", "سەد دۆلار بە دینار چەندە" to "سەد", "نان بخەرە لیستەکەم" to "نان",
            "پەیوەندی ڤیدیۆیی بە کوڕەکەم بکە" to "کوڕەکەم", "بە کوڕەکەم بڵێ من باشم" to "کوڕەکەم",
        )) assertTrue(want in ran(text)?.rest.orEmpty(), "$text: ${ran(text)}")
    }

    /** The phone is several times slower than this computer; the bound only catches a return to comparing every wording. */
    @Test fun `matching stays fast`() {
        val texts = listed.map { it.title }
        repeat(3) { texts.forEach(matcher::match) } // warm up
        val times = texts.map { text -> measureNanoTime { matcher.match(text) } / 1e6 }.sorted()
        println("match: median %.2f ms, slowest %.2f ms of ${times.size}, ${all.sumOf { it.slots.sumOf(List<String>::size) }} wordings".format(times[times.size / 2], times.last()))
        assertTrue(times[times.size / 2] < 30, "median ${times[times.size / 2]} ms")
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
