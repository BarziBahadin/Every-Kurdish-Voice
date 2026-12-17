package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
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
        val words = Text.words(KurdishText.letters(text)) { it == ':' }
        remindMe(words)?.let { return times(it).first.joinToString(" ") }
        val timer = words.firstOrNull(::isTimer) ?: return text
        val (fixed, found) = times(words)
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
        fun unit(said: String): List<String>? {
            val unit = units.firstOrNull { u -> said.firstOrNull() == u.first() && listOf(u, u + "ی").any { distance(said, it) <= 1 } }
            return unit?.let { if (later) listOf(it + "ی", "تر") else listOf(it) }
        }
        unit(body)?.let { return if (numberBefore || later) it else null }
        for (number in numbers) if (body.startsWith(number)) unit(body.drop(number.length))?.let { return listOf(number) + it }
        return null
    }

    private fun distance(a: String, b: String) = WakeWord.distance(plain(a), plain(b))

    /** Letters the models swap freely count as the same: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی. */
    internal fun plain(word: String) = word.replace('ڵ', 'ل').replace('ڕ', 'ر').replace('ۆ', 'و').replace('ێ', 'ی')
}
