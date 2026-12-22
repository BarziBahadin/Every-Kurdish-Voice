package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.reminders.ReminderParser
import kotlin.math.min

/** Numbers as people say them: «سەد و بیست», «هەزار و نۆسەد و پەنجا», «بیست و پێنج خولەک», 120. Port of iOS `KurdishNumbers`. */
object KurdishNumbers {
    private val big = mapOf(
        "شەست" to 60L, "حەفتا" to 70L, "هەفتا" to 70L, "هەشتا" to 80L, "هەشتێ" to 80L, "نەوەد" to 90L, "نۆت" to 90L, "سەد" to 100L, "هەزار" to 1000L,
        "sest" to 60L, "hefte" to 70L, "heste" to 80L, "not" to 90L, "nod" to 90L, "sed" to 100L, "hezar" to 1000L,
    )

    internal fun value(word: String): Long? {
        if (word.isNotEmpty() && word.all { it.isDigit() }) return word.map { it.digitToInt() }.joinToString("").toLongOrNull()
        // «هەزارە»: it is a thousand
        for (form in listOf(word, if (word.length > 3 && word.last() in "ەیe") word.dropLast(1) else word)) {
            big[form]?.let { return it }
            for (hundred in listOf("سەد", "sed")) if (form.endsWith(hundred)) {
                ReminderParser.number(form.removeSuffix(hundred))?.takeIf { it in 2..9 }?.let { return it * 100L }
            }
        }
        return ReminderParser.number(word)?.toLong()
    }

    /** The words of a sentence with every spoken number written in digits. */
    fun tokens(text: String): List<String> {
        val (raw, keys) = ReminderParser.words(text)
        val out = mutableListOf<String>()
        var total: Long? = null
        var grain = 1L // only smaller numbers can still be added
        var and = false
        fun flush() {
            total?.let { out += "$it" }
            if (and) out += "و"
            total = null
            and = false
        }
        for ((word, key) in raw.zip(keys)) {
            val v = value(key)
            if (v == null) {
                if (total != null && !and && (key == "و" || key == "u")) and = true else { flush(); out += word }
                continue
            }
            val size = when { v % 1000 == 0L -> 1000L; v % 100 == 0L -> 100L; v >= 20 && v % 10 == 0L -> 10L; else -> 1L }
            val digits = key.first().isDigit()
            val sum = total
            if (sum != null) {
                if (!and && (v == 1000L && sum < 1000 || v == 100L && sum < 10)) { total = sum * v; grain = v; continue }
                if (and && !digits && v > 0 && v < grain) { total = sum + v; grain = min(grain, size); and = false; continue }
                flush()
            }
            total = v
            grain = if (digits || v == 0L) 1 else size
        }
        flush()
        return out
    }

    fun all(text: String): List<Long> = tokens(text).mapNotNull { it.toLongOrNull() }

    /** «نان و شیر» → two things. */
    fun parts(text: String): List<String> {
        val parts = mutableListOf<MutableList<String>>(mutableListOf())
        for (word in text.replace("،", " و ").replace(",", " و ").split(Regex("[\\s\\p{Z}]+")).filter { it.isNotEmpty() }) {
            if (word == "و" || word == "û") parts += mutableListOf<String>() else parts.last() += word
        }
        return parts.filter { it.isNotEmpty() }.map { it.joinToString(" ") }
    }

    private val units = listOf(
        listOf("چرکە", "سانیە", "saniye", "cirke") to 1.0, listOf("خولەک", "دەقیقە", "دەقە", "deq", "xulek") to 60.0,
        listOf("چارەک", "caryek") to 900.0, listOf("سەعات", "کاتژمێر", "سەعەت", "ساعەت", "saet", "seet", "demjimer") to 3600.0,
    )
    private val halves = setOf("نیو", "نیڤ", "niv")

    /** The length of time said, in seconds: «١ کاتژمێر و ٣٠ خولەک», «سەعاتێک و نیو». null for a clock time («سەعات ٥») or none. */
    fun seconds(text: String): Double? {
        val keys = ReminderParser.words(tokens(text).joinToString(" ")).keys
        fun unit(key: String) = units.firstOrNull { (words, _) -> words.any(key::startsWith) }?.second
        var total = 0.0
        for ((i, key) in keys.withIndex()) {
            val unit = unit(key) ?: continue
            val before = keys.getOrElse(i - 1) { "" }
            val after = keys.getOrElse(i + 1) { "" }
            val number = before.toDoubleOrNull()
            var amount = when {
                number != null -> number
                before in halves -> 0.5
                key.endsWith("ێک") || key.endsWith("ek") || unit == 900.0 -> 1.0
                unit == 3600.0 && (after.toLongOrNull() != null || ":" in after) -> return null
                total > 0 && i > 1 && keys[i - 2] in setOf("و", "u") -> return null // «یەک سەعات و ؟ خولەک»: ask, not one hour
                else -> continue
            }
            if ((after == "و" || after == "u") && keys.getOrNull(i + 2) in halves && keys.getOrNull(i + 3)?.let(::unit) == null) amount += 0.5
            total += amount * unit
        }
        return total.takeIf { it > 0 }
    }
}
