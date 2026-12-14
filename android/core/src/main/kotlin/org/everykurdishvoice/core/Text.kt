package org.everykurdishvoice.core

import java.text.Normalizer

/** Small text helpers shared by every module. Match Swift's Character rules closely enough for Kurdish. */
internal object Text {
    private val punctuation = setOf(
        Character.CONNECTOR_PUNCTUATION, Character.DASH_PUNCTUATION, Character.START_PUNCTUATION,
        Character.END_PUNCTUATION, Character.INITIAL_QUOTE_PUNCTUATION, Character.FINAL_QUOTE_PUNCTUATION,
        Character.OTHER_PUNCTUATION,
    ).map { it.toInt() }.toSet()

    fun isPunctuation(c: Char) = Character.getType(c) in punctuation

    /** Splits on spaces and punctuation, dropping empty pieces (Swift's `split`). */
    fun words(text: String, keep: (Char) -> Boolean = { false }): List<String> {
        val out = mutableListOf<String>()
        val current = StringBuilder()
        for (c in text) {
            if ((c.isWhitespace() || isPunctuation(c)) && !keep(c)) {
                if (current.isNotEmpty()) out += current.toString()
                current.clear()
            } else current.append(c)
        }
        if (current.isNotEmpty()) out += current.toString()
        return out
    }

    fun replaceAll(text: String, pairs: List<Pair<String, String>>): String =
        pairs.fold(text) { acc, (from, to) -> acc.replace(from, to) }

    /** "ê" → "e", "ş" → "s": Latin letters without their marks. */
    fun foldLatin(word: String): String =
        Normalizer.normalize(word, Normalizer.Form.NFD).filter { Character.getType(it) != Character.NON_SPACING_MARK.toInt() }

    /** Western digits as Eastern Arabic ones: "12" → "١٢". */
    fun easternDigits(text: String): String =
        text.map { if (it.isDigit()) (0x0660 + it.digitToInt()).toChar() else it }.joinToString("")

    fun isLatinWord(word: String) = word.isNotEmpty() && word.codePointAt(0) < 0x0600
}
