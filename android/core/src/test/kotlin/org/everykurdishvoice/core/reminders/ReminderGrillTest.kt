package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestFactory
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Port of the iOS "self-grill" block (.scratch/reminders/grill.md): how older people say it. Monday 14 Dec 2026, 10:00. */
class ReminderGrillTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private val now = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private fun at(day: Int, hour: Int, minute: Int = 0): Instant = ZonedDateTime.of(2026, 12, day, hour, minute, 0, 0, zone).toInstant()
    private fun parse(text: String, time: Instant = now.toInstant()) = ReminderParser.parse(text, time.atZone(zone))
    private fun later(seconds: Long) = now.toInstant().plusSeconds(seconds)
    private fun reminder(title: String, date: Instant, frequency: Frequency = Frequency.ONCE, end: Instant? = null) =
        Reminder(title = title, at = date.toEpochMilli(), frequency = frequency, end = end?.toEpochMilli())

    private fun check(name: String, ok: () -> Boolean) = DynamicTest.dynamicTest(name) { assertTrue(ok(), name) }

    @TestFactory
    fun grill() = listOf(
        // 1 repeated trigger, 2 politeness words, 6 numbers in the title
        check("repeated trigger") { parse("بیرم بخەرەوە بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")?.title == "دەرمانەکەم بخۆم" },
        check("polite words") { parse("تکایە بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم گیان")?.title == "دەرمانەکەم بخۆم" },
        check("polite Kurmanji") { parse("Ji kerema xwe bîne bîra min saet 5 derman")?.title == "derman" },
        check("polite Badini") { parse("هیڤیە بینە بیرا من سەعەت پێنج دەرمان")?.title == "دەرمان" },
        check("number in title") { parse("بیرم بخەرەوە سەعات ٨ی بەیانی دوو حەب بخۆم") == ReminderRequest("دوو حەب بخۆم", at(15, 8), Frequency.ONCE) },
        // 3 part of the day only
        check("noon only") { parse("بیرم بخەرەوە نیوەڕۆ دەرمانەکەم بخۆم") == ReminderRequest("دەرمانەکەم بخۆم", at(14, 12), Frequency.ONCE) },
        check("evening only") { parse("بیرم بخەرەوە ئێوارە ئاو بدەمە گوڵەکان")?.date == at(14, 18) },
        check("night only") { parse("شەو بیرم بخەرەوە حەبی خەو بخۆم")?.date == at(14, 21) },
        check("evening only Kurmanji") { parse("Êvarê bîne bîra min derman")?.date == at(14, 18) },
        // 4 and a half, 5 dot in the time
        check("hour and a half") { parse("بیرم بخەرەوە دوای سەعاتێک و نیو چاکەکە بکوژێنمەوە") == ReminderRequest("چاکەکە بکوژێنمەوە", later(5400), Frequency.ONCE) },
        check("two and a half hours") { parse("بیرم بخەرەوە دوو سەعات و نیوی تر نان بکڕم")?.date == later(9000) },
        check("dot time") { parse("بیرم بخەرەوە سەعات ١٠.٣٠ بچم بۆ بانک") == ReminderRequest("بچم بۆ بانک", at(14, 10, 30), Frequency.ONCE) },
        // 11 midnight belongs to the next day, 12 «سبەی» after midnight, 13 twelve is noon
        check("tonight at 12") { parse("ئەمشەو سەعات ١٢ بیرم بخەرەوە دەرگاکە دابخەم")?.date == at(15, 0) },
        check("tonight at 2") { parse("ئەمشەو سەعات ٢ی شەو بیرم بخەرەوە حەبەکەم بخۆم")?.date == at(15, 2) },
        check("tomorrow night at 1") { parse("سبەی شەو سەعات ١ بیرم بخەرەوە")?.date == at(16, 1) },
        check("tomorrow said after midnight") { parse("سبەی سەعات ٩ بیرم بخەرەوە بچم بۆ دکتۆر", at(15, 0, 30))?.date == at(15, 9) },
        check("tomorrow said in the evening") { parse("سبەی سەعات ٩ بیرم بخەرەوە بچم بۆ دکتۆر", at(14, 22))?.date == at(15, 9) },
        check("twelve is noon") { parse("بیرم بخەرەوە سەعات ١٢ دەرمان بخۆم", at(14, 13))?.date == at(15, 12) },
        check("twelve at night") { parse("بیرم بخەرەوە سەعات ١٢ی شەو دەرمان بخۆم", at(14, 13))?.date == at(15, 0) },
        // 7 "for N days" ends the repeat, 8 "every two days" isn't guessed
        check("for seven days") {
            parse("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی حەوت ڕۆژ حەب بخۆم") == ReminderRequest("حەب بخۆم", at(15, 8), Frequency.DAILY, at(22, 8))
        },
        check("for a week makes it daily") {
            parse("بیرم بخەرەوە سەعات ٩ی شەو بۆ ماوەی هەفتەیەک دەرمانەکەم بخۆم") == ReminderRequest("دەرمانەکەم بخۆم", at(14, 21), Frequency.DAILY, at(21, 21))
        },
        check("for five days Kurmanji") {
            parse("Her roj saet 8 heta 5 rojan bîne bîra min derman") == ReminderRequest("derman", at(14, 20), Frequency.DAILY, at(19, 20))
        },
        check("every two days not guessed") { parse("بیرم بخەرەوە هەموو دوو ڕۆژ جارێک سەعات ٨ دەرمان بخۆم")?.date == null },
    )

    private fun count(text: String): Int? = parse(text)?.let { r ->
        r.end?.let { end -> reminder(r.title, r.date!!, r.frequency, end).occurrences(zone)?.size }
    }

    @Test
    fun `bounded repeats become a list of dates`() {
        assertEquals((15..21).map { at(it, 8) }, reminder("حەب بخۆم", at(15, 8), Frequency.DAILY, at(22, 8)).occurrences(zone))
        // Android has no 30 cap: the alarm rings until the end
        assertTrue(count("بیرم بخەرەوە ڕۆژانە سەعات ٨ بۆ ماوەی دوو مانگ حەب بخۆم")!! > 50)
        assertEquals(5, count("هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بۆ ماوەی مانگێک نوێژ"))
        assertNull(reminder("x", at(15, 8), Frequency.DAILY).occurrences(zone))
    }

    @Test
    fun `the same reminder said twice`() {
        val pills = reminder("دەرمانەکەم بخۆم", at(14, 17))
        assertTrue(reminder(" دەرمانەکەم  بخۆم", at(14, 17)).isSame(pills, zone))
        assertTrue(reminder("دەرمانەكەم بخۆم", at(14, 17)).isSame(pills, zone))
        assertFalse(reminder("دەرمانەکەم بخۆم", at(14, 18)).isSame(pills, zone))
        assertFalse(reminder("نان بخۆم", at(14, 17)).isSame(pills, zone))
        assertTrue(reminder("حەب", at(15, 8), Frequency.DAILY).isSame(reminder("حەب", at(16, 8), Frequency.DAILY), zone))
        assertFalse(reminder("حەب", at(15, 8), Frequency.DAILY).isSame(reminder("حەب", at(15, 8)), zone))
        assertFalse(reminder("نوێژ", at(18, 12), Frequency.WEEKLY).isSame(reminder("نوێژ", at(19, 12), Frequency.WEEKLY), zone))
    }

    @Test
    fun `a bounded repeat stops ringing at its end, and says how many times`() {
        val week = reminder("حەب بخۆم", at(15, 8), Frequency.DAILY, at(22, 8))
        assertEquals(at(21, 8), week.next(at(20, 9).atZone(zone))?.toInstant())
        assertNull(week.next(at(21, 9).atZone(zone)))
        // iOS issue 03 now also says until when: «، ٧ جار، تا …»
        assertTrue("، ٧ جار، تا " in week.summary(Dialect.SORANI, now))
    }

    @Test
    fun `a repeat that starts on a later day doesn't ring before it`() {
        // «every day for 5 days from Saturday at 8», said on Monday
        val course = reminder("حەب بخۆم", at(19, 8), Frequency.DAILY, at(24, 8))
        assertEquals(at(19, 8), course.next(at(14, 10).atZone(zone))?.toInstant())
        assertEquals(at(19, 8), reminder("نوێژ", at(19, 8), Frequency.WEEKLY).next(at(14, 10).atZone(zone))?.toInstant())
    }
}
