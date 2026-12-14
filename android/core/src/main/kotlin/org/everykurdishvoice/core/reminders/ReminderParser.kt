package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.Text
import java.time.Instant
import java.time.ZonedDateTime

/** What a spoken reminder sentence asks for. [date] is null when no usable time was heard; repeats stop before [end]. */
data class ReminderRequest(val title: String, val date: Instant?, val frequency: Frequency, val end: Instant? = null)

/**
 * Rule-based parser for sentences such as «بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم».
 * Sorani first; Kurmanji in Latin and Badini spelling where the words are known. Port of iOS `ReminderParser`.
 */
object ReminderParser {
    private enum class Period { MORNING, NOON, EVENING, NIGHT }

    private val triggers = listOf(
        listOf("بیرم", "بخەرەوە"), listOf("بیرم", "بخەوە"), listOf("بیرم", "بێنەوە"), listOf("بیرم", "بهێنەرەوە"), listOf("بیرم", "بهێنەوە"),
        listOf("یادم", "بخەرەوە"), listOf("ئاگادارم", "بکەرەوە"), listOf("بیرخەرەوە"), listOf("بیرخستنەوە"),
        listOf("bine", "bira", "min"), listOf("bira", "min", "bine"), listOf("bina", "min", "bine"), listOf("binin", "bira", "min"),
        listOf("بینە", "بیرا", "من"), listOf("بیرا", "من", "بینە"), listOf("بینە", "بیرا", "من", "ڤە"),
        listOf("بیرم", "بخەنەوە"), listOf("بیرم", "بخەیتەوە"), listOf("بیرم", "بێنیتەوە"), listOf("یادم", "بێنەوە"), listOf("ئاگادارم", "بکەوە"),
        listOf("ئاگادارم", "بکە"), listOf("لەبیرم", "مەچێت"), listOf("لەبیرم", "نەچێت"), listOf("لە", "بیرم", "نەچێت"), listOf("لە", "بیرم", "مەچێت"),
        listOf("بیرخستنەوەیەک", "دابنێ"), listOf("بیرخستنەوەیەک", "دانێ"),
        listOf("bini", "bira", "min"), listOf("min", "agahdar", "bike"), listOf("ji", "bir", "nekim"), listOf("biraninek", "deyne"),
        listOf("بیرا", "من", "بینەڤە"), listOf("ئاگەهدارم", "بکە"), listOf("من", "ئاگەهدار", "بکە"),
    )
    private val wakeWords = setOf("ئۆڤانیا", "ovanya", "برادەر", "bradar")
    /** Please, dear, my son…: never part of the title. */
    private val polite = setOf("تکایە", "تکایا", "گیان", "بەقوربانت", "کوڕم", "کچم", "ئازیزم", "هیڤیە", "lutfen", "hiviye", "delalo", "kuro", "keco")
    private val politePhrases = listOf(listOf("ji", "kerema", "xwe"), listOf("ئەگەر", "دەکرێت"), listOf("eger", "dibe"))
    private val daily = listOf(
        listOf("ڕۆژانە"), listOf("هەموو", "ڕۆژێک"), listOf("هەموو", "ڕۆژێ"), listOf("هەموو", "ڕۆژ"), listOf("هەر", "ڕۆژێک"),
        listOf("rojane"), listOf("her", "roj"), listOf("her", "roje"), listOf("هەر", "ڕۆژ"),
    )
    private val weekly = listOf(
        listOf("هەفتانە"), listOf("هەموو", "هەفتەیەک"), listOf("هەموو", "هەفتەیێک"), listOf("هەر", "هەفتەیەک"),
        listOf("heftane"), listOf("her", "hefte"), listOf("her", "heftî"),
    )
    /** Plural parts of the day mean "every morning", "every evening". */
    private val dailyPeriods = mapOf(
        "بەیانیان" to Period.MORNING, "ئێواران" to Period.EVENING, "شەوان" to Period.NIGHT, "sibehan" to Period.MORNING, "evaran" to Period.EVENING,
        "بەیانییەک" to Period.MORNING, "ئێوارەیەک" to Period.EVENING, "شەوێک" to Period.NIGHT, "نیوەڕۆیەک" to Period.NOON,
    )
    private val dailyPeriodPhrases = listOf(
        listOf("her", "sibeh") to Period.MORNING, listOf("her", "sibehe") to Period.MORNING, listOf("her", "evar") to Period.EVENING,
        listOf("her", "evare") to Period.EVENING, listOf("her", "sev") to Period.NIGHT, listOf("her", "seve") to Period.NIGHT,
        listOf("هەر", "بەیانی") to Period.MORNING, listOf("هەر", "ئێوارە") to Period.EVENING, listOf("هەر", "شەو") to Period.NIGHT,
    )
    /** "Tonight" names both the day and the part of it. */
    private val todayPeriods = mapOf("ئەمشەو" to Period.NIGHT, "isev" to Period.NIGHT, "iseve" to Period.NIGHT, "ئێمشەڤ" to Period.NIGHT, "ئەمئێوارە" to Period.EVENING)
    /** «نانی بەیانی» is breakfast and «نوێژی ئێوارە» a prayer: part of the title, not a time. */
    private val mealsAndPrayers = setOf("نانی", "نوێژی", "ژەمی", "خواردنی", "نڤێژا", "nimeja", "xwarina", "taste")
    private val periodPhrases = listOf(
        listOf("دوای", "نیوەڕۆ") to Period.EVENING, listOf("پاش", "نیوەڕۆ") to Period.EVENING, listOf("pisti", "nivro") to Period.EVENING,
        listOf("sibe", "zu") to Period.MORNING, listOf("بەیانی", "زوو") to Period.MORNING,
    )
    private val periods = mapOf(
        "بەیانی" to Period.MORNING, "بەیانیی" to Period.MORNING, "سپێدێ" to Period.MORNING, "sibehe" to Period.MORNING, "sibeh" to Period.MORNING,
        "نیوەڕۆ" to Period.NOON, "نیوەڕۆی" to Period.NOON, "nivro" to Period.NOON,
        "ئێوارە" to Period.EVENING, "ئێوارێ" to Period.EVENING, "ئێوارەی" to Period.EVENING, "ئێڤارێ" to Period.EVENING, "evare" to Period.EVENING, "evar" to Period.EVENING,
        "شەو" to Period.NIGHT, "شەوی" to Period.NIGHT, "شەڤ" to Period.NIGHT, "شەڤێ" to Period.NIGHT, "sev" to Period.NIGHT, "seve" to Period.NIGHT,
    )
    private val days = mapOf(
        "ئەمڕۆ" to 0, "iro" to 0, "ئیرۆ" to 0,
        "سبەی" to 1, "سبەینێ" to 1, "سبەینی" to 1, "sibe" to 1, "سوبەهی" to 1, "سبێ" to 1,
        "دووسبەی" to 2, "dusibe" to 2,
    )
    private val weekdays = listOf( // Apple weekday: 1 = Sunday
        "یەکشەممە" to 1, "دووشەممە" to 2, "سێشەممە" to 3, "چوارشەممە" to 4, "پێنجشەممە" to 5, "هەینی" to 6, "جومعە" to 6, "شەممە" to 7,
        "yeksem" to 1, "dusem" to 2, "sesem" to 3, "carsem" to 4, "pencsem" to 5, "ini" to 6, "semi" to 7,
        "یەکشەمب" to 1, "دووشەمب" to 2, "سێشەمب" to 3, "چارشەمب" to 4, "پێنجشەمب" to 5, "ئەینی" to 6, "شەمبی" to 7,
    )
    private val clockMarkers = setOf(
        "سەعات", "سەعاتی", "کاتژمێر", "کاتژمێری", "سەعەت", "ساعەت", "ساعەتا", "سەعەتا",
        "saet", "saeta", "seet", "seeta", "demjimer", "demjimera",
    )
    private val relativePrepositions = setOf("دوای", "پاش", "لەدوای", "لەپاش", "pisti", "pas", "di")
    private val connectors = setOf("کە", "بۆ", "لە", "و", "تا", "با", "ku", "ji", "bo", "u", "de", "دا", "bila")
    private val quarterTo = listOf(
        listOf("کەم", "چارەک"), listOf("کەم", "چارەکێک"), listOf("چارەک", "کەم"), listOf("چارەکێک", "کەم"), listOf("kem", "caryek"), listOf("caryek", "kem"),
    )
    private val numberWords = mapOf(
        "سفر" to 0, "یەک" to 1, "دوو" to 2, "دو" to 2, "سێ" to 3, "چوار" to 4, "چار" to 4, "پێنج" to 5, "شەش" to 6, "حەوت" to 7, "حەفت" to 7,
        "هەشت" to 8, "نۆ" to 9, "نەه" to 9, "دە" to 10, "دەه" to 10, "یازدە" to 11, "دوازدە" to 12, "سیازدە" to 13, "چواردە" to 14,
        "پازدە" to 15, "شازدە" to 16, "حەڤدە" to 17, "هەژدە" to 18, "نۆزدە" to 19, "یانزە" to 11, "دوانزە" to 12, "سیانزە" to 13,
        "بیست" to 20, "سی" to 30, "چل" to 40, "پەنجا" to 50,
        "yek" to 1, "du" to 2, "se" to 3, "car" to 4, "penc" to 5, "ses" to 6, "heft" to 7, "hest" to 8, "neh" to 9, "deh" to 10,
        "yazdeh" to 11, "diwanzdeh" to 12, "dwanzdeh" to 12, "sezdeh" to 13, "cardeh" to 14, "panzdeh" to 15, "sanzdeh" to 16,
        "hivdeh" to 17, "hejdeh" to 18, "nozdeh" to 19, "bist" to 20, "si" to 30, "cil" to 40, "penci" to 50,
    )
    private val replacements = listOf("ي" to "ی", "ى" to "ی", "ك" to "ک", "ة" to "ە", "‌" to "", "ـ" to "", "٫" to ":")

    /** Normalised words: Arabic letter forms mapped to Kurdish; [keys] fold Latin to plain letters (ê → e, ş → s). */
    data class Words(val raw: List<String>, val keys: List<String>)

    private val decimalTime = Regex("""(\d)[.،](\d)""")

    fun words(text: String): Words {
        val normalised = Text.replaceAll(text.lowercase(), replacements).replace(decimalTime, "$1:$2") // «١٠.٣٠» → «١٠:٣٠»
        val raw = Text.words(normalised) { it == ':' }.toMutableList()
        // «یەک شەممە» → «یەکشەممە»
        var i = 0
        while (i + 1 < raw.size) {
            if (raw[i + 1].startsWith("شەممە") && raw[i] in listOf("یەک", "دوو", "سێ", "چوار", "پێنج")) raw[i] += raw.removeAt(i + 1)
            i++
        }
        return Words(raw, raw.map { if (Text.isLatinWord(it)) Text.foldLatin(it) else it })
    }

    fun number(word: String): Int? {
        var w = word
        repeat(2) {
            if (w.isNotEmpty() && w.length <= 2 && w.all { it.isDigit() }) return w.fold(0) { acc, c -> acc * 10 + c.digitToInt() }
            numberWords[w]?.let { return it }
            // ezafe or case ending: «٥ی», «پێنجی», "pence"
            if (w.length <= 1 || w.last() !in "یێەea") return null
            w = w.dropLast(1)
        }
        return null
    }

    private fun weekday(word: String): Int? = weekdays.firstOrNull { (name, _) ->
        word == name || (word.startsWith(name) && word.removePrefix(name) in listOf("یەک", "ێک", "ی", "ان", "e", "an"))
    }?.second

    private fun unitSeconds(word: String): Long? = when {
        listOf("خولەک", "دەقیقە", "دەقە", "deq").any { word.startsWith(it) } -> 60
        listOf("سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer").any { word.startsWith(it) } -> 3600
        listOf("چارەک", "caryek").any { word.startsWith(it) } -> 900
        else -> null
    }

    private fun dayUnit(word: String): Int? = when {
        listOf("ڕۆژ", "roj").any { word.startsWith(it) } -> 1
        listOf("هەفتە", "hefte").any { word.startsWith(it) } -> 7
        listOf("مانگ", "meh", "heyv").any { word.startsWith(it) } -> 30
        else -> null
    }

    private fun clock(word: String): Pair<Int, Int?>? {
        val parts = word.split(':').filter { it.isNotEmpty() }
        if (parts.size !in 1..2) return null
        val hour = number(parts[0])?.takeIf { it in 0..23 } ?: return null
        if (parts.size == 1) return hour to null
        val minute = number(parts[1])?.takeIf { it in 0..59 } ?: return null
        return hour to minute
    }

    /** null means the sentence isn't a reminder request. */
    fun parse(text: String, now: ZonedDateTime = ZonedDateTime.now()): ReminderRequest? {
        val (raw, w) = words(text)
        val used = mutableSetOf<Int>()
        fun free(i: Int): String? = if (i in w.indices && i !in used) w[i] else null
        fun take(phrases: List<List<String>>): Boolean {
            for (phrase in phrases) {
                if (phrase.size > w.size) continue
                for (i in 0..(w.size - phrase.size)) {
                    val span = i until i + phrase.size
                    if (span.all { free(it) != null } && w.subList(i, i + phrase.size) == phrase) {
                        used += span
                        return true
                    }
                }
            }
            return false
        }
        if (!take(triggers)) return null
        while (take(triggers)) Unit
        while (take(politePhrases)) Unit
        used += w.indices.filter { w[it] in wakeWords }

        var frequency = Frequency.ONCE
        if (take(daily)) frequency = Frequency.DAILY else if (take(weekly)) frequency = Frequency.WEEKLY

        var period: Period? = null
        for ((phrase, value) in dailyPeriodPhrases) if (take(listOf(phrase))) { period = value; frequency = Frequency.DAILY }
        for ((phrase, value) in periodPhrases) if (take(listOf(phrase))) period = value
        var dayOffset: Int? = null
        var looseMorning = false // «بەیانی» not right after the hour: "morning" or "tomorrow"
        for (i in w.indices) {
            if (free(i) == null || (i > 0 && w[i - 1] in mealsAndPrayers)) continue
            val daily = dailyPeriods[w[i]]
            val today = todayPeriods[w[i]]
            val plain = periods[w[i]]
            when {
                daily != null -> {
                    period = daily
                    frequency = Frequency.DAILY
                    used += i
                    if (free(i - 1) in listOf("هەموو", "هەر")) used += i - 1
                }
                today != null -> { period = today; dayOffset = 0; used += i }
                plain != null -> {
                    used += i
                    val afterHour = i > 0 && clock(w[i - 1]) != null
                    if (plain == Period.MORNING && w[i].startsWith("بەیانی") && !afterHour) looseMorning = true else period = plain
                }
            }
        }

        if (dayOffset == null) {
            w.indices.firstOrNull { free(it)?.let(days::get) != null }?.let { dayOffset = days[w[it]]; used += it }
        }
        // shortcut: «بەیانی سەعات ٥ی ئێوارە» → tomorrow; otherwise «بەیانی» is the morning. Upgrade if speakers disagree.
        if (looseMorning) {
            if (period != null && dayOffset == null) dayOffset = 1 else if (period == null) period = Period.MORNING
        }
        var weekdayNumber: Int? = null
        w.indices.firstOrNull { free(it)?.let(::weekday) != null }?.let { i ->
            weekdayNumber = weekday(w[i])
            used += i
            if (free(i - 1) in listOf("هەموو", "هەر", "her")) { used += i - 1; frequency = Frequency.WEEKLY }
            if (free(i + 1) in listOf("داهاتوو", "داهاتی", "تر", "be", "دی")) used += i + 1
        }

        // «سەعات ٥», «کاتژمێر ٩:٣٠», «سەعات پێنج و نیو», «٥ی ئێوارە»
        var hour: Int? = null
        var minute = 0
        for (i in w.indices) {
            if (free(i) == null) continue
            val marker = w[i] in clockMarkers
            val before = marker && i + 2 < w.size && listOf(w[i + 1], w[i + 2]) in quarterTo // "saet çaryek kêm pênc"
            val j = if (marker) (if (before) i + 3 else i + 1) else i
            val token = free(j) ?: continue
            var (h, m) = clock(token) ?: continue
            if (before) { h = if (h == 1) 12 else h - 1; m = 45 }
            if (!marker) {
                val next = w.getOrElse(j + 1) { "" }
                if (':' !in token && periods[next] == null && dailyPeriods[next] == null) continue
            }
            hour = h
            minute = m ?: 0
            used += i..j
            if (marker && free(i - 1) in listOf("لە", "di")) used += i - 1
            var k = j + 1
            val and = free(k)
            if (m == null && and != null && and in listOf("و", "u") && free(k + 1) != null) {
                val next = free(k + 1)!!
                if (next in listOf("نیو", "niv", "نیڤ")) { minute = 30; used += k..k + 1; k += 2 }
                else if (next in listOf("چارەک", "چارەکێک", "caryek")) { minute = 15; used += k..k + 1; k += 2 }
                else {
                    var n = number(next)
                    if (n != null && n < 60) {
                        var end = k + 1
                        val units = free(k + 3)?.let(::number)
                        if (n % 10 == 0 && free(k + 2) in listOf("و", "u") && units != null && units < 10) { n += units; end = k + 3 }
                        if (free(end + 1)?.let(::unitSeconds) == 60L) end += 1
                        minute = n
                        used += k..end
                        k = end + 1
                    }
                }
            } else if (m == null && free(k) != null && free(k + 1) != null) {
                val a = free(k)!!
                val b = free(k + 1)!!
                val n = number(b)
                if (listOf(a, b) in quarterTo) {
                    hour = if (h == 1) 12 else h - 1; minute = 45
                    used += k..k + 1
                    k += 2
                } else if (a in listOf("کەم", "kem") && n != null && n in 1 until 60) { // «پێنج کەم دە خولەک»
                    hour = if (h == 1) 12 else h - 1; minute = 60 - n
                    var end = k + 1
                    if (free(end + 1)?.let(::unitSeconds) == 60L) end += 1
                    used += k..end
                    k = end + 1
                }
            }
            if (free(k) in listOf("دا", "de")) used += k
            break
        }

        // «دوای ١٠ خولەک», «دوو سەعاتی تر», «نیو سەعاتی تر», "piştî 10 deqeyan"
        var interval: Double? = null
        if (hour == null) for (i in w.indices) {
            if (free(i) == null) continue
            val unit = unitSeconds(w[i]) ?: continue
            var start = i
            var end = i
            val beforeWord = free(i - 1)
            var amount: Double = when {
                beforeWord != null && number(beforeWord) != null -> { start -= 1; number(beforeWord)!!.toDouble() }
                beforeWord != null && beforeWord in listOf("نیو", "niv") -> { start -= 1; 0.5 }
                w[i].endsWith("ێک") || unit == 900L -> 1.0
                else -> continue
            }
            val preposition = free(start - 1)?.let { it in relativePrepositions } == true
            if (free(end + 1) in listOf("و", "u") && free(end + 2) in listOf("نیو", "نیوی", "نیوێکی", "niv", "nive")) { // «سەعاتێک و نیو»
                amount += 0.5
                end += 2
            }
            val later = free(end + 1)?.let { it in listOf("تر", "دیکە", "تریش") } == true
            if (!preposition && !later && unit != 60L) continue
            if (preposition) { start -= 1; if (free(start - 1) == "لە") start -= 1 }
            if (later) end += 1
            if (free(end + 1) in listOf("دا", "de")) end += 1
            interval = amount * unit
            used += start..end
            break
        }

        // «بۆ ماوەی حەوت ڕۆژ», «بۆ ماوەی هەفتەیەک», «heta 5 rojan»; «هەموو دوو ڕۆژ جارێک» can't be a calendar repeat
        var days: Int? = null
        var everyFew = false
        for (i in w.indices) {
            if (free(i) == null) continue
            val unit = dayUnit(w[i]) ?: continue
            var start = i
            var count = 1
            val before = free(i - 1)?.let(::number)
            if (before != null) { count = before; start -= 1 }
            else if (listOf("یەک", "ێک", "eke", "ek").none { w[i].endsWith(it) }) continue
            if (free(start - 1) in listOf("هەموو", "هەر", "her")) {
                everyFew = true
                var end = i
                if (free(i + 1) in listOf("جارێک", "جار", "careke", "care", "car")) end += 1
                used += (start - 1)..end
                break
            }
            if (free(start - 1) !in listOf("ماوەی", "تا", "هەتا", "حەتا", "heta", "ta", "bo", "بۆ")) continue
            start -= 1
            if (free(start - 1) in listOf("بۆ", "ji", "بە")) start -= 1
            days = count * unit
            used += start..i
            break
        }
        if (days != null && frequency == Frequency.ONCE) frequency = Frequency.DAILY

        val titleWords = w.indices.filter { it !in used }.map { raw[it] }.toMutableList()
        fun dropped(word: String?) = word != null && (word in connectors || word in polite)
        while (dropped(titleWords.firstOrNull())) titleWords.removeAt(0)
        while (dropped(titleWords.lastOrNull())) titleWords.removeAt(titleWords.size - 1)
        val title = if (titleWords.isEmpty()) "بیرخستنەوە" else titleWords.joinToString(" ")

        // «ئێوارە بیرم بخەرەوە…»: a usual hour for that part of the day
        if (hour == null && interval == null && period != null) {
            hour = when (period) { Period.MORNING -> 8; Period.NOON -> 12; Period.EVENING -> 18; Period.NIGHT -> 21; null -> null }
        }

        val date: Instant? = when {
            interval != null -> now.toInstant().plusMillis((interval * 1000).toLong())
            hour != null -> {
                val h = hour
                val hours = when {
                    period == Period.MORNING -> listOf(if (h == 12) 0 else h)
                    period == Period.NOON || period == Period.EVENING -> listOf(if (h < 12) h + 12 else h)
                    period == Period.NIGHT -> listOf(if (h == 12) 0 else if (h in 6..11) h + 12 else h)
                    h == 0 || h >= 12 -> listOf(h) // twelve alone is noon
                    // shortcut: no part of the day on a named day means daytime (7–12 morning, 1–6 afternoon)
                    dayOffset != null || weekdayNumber != null -> listOf(if (h in 7..12) h else h + 12)
                    else -> listOf(h % 12, h % 12 + 12) // soonest of the two
                }
                hours.mapNotNull { hh ->
                    var offset = dayOffset
                    if (offset != null) {
                        if (offset == 1 && now.hour < 4) offset = 0 // «سبەی» before sleeping
                        if (period == Period.NIGHT && hh < 5) offset += 1 // «ئەمشەو سەعات ١٢» is after midnight
                        val day = now.toLocalDate().plusDays(offset.toLong())
                        ZonedDateTime.of(day, java.time.LocalTime.of(hh % 24, minute), now.zone).takeIf { it.isAfter(now) }
                    } else Clock.next(now, hh % 24, minute, weekdayNumber)
                }.minOrNull()?.toInstant()
            }
            else -> null
        }?.takeUnless { everyFew } // shortcut: "every two days" opens the editor; add interval repeats if people ask
        val end = days?.let { d -> date?.atZone(now.zone)?.plusDays(d.toLong())?.toInstant() }
        return ReminderRequest(title, date, frequency, end)
    }
}
