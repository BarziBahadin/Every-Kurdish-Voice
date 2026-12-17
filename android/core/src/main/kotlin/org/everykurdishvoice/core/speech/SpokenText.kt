package org.everykurdishvoice.core.speech

import org.everykurdishvoice.core.KurdishText
import java.text.Normalizer

/** The two offline voices. Southern Kurdish and Hawrami use the Sorani voice. */
enum class Voice(val folder: String) { SORANI("sorani"), KURMANJI("kurmanji") }

/** Text preparation for the spoken replies. Port of iOS `SpokenText` (integration ced2e5d). */
object SpokenText {
    // : \d and \w match every script's digits (1, ١, ۱), as Swift's do.
    // \p{Nd}, not \d: Kurdish digits too. (?U) would do it on the Mac, but Android refuses it and crashes.
    private val clockTime = Regex("(?<!\\p{Nd})(\\p{Nd}{1,2}):(\\p{Nd}{2})(?!\\p{Nd})")
    private val isoDate = Regex("(?<!\\p{Nd})(\\p{Nd}{4})-(\\p{Nd}{1,2})-(\\p{Nd}{1,2})(?!\\p{Nd})")
    private val dayMonth = Regex("(?<![\\p{Nd}/])(\\p{Nd}{1,2})/(\\p{Nd}{1,2})(?:/(\\p{Nd}{4}))?(?![\\p{Nd}/])")
    private val phone = Regex("(?<![\\p{L}\\p{M}\\p{Nd}_])(?:\\+|(?=[0٠۰]))\\p{Nd}(?:[ \\-]?\\p{Nd}){6,}(?!\\p{Nd})")

    /** Writes numbers out as words, because the voices can't read digits (Latin, Arabic or Persian). */
    fun spoken(written: String, voice: Voice): String {
        val sorani = voice == Voice.SORANI
        val pause = if (sorani) "، " else ", "
        fun date(day: Int, month: Int, year: Int?): String? {
            if (day !in 1..31 || month !in 1..12) return null
            val parts = listOf(words(day, voice), (if (sorani) "مانگی " else "meha ") + words(month, voice)) +
                listOfNotNull(year?.let { words(it, voice) })
            return parts.joinToString(pause)
        }
        var text = clockTime.replaceOrKeep(written) { g ->
            val hour = number(g[1]); val minute = number(g[2])
            if (hour < 24 && minute < 60) time(hour, minute, voice, withPart = hour == 0 || hour > 12) else null
        }
        text = isoDate.replaceOrKeep(text) { g -> date(number(g[3]), number(g[2]), number(g[1])) }
        text = dayMonth.replaceOrKeep(text) { g -> date(number(g[1]), number(g[2]), g[3].takeIf { it.isNotEmpty() }?.let(::number)) }
        // Phone numbers start with 0 or +: digit by digit, pausing between groups (0750 123 4567).
        text = phone.replaceOrKeep(text) { g ->
            val digits = g[0].removePrefix("+")
            var parts = digits.split(' ', '-')
            if (parts.size == 1 && digits.length == 11) parts = listOf(digits.substring(0, 4), digits.substring(4, 7), digits.substring(7))
            parts.joinToString(pause) { digitByDigit(it, voice) }
        }
        val result = StringBuilder()
        val digits = StringBuilder()
        fun flush() {
            // Past a billion, a number is more likely a code than an amount: read it digit by digit.
            if (digits.isNotEmpty()) result.append(if (digits.length > 9) digitByDigit(digits.toString(), voice) else words(number(digits.toString()), voice))
            digits.clear()
        }
        for (c in text) {
            if (Character.isDigit(c)) digits.append(Character.digit(c, 10)) else { flush(); result.append(c) }
        }
        flush()
        return result.toString()
    }

    /** "nine and a half, morning". `withPart` adds the part of the day; written times leave it out when 9:30 could be either. */
    fun time(hour: Int, minute: Int, voice: Voice, withPart: Boolean = true): String {
        val sorani = voice == Voice.SORANI
        val twelve = if (hour % 12 == 0) 12 else hour % 12
        val and = if (sorani) " و " else " û "
        val minutes = when (minute) {
            0 -> ""
            30 -> and + (if (sorani) "نیو" else "nîv")
            else -> and + words(minute, voice) + (if (sorani) " خولەک" else " deqîqe")
        }
        if (!withPart) return words(twelve, voice) + minutes
        val part = when (hour) {
            in 5..11 -> if (sorani) "بەیانی" else "sibehê"
            in 12..16 -> if (sorani) "دوای نیوەڕۆ" else "piştî nîvro"
            in 17..20 -> if (sorani) "ئێوارە" else "êvarê"
            else -> if (sorani) "شەو" else "şevê"
        }
        return words(twelve, voice) + minutes + (if (sorani) "، " else ", ") + part
    }

    /** A whole number in words: 0 to 999,999,999. */
    fun words(n: Int, voice: Voice): String {
        val sorani = voice == Voice.SORANI
        val ones = if (sorani) SORANI_ONES else KURMANJI_ONES
        val tens = if (sorani) SORANI_TENS else KURMANJI_TENS
        val and = if (sorani) " و " else " û "
        val hundred = if (sorani) "سەد" else "sed"
        val thousand = if (sorani) "هەزار" else "hezar"
        val million = if (sorani) "ملیۆن" else "milyon"
        if (n < 0 || n >= 1_000_000_000) return n.toString()
        if (n < 20) return ones[n]
        if (n < 100) return tens[n / 10] + (if (n % 10 == 0) "" else and + ones[n % 10])
        // Above 99: join the parts with "and", and drop "one" before hundred and thousand.
        val parts = mutableListOf<String>()
        if (n >= 1_000_000) parts += words(n / 1_000_000, voice) + " " + million
        val thousands = n / 1_000 % 1_000
        if (thousands == 1) parts += thousand else if (thousands > 1) parts += words(thousands, voice) + " " + thousand
        val hundreds = n / 100 % 10
        if (hundreds == 1) parts += hundred else if (hundreds > 1) parts += ones[hundreds] + " " + hundred
        if (n % 100 > 0) parts += words(n % 100, voice)
        return parts.joinToString(and)
    }

    private fun digitByDigit(digits: String, voice: Voice) = digits.map { words(Character.digit(it, 10).coerceAtLeast(0), voice) }.joinToString(" ")

    /** The value of a digit string in any script (1, ١ or ۱). */
    private fun number(digits: String) = digits.fold(0) { acc, c -> acc * 10 + Character.digit(c, 10).coerceAtLeast(0) }

    /** Replaces each match with `transform(groups)`, or leaves it when that returns null. */
    private fun Regex.replaceOrKeep(text: String, transform: (List<String>) -> String?) =
        replace(text) { m -> transform(m.groupValues) ?: m.value }

    private val SORANI_ONES = listOf("سفر", "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "دوازدە",
        "سیازدە", "چواردە", "پازدە", "شازدە", "حەڤدە", "هەژدە", "نۆزدە")
    private val KURMANJI_ONES = listOf("sifir", "yek", "du", "sê", "çar", "pênc", "şeş", "heft", "heşt", "neh", "deh", "yanzdeh", "diwanzdeh",
        "sêzdeh", "çardeh", "panzdeh", "şanzdeh", "hivdeh", "hejdeh", "nozdeh")
    private val SORANI_TENS = listOf("", "", "بیست", "سی", "چل", "پەنجا", "شەست", "حەفتا", "هەشتا", "نەوەد")
    private val KURMANJI_TENS = listOf("", "", "bîst", "sî", "çil", "pêncî", "şêst", "heftê", "heştê", "nod")

    private val arabic = Regex("\\p{IsArabic}")
    private val soraniPairs = listOf(
        "ۊ" to "وو", "ڎ" to "د", "ۉ" to "و", "?" to "؟", "," to "،", ";" to "؛",
    )

    /** Kurmanji for Latin script, otherwise Sorani. */
    fun voiceFor(text: String) = if (arabic.containsMatchIn(text)) Voice.SORANI else Voice.KURMANJI

    /** The Sorani voice was trained on decomposed text (ئ is ی plus a hamza mark), so the text is decomposed too. */
    fun normalised(written: String, voice: Voice): String {
        val text = spoken(written, voice)
        return when (voice) {
        Voice.KURMANJI -> text.lowercase()
        Voice.SORANI -> Normalizer.normalize(soraniPairs.fold(KurdishText.letters(text)) { acc, (from, to) -> acc.replace(from, to) }, Normalizer.Form.NFD)
        }
    }

    /** Splits after sentence ends, keeping the mark for the tune, so long replies start playing quickly. */
    fun sentences(text: String): List<String> {
        val out = mutableListOf<String>()
        val current = StringBuilder()
        for (c in text) {
            if (c != '\n') current.append(c)
            if (c in ".!?؟\n") { out += current.toString(); current.clear() }
        }
        out += current.toString()
        return out.map { it.trim() }.filter { s -> s.any { it.isLetter() } }
    }
}
