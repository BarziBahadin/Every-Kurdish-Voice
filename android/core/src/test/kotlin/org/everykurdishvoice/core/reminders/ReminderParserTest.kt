package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestFactory
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** Port of `.scratch/reminders/ReminderParserTests.swift`. Monday 14 December 2026, 10:00 in Erbil. */
class ReminderParserTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private val now = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private fun at(day: Int, hour: Int, minute: Int = 0): Instant = ZonedDateTime.of(2026, 12, day, hour, minute, 0, 0, zone).toInstant()
    private fun later(seconds: Long): Instant = now.toInstant().plusSeconds(seconds)

    private data class Case(val text: String, val title: String, val date: Instant?, val frequency: Frequency)

    private val once = Frequency.ONCE
    private val daily = Frequency.DAILY
    private val weekly = Frequency.WEEKLY

    @TestFactory
    fun `reminder sentences`() = listOf(
        // Sorani
        Case("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(14, 17), once),
        Case("بیرم بخەرەوە سەعات ٥ی بەیانی دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(15, 5), once),
        Case("بیرم بخەرەوە کە سبەی سەعات ١٠ی بەیانی بچم بۆ لای دکتۆر", "بچم بۆ لای دکتۆر", at(15, 10), once),
        Case("سبەی سەعات دوو بیرم بخەرەوە تەلەفۆن بۆ کوڕەکەم بکەم", "تەلەفۆن بۆ کوڕەکەم بکەم", at(15, 14), once),
        Case("بیرم بخەرەوە ئێوارە سەعات حەوت و نیو نان بخۆم", "نان بخۆم", at(14, 19, 30), once),
        Case("بیرم بخەرەوە کاتژمێر ٩:١٥ ئاو بخۆمەوە", "ئاو بخۆمەوە", at(14, 21, 15), once),
        Case("ڕۆژانە سەعات هەشتی بەیانی بیرم بخەرەوە دەرمان بخۆم", "دەرمان بخۆم", at(15, 8), daily),
        Case("بیرم بخەرەوە هەموو ڕۆژێک سەعات نۆی شەو حەبەکەم بخۆم", "حەبەکەم بخۆم", at(14, 21), daily),
        Case("بەیانیان سەعات حەوت بیرم بخەرەوە پیاسە بکەم", "پیاسە بکەم", at(15, 7), daily),
        Case("بیرم بخەرەوە دوای ١٠ خولەک چاکەکە بکوژێنمەوە", "چاکەکە بکوژێنمەوە", later(600), once),
        Case("بیرم بخەرەوە نیو سەعاتی تر نانەکە دەربهێنم", "نانەکە دەربهێنم", later(1800), once),
        Case("بیرم بخەرەوە دوو سەعاتی تر", "بیرخستنەوە", later(7200), once),
        Case("هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بچم بۆ مزگەوت", "بچم بۆ مزگەوت", at(18, 12), weekly),
        Case("یەک شەممە سەعات ١١ بیرم بخەرەوە بچم بۆ بازاڕ", "بچم بۆ بازاڕ", at(20, 11), once),
        Case("بیرم بخەرەوە دووسبەی سەعات سێ و بیست و پێنج خولەک کۆبوونەوەم هەیە", "کۆبوونەوەم هەیە", at(16, 15, 25), once),
        Case("بیرم بخەرەوە دوای نیوەڕۆ سەعات دوو بچمە دەرەوە", "بچمە دەرەوە", at(14, 14), once),
        Case("ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ", "دەرمان", at(14, 21), daily),
        Case("بیرم بخەرەوە دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", null, once),
        Case("بيرم بخەرەوە سەعات 5 دەرمانەكەم بخۆم", "دەرمانەکەم بخۆم", at(14, 17), once),
        // Kurmanji (Latin)
        Case("Bîne bîra min saet 5 dermanê xwe vexwim", "dermanê xwe vexwim", at(14, 17), once),
        Case("Sibê saet deh bîne bîra min biçim nexweşxaneyê", "biçim nexweşxaneyê", at(15, 10), once),
        Case("Her roj saet heşt bîne bîra min derman", "derman", at(14, 20), daily),
        Case("Bîne bîra min piştî 10 deqeyan", "bîrxistin", later(600), once),
        // Kurmanji (Badini spelling)
        Case("بینە بیرا من سەعەت پێنج دەرمانێ خۆ بخۆم", "دەرمانێ خۆ بخۆم", at(14, 17), once),
        // quarter-to, «بەیانی» from context, older people's phrasing
        Case("بیرم بخەرەوە سەعات پێنج کەم چارەک دەرمانەکەم بخۆم", "دەرمانەکەم بخۆم", at(14, 16, 45), once),
        Case("بیرم بخەرەوە سەعات ٨ کەم دە خولەک بچم بۆ نەخۆشخانە", "بچم بۆ نەخۆشخانە", at(14, 19, 50), once),
        Case("بیرم بخەرەوە بەیانی سەعات ٥ی ئێوارە بچم بۆ لای دکتۆر", "بچم بۆ لای دکتۆر", at(15, 17), once),
        Case("بەیانی سەعات ١١ بیرم بخەرەوە ئاو بدەمە گوڵەکان", "ئاو بدەمە گوڵەکان", at(14, 11), once),
        Case("بەیانی سەعات ٩ بیرم بخەرەوە حەبی فشارەکەم بخۆم", "حەبی فشارەکەم بخۆم", at(15, 9), once),
        Case("هەموو بەیانییەک سەعات حەوت بیرم بخەرەوە حەبی شەکرەکەم بخۆم", "حەبی شەکرەکەم بخۆم", at(15, 7), daily),
        Case("لەبیرم مەچێت سەعات دوو دەرمانی دڵەکەم بخۆم", "دەرمانی دڵەکەم بخۆم", at(14, 14), once),
        Case("بیرم بخەرەوە دوای نانی بەیانی دەرمانەکەم بخۆم", "دوای نانی بەیانی دەرمانەکەم بخۆم", null, once),
        Case("بیرم بخەرەوە سەعات ١٢ نوێژی نیوەڕۆ بکەم", "نوێژی نیوەڕۆ بکەم", at(14, 12), once),
        Case("ئەمشەو سەعات ١٠ بیرم بخەرەوە دەرگاکە دابخەم", "دەرگاکە دابخەم", at(14, 22), once),
        Case("بیرم بخەرەوە یەکشەممەی داهاتوو سەعات ١٠ ژوانم هەیە لای دکتۆری ددان", "ژوانم هەیە لای دکتۆری ددان", at(20, 10), once),
        Case("بیرم بخەرەوە دوای چارەکێک چاکەکە دابگرم", "چاکەکە دابگرم", later(900), once),
        Case("بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ و نیو کۆبوونەوەی قوتابخانە", "کۆبوونەوەی قوتابخانە", at(15, 9, 30), once),
        Case("بیرم بخەنەوە هەموو شەوێک سەعات دە حەبی خەو بخۆم", "حەبی خەو بخۆم", at(14, 22), daily),
        Case("سەعات سێ و چارەکێک بیرم بخەرەوە منداڵەکان لە قوتابخانە بهێنمەوە", "منداڵەکان لە قوتابخانە بهێنمەوە", at(14, 15, 15), once),
        Case("بیرم بخەرەوە هەموو هەینییەک سەعات یانزە بچم بۆ نوێژی هەینی", "بچم بۆ نوێژی هەینی", at(18, 11), weekly),
        Case("ئاگادارم بکەرەوە سبەینێ سەعات ٨ی بەیانی پسوولەی کارەبا بدەم", "پسوولەی کارەبا بدەم", at(15, 8), once),
        Case("بیرم بخەرەوە پێنجشەممە سەعات چوار تەلەفۆن بۆ کچەکەم بکەم", "تەلەفۆن بۆ کچەکەم بکەم", at(17, 16), once),
        Case("بیرم بخەرەوە سەعات ١٧:٣٠ دەرمانی گورچیلەکەم بخۆم", "دەرمانی گورچیلەکەم بخۆم", at(14, 17, 30), once),
        Case("بیرم بخەرەوە سێ سەعاتی تر شیرەکە بخۆمەوە", "شیرەکە بخۆمەوە", later(3 * 3600), once),
        Case("Bîne bîra min saet pênc kêm çaryek derman", "derman", at(14, 16, 45), once),
        Case("Saet çaryek kêm heft bîne bîra min nimêj bikim", "nimêj bikim", at(14, 18, 45), once),
        Case("Her sibeh saet heft bîne bîra min dermanê şekirê", "dermanê şekirê", at(15, 7), daily),
        Case("Îşev saet deh bîne bîra min derî bigire", "derî bigire", at(14, 22), once),
        Case("بیرا من بینەڤە سوبەهی سەعەت هەشت دەرمانێ دلی", "دەرمانێ دلی", at(15, 8), once),
        Case("بینە بیرا من ئەینی سەعەت دوازدە نڤێژ", "نڤێژ", at(18, 12), once),
    ).map { c ->
        DynamicTest.dynamicTest(c.text) {
            val got = ReminderParser.parse(c.text, now)
            if (c.title == "bîrxistin") assertEquals(c.date, got?.date) // any title is fine for this one
            else assertEquals(ReminderRequest(c.title, c.date, c.frequency), got)
        }
    }

    @TestFactory
    fun `not reminders`() = listOf("سەعات چەندە", "ئەمڕۆ کەشەکە خۆشە", "کاتژمێر پێنج دەچم بۆ ماڵەوە", "بەیانی دەچمە بازاڕ", "نانی بەیانیم خوارد")
        .map { DynamicTest.dynamicTest(it) { assertNull(ReminderParser.parse(it, now)) } }

    @Test
    fun `Kurdish replies`() {
        assertEquals("سبەی سەعات ٥ی ئێوارە", KurdishTime.`when`(at(15, 17).atZone(zone), Frequency.ONCE, Dialect.SORANI, now))
        assertEquals("ئەمڕۆ سەعات ٤:٤٥ی ئێوارە", KurdishTime.`when`(at(14, 16, 45).atZone(zone), Frequency.ONCE, Dialect.SORANI, now))
        assertEquals("هەموو ڕۆژێک سەعات ٨ی بەیانی", KurdishTime.`when`(at(15, 8).atZone(zone), Frequency.DAILY, Dialect.SORANI, now))
        assertEquals("هەموو هەینییەک سەعات ١٢ی نیوەڕۆ", KurdishTime.`when`(at(18, 12).atZone(zone), Frequency.WEEKLY, Dialect.SORANI, now))
        assertEquals("sibê saet 5 êvarê", KurdishTime.`when`(at(15, 17).atZone(zone), Frequency.ONCE, Dialect.KURMANJI, now))
        assertEquals("سوبەهی سەعەت ٨ سپێدێ", KurdishTime.`when`(at(15, 8).atZone(zone), Frequency.ONCE, Dialect.BADINI, now))
        assertEquals("دووشەممە، ٢٨ی کانوونی یەکەمی ٢٠٢٦ سەعات ١٠ی شەو", KurdishTime.`when`(at(28, 22).atZone(zone), Frequency.ONCE, Dialect.SORANI, now))
        assertEquals("بیرت دەخەمەوە: %s. ڕاستە؟ بڵێ بەڵێ.", Phrase.CONFIRM_SAVE.text(Dialect.SORANI))
        assertEquals(Dialect.KURMANJI, Dialect.of("Bîne bîra min saet 5"))
        assertEquals(Dialect.BADINI, Dialect.of("بینە بیرا من سەعەت پێنج"))
        assertEquals(Dialect.SORANI, Dialect.of("بیرم بخەرەوە سەعات ٥"))
        assertNull(Dialect.of("بەڵێ"))
    }

    @TestFactory
    fun `commands about saved reminders`() = listOf<Pair<String, ReminderCommand?>>(
        "بیرخستنەوەکانم چین" to ReminderCommand.List,
        "بیرخستنەوەکانم بخوێنەوە" to ReminderCommand.List,
        "چ بیرخستنەوەیەکم هەیە" to ReminderCommand.List,
        "ئۆڤانیا بیرخستنەوەکان" to ReminderCommand.List,
        "Bîranînên min çi ne" to ReminderCommand.List,
        "بیرئینانێن من چنە" to ReminderCommand.List,
        "بیرخستنەوەی دەرمانەکە هەڵبوەشێنەوە" to ReminderCommand.Cancel("دەرمانەکە"),
        "بیرخستنەوەی دکتۆر بسڕەوە" to ReminderCommand.Cancel("دکتۆر"),
        "تکایە بیرخستنەوەی نوێژ لابە" to ReminderCommand.Cancel("نوێژ"),
        "هەموو بیرخستنەوەکان بسڕەوە" to ReminderCommand.CancelAll,
        "بیرخستنەوەکانم بسڕەوە" to ReminderCommand.CancelAll,
        "گشت بیرخستنەوەکانم هەڵبوەشێنەوە" to ReminderCommand.CancelAll,
        "Bîranîna dermên betal bike" to ReminderCommand.Cancel("dermên"),
        "Hemû bîranînan jê bibe" to ReminderCommand.CancelAll,
        "بیرئینانا دەرمانی ژێ ببە" to ReminderCommand.Cancel("دەرمانی"),
        "هەمی بیرئینانان ژێ ببە" to ReminderCommand.CancelAll,
        "بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦" to ReminderCommand.Change("دەرمان", "بۆ سەعات ٦"),
        "بیرخستنەوەی دەرمان بۆ سەعات ٦ بگۆڕە" to ReminderCommand.Change("دەرمان", "بۆ سەعات ٦"),
        "بیرخستنەوەی دکتۆر بگۆڕە" to ReminderCommand.Change("دکتۆر", ""),
        "Bîranîna dermên biguherîne bo saet 6" to ReminderCommand.Change("dermên", "bo saet 6"),
        "بیرئینانا دەرمانی بگوهۆڕە بۆ سەعەت ٦" to ReminderCommand.Change("دەرمانی", "بۆ سەعەت ٦"),
        // not commands
        "بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ تایەکە بگۆڕە" to null,
        "بیرم بخەرەوە سەعات ٥ تایەکە بگۆڕە" to null,
        "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم" to null,
        "ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ" to null,
        "بیرخستنەوەیەک دابنێ بۆ سبەی سەعات نۆ" to null,
        "ئەم نووسینە بسڕەوە" to null,
    ).map { (text, want) -> DynamicTest.dynamicTest(text) { assertEquals(want, ReminderCommand.parse(text)) } }

    @TestFactory
    fun `finds saved reminders by a word`(): List<DynamicTest> {
        val saved = listOf("دەرمانەکەم بخۆم", "بچم بۆ لای دکتۆر", "حەبی شەکرەکەم بخۆم", "dermanê xwe vexwim")
            .map { Reminder(title = it, at = 0, frequency = Frequency.ONCE) }
        return listOf(
            "دەرمانەکە" to listOf("دەرمانەکەم بخۆم"),
            "دەرمانی" to listOf("دەرمانەکەم بخۆم"),
            "دکتۆر" to listOf("بچم بۆ لای دکتۆر"),
            "حەبەکە" to listOf("حەبی شەکرەکەم بخۆم"),
            "derman" to listOf("dermanê xwe vexwim"),
            "بازاڕ" to emptyList(),
        ).map { (query, want) -> DynamicTest.dynamicTest(query) { assertEquals(want, ReminderCommand.matches(query, saved).map { it.title }) } }
    }
}
