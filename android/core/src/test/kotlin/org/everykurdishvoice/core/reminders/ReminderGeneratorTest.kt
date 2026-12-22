package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.Test
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals

/**
 * Port of `.scratch/reminders/GeneratorTests.swift`: builds thousands of Sorani and Kurmanji sentences from known hours,
 * minutes, days and dates, and compares what the parser reads with the number the sentence was built from. The words are
 * written out here, not taken from the app. Reading the wrong time fails; asking (no date) also fails, except where the
 * sentence really is unclear. The word orders are taken in turn, as on iOS.
 */
class ReminderGeneratorTest {
    private val zone: ZoneId = ZoneId.of("Asia/Baghdad")
    private val now: ZonedDateTime = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private var passed = 0
    private var wrong = 0
    private var asked = 0
    private var turn = 0
    private val shown = mutableListOf<String>()

    private fun at(month: Int, day: Int, hour: Int, minute: Int = 0, year: Int = 2026): Instant =
        ZonedDateTime.of(year, month, day, hour, minute, 0, 0, zone).toInstant()
    private fun parse(text: String) = ReminderParser.parse(SpokenTime.repair(text), now)
    private fun show(date: Instant?) = date?.atZone(zone)?.toLocalDateTime()?.toString() ?: "ask"
    private fun later(seconds: Double): Instant = now.toInstant().plusMillis((seconds * 1000).toLong())

    private fun expect(text: String, want: List<Instant>, title: String, frequency: Frequency = Frequency.ONCE) {
        val got = parse(text)
        val dates = got?.let { listOfNotNull(it.date) + it.others } ?: emptyList()
        if (dates == want && got?.title == title && got.frequency == frequency) { passed++; return }
        if (dates.isEmpty()) asked++ else wrong++
        if (shown.size < 25) shown += "«$text»\n  want ${want.map(::show)} $frequency\n  got  ${dates.map(::show)} «${got?.title ?: "-"}» ${got?.frequency}"
    }

    private fun orders(time: String, latin: Boolean): List<Pair<String, String>> {
        val orders = if (latin) listOf("Bîne bîra min $time dermanê xwe vexwim" to "dermanê xwe vexwim", "$time bîne bîra min dermanê xwe vexwim" to "dermanê xwe vexwim")
        else listOf(
            "بیرم بخەرەوە $time دەرمانەکەم بخۆم" to "دەرمانەکەم بخۆم", "$time بیرم بخەرەوە دەرمانەکەم بخۆم" to "دەرمانەکەم بخۆم",
            "بیرم بخەرەوە دەرمانەکەم بخۆم $time" to "دەرمانەکەم بخۆم",
        )
        turn++
        return listOf(orders[turn % orders.size])
    }

    private companion object {
        // 0...19 and the tens, as people say them.
        val sorani = listOf("سفر", "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "دوازدە", "سیازدە", "چواردە", "پازدە",
            "شازدە", "حەڤدە", "هەژدە", "نۆزدە")
        val kurmanji = listOf("sifir", "yek", "du", "sê", "çar", "pênc", "şeş", "heft", "heşt", "neh", "deh", "yazdeh", "diwanzdeh", "sêzdeh", "çardeh", "panzdeh",
            "şanzdeh", "hivdeh", "hejdeh", "nozdeh")
        fun words(n: Int, latin: Boolean): String {
            val small = if (latin) kurmanji else sorani
            if (n < 20) return small[n]
            val ten = (if (latin) listOf("bîst", "sî", "çil", "pêncî") else listOf("بیست", "سی", "چل", "پەنجا"))[n / 10 - 2]
            return if (n % 10 == 0) ten else ten + (if (latin) " û " else " و ") + small[n % 10]
        }
        fun arabic(n: Int) = "$n".map { (0x0660 + it.digitToInt()).toChar() }.joinToString("")
        fun ways(n: Int, latin: Boolean) = if (latin) listOf(words(n, true), "$n") else listOf(words(n, false), arabic(n), "$n")
    }

    @Test
    fun `generated sentences read the time they were built from`() {
        // The next time the clock shows this, after 10:00 on 14 December.
        fun next(hour: Int, minute: Int) = at(12, if (hour * 60 + minute > 600) 14 else 15, hour, minute)

        for (latin in listOf(false, true)) {
            // In N minutes, N hours, and both
            for (n in 1..59) for (said in ways(n, latin)) {
                for (time in if (latin) listOf("piştî $said deqeyan") else listOf("دوای $said خولەک", "$said خولەکی تر", "پاش $said دەقە", "دوای $said دەقیقە")) {
                    for ((text, title) in orders(time, latin)) expect(text, listOf(later(n * 60.0)), title)
                }
            }
            for (n in 1..48) for (said in ways(n, latin)) {
                for (time in if (latin) listOf("piştî $said saetan") else listOf("دوای $said سەعات", "$said سەعاتی تر", "دوای $said کاتژمێر")) {
                    for ((text, title) in orders(time, latin)) expect(text, listOf(later(n * 3600.0)), title)
                }
                val half = if (latin) "piştî $said saet û nîv" else "دوای $said سەعات و نیو"
                for ((text, title) in orders(half, latin)) expect(text, listOf(later((n + 0.5) * 3600)), title)
            }
            for (h in 1..12) for (m in listOf(1, 5, 10, 21, 25, 30, 45, 59)) {
                val time = if (latin) "piştî ${words(h, true)} saet û ${words(m, true)} deqeyan" else "دوای ${words(h, false)} سەعات و ${words(m, false)} خولەک"
                for ((text, title) in orders(time, latin)) expect(text, listOf(later((h * 60 + m) * 60.0)), title)
            }

            // Clock times with a part of the day: every hour and minute
            val parts: List<Pair<String, List<Pair<Int, Int>>>> = if (latin) listOf(
                "sibehê" to (1..11).map { it to it }, "êvarê" to (3..11).map { it to it + 12 }, "şevê" to (6..11).map { it to it + 12 } + listOf(1 to 1, 2 to 2),
            ) else listOf(
                "بەیانی" to (1..11).map { it to it }, "نیوەڕۆ" to listOf(12 to 12, 1 to 13, 2 to 14, 3 to 15), "ئێوارە" to (3..11).map { it to it + 12 },
                "شەو" to (6..11).map { it to it + 12 } + listOf(12 to 0, 1 to 1, 2 to 2), "دوای نیوەڕۆ" to (1..6).map { it to it + 12 },
            )
            for ((part, hours) in parts) for ((h, h24) in hours) for (m in 0..59) {
                if (!(m % 15 == 0 || (m + h) % 6 == 0)) continue
                val times = mutableListOf<String>()
                if (latin) {
                    times += if (m == 0) listOf("saet ${words(h, true)} $part", "saet ${h}ê $part", "di saet $h $part de")
                    else listOf("saet $h:${"%02d".format(m)} $part", "saet ${words(h, true)} û ${words(m, true)} deqe $part")
                    if (m == 30) times += "saet ${words(h, true)} û nîv $part"
                    if (m == 15) times += "saet ${words(h, true)} û çaryek $part"
                } else {
                    times += if (m == 0) ways(h, false).map { "سەعات ${it}ی $part" } + listOf("$part سەعات ${words(h, false)}", "کاتژمێر ${arabic(h)}ی $part")
                    else listOf("سەعات ${arabic(h)}:${arabic(m / 10)}${arabic(m % 10)}ی $part", "سەعات ${words(h, false)} و ${words(m, false)} خولەکی $part",
                        "سەعات ${arabic(h)} و ${arabic(m)} خولەکی $part")
                    if (m > 12) times += "سەعات ${words(h, false)} و ${words(m, false)}ی $part"
                    if (m == 30) times += listOf("سەعات ${words(h, false)} و نیوی $part", "$part سەعات ${words(h, false)} و نیو")
                    if (m == 15) times += "سەعات ${words(h, false)} و چارەکی $part"
                    if (m > 30) { // «نۆ کەم دە خولەک» is 8:50
                        val to = 60 - m
                        val up = if (h == 12) 1 else h + 1
                        if (hours.any { it.first == up && it.second == h24 + 1 }) times += "سەعات ${words(up, false)} کەم ${words(to, false)} خولەکی $part"
                    }
                }
                // «بەیانی سەعات ٨» is this morning or the next, so the first word alone is fine too
                for (time in times) for ((text, title) in orders(time, latin)) expect(text, listOf(next(h24, m)), title)
            }

            // Every day of the year, with the time
            val months = if (latin) listOf("Çileyê", "Sibatê", "Adarê", "Nîsanê", "Gulanê", "Hezîranê", "Tîrmehê", "Tebaxê", "Îlonê", "Cotmehê", "Mijdarê", "Berfanbarê")
            else listOf("کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم")
            for (month in 1..12) for (day in 1..31) {
                val year = if (month == 12 && day >= 14) 2026 else 2027
                val real = day <= listOf(31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)[month - 1]
                val times = if (latin) listOf("di ${day}ê ${months[month - 1]} de saet nehê sibehê", "${words(day, true)} ${months[month - 1]} saet 9 sibehê")
                else ways(day, false).map { "${it}ی ${months[month - 1]} سەعات نۆی بەیانی" } + listOf(
                    "لە ${arabic(day)}ی مانگی ${arabic(month)} سەعات ٩ی بەیانی", "${arabic(day)}/${arabic(month)} سەعات ٩ی بەیانی",
                    "سەعات ٩ی بەیانی ${words(day, false)}ی ${months[month - 1]}", "${words(day, false)}ی ${words(month, false)} سەعات نۆی بەیانی",
                    "${arabic(day)}ی ${months[month - 1]}ی ${arabic(year)} سەعات نۆی بەیانی",
                )
                val want = if (real && !(month == 12 && day == 14)) listOf(at(month, day, 9, year = year)) else emptyList() // 14 December at 9 has passed
                for (time in times) for ((text, title) in orders(time, latin)) {
                    if (want.isEmpty()) { if (parse(text)?.date == null) passed++ else { wrong++; shown += "no such day «$text»" } }
                    else expect(text, want, title)
                }
            }

            // In N days, weekdays, tomorrow
            for (n in 2..59) for (said in ways(n, latin)) {
                val want = at(12, 14, 17).atZone(zone).plusDays(n.toLong()).toInstant()
                for (time in if (latin) listOf("piştî $said rojan saet pêncê êvarê") else listOf("دوای $said ڕۆژ سەعات پێنجی ئێوارە", "$said ڕۆژی تر سەعات پێنجی ئێوارە", "سەعات پێنجی ئێوارە دوای $said ڕۆژ")) {
                    for ((text, title) in orders(time, latin)) expect(text, listOf(want), title)
                }
                val course = if (latin) "Her roj saet 5ê êvarê heta $said rojan bîne bîra min derman" else "ڕۆژانە سەعات ٥ی ئێوارە بۆ ماوەی $said ڕۆژ بیرم بخەرەوە دەرمان"
                val got = parse(course)
                if (got?.date == at(12, 14, 17) && got.end == want && got.frequency == Frequency.DAILY) passed++
                else { wrong++; shown += "course «$course» end ${show(got?.end)}" }
            }
            val weekdays = if (latin) listOf("duşemê", "sêşemê", "çarşemê", "pêncşemê", "înê", "şemiyê", "yekşemê")
            else listOf("دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە", "یەکشەممە")
            for ((n, weekday) in weekdays.withIndex()) for (h in 1..11) {
                val evening = at(12, 14 + n, h + 12)
                for ((text, title) in orders(if (latin) "roja $weekday saet ${h}ê êvarê" else "ڕۆژی $weekday سەعات ${words(h, false)}ی ئێوارە", latin)) expect(text, listOf(evening), title)
                for ((text, title) in orders(if (latin) "her $weekday saet ${h}ê êvarê" else "هەموو ${weekday}یەک سەعات ${words(h, false)}ی ئێوارە", latin)) {
                    expect(text, listOf(evening), title, Frequency.WEEKLY)
                }
            }

            // Twice a day, every pair of hours
            for (a in 1..11) for (b in 3..11) {
                val times = if (latin) listOf("her roj saet ${a}ê sibehê û ${b}ê êvarê", "her roj saet ${words(a, true)} sibehê û saet ${words(b, true)} êvarê")
                else listOf(
                    "ڕۆژانە سەعات ${arabic(a)}ی بەیانی و ${arabic(b)}ی ئێوارە", "هەموو ڕۆژێک سەعات ${words(a, false)}ی بەیانی و سەعات ${words(b, false)}ی ئێوارە",
                    "ڕۆژانە بەیانی سەعات ${words(a, false)} و ئێوارە سەعات ${words(b, false)} و نیو",
                )
                for (time in times) for ((text, title) in orders(time, latin)) {
                    expect(text, listOf(next(a, 0), next(b + 12, if (time.endsWith("نیو")) 30 else 0)), title, Frequency.DAILY)
                }
            }
        }
        println("generated: $passed right, $wrong wrong, $asked asked without need")
        assertEquals(0, wrong + asked, "$wrong wrong, $asked asked of ${passed + wrong + asked}:\n" + shown.take(25).joinToString("\n"))
    }
}
