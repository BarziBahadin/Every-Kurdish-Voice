package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.reminders.SpokenTime
import kotlin.math.pow

/** Amounts with halves, decimals, per cent and millions, for sums and money. Port of iOS `KurdishNumbers.words` and `quantities`. */
internal object SpokenAmounts {
    const val PERCENT = "پێرسێنت"
    private const val DIGITS = "0-9٠-٩۰-۹"
    private const val POINT = "پۆینت"
    private val thousands = Regex("([$DIGITS])[,٬،](?=[$DIGITS]{3}(?![$DIGITS]))")
    private val decimals = Regex("([$DIGITS])[.٫,]([0٠۰]*)(?=[$DIGITS])")
    private val percent = Regex("[%٪]")
    private val endings = Regex("([$DIGITS])(?=[^\\s$DIGITS:])")
    private val halves = setOf("نیو", "نیڤ", "نیوی", "nîv", "nîvek")
    private val millions = listOf("ملیۆن", "ملیون", "mîlyon", "milyon")
    private val and = setOf("و", "û")
    private val points = setOf(POINT, "فاریزە", "خاڵ", "nuqte")
    private val small = setOf("ی", "ê", "ێ", "î", "yê")

    /** [before] is the word in front of the amount, [after] the words up to the next one. */
    class Amount(val value: Double, val before: String, val after: MutableList<String> = mutableListOf())

    /** Digits and the ending after them apart, «١٥ی» → «١٥ ی»; spoken numbers in digits. */
    fun words(text: String): List<String> = KurdishNumbers.tokens(split(text))

    private fun split(text: String) = text.replace(thousands, "$1")
        .replace(decimals) { "${it.groupValues[1]} $POINT ${"$POINT ".repeat(it.groupValues[2].length)}" } // one more for every zero: 2.05 is not 2.5
        .replace(percent, " $PERCENT ").replace(endings, "$1 ")

    /** Every amount said: «٣ و نیو», 2.5, «دوو ملیۆن و پێنج سەد هەزار». */
    fun all(text: String): List<Amount> {
        val words = words(text)
        fun at(i: Int) = words.getOrElse(i) { "" }
        fun half(i: Int) = at(i) in halves
        fun million(i: Int) = at(i).lowercase().let { word -> millions.any(word::startsWith) }
        val found = mutableListOf<Amount>()
        var i = 0
        while (i < words.size) {
            val start = i
            var value = when {
                words[i].toLongOrNull() != null -> words[i++].toDouble()
                half(i) -> { i++; 0.5 }
                million(i) -> 1.0
                else -> { found.lastOrNull()?.after?.add(words[i]); i++; continue }
            }
            var point = i
            while (at(point) in points) point++
            if (point > i) at(point).toLongOrNull()?.let {
                value += it / 10.0.pow(at(point).length + point - i - 1)
                i = point + 1
            }
            if (million(i)) {
                value *= 1_000_000
                i++
                val more = at(i + 1).toLongOrNull()
                if (at(i) in and && half(i + 1)) { value += 500_000; i += 2 }
                else if (at(i) in and && more != null && more < 1_000_000) { value += more; i += 2 }
            } else if (at(i) in and && half(i + 1)) { value += 0.5; i += 2 }
            while (at(i) in small) i++ // «١٠ی ٢٠٠»
            found += Amount(value, at(start - 1))
        }
        return found
    }

    /** One spelling for letters the models mix up: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی. */
    fun plain(text: String) = SpokenTime.plain(Text.foldLatin(KurdishText.letters(text.lowercase()))).replace("وو", "و")
}

/** Two units: how their words begin when said, their names, and the way from one to the other. */
internal class Conversion(
    val from: List<String>, val to: List<String>, val names: Pair<String, String>, val kurmanji: Pair<String, String>,
    val note: Pair<String, String> = "" to "", val back: (Double) -> Double, val there: (Double) -> Double,
) {
    companion object {
        private fun times(factor: Double, from: List<String>, to: List<String>, names: Pair<String, String>, kurmanji: Pair<String, String>, note: Pair<String, String> = "" to "") =
            Conversion(from, to, names, kurmanji, note, { it / factor }) { it * factor }

        val all = mapOf(
            CommandId.Miles to times(1.609344, listOf("میل", "mîl"), listOf("کیلۆم", "کیلۆ", "کیلومی", "kîlom", "km"), "میل" to "کیلۆمەتر", "mîl" to "kîlometre"),
            CommandId.Pounds to times(0.45359237, listOf("پاوند", "پاوەند", "ڕەتڵ", "pawnd", "pound"), listOf("کیلۆ", "kîlo", "kg"), "پاوند" to "کیلۆ", "pawnd" to "kîlo"),
            CommandId.Fahrenheit to Conversion(
                listOf("فەهر", "فارن", "fahr", "fehr"), listOf("سیلیز", "سەنتی", "سانتی", "cels", "santîg"),
                "پلەی فەهرەنهایت" to "پلەی سیلیزی", "pileyên Fahrenheit" to "pileyên Celsius", back = { it * 1.8 + 32 },
            ) { (it - 32) / 1.8 },
            CommandId.Mithqal to times(
                5.0, listOf("مسقاڵ", "مثقاڵ", "misqal"), listOf("گرام", "گەرەم", "gram"), "مسقاڵ" to "گرام", "misqal" to "gram",
                " بە مسقاڵی عێراق، کە ٥ گرامە." to " Bi misqalê Iraqê, ku 5 gram e.",
            ),
            CommandId.Donum to times(
                2500.0, listOf("دۆنم", "donim"), listOf("مەتر", "میتر", "metre"), "دۆنم" to "مەتری چوارگۆشە", "donim" to "metreçargoşe",
                " بە دۆنمی عێراق، کە ٢٥٠٠ مەترە." to " Bi donimê Iraqê, ku 2500 metre ye.",
            ),
        )
    }
}
