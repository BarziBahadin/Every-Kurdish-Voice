package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.commands.KurdishNumbers
import org.everykurdishvoice.core.commands.Letters
import org.everykurdishvoice.core.wake.WakeWord

/**
 * Repairs what the speech model gets wrong in reminder and timer requests, before anything reads them:
 * «بیرم پخەرەوە دەدەقەیتر نان بخۆم» → «بیرم بخەرەوە دە دەقەی تر نان بخۆم». Port of iOS `SpokenTime`.
 * It changes nothing unless it hears "remind me", or a timer together with a length of time, so dictation stays as said.
 */
object SpokenTime {
    private val reminders = listOf(
        "بیرم" to "بخەرەوە", "بیرم" to "بخەرۆ", "بیرم" to "بخەوە", "بیرم" to "بهێنەرەوە",
        "یادم" to "بخەرەوە", "یادم" to "بخەرۆ", "ئاگادارم" to "بکەرەوە", "ئاگادارم" to "بکەرۆ",
    )
    private val units = listOf("خولەک", "دەقە", "دەقیقە", "سەعات")
    private val numbers = listOf(
        "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "یانزە", "دوازدە", "دوانزە",
        "پازدە", "بیست", "سی", "چل", "پەنجا", "نیو",
    ).sortedByDescending { it.length }

    /** Stop, cancel, how much is left, don't: not a new timer. */
    private val otherwise = listOf("وەست", "ڕاگر", "راگر", "کوژ", "لابە", "لادە", "بسڕ", "بسر", "ماوە", "چەند", "مەنێ", "مەنی")

    fun repair(text: String): String {
        val words = Text.words(ReminderParser.written(KurdishText.letters(text))) { it == ':' }
        remindMe(words)?.let { return times(numbers(it)).first.joinToString(" ") }
        val timer = words.firstOrNull(::isTimer) ?: run {
            if (ReminderParser.parse(text) == null && ReminderCommand.parse(text) == null) return text
            val fixed = numbers(words)
            return if (fixed == words) text else fixed.joinToString(" ")
        }
        val (fixed, found) = times(numbers(words, timer = true))
        val at = fixed.indexOf(timer)
        if (!found || at < 0) return text
        // A timer with a length of time is clear without "set", and that verb is often misheard.
        val set = if (words.any { word -> otherwise.any { it in word } }) emptyList() else listOf("دابنێ")
        return (fixed.take(at) + "تایمەر" + fixed.drop(at + 1) + set).joinToString(" ")
    }

    /** The words with «بیرم بخەرەوە» written right, or null when nobody asked for a reminder. */
    private fun remindMe(words: List<String>): List<String>? {
        for (i in 0 until words.lastIndex) {
            if (words[i + 1].startsWith("مە") || words[i + 1].startsWith("نە")) continue // "don't remind me"
            for ((first, second) in reminders) {
                val wrong = distance(words[i], first)
                if (wrong > 1 || wrong + distance(words[i + 1], second) > 2) continue
                return words.take(i) + first + (if (first == "ئاگادارم") "بکەرەوە" else "بخەرەوە") + words.drop(i + 2)
            }
        }
        return null
    }

    // Misheard numbers

    /** Every way to say a number, Sorani and Kurmanji. The first of each script is what the parser gets. */
    private val ways: Map<Int, List<String>> = mapOf(
        1 to listOf("یەک", "yek"), 2 to listOf("دوو", "دو", "du"), 3 to listOf("سێ", "sê"), 4 to listOf("چوار", "چار", "çar"), 5 to listOf("پێنج", "pênc"),
        6 to listOf("شەش", "şeş"), 7 to listOf("حەوت", "حەفت", "heft"), 8 to listOf("هەشت", "heşt"), 9 to listOf("نۆ", "نەه", "neh"), 10 to listOf("دە", "دەه", "deh"),
        11 to listOf("یازدە", "یانزە", "یانزدە", "yazdeh", "yanzdeh"), 12 to listOf("دوازدە", "دوانزە", "دوانزدە", "diwanzdeh", "dwanzdeh", "donzdeh"),
        13 to listOf("سیازدە", "سێزدە", "سیانزە", "sêzdeh"), 14 to listOf("چواردە", "çardeh"), 15 to listOf("پازدە", "پانزە", "پانزدە", "panzdeh", "panze"),
        16 to listOf("شازدە", "شانزە", "şanzdeh"), 17 to listOf("حەڤدە", "hivdeh"), 18 to listOf("هەژدە", "hejdeh"), 19 to listOf("نۆزدە", "nozdeh"),
        20 to listOf("بیست", "bîst"), 30 to listOf("سی", "sî"), 40 to listOf("چل", "çil"), 50 to listOf("پەنجا", "pêncî"), 60 to listOf("شەست", "şest"),
    )
    private val half = listOf("نیو", "نیم", "nîv", "niv")
    private val and = setOf("و", "û", "u")
    private val hours = (1..12).toList()

    private class Near(val value: Int, val word: String)

    /**
     * The number a word was meant to be, or null when none is near enough or two are about equally near.
     * Measured on real mistakes and 4,700 ordinary words: .scratch/voice-commands/real/.
     */
    private fun nearest(heard: String, numbers: Collection<Int>, limit: Double): Near? {
        val said = heard.lowercase()
        if (said in half) return null // «سەعات نیو» is not nine
        val ranked = numbers.map { n -> n to ways.getValue(n).minOf { misheard(said, it) } }.sortedBy { it.second }
        if (ranked[0].second > limit || ranked[1].second - ranked[0].second < 0.1) return null
        return Near(ranked[0].first, ways.getValue(ranked[0].first).first { isLatin(it) == isLatin(said) })
    }

    /** How badly a whole word was misheard, with the models' own letter mistakes: 0 the same, 1 nothing alike. Counted per letter as Swift does. */
    private fun misheard(said: String, word: String): Double {
        val a = Letters.characters(said)
        val b = Letters.characters(word)
        return WakeWord.distance(a, b, Letters::swapCost, Letters::dropCost) / maxOf(a.size, b.size, 1)
    }

    private fun isLatin(word: String) = word.codePointAt(0) < 0x0600

    /**
     * Corrects misheard numbers, only where nothing but a number fits: before «خولەک», «کاتژمێر», «ڕۆژ», and after «سەعات».
     * A timer starts at once, so there the word must be nearer. What stays unclear is left as heard: then the app asks.
     */
    private fun numbers(said: List<String>, timer: Boolean = false): List<String> {
        val limit = if (timer) 0.15 else 0.25
        val w = said.toMutableList()
        fun key(i: Int) = if (i in w.indices) ReminderParser.words(w[i]).keys.firstOrNull() ?: "" else ""
        fun isNumber(i: Int) = key(i).any { it.isDigit() } || KurdishNumbers.value(key(i)) != null
        fun isHour(i: Int) = key(i).any { it.isDigit() } || ReminderParser.number(key(i))?.let { it < 24 } == true
        fun replace(from: Int, to: Int, with: List<String>) { repeat(to - from + 1) { w.removeAt(from) }; w.addAll(from, with) }

        for (i in 1 until w.size) {
            if ((ReminderParser.unitSeconds(key(i)) ?: 900.0) == 900.0 && ReminderParser.dayUnit(key(i)) == null) continue
            if (isNumber(i - 1) || listOf("ێک", "ek").any { key(i).endsWith(it) }) continue
            var start = i - 1
            while (start > 1 && w[start - 1] in and && (isNumber(start - 2) || ReminderParser.unitSeconds(key(start - 2)) != null)) start -= 2
            // Anywhere else it may be the title: «سەعات ٥ چەند خولەک پیاسە بکەم».
            if (!(timer || start < i - 1 || key(start - 1) in ReminderParser.relativePrepositions || key(i + 1) in listOf("تر", "دیکە", "din"))) continue
            nearest(w[i - 1], ways.keys, limit)?.let { w[i - 1] = it.word }
        }

        var i = -1
        while (++i < w.size) {
            if (key(i) !in ReminderParser.clockMarkers) {
                // «کاتژمێریازە», «کاتژمێریان زەو»: written as one word.
                val marker = listOf("سەعات", "کاتژمێر", "saet").firstOrNull { key(i).startsWith(it) && w[i].length >= it.length + 3 }
                if (marker != null) {
                    val rest = w[i].drop(marker.length)
                    val hour = nearest(rest, hours, limit)
                    val joined = if (hour == null && i + 1 < w.size) nearest(rest + w[i + 1], hours, 0.15) else null
                    if (hour != null) replace(i, i, listOf(marker, hour.word))
                    else if (joined != null) replace(i, i + 1, listOf(marker, joined.word))
                    else continue
                } else if (distance(w[i], "سەعات") <= 1 && isHour(i + 1)) w[i] = "سەعات" // «ساعات»
                else continue
            }
            if (i + 1 >= w.size || isNumber(i - 1) || key(i - 1) in half) continue // «دوای دوو سەعات» is a length
            if (!isHour(i + 1)) {
                val hour = nearest(w[i + 1], hours, limit)
                val next = (i + 2 until i + 5).firstOrNull(::isHour)
                if (next != null) {
                    // Said again, clearer: «دووعەمزە دووعامزەخ دوازدە». The last one counts, if the others sound like it.
                    val meant = ReminderParser.number(key(next))
                    if ((i + 1 until next).all { nearest(w[it], hours, 0.6)?.value == meant }) repeat(next - i - 1) { w.removeAt(i + 1) }
                    else if (next == i + 2 && hour != null) continue // two different hours: ask
                }
                if (!isHour(i + 1)) {
                    val joined = if (hour == null && i + 2 < w.size) nearest(w[i + 1] + w[i + 2], hours, 0.15) else null
                    if (hour != null) w[i + 1] = hour.word
                    else if (joined != null) replace(i + 1, i + 2, listOf(joined.word))
                    else continue
                }
            }
            if (i + 3 < w.size && w[i + 2] in and && half.any { misheard(w[i + 3].lowercase(), it) <= 0.1 }) {
                w[i + 3] = if (isLatin(w[i + 3])) "nîv" else "نیو"
            }
        }
        return w
    }

    /** «تایمەر», «پایمەر», «تایمەرێکم»: one wrong letter, and an ending. */
    private fun isTimer(word: String) = (5..7).any { word.length >= it && word.length - it <= 4 && distance(word.take(it), "تایمەر") <= 1 }

    /** Splits and corrects lengths of time: «دەخولەک» → «دە خولەک», «دە دەقیتر» → «دە دەقەی تر». True when there was one. */
    private fun times(words: List<String>): Pair<List<String>, Boolean> {
        val out = mutableListOf<String>()
        var found = false
        var i = 0
        while (i < words.size) {
            val numberBefore = out.lastOrNull()?.let { last -> last in numbers || last.all { it.isDigit() } } ?: false
            val next = words.getOrNull(i + 1)
            var read = length(words[i], numberBefore)
            var used = 1
            // The model can also cut a word in two: «خووڵە ک».
            if (read == null && next != null && next.length <= 2 && next !in numbers && next != "و" && next != "تر") {
                read = length(words[i] + next, numberBefore)
                if (read != null) used = 2
            }
            if (read != null) found = true
            out += read ?: listOf(words[i])
            i += used
        }
        return out to found
    }

    private fun length(word: String, numberBefore: Boolean): List<String>? {
        val later = word.endsWith("تر") && word.length > 5
        val body = if (later) word.dropLast(2) else word
        fun unit(said: String) = units.firstOrNull { u -> said.firstOrNull() == u.first() && listOf(u, u + "ی").any { distance(said, it) <= 1 } }
        fun written(unit: String) = if (later) listOf(unit + "ی", "تر") else listOf(unit)
        unit(body)?.let { return if (numberBefore || later) written(it) else null }
        for (number in numbers) if (body.startsWith(number)) {
            // «دەسەڵات» is power, not ten hours.
            unit(body.drop(number.length))?.takeIf { it != "سەعات" || it in body }?.let { return listOf(number) + written(it) }
        }
        return null
    }

    private fun distance(a: String, b: String) = WakeWord.distance(plain(a), plain(b))

    /** Letters the models swap freely count as the same: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی. */
    internal fun plain(word: String) = word.replace('ڵ', 'ل').replace('ڕ', 'ر').replace('ۆ', 'و').replace('ێ', 'ی')
}
