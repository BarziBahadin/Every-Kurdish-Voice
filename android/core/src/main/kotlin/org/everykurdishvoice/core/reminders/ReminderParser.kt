package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.answers.KurdishDate
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.commands.KurdishNumbers
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.math.min

/**
 * What a spoken reminder sentence asks for. [date] is null when no usable time was heard; repeats stop before [end].
 * [others]: «٨ی بەیانی و ٨ی ئێوارە», the times after the first. [known]: when [date] is null, the day or time understood, for the editor.
 */
data class ReminderRequest(
    val title: String,
    val date: Instant?,
    val frequency: Frequency,
    val end: Instant? = null,
    val others: List<Instant> = emptyList(),
    val known: Instant? = null,
)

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
    /** "Tonight" and "this evening" name both the day and the part of it. */
    private val todayPeriods = mapOf("ئەمشەو" to Period.NIGHT, "isev" to Period.NIGHT, "iseve" to Period.NIGHT, "ئێمشەڤ" to Period.NIGHT, "ئەمئێوارە" to Period.EVENING)
    /** «نانی بەیانی» is breakfast and «نوێژی ئێوارە» a prayer: part of the title, not a time. */
    private val mealsAndPrayers = setOf("نانی", "نوێژی", "ژەمی", "خواردنی", "نڤێژا", "nimeja", "xwarina", "taste")
    private val periodPhrases = listOf(
        listOf("دوای", "نیوەڕۆ") to Period.EVENING, listOf("پاش", "نیوەڕۆ") to Period.EVENING, listOf("pisti", "nivro") to Period.EVENING,
        listOf("دوای", "نیوەڕۆی") to Period.EVENING, listOf("پاش", "نیوەڕۆی") to Period.EVENING, listOf("nive", "seve") to Period.NIGHT, listOf("niva", "seve") to Period.NIGHT,
        listOf("پێش", "نیوەڕۆ") to Period.MORNING, listOf("beri", "nivro") to Period.MORNING, listOf("سەر", "لە", "بەیانی") to Period.MORNING,
        listOf("sibe", "zu") to Period.MORNING, listOf("بەیانی", "زوو") to Period.MORNING,
    )
    /** Parts of the day with no usual hour: right after an hour they are clear, alone they are not. */
    private val vaguePeriods = mapOf(
        "سەرلەبەیانی" to Period.MORNING, "پێشنیوەڕۆ" to Period.MORNING, "دوانیوەڕۆ" to Period.EVENING, "پاشنیوەڕۆ" to Period.EVENING,
        "عەسر" to Period.EVENING, "عەسرێ" to Period.EVENING, "نیوەشەو" to Period.NIGHT, "nivesev" to Period.NIGHT,
    )
    private val periods = mapOf(
        "بەیانی" to Period.MORNING, "بەیانیی" to Period.MORNING, "سپێدێ" to Period.MORNING, "sibehe" to Period.MORNING, "sibeh" to Period.MORNING,
        "نیوەڕۆ" to Period.NOON, "نیوەڕۆی" to Period.NOON, "نیڤرۆ" to Period.NOON, "نیڤڕۆ" to Period.NOON, "nivro" to Period.NOON,
        "ئێوارە" to Period.EVENING, "ئێوارێ" to Period.EVENING, "ئێوارەی" to Period.EVENING, "ئێڤارێ" to Period.EVENING, "evare" to Period.EVENING, "evar" to Period.EVENING,
        "شەو" to Period.NIGHT, "شەوی" to Period.NIGHT, "شەڤ" to Period.NIGHT, "شەڤێ" to Period.NIGHT, "sev" to Period.NIGHT, "seve" to Period.NIGHT,
    )
    private val dayNames = mapOf(
        "ئەمڕۆ" to 0, "iro" to 0, "ئیرۆ" to 0,
        "سبەی" to 1, "سبەینێ" to 1, "سبەینی" to 1, "sibe" to 1, "سوبەهی" to 1, "سبێ" to 1,
        "دووسبەی" to 2, "dusibe" to 2,
    )
    private val weekdays = listOf( // Apple weekday: 1 = Sunday
        "یەکشەممە" to 1, "دووشەممە" to 2, "سێشەممە" to 3, "چوارشەممە" to 4, "پێنجشەممە" to 5, "هەینی" to 6, "جومعە" to 6, "شەممە" to 7,
        "yeksem" to 1, "dusem" to 2, "sesem" to 3, "carsem" to 4, "pencsem" to 5, "ini" to 6, "semi" to 7,
        "یەکشەمب" to 1, "دووشەمب" to 2, "سێشەمب" to 3, "چارشەمب" to 4, "پێنجشەمب" to 5, "ئەینی" to 6, "شەمبی" to 7,
    )
    internal val clockMarkers = setOf(
        "سەعات", "سەعاتی", "کاتژمێر", "کاتژمێری", "سەعەت", "ساعەت", "ساعەتا", "سەعەتا",
        "saet", "saeta", "seet", "seeta", "demjimer", "demjimera",
    )
    internal val relativePrepositions = setOf("دوای", "پاش", "پشتی", "لەدوای", "لەپاش", "pisti", "pas", "di")
    private val connectors = setOf("کە", "بۆ", "لە", "و", "تا", "با", "ku", "ji", "bo", "u", "de", "دا", "bila")
    private val quarterTo = listOf(
        listOf("کەم", "چارەک"), listOf("کەم", "چارەکێک"), listOf("چارەک", "کەم"), listOf("چارەکێک", "کەم"), listOf("kem", "caryek"), listOf("caryek", "kem"),
    )
    private val numberWords = mapOf(
        "سفر" to 0, "یەک" to 1, "دوو" to 2, "دو" to 2, "سێ" to 3, "چوار" to 4, "چار" to 4, "پێنج" to 5, "شەش" to 6, "حەوت" to 7, "حەفت" to 7,
        "هەشت" to 8, "نۆ" to 9, "نەه" to 9, "دە" to 10, "دەه" to 10, "یازدە" to 11, "دوازدە" to 12, "سیازدە" to 13, "چواردە" to 14,
        "پازدە" to 15, "شازدە" to 16, "حەڤدە" to 17, "هەژدە" to 18, "نۆزدە" to 19, "یانزە" to 11, "دوانزە" to 12, "سیانزە" to 13,
        "بیست" to 20, "سی" to 30, "چل" to 40, "پەنجا" to 50, "شەست" to 60,
        "یانزدە" to 11, "دوانزدە" to 12, "سێزدە" to 13, "پانزە" to 15, "پانزدە" to 15, "شانزە" to 16, "شانزدە" to 16,
        "yek" to 1, "du" to 2, "se" to 3, "car" to 4, "penc" to 5, "ses" to 6, "heft" to 7, "hest" to 8, "neh" to 9, "deh" to 10,
        "yazdeh" to 11, "diwanzdeh" to 12, "dwanzdeh" to 12, "sezdeh" to 13, "cardeh" to 14, "panzdeh" to 15, "sanzdeh" to 16,
        "didu" to 2, "diduyan" to 2, "sise" to 3, "sisiyan" to 3, "hivdeh" to 17, "hejdeh" to 18, "nozdeh" to 19, "bist" to 20, "si" to 30, "cil" to 40, "penci" to 50, "sest" to 60,
        "yanzdeh" to 11, "donzdeh" to 12, "panze" to 15,
    )

    /** Normalised words: Arabic letter forms mapped to Kurdish; [keys] fold Latin to plain letters (ê → e, ş → s). */
    data class Words(val raw: List<String>, val keys: List<String>)

    private val decimalTime = Regex("""(\p{Nd})[.،](\p{Nd})""") // Kurdish digits too, as in Swift
    private val weekdayParts = listOf("یەک", "دوو", "سێ", "چوار", "پێنج")

    fun words(text: String): Words {
        val normalised = KurdishText.letters(text.lowercase()).replace("٫", ":").replace(decimalTime, "$1:$2") // «١٠.٣٠» → «١٠:٣٠»
        val raw = Text.words(normalised) { it == ':' }.toMutableList()
        // «یەک شەممە» → «یەکشەممە», «دوو سبەی» → «دووسبەی»
        var i = 0
        while (i + 1 < raw.size) {
            val word = raw[i]
            val name = weekdayParts.withIndex().firstOrNull { (n, name) -> name == word || (word.length == 1 && word[0].isDigit() && word[0].digitToInt() == n + 1) }?.value
            if (raw[i + 1].startsWith("شەممە") && name != null) raw[i] = name + raw.removeAt(i + 1)
            else if (word == "دوو" && raw[i + 1].startsWith("سبەی")) { raw[i] = "دووسبەی"; raw.removeAt(i + 1) }
            i++
        }
        return Words(raw, raw.map { if (Text.isLatinWord(it)) Text.foldLatin(it) else it })
    }

    fun number(word: String): Int? {
        var w = word
        repeat(2) {
            if (w.isNotEmpty() && w.length <= 2 && w.all { it.isDigit() }) return w.fold(0) { acc, c -> acc * 10 + c.digitToInt() }
            numberWords[w]?.let { return it }
            // ezafe or case ending: «٥ی», «پێنجی», "pence", "saet 8an"; "cilan" is clothes
            if (w.length > 2 && w.endsWith("an") && w != "caran" && w != "cilan") { w = w.dropLast(2); return@repeat }
            if (w.length <= 1 || w.last() !in "یێەea") return null
            w = w.dropLast(1)
        }
        return null
    }

    private val weekdayEndings = setOf("یەک", "ێک", "ی", "ان", "یە", "ە", "دا", "e", "an", "ye", "a", "ya", "yan")
    private fun weekday(word: String): Int? = weekdays.firstOrNull { (name, _) ->
        word == name || (word.startsWith(name) && word.removePrefix(name) in weekdayEndings)
    }?.second

    internal fun unitSeconds(word: String): Double? = when {
        listOf("خولەک", "دەقیقە", "دەقە", "deq").any { word.startsWith(it) } -> 60.0
        listOf("سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer").any { word.startsWith(it) } -> 3600.0
        listOf("چارەک", "caryek").any { word.startsWith(it) } -> 900.0
        else -> null
    }

    private val dayEndings = setOf(
        "", "ی", "ێ", "ە", "ەکە", "ێک", "ێکی", "یەک", "یەکی", "یێک", "دا", "ێکدا", "ان", "انی", "یان", "ەی",
        "e", "a", "ek", "eke", "eki", "en", "an", "yek", "yeke", "yeki", "ya", "ye", "yan", "yen",
    )
    /** Whole words only: «مانگا» is a cow and «ڕۆژوو» is fasting. */
    internal fun dayUnit(word: String): Int? =
        listOf("ڕۆژ" to 1, "roj" to 1, "هەفتە" to 7, "hefte" to 7, "مانگ" to 30, "meh" to 30, "heyv" to 30).firstOrNull { (name, _) ->
            word.startsWith(name) && word.removePrefix(name) in dayEndings
        }?.second

    private fun clock(word: String): Pair<Int, Int?>? {
        val parts = word.split(':').filter { it.isNotEmpty() }
        if (parts.size !in 1..2) return null
        val hour = number(parts[0])?.takeIf { it in 0..23 } ?: return null
        if (parts.size == 1) return hour to null
        val minute = number(parts[1])?.takeIf { it in 0..59 } ?: return null
        return hour to minute
    }

    /** null means the sentence isn't a reminder request. */
    fun parse(text: String, now: ZonedDateTime = ZonedDateTime.now()): ReminderRequest? = Reading(text, now).request()

    /** The reminder with the time said now («سەعات ٦», «سبەی», «ڕۆژانە»). What isn't said stays: the day, the repeat. null when it isn't clear. */
    fun changed(item: Reminder, text: String, now: ZonedDateTime = ZonedDateTime.now()): Reminder? {
        val said = Reading("بیرخەرەوە $text", now)
        val request = said.request() ?: return null
        if (said.unsure || said.title.isNotEmpty() || said.clocks.size > 1) return null
        val old = Instant.ofEpochMilli(item.at).atZone(now.zone)
        if (said.interval != null) {
            if (item.frequency != Frequency.ONCE) return null
            return item.copy(at = (request.date ?: return null).toEpochMilli())
        }
        val day = said.namedDay
        if (day == null && said.clocks.isEmpty() && said.frequency == Frequency.ONCE) return null
        val frequency = if (said.frequency != Frequency.ONCE) said.frequency else item.frequency
        if (day != null && frequency == Frequency.DAILY) return null
        var hour = old.hour
        var minute = old.minute
        said.clocks.firstOrNull()?.let { clock ->
            minute = clock.minute
            val period = clock.period
            if (period != null) {
                val exact = hour24(clock.hour, period) ?: return null
                if (period == Period.NIGHT && exact < 5 && frequency != Frequency.DAILY) return null // which day's night?
                hour = exact
            } else if (clock.hour == 0 || clock.hour >= 12) {
                hour = clock.hour
            } else { // the half of the day nearest to the old time: 8 in the morning → «سەعات ٩» is the morning
                fun apart(h: Int): Int {
                    val minutes = abs(h * 60 + minute - old.hour * 60 - old.minute)
                    return min(minutes, 24 * 60 - minutes)
                }
                hour = if (apart(clock.hour) < apart(clock.hour + 12)) clock.hour else clock.hour + 12
            }
        }
        val date = ZonedDateTime.of(day ?: old.toLocalDate(), LocalTime.of(hour, minute), now.zone)
        if (frequency == Frequency.ONCE && !date.isAfter(now)) return null
        val at = date.toInstant().toEpochMilli()
        val end = said.days?.let { date.plusDays(it.toLong()).toInstant().toEpochMilli() } ?: item.end?.let { it + at - item.at }
        return item.copy(at = at, frequency = frequency, end = end)
    }

    private val apostrophe = Regex("""(\p{Nd})['’](\p{L})""")
    private val writtenDecimal = Regex("""(\p{Nd})[.،٫](\p{Nd})""")
    private val slashDate = Regex("""(?<![\p{L}\p{M}\p{Nd}_])(\p{Nd}{1,2})/(\p{Nd}{1,2})(?![\p{L}\p{M}\p{Nd}_])""")

    /** «٨.٣٠» is 8:30, «٢٥/١٢» is a date, «8'an» is one word. Before punctuation is dropped. */
    fun written(text: String): String =
        text.replace(apostrophe, "$1$2").replace(writtenDecimal, "$1:$2").replace(slashDate, "$1 مانگی $2")

    // Reading a sentence

    private val and = setOf("و", "u")
    private val every = setOf("هەموو", "هەر", "her", "hemu")
    private val at = setOf("لە", "ل", "di", "li")
    private val within = setOf("دا", "de")
    private val half = setOf("نیو", "نیوی", "نیوێک", "نیوێکی", "نیڤ", "نیڤێ", "niv", "nive")
    private val quarter = setOf("چارەک", "چارەکی", "چارەکێک", "چارەکێکی", "caryek", "caryeke")
    private val later = setOf("تر", "دیکە", "تریش", "دی", "din", "sunda", "pase")
    private val next = setOf("داهاتوو", "داهاتی", "ئایندە", "be")
    private val after = setOf("دوای", "پاش", "پشتی", "لەدوای", "لەپاش", "pisti", "pas")
    private val before = setOf("پێش", "پێشی", "لەپێش", "بەر", "beri")
    private val until = setOf("تا", "هەتا", "حەتا", "heta", "ta")
    private val or = setOf("یان", "یا", "an", "نا", "نەخێر", "نەک", "na", "بۆ", "bo")
    private val dayWords = setOf("ڕۆژی", "ڕۆژێکی", "ڕۆژانی", "بەرواری", "ڕێکەوتی", "roja", "rojen")
    private val countWords = setOf("جار", "جاران", "car", "caran", "cara")
    /** Month names that are also names of people or ordinary words («حەبی ئازار»): alone they are not a day. */
    private val ordinaryMonths = setOf("ئازار", "گەلاوێژ", "گوڵان", "gulan", "nisan", "adar", "heziran", "berfanbar")
    private val vagueMonths = listOf("کانوون", "تشرین", "گوڵان", "ciri", "چریا", "kanun").map(::loosely)
    private val feasts = listOf("نەورۆز", "newroz", "جەژن", "cejn")
    private val otherMonths = listOf(
        "مایس" to 5, "ئادار" to 3, "مارت" to 3, "kanun" to 12,
        "جانیوەری" to 1, "یەنایەر" to 1, "فێبریوەری" to 2, "مارس" to 3, "ئەپریل" to 4, "جوون" to 6, "جولای" to 7, "ئۆگەست" to 8, "ئۆگست" to 8,
        "سێپتەمبەر" to 9, "ئۆکتۆبەر" to 10, "نۆڤەمبەر" to 11, "دیسەمبەر" to 12,
    )

    /** ڵ/ل, ڕ/ر, ێ/ی and doubled letters are written either way. */
    private fun loosely(word: String): String =
        listOf("ڵ" to "ل", "ڕ" to "ر", "ێ" to "ی", "ۆ" to "و", "وو" to "و", "مم" to "م").fold(word) { acc, (a, b) -> acc.replace(a, b) }

    private class MonthName(val words: List<String>, val number: Int, val kurdish: Boolean)

    private val monthNames: List<MonthName> by lazy {
        fun key(name: String) = words(name).keys.map(::loosely)
        listOf(KurdishTime.soraniMonths, KurdishTime.kurmanjiMonths).flatMap { names -> names.mapIndexed { i, name -> MonthName(key(name), i + 1, false) } } +
            otherMonths.map { (name, n) -> MonthName(key(name), n, false) } +
            QuickAnswer.KURDISH_MONTHS.mapIndexed { i, name -> MonthName(key(name), i + 1, true) }
    }

    /** The name, alone or with an ending: «شوباتی», «ئازاردا», "Adarê". */
    private fun isName(word: String, name: String) = word.startsWith(name) && word.removePrefix(name) in listOf("", "ی", "دا", "یدا", "e", "a", "ye", "ya")

    private fun isOne(word: String) = listOf("ێک", "ێکی", "یەک", "یەکی", "ek", "eke", "eki").any { word.endsWith(it) }

    private val usual = mapOf(Period.MORNING to 8, Period.NOON to 12, Period.EVENING to 18, Period.NIGHT to 21)

    /** The hour of 24; null when the words disagree («١٧ی بەیانی») or could mean two hours («١٢ی بەیانی»). */
    private fun hour24(hour: Int, period: Period): Int? = when (period) {
        Period.MORNING -> hour.takeIf { it in 0 until 12 }
        Period.NOON -> if (hour in 1..5) hour + 12 else hour.takeIf { it in 11..16 }
        Period.EVENING -> if (hour in 1 until 12) hour + 12 else hour.takeIf { it > 12 }
        Period.NIGHT -> if (hour == 12) 0 else if (hour in 6 until 12) hour + 12 else hour.takeIf { it < 5 || it >= 18 }
    }

    /** Apple's weekday number: 1 = Sunday. */
    private fun weekdayOf(date: LocalDate) = date.dayOfWeek.value % 7 + 1

    /**
     * One look at the words of a sentence. Each step takes the words it understands; the rest is the title.
     * Words that could be a time and weren't understood make it [unsure]: then there is no date, and the app asks.
     */
    private class Reading(text: String, val now: ZonedDateTime) {
        data class Time(val hour: Int, val minute: Int, val period: Period?, val start: Int, val end: Int, val before: Boolean = false)
        data class Part(val period: Period, val start: Int, val end: Int, val daily: Boolean = false, val today: Boolean = false, val vague: Boolean = false, val morning: Boolean = false)
        class MonthAt(val number: Int, val kurdish: Boolean, val end: Int)

        private val raw: MutableList<String>
        private val w: MutableList<String>
        /** Numbers with an ending, «٢٥ی», «بیستی», "25ê": usually the day of a month. */
        private val ordinal = mutableSetOf<Int>()
        private val used = mutableSetOf<Int>()
        var unsure = false; private set
        var frequency = Frequency.ONCE; private set
        var clocks = mutableListOf<Time>(); private set
        var interval: Double? = null; private set
        /** "For N days." */
        var days: Int? = null; private set
        var title = ""; private set
        private val parts = mutableListOf<Part>()
        private var timesADay: Int? = null
        /** The day said. [fixed]: a date, not "today" or "tomorrow". */
        private var day: LocalDate? = null
        private var fixed = false
        private var weekdayNumber: Int? = null
        private var guess: ZonedDateTime? = null
        private var titleWeekday: Int? = null

        init {
            val (r, k) = words(written(text))
            raw = r.toMutableList()
            w = k.toMutableList()
            joinNumbers()
        }

        /** «بیست و پێنج» becomes one word, 25. The title keeps the words as said. */
        private fun joinNumbers() {
            var i = 0
            while (i < w.size) {
                if (KurdishNumbers.value(w[i]) == null) { i++; continue }
                var last = raw[i]
                // "saet heştê û deh": eight, not eighty
                val next = if (i + 1 < w.size && w[i + 1] in and) i + 2 else i + 1
                if (next < w.size && KurdishNumbers.value(w[next]) != null &&
                    (i == 0 || w[i - 1] !in clockMarkers || w[i] !in listOf("hefte", "heste", "هەشتێ"))
                ) {
                    for (end in min(i + 7, w.size) downTo i + 2) {
                        val joined = KurdishNumbers.tokens(raw.subList(i, end).joinToString(" "))
                        val n = joined.singleOrNull()?.toIntOrNull() ?: continue
                        last = raw[end - 1]
                        val said = raw.subList(i, end).joinToString(" ")
                        repeat(end - i - 1) { raw.removeAt(i + 1); w.removeAt(i + 1) }
                        raw[i] = said
                        w[i] = "$n"
                        break
                    }
                }
                val ending = if (last.first().isDigit()) !last.last().isDigit()
                else last.last() in "یێê" && numberWords[Text.foldLatin(last)] == null
                if (ending) ordinal += i
                i++
            }
        }

        // Words

        private fun free(i: Int): String? = if (i in w.indices && i !in used) w[i] else null
        private fun has(i: Int, words: Set<String>) = free(i)?.let { it in words } == true
        private fun num(i: Int): Int? {
            val word = free(i) ?: return null
            return if (word.isNotEmpty() && word.length <= 6 && word.all { it.isDigit() }) word.fold(0) { acc, c -> acc * 10 + c.digitToInt() } else number(word)
        }
        private fun unit(i: Int): Double? = free(i)?.let(::unitSeconds)
        private fun take(range: IntRange) { used += range }
        private fun take(phrases: List<List<String>>): Boolean {
            for (phrase in phrases) {
                if (phrase.size > w.size) continue
                for (i in 0..(w.size - phrase.size)) {
                    if (phrase.indices.all { free(i + it) == phrase[it] }) { take(i until i + phrase.size); return true }
                }
            }
            return false
        }
        /** "2 or 3 hours", "20 and 5 minutes", "2 3 hours": the number before [i] belongs to it, but not clearly. Not in «سەعات ٨ بۆ سێ ڕۆژ». */
        private fun numberBefore(i: Int) =
            num(i - 1) != null || (has(i - 1, and + or + until) && num(i - 2) != null && !has(i - 3, clockMarkers))
        private fun date(hour: Int, minute: Int, day: LocalDate): ZonedDateTime = ZonedDateTime.of(day, LocalTime.of(hour, minute), now.zone)
        private fun dayAfter(days: Int): LocalDate = now.toLocalDate().plusDays(days.toLong())
        /** «سبەی» said before sleeping, after midnight, is the day that has begun. */
        private val tomorrow get() = dayAfter(if (now.hour < 4) 0 else 1)

        private fun set(new: LocalDate?, fixed: Boolean = false) {
            if (new == null) { unsure = true; return }
            if (day != null && day != new) unsure = true
            day = new
            this.fixed = this.fixed || fixed
        }

        /** The day named, also as a weekday. */
        val namedDay: LocalDate?
            get() = day ?: weekdayNumber?.let { n -> generateSequence(now.toLocalDate()) { it.plusDays(1) }.first { weekdayOf(it) == n } }

        // The steps

        fun request(): ReminderRequest? {
            if (!take(triggers)) return null
            while (take(triggers)) Unit
            while (take(politePhrases)) Unit
            used += w.indices.filter { w[it] in wakeWords }
            readWeekdays() // before «هەموو ڕۆژێک»: «هەموو ڕۆژێکی هەینی»
            if (take(daily)) frequency = Frequency.DAILY else if (take(weekly)) frequency = Frequency.WEEKLY
            readTimesADay()
            readDates()
            readDayLengths()
            val lengths = readTimeLengths()
            readClocks()
            readParts()
            readDays()
            checkLengths(lengths)
            checkLeftovers()

            val words = w.indices.filter { it !in used }.map { raw[it] }.toMutableList()
            fun dropped(word: String?) = word != null && (word in connectors || word in polite)
            while (dropped(words.firstOrNull())) words.removeAt(0)
            while (dropped(words.lastOrNull())) words.removeAt(words.size - 1)
            title = words.joinToString(" ")

            matchParts()
            if (days != null && frequency == Frequency.ONCE) frequency = Frequency.DAILY
            var dates = resolve()
            timesADay?.let { if (it != dates.size || frequency != Frequency.DAILY) unsure = true }
            val needsDay = frequency == Frequency.WEEKLY && namedDay == null // «هەموو هەفتەیەک»: which day?
            var known = dates.firstOrNull() ?: guess ?: namedDay?.let { date(9, 0, it) }
            if (unsure || needsDay) dates = emptyList()
            if (dates.isNotEmpty() || known?.isAfter(now) == false) known = null
            val end = days?.let { d -> dates.firstOrNull()?.plusDays(d.toLong()) }
            return ReminderRequest(title.ifEmpty { "بیرخستنەوە" }, dates.firstOrNull()?.toInstant(), frequency, end?.toInstant(),
                dates.drop(1).map { it.toInstant() }, known?.toInstant())
        }

        private fun readWeekdays() {
            val found = mutableSetOf<Int>()
            val inTitle = mutableSetOf<Int>()
            for (i in w.indices) {
                val word = free(i) ?: continue
                val number = weekday(word)
                    ?: (if (raw[i] in listOf("în", "înê") || (word in listOf("in", "ine") && has(i - 1, every + dayWords))) 6 else null)
                    ?: continue
                if (i > 0 && w[i - 1] in mealsAndPrayers) { inTitle += number; continue } // «نوێژی هەینی»
                found += number
                var start = i
                var end = i + 1
                if (word.endsWith("ان") || word.endsWith("eman")) frequency = Frequency.WEEKLY
                if (has(start - 1, dayWords)) {
                    start -= 1
                    if (w[start] in listOf("ڕۆژانی", "rojen")) frequency = Frequency.WEEKLY
                }
                if (has(start - 1, every)) { start -= 1; frequency = Frequency.WEEKLY }
                else if (has(start - 1, setOf("ئەم"))) start -= 1
                if (has(start - 1, at)) start -= 1
                if (has(end, next + setOf("تر", "دی"))) end += 1
                if (has(end, within)) end += 1
                if (has(start - 1, after + before + until + setOf("جگە", "بێجگە", "bili"))) unsure = true
                take(start until end)
                if (has(start - 1, and)) used += start - 1
            }
            if (found.size > 1) unsure = true
            if (found.isEmpty() && inTitle.size == 1) titleWeekday = inTitle.first()
            weekdayNumber = found.firstOrNull()
        }

        /** «ڕۆژی دوو جار», «سێ جار لە ڕۆژێکدا»: must agree with the number of times said. */
        private fun readTimesADay() {
            for (i in w.indices) {
                val n = num(i) ?: continue
                if (!has(i + 1, countWords)) continue
                timesADay = n
                take(i until i + 2)
                if (has(i - 1, setOf("ڕۆژی", "ڕۆژێ", "roje"))) { used += i - 1; frequency = Frequency.DAILY }
                else if (has(i + 2, at) && free(i + 3)?.let(::dayUnit) == 1) {
                    take(i + 2 until i + 4)
                    if (has(i + 4, within)) used += i + 4
                    frequency = Frequency.DAILY
                }
            }
        }

        // Days

        /** A month's name at [i], in one or two words. */
        private fun month(i: Int): MonthAt? {
            val first = free(i)?.let(::loosely) ?: return null
            val found = monthNames.firstOrNull { month ->
                isName(first, month.words[0]) && (month.words.size == 1 || free(i + 1)?.let { isName(loosely(it), month.words[1]) } == true)
            } ?: return null
            val end = i + found.words.size
            // "Çileya Pêşîn" is December, "Çileya Paşîn" January: not the plain name
            val more = free(end)
            if (more != null && listOf("pes", "pas", "yekem", "duyem", "ewil").any { more.startsWith(it) }) return null
            return MonthAt(found.number, found.kurdish, end)
        }

        /** «٢٥ی کانوونی یەکەم», «بیست و پێنجی دوازدە», «٢٥ی مانگی ١٢», "25ê Berfanbarê", with or without a year. */
        private fun readDates() {
            for (i in w.indices) {
                val d = num(i) ?: continue
                if (d !in 1..31 || (i > 0 && w[i - 1] in clockMarkers)) continue
                var j = i + 1
                if (has(j, setOf("ی"))) j += 1
                val named = has(j, setOf("مانگی", "meha", "mehe"))
                if (named) j += 1
                var found = month(j)
                if (found == null && (named || i in ordinal)) {
                    val n = num(j)
                    if (n != null) {
                        // without «مانگی», only when nothing else could be counted: «٢٥ی ١٢ سەعات نۆ»
                        val alone = free(j + 1) == null || w[j + 1] in clockMarkers || (num(j + 1) ?: 0) >= 2000
                        if (named || alone) found = MonthAt(n, false, j + 1)
                    }
                }
                if (found == null) continue
                var end = found.end
                var year: Int? = null
                if (has(end, setOf("ساڵی", "sala"))) end += 1
                num(end)?.let { if (it >= 1000) { year = it; end += 1 } }
                if (has(end, within)) end += 1
                var start = i
                if (has(start - 1, dayWords)) start -= 1
                if (has(start - 1, at)) start -= 1
                if (numberBefore(start) || has(start - 1, after + before + until)) unsure = true
                take(start until end)
                if (day != null) unsure = true
                set(calendarDay(d, found.number, year, found.kurdish), fixed = true)
            }
        }

        /** This year's date, or next year's when it has passed. null when there is no such day. Kurdish months: Kurdish solar years. */
        private fun calendarDay(day: Int, month: Int, year: Int?, kurdish: Boolean): LocalDate? {
            fun on(y: Int): LocalDate? = if (month !in 1..12) null
            else if (kurdish) KurdishDate.date(day, month, y)
            else runCatching { LocalDate.of(y, month, day) }.getOrNull()
            val today = now.toLocalDate()
            val thisYear = if (kurdish) KurdishDate.of(today).year else today.year
            if (year != null) return on(year)?.takeIf { it >= today && it < today.plusDays(5 * 366) }
            val date = on(thisYear) ?: return null
            return if (date >= today) date else on(thisYear + 1)
        }

        /** «دوای سێ ڕۆژ», «سێ ڕۆژی تر», «بۆ ماوەی حەوت ڕۆژ», «هەموو دوو ڕۆژ جارێک». */
        private fun readDayLengths() {
            for (i in w.indices) {
                val unit = free(i)?.let(::dayUnit) ?: continue
                val count = num(i - 1)
                val one = count == null && isOne(w[i])
                if (count == null && !one) {
                    if (has(i - 1, every + half + setOf("ئەم", "ev", "ve", "کۆتایی", "سەرەتای", "ناوەڕاستی")) || has(i + 1, next + later) || has(i - 2, after)) unsure = true
                    continue
                }
                var start = if (one) i else i - 1
                var end = i + 1
                val isLater = has(end, later)
                if (start in ordinal || numberBefore(start) || has(start - 1, half) || has(start - 1, every) ||
                    (has(end, and) && (num(end + 1) != null || has(end + 1, half) || free(end + 1)?.let(::dayUnit) != null))
                ) {
                    unsure = true
                    if (has(start - 1, every)) { // shortcut: "every two days" opens the editor; add interval repeats if people ask
                        if (has(end, setOf("جارێک", "جار", "careke", "care", "car"))) end += 1
                        take(start - 1 until end)
                    }
                } else if (has(start - 1, until + setOf("ماوەی", "bo", "بۆ"))) {
                    if (isLater || days != null) unsure = true
                    start -= 1
                    if (has(start - 1, setOf("بۆ", "ji", "بە"))) start -= 1
                    days = (count ?: 1) * unit
                    take(start until end)
                } else if (has(start - 1, after) || (isLater && !one)) {
                    if (has(start - 1, after)) start -= 1
                    if (has(start - 1, at)) start -= 1
                    if (isLater) end += 1
                    if (has(end, within)) end += 1
                    take(start until end)
                    val from = now.toLocalDate()
                    set(if (unit == 30) from.plusMonths((count ?: 1).toLong()) else from.plusDays(((count ?: 1) * unit).toLong()), fixed = true)
                } else unsure = true
            }
        }

        private fun readDays() {
            for (i in w.indices) {
                val offset = free(i)?.let { dayNames[it] } ?: continue
                if (has(i - 1, after + before + until + setOf("هەموو", "her"))) unsure = true // "her sibe": every morning
                used += i
                set(if (offset == 1) tomorrow else dayAfter(offset))
            }
            if (day == null && weekdayNumber == null && frequency != Frequency.DAILY) weekdayNumber = titleWeekday
            val d = day
            val n = weekdayNumber
            if (d != null && n != null && weekdayOf(d) != n) unsure = true
            if (n != null && frequency == Frequency.DAILY) unsure = true
        }

        // Lengths of time

        private class Piece(val seconds: Double, val end: Int, val unit: Double)

        private fun piece(i: Int): Piece? {
            val n = num(i)
            if (n != null) unit(i + 1)?.let { return Piece(n * it, i + 2, it) }
            if (has(i, half)) unit(i + 1)?.let { return Piece(it / 2, i + 2, it) }
            val u = unit(i) ?: return null
            if (!(u == 900.0 || isOne(w[i]) || (u == 3600.0 && has(i + 1, and) && has(i + 2, half)))) return null
            return Piece(u, i + 1, u)
        }

        /** «سەعاتێک و بیست خولەک», «نیو سەعات», «سێ چارەک» from [start]: seconds and the end. */
        private fun length(start: Int): Pair<Double, Int>? {
            val first = piece(start) ?: return null
            var total = first.seconds
            var end = first.end
            var step = first.unit
            while (true) {
                val next = if (has(end, and)) end + 1 else end
                if (next > end && has(next, half) && unit(next + 1) == null) { total += step / 2; end = next + 1; break }
                val more = piece(next) ?: break
                if (!(more.unit < step && (next > end || num(next) != null))) break
                total += more.seconds
                end = more.end
                step = more.unit
            }
            return total to end
        }

        /** «دوای ١٠ خولەک», «دوو سەعاتی تر», "piştî 10 deqeyan". Returns the lengths without "after" or "more". */
        private fun readTimeLengths(): List<IntRange> {
            val rest = mutableListOf<IntRange>()
            var i = 0
            while (i < w.size) {
                val found = length(i)
                if (found == null) { i++; continue }
                val (seconds, stop) = found
                var start = i
                var end = stop
                i = stop
                val isAfter = has(start - 1, relativePrepositions)
                val isLater = has(end, later)
                if (!isAfter && !isLater) {
                    rest += start until end
                    if (!numberBefore(start) && !has(start - 1, and)) guess = now.plusNanos((seconds * 1e9).toLong())
                    continue
                }
                if (isAfter) start -= 1
                if (interval != null || seconds == 0.0 || numberBefore(start) || has(start - 1, every)) unsure = true
                if (has(start - 1, at)) start -= 1
                if (isLater) end += 1
                if (has(end, within)) end += 1
                // «دوای دوو سەعات لە نانخواردن»: after the meal, not from now
                if (has(end, at)) free(end + 1)?.let { what -> if (listOf("نان", "خواردن", "ژەم", "خەو", "xwarin").any { what.startsWith(it) }) unsure = true }
                if (has(end, and) && (num(end + 1) != null || has(end + 1, half))) unsure = true
                interval = seconds
                take(start until end)
            }
            return rest
        }

        /** A length with no "after": part of the title («سەعات ٥ بیست خولەک پیاسە بکەم») only when the time is clear without it. */
        private fun checkLengths(lengths: List<IntRange>) {
            val around = after + before
            for (range in lengths) {
                if (range.any { it in used }) continue
                if (clocks.isEmpty() || has(range.first - 1, every) || has(range.last + 1, around + setOf("کەم", "kem")) || has(range.first - 1, around + setOf("بە"))) unsure = true
            }
        }

        // Clock times

        /** The part of the day at [i]; meals and prayers («نانی بەیانی») are not a time. */
        private fun part(i: Int): Part? {
            val word = free(i) ?: return null
            if (i > 0 && w[i - 1] in mealsAndPrayers) return null
            for ((phrase, period) in periodPhrases) {
                if (phrase.indices.all { free(i + it) == phrase[it] }) return Part(period, i, i + phrase.size, vague = true)
            }
            if (word in every) {
                val found = part(i + 1)
                if (found != null && !found.today) return found.copy(start = i, daily = true)
            }
            dailyPeriods[word]?.let { return Part(it, i, i + 1, daily = true) }
            todayPeriods[word]?.let { return Part(it, i, i + 1, today = true) }
            vaguePeriods[word]?.let { return Part(it, i, i + 1, vague = true) }
            return periods[word]?.let { Part(it, i, i + 1, morning = word.startsWith("بەیانی")) }
        }

        private fun partBefore(i: Int): Part? = (maxOf(0, i - 4) until maxOf(0, i)).mapNotNull { part(it) }.firstOrNull { it.end == i }

        private fun accept(part: Part) {
            take(part.start until part.end)
            if (part.daily) frequency = Frequency.DAILY
            if (part.today) set(dayAfter(0))
        }

        /** «سەعات ٥», «کاتژمێر ٩:٣٠», «سەعات پێنج و نیو», «٥ی ئێوارە», "saet çaryek kêm pênc"; and several of them. */
        private fun readClocks() {
            var i = 0
            while (i < w.size) {
                val found = if (free(i) != null) clockAt(i) else null
                if (found == null) { i++; continue }
                val (clock, own, doubt) = found
                var new = clock
                if (doubt) unsure = true
                take(new.start until new.end)
                if (own != null) { accept(own); new = new.copy(end = own.end, period = own.period) }
                else {
                    val before = partBefore(if (has(i - 1, at)) i - 1 else i)
                    // «بەیانیان و ئێواران سەعات ٨» is both
                    if (before != null && !(clocks.isEmpty() && has(before.start - 1, and) && partBefore(before.start - 1) != null)) {
                        accept(before)
                        new = new.copy(start = before.start, period = before.period, before = true)
                    }
                }
                if (has(clock.start - 1, at)) used += clock.start - 1
                if (has(new.end, within)) { used += new.end; new = new.copy(end = new.end + 1) }
                checkAround(new, marked = w[i] in clockMarkers)
                clocks.lastOrNull()?.let { last -> // only «و» may stand between two times of one reminder
                    val between = (last.end until maxOf(last.end, new.start)).filter { free(it) != null }
                    if (between.size > 1 || !between.all { w[it] in and } || (between.isEmpty() && (last.period == null || new.period == null))) unsure = true
                    else used += between
                }
                clocks.add(new)
                // «٨ی بەیانی و ئێوارە»: the same hour twice
                while (own != null && has(new.end, and)) {
                    val more = part(new.end + 1) ?: break
                    if (num(more.end) != null || has(more.end, clockMarkers)) break
                    used += new.end
                    accept(more)
                    new = new.copy(end = more.end, period = more.period)
                    clocks.add(new)
                }
                i = maxOf(new.end, i + 1)
            }
        }

        private fun clockAt(i: Int): Triple<Time, Part?, Boolean>? {
            val marked = w[i] in clockMarkers
            var j = if (marked) i + 1 else i
            var doubt = false
            if (marked && has(j, at)) j += 1
            val quarterBefore = marked && free(j) != null && free(j + 1) != null && listOf(w[j], w[j + 1]) in quarterTo
            if (quarterBefore) j += 2
            val token = free(j) ?: return null
            val said = clock(token) ?: return null
            var hour = said.first
            var minute = said.second ?: 0
            var k = j + 1
            fun to(minutes: Int) { hour = if (hour == 1) 12 else if (hour == 0) 23 else hour - 1; minute = 60 - minutes }
            if (quarterBefore) to(15)
            else if (said.second == null && has(k, and)) {
                if (has(k + 1, half)) { minute = 30; k += 2 }
                else if (has(k + 1, quarter)) { minute = 15; k += 2 }
                else {
                    val n = num(k + 1)
                    if (n != null && n < 60) {
                        val named = unit(k + 2) == 60.0
                        if (!named && n <= 12) doubt = true // «سەعات هەشت و چوار»: 8:04, or 8 and 4?
                        minute = n
                        k += if (named) 3 else 2
                    } else if (free(k + 1) != null && SpokenTime.maybePart(raw[k + 1])) doubt = true // "şeş û çarik": a quarter past?
                }
            } else if (said.second == null) {
                val a = free(k)
                val b = free(k + 1)
                if (a != null && b != null) {
                    val n = num(k + 1)
                    if (listOf(a, b) in quarterTo) { to(15); k += 2 }
                    else if (a in setOf("کەم", "kem") && n != null && n in 1 until 60) { // «پێنج کەم دە خولەک»
                        val named = unit(k + 2) == 60.0
                        if (!named && n <= 12) doubt = true
                        to(n)
                        k += if (named) 3 else 2
                    }
                }
            }
            if (has(k, and) && num(k + 1) == null && unit(k + 2) == 60.0) doubt = true // minutes were said, but which?
            if (has(k, setOf("ی"))) k += 1
            val own = part(k) ?: if (has(k, at)) part(k + 1) else null
            if (!(marked || ':' in token || own != null)) return null
            return Triple(Time(hour, minute, null, i, own?.start ?: k), own, doubt)
        }

        /** Words beside a clock time that change it: "before 8", "8 to 10", "5, no, 6", «سەعات دە خولەکی ماوە بۆ هەشت». */
        private fun checkAround(clock: Time, marked: Boolean) {
            val i = clock.end
            if (has(clock.start - 1, after + before + until + setOf("ماوەی")) || (marked && num(clock.start - 1) != null)) unsure = true
            if ((unit(i) != null && !has(i, clockMarkers)) || has(i, half + quarter + setOf("کەم", "kem", "ماوە", "maye"))) unsure = true
            if ((clock.period == null || clock.before) && (num(i) ?: 0) in 13 until 60) unsure = true // «سەعات هەشت بیست»
            if (has(i, or + until) && (num(i + 1) != null || has(i + 1, clockMarkers))) unsure = true
        }

        private fun readParts() {
            var i = 0
            while (i < w.size) {
                val found = part(i)
                if (found == null) { i++; continue }
                accept(found)
                parts += found
                i = found.end
            }
        }

        /** Gives the parts of the day that stand apart to the clock times. */
        private fun matchParts() {
            val joined = parts.size > 1 && parts.zipWithNext().all { (a, b) -> b.start == a.end + 1 && w[a.end] in and }
            if (joined) for (part in parts.dropLast(1)) used += part.end
            if (joined && (clocks.isEmpty() || (clocks.size == 1 && clocks[0].period == null))) { // «بەیانی و ئێوارە»
                if (clocks.isEmpty() && (parts.any { it.vague } || interval != null)) unsure = true
                val first = clocks.firstOrNull()
                clocks = parts.map { Time(first?.hour ?: usual.getValue(it.period), first?.minute ?: 0, it.period, it.start, it.end) }.toMutableList()
                return
            }
            // shortcut: «بەیانی سەعات ٥ی ئێوارە» → tomorrow; otherwise «بەیانی» is the morning. Upgrade if speakers disagree.
            if (clocks.size <= 1 && parts.size + (if (clocks.firstOrNull()?.period == null) 0 else 1) > 1) {
                val i = parts.indexOfFirst { it.morning }
                if (i >= 0) {
                    val other = clocks.firstOrNull()?.period ?: parts.firstOrNull { !it.morning }?.period
                    parts.removeAt(i)
                    if (day == null && weekdayNumber == null) set(tomorrow) else if (other != Period.MORNING) unsure = true
                }
            }
            if (clocks.isEmpty()) { // «ئێوارە بیرم بخەرەوە…»: a usual hour for that part of the day
                val part = parts.firstOrNull() ?: return
                if (interval != null || part.vague || parts.any { it.period != part.period } || num(part.end) != null || num(part.start - 1) != null) unsure = true
                clocks = mutableListOf(Time(usual.getValue(part.period), 0, part.period, part.start, part.end))
                return
            }
            if (interval != null) unsure = true
            if (clocks.all { it.period == null } && parts.size == 1) {
                clocks = clocks.map { it.copy(period = parts[0].period) }.toMutableList()
            } else if (clocks.size == 1) {
                if (clocks[0].period == null) clocks[0] = clocks[0].copy(period = parts.firstOrNull()?.period)
                val c = clocks[0]
                if (parts.any { hour24(c.hour, it.period) != c.period?.let { p -> hour24(c.hour, p) } }) unsure = true
            } else {
                if (parts.isNotEmpty()) unsure = true
                for (i in 1 until clocks.size) { // «ئێوارە سەعات ٧ و سەعات ٩»
                    if (clocks[i].period == null && clocks[i - 1].before) clocks[i] = clocks[i].copy(period = clocks[i - 1].period, before = true)
                }
                if (clocks.any { it.period == null && it.hour in 1..12 }) unsure = true
            }
        }

        // The result

        private fun resolve(): List<ZonedDateTime> {
            interval?.let {
                if (day != null || weekdayNumber != null || frequency != Frequency.ONCE) unsure = true
                return listOf(now.plusNanos((it * 1e9).toLong()))
            }
            val dates = mutableListOf<ZonedDateTime>()
            for (clock in clocks) {
                val date = resolve(clock)
                if (date == null) { unsure = true; continue }
                if (date !in dates) dates += date
            }
            return dates
        }

        private fun resolve(clock: Time): ZonedDateTime? {
            val hour = clock.hour
            val period = clock.period
            val hours = when {
                period != null -> listOf(hour24(hour, period) ?: return null)
                hour == 0 || hour >= 12 -> listOf(hour) // twelve alone is noon
                // shortcut: no part of the day on a named day means daytime (7–11 morning, 12–6 afternoon)
                day != null || weekdayNumber != null -> listOf(if (hour >= 7) hour else hour + 12)
                else -> listOf(hour, hour + 12) // soonest of the two
            }
            val smallHours = period == Period.NIGHT && hours[0] < 5
            if (smallHours && (fixed || weekdayNumber != null)) return null // «هەینی شەو سەعات ١٢»: which midnight?
            return hours.mapNotNull { h ->
                val named = day
                if (named != null) {
                    val date = date(h, clock.minute, if (smallHours) named.plusDays(1) else named) // «ئەمشەو سەعات ١٢» is after midnight
                    if (!date.isAfter(now)) return@mapNotNull null
                    // A repeat with no end starts at once, so it can't wait for a later day.
                    val weekday = if (frequency == Frequency.WEEKLY) weekdayOf(date.toLocalDate()) else null
                    if (frequency != Frequency.ONCE && days == null && Clock.next(now, h, clock.minute, weekday) != date) return@mapNotNull null
                    date
                } else Clock.next(now, h, clock.minute, weekdayNumber)
            }.minOrNull()
        }

        /** Words left for the title that look like a day or a time. */
        private fun checkLeftovers() {
            for (i in w.indices) {
                val word = free(i) ?: continue
                val placed = has(i - 1, at + dayWords + setOf("مانگی", "meha", "شەوی")) || (i + 1 < w.size && w[i + 1] in clockMarkers)
                val loose = loosely(word)
                val monthName = vagueMonths.any { loose.startsWith(it) } || monthNames.any { isName(loose, it.words[0]) }
                if (word in clockMarkers ||
                    (':' in word && word.any { it.isDigit() }) ||
                    (i in ordinal && num(i) != 1 && word != "دەی") || // «یەکێ»: someone; «دەی»: come on
                    (monthName && (placed || num(i - 1) != null || ordinaryMonths.none { loose.startsWith(loosely(it)) })) ||
                    word.startsWith("سبە") || // «سبەیەوە»: from tomorrow
                    ((num(i) ?: 0) in 13..31 && namedDay == null && free(i + 1) != null && i + 2 < w.size && w[i + 2] in clockMarkers) || // "25 of some month at 9"
                    (placed && feasts.any { word.startsWith(it) }) ||
                    (has(i - 1, dayWords) && (num(i) != null || namedDay == null))
                ) unsure = true
            }
        }
    }
}
