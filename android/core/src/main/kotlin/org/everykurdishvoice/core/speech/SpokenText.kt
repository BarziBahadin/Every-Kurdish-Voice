package org.everykurdishvoice.core.speech

import java.text.Normalizer

/** The two offline voices. Southern Kurdish and Hawrami use the Sorani voice. */
enum class Voice(val folder: String) { SORANI("sorani"), KURMANJI("kurmanji") }

/** Text preparation for the spoken replies. Port of iOS `Speaker.normalised` and `Speaker.sentences`. */
object SpokenText {
    private val arabic = Regex("\\p{IsArabic}")
    private val soraniPairs = listOf(
        "ۊ" to "وو", "ڎ" to "د", "ۉ" to "و", "ي" to "ی", "ى" to "ی", "ك" to "ک", "ة" to "ە", "ه‌" to "ە",
        "‌" to "", "ـ" to "", "?" to "؟", "," to "،", ";" to "؛",
    )

    /** Kurmanji for Latin script, otherwise Sorani. */
    fun voiceFor(text: String) = if (arabic.containsMatchIn(text)) Voice.SORANI else Voice.KURMANJI

    /** The Sorani voice was trained on decomposed text (ئ is ی plus a hamza mark), so the text is decomposed too. */
    fun normalised(text: String, voice: Voice): String = when (voice) {
        Voice.KURMANJI -> text.lowercase()
        Voice.SORANI -> Normalizer.normalize(soraniPairs.fold(text) { acc, (from, to) -> acc.replace(from, to) }, Normalizer.Form.NFD)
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
