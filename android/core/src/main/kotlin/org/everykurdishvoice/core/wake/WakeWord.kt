package org.everykurdishvoice.core.wake

import org.everykurdishvoice.core.Text
import kotlin.math.min
import kotlin.math.sqrt

/** Finds the wake word «برادەر» in live Sorani text and returns what was said after it. Port of iOS `WakeWord`. */
object WakeWord {
    private val forms = listOf("برادەر", "برادەرە")
    /** Letters that start an ending: «برادەرەکەم» is "my friend", not the wake word. */
    private val endingStarts = setOf('ە', 'ی', 'م', 'ت', 'ا', 'ێ')
    private val replacements = listOf("ي" to "ی", "ى" to "ی", "ك" to "ک", "ة" to "ە", "‌" to "", "‍" to "")

    /**
     * The command after the wake word, or null when there is none yet. Live text can show «برادەر» before
     * «ەکەم» arrives, so a wake word that is still the last word only counts once the text is [final].
     */
    fun command(text: String, final: Boolean = false): String? {
        val words = Text.replaceAll(text, replacements).split(Regex("\\s+"))
            .map { it.trim { c -> Text.isPunctuation(c) } }
            .filter { it.isNotEmpty() }
        val wake = forms[0]
        for ((i, word) in words.withIndex()) {
            val next = words.getOrElse(i + 1) { "" }
            var used = 0
            if (close(word)) {
                used = 1
            } else if (next.isNotEmpty() && close(word + next)) { // «برا دەر»
                used = 2
            } else if (word.startsWith(wake) && word.length - wake.length >= 3 && word[wake.length] !in endingStarts) {
                // «برادەربیرم»: glued to the next word.
                return (listOf(word.substring(wake.length)) + words.drop(i + 1)).joinToString(" ")
            }
            if (used > 0 && (i + used < words.size || final)) return words.drop(i + used).joinToString(" ")
        }
        return null
    }

    /** One edit from a wake form, so «برادر» still wakes. A word spelled «برادەر…» must be exact. */
    private fun close(word: String): Boolean {
        if (word.startsWith(forms[0])) return word in forms
        return word.length >= 5 && forms.any { distance(word, it) <= 1 }
    }

    private fun distance(a: String, b: String): Int {
        val row = IntArray(b.length + 1) { it }
        for (i in a.indices) {
            var previous = row[0]
            row[0] = i + 1
            for (j in b.indices) {
                val above = row[j + 1]
                row[j + 1] = min(min(row[j + 1] + 1, row[j] + 1), previous + if (a[i] == b[j]) 0 else 1)
                previous = above
            }
        }
        return row[b.length]
    }
}

/**
 * Lets the speech model run only while there is sound. Feed 16 kHz mono blocks; it returns the blocks for
 * the model, including 0.6 s from before the sound started so the first syllable of «برادەر» isn't cut.
 */
class WakeGate(var threshold: Double = 0.01) {
    private val preRoll = ArrayDeque<ShortArray>()
    private var preRollSamples = 0
    private var quietSamples = 0
    var open = false; private set

    data class Result(val blocks: List<ShortArray>, val segmentEnded: Boolean)

    /** [Result.segmentEnded] is true on the push that closes the gate: finish the model stream then. */
    fun push(block: ShortArray): Result {
        val loud = rms(block) > threshold
        if (open) {
            quietSamples = if (loud) 0 else quietSamples + block.size
            if (quietSamples >= HANGOVER) {
                open = false
                quietSamples = 0
                return Result(listOf(block), true)
            }
            return Result(listOf(block), false)
        }
        preRoll.addLast(block)
        preRollSamples += block.size
        while (preRollSamples - (preRoll.firstOrNull()?.size ?: 0) >= PRE_ROLL_LIMIT) {
            preRollSamples -= preRoll.removeFirst().size
        }
        if (!loud) return Result(emptyList(), false)
        open = true
        val blocks = preRoll.toList()
        preRoll.clear()
        preRollSamples = 0
        return Result(blocks, false)
    }

    companion object {
        const val PRE_ROLL_LIMIT = 9_600 // 0.6 s
        const val HANGOVER = 32_000 // 2 s of quiet closes the gate (older speakers pause)

        fun rms(block: ShortArray): Double {
            if (block.isEmpty()) return 0.0
            val sum = block.fold(0.0) { acc, s -> acc + s.toDouble() * s }
            return sqrt(sum / block.size) / 32_768
        }
    }
}
