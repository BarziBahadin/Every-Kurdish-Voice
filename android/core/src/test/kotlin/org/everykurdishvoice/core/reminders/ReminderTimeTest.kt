package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.Test
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertTrue

/**
 * Port of `.scratch/reminders/TimeTests.swift`: compound numbers, dates and several times. A wrong time is worse than none,
 * so a doubt must give `date == null` (the app then asks). Every expected value is written by hand. Monday 14 Dec 2026, 10:00.
 */
class ReminderTimeTest {
    private val zone: ZoneId = ZoneId.of("Asia/Baghdad")
    private val now: ZonedDateTime = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private val failures = mutableListOf<String>()

    private fun at(month: Int, day: Int, hour: Int, minute: Int = 0, year: Int = 2026): Instant =
        ZonedDateTime.of(year, month, day, hour, minute, 0, 0, zone).toInstant()
    private fun after(minutes: Double): Instant = now.toInstant().plusSeconds((minutes * 60).toLong())

    /** As in the app: the speech repair runs first. */
    private fun parse(text: String, now: Instant? = null) = ReminderParser.parse(SpokenTime.repair(text), (now ?: this.now.toInstant()).atZone(zone))
    private fun show(date: Instant?) = date?.atZone(zone)?.toLocalDateTime()?.toString() ?: "ask"
    private fun check(ok: Boolean, what: String) { if (!ok) failures += what }

    private fun time(text: String, want: Instant?, title: String? = null, frequency: Frequency? = null, now: Instant? = null) {
        val got = parse(text, now)
        check(got != null && got.date == want && got.others.isEmpty() && (title == null || got.title == title) && (frequency == null || got.frequency == frequency),
            "«$text»\n  want ${show(want)} «${title ?: "any"}»\n  got  ${show(got?.date)} + ${got?.others?.map(::show)} «${got?.title ?: "no reminder"}» ${got?.frequency}")
    }
    private fun times(text: String, want: List<Instant>, title: String, frequency: Frequency) {
        val got = parse(text)
        check(got?.let { listOfNotNull(it.date) + it.others } == want && got?.title == title && got.frequency == frequency,
            "«$text»\n  want ${want.map(::show)}\n  got  ${show(got?.date)} + ${got?.others?.map(::show)} «${got?.title ?: "-"}» ${got?.frequency}")
    }
    private fun reminder(title: String, date: Instant, frequency: Frequency = Frequency.ONCE, end: Instant? = null) =
        Reminder(title = title, at = date.toEpochMilli(), frequency = frequency, end = end?.toEpochMilli())

    @Test
    fun `times people can trust`() {
        val once = Frequency.ONCE
        val daily = Frequency.DAILY
        val weekly = Frequency.WEEKLY
        // 1. Compound numbers
        time("بیرم بخەرەوە دوای بیست و پێنج خولەک چاکەکە بکوژێنمەوە", after(25.0), "چاکەکە بکوژێنمەوە", once)
        time("بیرم بخەرەوە دوای ٢٥ خولەک چاکەکە بکوژێنمەوە", after(25.0), "چاکەکە بکوژێنمەوە")
        time("بیرم بخەرەوە دوای 25 خولەک چاکەکە بکوژێنمەوە", after(25.0), "چاکەکە بکوژێنمەوە")
        time("بیرم بخەرەوە بیست و پێنج خولەکی تر چاکەکە بکوژێنمەوە", after(25.0), "چاکەکە بکوژێنمەوە")
        time("بیرم بخەرەوە دوای چل و پێنج دەقە نان بخۆم", after(45.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای سەد و بیست خولەک نان بخۆم", after(120.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای ١٢٠ خولەک نان بخۆم", after(120.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای بیست و چوار سەعات حەبەکەم بخۆم", after(24.0 * 60), "حەبەکەم بخۆم")
        time("بیرم بخەرەوە دوای سەعاتێک و نیو چاکەکە بکوژێنمەوە", after(90.0), "چاکەکە بکوژێنمەوە")
        time("بیرم بخەرەوە دوای سەعاتێک و بیست خولەک نان بخۆم", after(80.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای دوو سەعات و بیست و پێنج خولەک نان بخۆم", after(145.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای ٢ سەعات ٥ خولەک نان بخۆم", after(125.0), "نان بخۆم")
        time("بیرم بخەرەوە دوای سەعاتێک و چارەکێک نان بخۆم", after(75.0), "نان بخۆم")
        time("بیرم بخەرەوە سێ چارەکی تر نان بخۆم", after(45.0), "نان بخۆم")
        time("Bîne bîra min piştî bîst û pênc deqeyan çayê vemirînim", after(25.0), "çayê vemirînim")
        time("Bîne bîra min piştî 25 deqeyan çayê vemirînim", after(25.0), "çayê vemirînim")
        time("Bîne bîra min piştî saetek û nîv çayê vemirînim", after(90.0), "çayê vemirînim")
        time("بیرم بخەرەوە دوای بیست و پێنج ڕۆژ سەعات نۆی بەیانی بچم بۆ دکتۆر", at(1, 8, 9, year = 2027), "بچم بۆ دکتۆر", once)
        time("بیرم بخەرەوە سێ ڕۆژی تر سەعات نۆی بەیانی بچم بۆ دکتۆر", at(12, 17, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە دوای هەفتەیەک سەعات نۆی بەیانی بچم بۆ دکتۆر", at(12, 21, 9), "بچم بۆ دکتۆر")
        time("Bîne bîra min piştî bîst û pênc rojan saet neh biçim cem doktor", at(1, 8, 9, year = 2027), "biçim cem doktor")
        time("بیرم بخەرەوە سەعات هەشت و نیوی ئێوارە نان بخۆم", at(12, 14, 20, 30), "نان بخۆم")
        time("بیرم بخەرەوە سەعات هەشت و بیست و پێنج خولەکی ئێوارە نان بخۆم", at(12, 14, 20, 25), "نان بخۆم")
        time("بیرم بخەرەوە حەوت و نیوی ئێوارە نان بخۆم", at(12, 14, 19, 30), "نان بخۆم")
        time("بیرم بخەرەوە سەعات ٥ی ئێوارە بیست و پێنج هەزار دینار بدەم", at(12, 14, 17), "بیست و پێنج هەزار دینار بدەم")
        val days = parse("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی بیست و یەک ڕۆژ حەب بخۆم")
        check(days == ReminderRequest("حەب بخۆم", at(12, 15, 8), daily, at(1, 5, 8, year = 2027)), "21 days: $days")

        // 2. Dates
        time("بیرم بخەرەوە ٢٥ی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر", once)
        time("بیرم بخەرەوە بیست و پێنجی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە لە ٢٥ی مانگی کانونی یەکەمدا سەعات نۆی بەیانی بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ١٠ی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", at(12, 10, 9, year = 2027), "بچم بۆ دکتۆر") // passed: next year
        time("بیرم بخەرەوە ٥ی کانوونی دووەم سەعات چوار بچم بۆ دکتۆر", at(1, 5, 16, year = 2027), "بچم بۆ دکتۆر")
        time("سەعات نۆی بەیانی ٣ی ئازار بیرم بخەرەوە بچم بۆ دکتۆر", at(3, 3, 9, year = 2027), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ٢٥ی کانوونی یەکەمی ٢٠٢٧ سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9, year = 2027), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ٢٥/١٢ سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ٢٥ی مانگی دوازدە سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە بیست و پێنجی دوازدە سەعات نۆ بچم بۆ دکتۆر", at(12, 25, 9), "بچم بۆ دکتۆر")
        time("Bîne bîra min di 25ê Berfanbarê de saet neh biçim cem doktor", at(12, 25, 9), "biçim cem doktor")
        time("Bîne bîra min 5'ê Çileyê saet neh biçim cem doktor", at(1, 5, 9, year = 2027), "biçim cem doktor")
        time("Bîne bîra min bîst û pêncê Berfanbarê saet neh biçim cem doktor", at(12, 25, 9), "biçim cem doktor")
        // Kurdish calendar: 1 Rêbendan 2726 is 21 January 2027, 1 Xakelêwe 2727 is Newroz
        time("بیرم بخەرەوە ١ی ڕێبەندان سەعات نۆ بچم بۆ دکتۆر", at(1, 21, 9, year = 2027), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە یەکی خاکەلێوە سەعات نۆ بچم بۆ دکتۆر", at(3, 21, 9, year = 2027), "بچم بۆ دکتۆر")
        for (doubt in listOf(
            "٣١ی نیسان سەعات نۆ بچم بۆ دکتۆر", "٢٩ی شوبات سەعات نۆ بچم بۆ دکتۆر", "٢٥ی کانوون سەعات نۆ بچم بۆ دکتۆر",
            "٢٥ی مانگ سەعات نۆ بچم بۆ دکتۆر", "ڕۆژی ٢٥ سەعات نۆ بچم بۆ دکتۆر", "٢٥ی فلانمانگ سەعات نۆ بچم بۆ دکتۆر",
            "٢٥ی کانوونی یەکەم بچم بۆ دکتۆر", "مانگی داهاتوو سەعات نۆ بچم بۆ دکتۆر", "هەفتەی داهاتوو سەعات نۆ بچم بۆ دکتۆر",
            "لە کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", "٢٥/١٣ سەعات نۆ بچم بۆ دکتۆر", "دوای سێ ڕۆژ بچم بۆ دکتۆر",
            "٢٥ی کانوونی یەکەمی ٢٠٢٥ سەعات نۆ بچم بۆ دکتۆر", "ڕۆژی نەورۆز سەعات نۆ بچم بۆ دکتۆر", "تا ٢٥ی کانوونی یەکەم ڕۆژانە سەعات نۆ حەب بخۆم",
            "٢٥ی کانوونی یەکەم و ٢٧ی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", "دووشەممە و چوارشەممە سەعات نۆ بچم بۆ دکتۆر",
            "پێنج شەممە و هەینی سەعات نۆ بچم بۆ دکتۆر", "ڕۆژانە جگە لە هەینی سەعات نۆ حەب بخۆم", "هەموو هەفتەیەک سەعات نۆ حەب بخۆم",
            "ڕۆژێک نا ڕۆژێک سەعات نۆ حەب بخۆم", "دوای سبەی سەعات نۆ بچم بۆ دکتۆر", "هەینی شەو سەعات ١٢ دەرمان بخۆم",
            "٢٥ فلانمانگ سەعات نۆ بچم بۆ دکتۆر", "ڕۆژانە لە سبەیەوە سەعات هەشتی ئێوارە حەب بخۆم", "لە ٢٥ی کانوونی یەکەمەوە ڕۆژانە سەعات نۆ حەب بخۆم",
            "پێنجشەممە ٢٥ی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر", "هەموو مانگێک ٢٥ی مانگ سەعات نۆ پارە بدەم",
            "ڕۆژی پێش هەینی سەعات نۆ بچم", "یەک ڕۆژ پێش ٢٥ی کانوونی یەکەم سەعات نۆ بچم", "لە ٢٥ تا ٢٨ی کانوونی یەکەم سەعات نۆ بچم",
            "کانوونی یەکەم ٢٥ سەعات نۆ بچم",
        )) time("بیرم بخەرەوە $doubt", null)
        time("بیرم بخەرەوە ١٤ی کانوونی یەکەم سەعات هەشتی بەیانی بچم بۆ دکتۆر", null) // today, already passed
        time("بیرم بخەرەوە دوو سبەی سەعات نۆ بچم بۆ دکتۆر", at(12, 16, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ٣ شەممە سەعات نۆ بچم بۆ دکتۆر", at(12, 15, 9), "بچم بۆ دکتۆر")
        time("بیرم بخەرەوە ئەم هەینییە سەعات نۆ بچم بۆ دکتۆر", at(12, 18, 9), "بچم بۆ دکتۆر", once)
        time("بیرم بخەرەوە هەموو ڕۆژێکی هەینی سەعات نۆ بچم بۆ مزگەوت", at(12, 18, 9), "بچم بۆ مزگەوت", weekly)
        check(parse("بیرم بخەرەوە ٢٥ی کانوونی یەکەم بچم بۆ دکتۆر")?.known?.atZone(zone)?.toLocalDate() == at(12, 25, 9).atZone(zone).toLocalDate(), "the editor keeps the day")

        // 3. Several times
        times("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 20)), "دەرمان بخۆم", daily)
        times("ڕۆژانە سەعات هەشتی بەیانی و سەعات هەشتی شەو بیرم بخەرەوە دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 20)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە هەموو ڕۆژێک سەعات ٨ی بەیانی و ئێوارە دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 20)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە ڕۆژانە بەیانی سەعات ٨ و ئێوارە سەعات ٧ و نیو دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 19, 30)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٢ی نیوەڕۆ و ٩ی شەو دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 14), at(12, 14, 21)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە هەموو ڕۆژێک بەیانی و ئێوارە دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 18)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە ڕۆژی دوو جار سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 20)), "دەرمان بخۆم", daily)
        times("Her roj saet 8ê sibehê û 8ê êvarê bîne bîra min dermanê xwe vexwim", listOf(at(12, 15, 8), at(12, 14, 20)), "dermanê xwe vexwim", daily)
        times("بیرم بخەرەوە بەیانیان و ئێواران سەعات ٨ دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 20)), "دەرمان بخۆم", daily)
        times("بیرم بخەرەوە بەیانیان سەعات ٨ و ئێواران سەعات ٧ دەرمان بخۆم", listOf(at(12, 15, 8), at(12, 14, 19)), "دەرمان بخۆم", daily)
        for (doubt in listOf(
            "ڕۆژانە سەعات ٨ و سەعات ٤ دەرمان بخۆم", "ڕۆژی سێ جار دەرمان بخۆم", "ڕۆژی سێ جار سەعات ٨ی بەیانی دەرمان بخۆم",
            "سەعات هەشت و چوار دەرمان بخۆم", "سەعات ٥ یان ٦ی ئێوارە دەرمان بخۆم", "سەعات ٥ نا سەعات ٦ دەرمان بخۆم",
            "لە سەعات ٨ تا ١٠ چاوەڕێ بکەم", "سەعات ٨ی بەیانی دەرمان بخۆم و سەعات ٩ی بەیانی بچمە دەرەوە", "هەموو ٨ سەعات جارێک دەرمان بخۆم",
            // other doubts about the clock
            "سەعات دە خولەکی ماوە بۆ هەشت بچم", "١٠ خولەک پێش سەعات ٨ بچم", "پێش سەعات ٨ دەرمان بخۆم", "سەعات هەشت بیست دەرمان بخۆم",
            "سەعات ٢٥ دەرمان بخۆم", "سەعات بیست و پێنج دەرمان بخۆم", "سەعات ١٢ی بەیانی دەرمان بخۆم", "سەعات ١٧ی بەیانی دەرمان بخۆم",
            "ئێوارە حەوت دەرمان بخۆم", "دوای دوو سێ سەعات دەرمان بخۆم", "دوای ٢٠ و ٥ خولەک دەرمان بخۆم", "بۆ ماوەی ٢٠ خولەک پیاسە بکەم",
            "دوای ٢٠ خولەک سەعات ٥ دەرمان بخۆم", "دوای نان بە ١٠ خولەک دەرمان بخۆم",
            "سەعات هەشت بە دە خولەک کەم بچم", "سەعات ٥ی ئێوارە نا ٦ی ئێوارە بچم", "سەعات ١٠ی شەو تا ١٢ی شەو",
        )) time("بیرم بخەرەوە $doubt", null)
        for (doubt in listOf(
            "di 25 Kanûna Pêşîn de saet 9 doktor", "25ê çiriya pêşîn saet 9 doktor", "nîvê şevê derman", "saet deh kêm heşt derman",
            "berî saet 8 derman", "saet 8 an 9 derman", "hefteya bê saet 9 doktor", "her sibe saet 8 derman", "duşemê û pêncşemê saet 9 doktor",
        )) time("Bîne bîra min $doubt", null)
        time("بیرم بخەرەوە سەعات سێی دوای نیوەڕۆی هەینی بچم", at(12, 18, 15), "بچم")
        time("بیرم بخەرەوە سەعات ١٠ی پێش نیوەڕۆ دەرمان بخۆم", at(12, 15, 10), "دەرمان بخۆم")
        time("بیرم بخەرەوە سەعات ١١ی نیوەڕۆ دەرمان بخۆم", at(12, 14, 11), "دەرمان بخۆم")
        time("بیرم بخەرەوە سەعات ٤ی عەسر دەرمان بخۆم", at(12, 15, 16), "دەرمان بخۆم", now = at(12, 14, 20))
        time("بیرم بخەرەوە سەعات ١٠.٣٠ بچم بۆ بانک", at(12, 14, 10, 30), "بچم بۆ بانک")
        // What stays in the title is not a time
        time("بیرم بخەرەوە سەعات ٥ حەبی ئازار بخۆم", at(12, 14, 17), "حەبی ئازار بخۆم")
        time("بیرم بخەرەوە سەعات ٥ی ئێوارە بیست خولەک پیاسە بکەم", at(12, 14, 17), "بیست خولەک پیاسە بکەم")
        time("بیرم بخەرەوە سەعات ٥ مانگاکە بدۆشم", at(12, 14, 17), "مانگاکە بدۆشم")
        time("بیرم بخەرەوە سەعات ١٢ نوێژی هەینی بکەم", at(12, 18, 12), "نوێژی هەینی بکەم")
        time("بیرم بخەرەوە ١٥ دیسەمبەر سەعات ٩ بچم بۆ دکتۆر", at(12, 15, 9), "بچم بۆ دکتۆر")
        time("Bîne bîra min roja înê saet 12 nimêj", at(12, 18, 12), "nimêj")
        time("Bîne bîra min saet didu dermanê xwe vexwim", at(12, 14, 14), "dermanê xwe vexwim")
        time("Bîne bîra min di saet 8an de derman", at(12, 14, 20), "derman")

        // 5. Changing a saved reminder: what isn't said stays
        val morning = reminder("دەرمان", at(12, 13, 8), daily)
        val visit = reminder("دکتۆر", at(12, 25, 16))
        val friday = reminder("مزگەوت", at(12, 18, 12), weekly)
        val course = reminder("حەب", at(12, 13, 8), daily, end = at(12, 20, 8))
        fun change(item: Reminder, text: String, date: Instant?, frequency: Frequency = daily, end: Instant? = null) {
            val got = ReminderParser.changed(item, text, now)
            check(got?.at == date?.toEpochMilli() && (date == null || got?.frequency == frequency && got.end == end?.toEpochMilli() && got.id == item.id && got.title == item.title),
                "change ${item.title} «$text»: want ${show(date)}, got ${show(got?.at?.let(Instant::ofEpochMilli))} ${got?.frequency} end ${show(got?.end?.let(Instant::ofEpochMilli))}")
        }
        change(morning, "بۆ سەعات ٦", at(12, 13, 6)); change(morning, "سەعات ٦ی ئێوارە", at(12, 13, 18)); change(morning, "بۆ سەعات ١", at(12, 13, 13))
        change(morning, "سەعات نۆ و نیو", at(12, 13, 9, 30)); change(morning, "هەموو هەفتەیەک", at(12, 13, 8), weekly)
        change(visit, "بۆ سەعات ٦", at(12, 25, 18), once); change(visit, "بۆ سبەی", at(12, 15, 16), once); change(visit, "سبەی سەعات ٩ی بەیانی", at(12, 15, 9), once)
        change(visit, "بۆ ٢٧ی کانوونی یەکەم", at(12, 27, 16), once); change(visit, "دوای بیست و پێنج خولەک", after(25.0), once)
        change(friday, "سەعات ١١ی بەیانی", at(12, 18, 11), weekly); change(friday, "بۆ شەممە", at(12, 19, 12), weekly)
        change(course, "بۆ سەعات ٩", at(12, 13, 9), end = at(12, 20, 9))
        change(morning, "دەرمانی نوێ", null); change(morning, "بۆ سەعات ٦ یان ٧", null); change(morning, "بۆ ٢٥ی کانوونی یەکەم", null)
        change(morning, "سەعات ٨ی بەیانی و ٨ی ئێوارە", null); change(visit, "٣١ی نیسان", null); change(morning, "", null)

        assertTrue(failures.isEmpty(), "${failures.size} failed:\n" + failures.joinToString("\n"))
    }
}
