package org.everykurdishvoice.core.wake

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.calling.CallMatcher
import kotlin.math.min
import kotlin.math.sqrt

/** Finds the wake word «برادەر» in live Sorani text and returns what was said after it. Port of iOS `WakeWord`. */
object WakeWord {
    private val forms = listOf("برادەر", "برادەرە")
    /** Letters that start an ending: «برادەرەکەم» is "my friend", not the wake word. */
    private val endingStarts = setOf('ە', 'ی', 'م', 'ت', 'ا', 'ێ')

    /**
     * The command after the wake word, or null when there is none yet. Live text can show «برادەر» before
     * «ەکەم» arrives, so a wake word that is still the last word only counts once the text is [final].
     */
    fun command(text: String, final: Boolean = false): String? {
        val words = KurdishText.letters(text).split(Regex("\\s+"))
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

    internal fun distance(a: String, b: String): Int {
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

    /** With a price for every letter heard as another, and for every letter lost or added. Letters as [Letters.characters] gives them. */
    internal fun distance(a: List<String>, b: List<String>, swap: (String, String) -> Double, drop: (String) -> Double): Double {
        val row = DoubleArray(b.size + 1)
        for (j in b.indices) row[j + 1] = row[j] + drop(b[j])
        for (x in a) {
            var previous = row[0]
            row[0] += drop(x)
            for ((j, y) in b.withIndex()) {
                val above = row[j + 1]
                row[j + 1] = minOf(row[j + 1] + drop(x), row[j] + drop(y), previous + swap(x, y))
                previous = above
            }
        }
        return row[b.size]
    }
}

/**
 * Lets the speech model run only while there is sound, and decides when what was said is complete. Port of iOS `WakeGate`.
 * Feed 16 kHz mono blocks with [push] and give the model's text after every block to [heard]. Each opening is one model pass.
 */
class WakeGate(var threshold: Double = 0.01) {
    sealed class Request {
        abstract val text: String
        /** What followed «برادەر». */
        data class Command(override val text: String) : Request()
        /** A strict yes or no to an open question, without «برادەر». */
        data class Answer(override val text: String) : Request()
    }

    /** [feed]: blocks for the open pass, or a new one. [end]: the pass is over, after [feed]. [next]: the next pass's first blocks. */
    class Step(val feed: List<ShortArray> = emptyList(), val end: End? = null, val next: List<ShortArray> = emptyList())

    /** The end of a pass. After quiet the model may still write its last word ([text] null: finish the stream); otherwise [text] is all of it. */
    class End internal constructor(val text: String?, private val wholeAnswer: Boolean) {
        fun request(final: String, asked: Boolean): Request? {
            val said = text ?: final
            WakeWord.command(said, final = true)?.let { return if (it.isEmpty()) null else Request.Command(it) }
            return if (wholeAnswer && asked && CallMatcher.roomAnswer(said) != null) Request.Answer(said) else null
        }
    }

    var open = false; private set
    private val recent = ArrayDeque<ShortArray>() // the pre-roll while shut, the overlap while open
    private var recentSamples = 0
    private var quietSamples = 0
    private var skip = 0
    private var pass = Pass()

    /** What is known about the open pass. Times are in samples. */
    private class Pass(
        var fresh: Boolean = false, // it began in quiet, not in the middle of someone's talk
        val carried: Int = 0, // audio from before it began
        var fed: Int = carried,
        var asked: Boolean = false, // a question was open when the first word came
    ) {
        var decoded = 0
        var text = ""
        var sinceWord = 0
        var sinceWake: Int? = null
    }

    /** [asked]: a yes/no question is open. */
    fun push(block: ShortArray, asked: Boolean = false): Step {
        if (skip > 0) { skip -= block.size; return Step() }
        val loud = rms(block) > threshold
        val before = recentSamples
        recent.addLast(block)
        recentSamples += block.size
        while (recentSamples - recent.first().size >= if (open) OVERLAP else PRE_ROLL_LIMIT) recentSamples -= recent.removeFirst().size
        if (!open) {
            if (!loud) return Step()
            open = true
            quietSamples = 0
            pass = Pass(fresh = before >= GAP, carried = recentSamples, asked = asked)
            return Step(feed = recent.toList())
        }
        quietSamples = if (loud) 0 else quietSamples + block.size
        pass.fed += block.size
        if (pass.text.isEmpty()) pass.asked = asked
        if (quietSamples >= HANGOVER) {
            open = false
            recent.clear()
            recentSamples = 0
            return Step(feed = listOf(block), end = End(null, pass.fresh && pass.asked))
        }
        val still = pass.text.isNotEmpty() && pass.sinceWord >= STILL
        if (!still && !(pass.sinceWake?.let { it >= LONGEST_COMMAND } ?: (pass.fed >= LIMIT))) return Step(feed = listOf(block))
        val end = End(pass.text, still && pass.fresh && pass.asked)
        pass = Pass(fresh = still, carried = recentSamples, asked = asked)
        return Step(end = end, next = recent.toList())
    }

    /**
     * The model's text so far, after every decoded block of [samples], also when no word changed. Time is counted in
     * decoded audio, so a model that falls behind never ends a command early. One stream per pass on Android (no `FirstWordRace`).
     */
    fun heard(text: String, samples: Int) {
        pass.decoded += samples
        if (text == pass.text) {
            pass.sinceWord += samples
        } else {
            if (pass.text.isEmpty() && pass.decoded >= pass.carried + LATE_WORD) pass.fresh = true
            pass.text = text
            pass.sinceWord = 0
        }
        pass.sinceWake = WakeWord.command(text, final = true)?.let { (pass.sinceWake ?: -samples) + samples }
    }

    /** The app itself is speaking, or just acted on a request: forget the pass, and hear nothing until the echo is gone. */
    fun deafen() {
        open = false
        recent.clear()
        recentSamples = 0
        skip = ECHO
    }

    companion object {
        const val PRE_ROLL_LIMIT = 9_600 // 0.6 s before the sound, so the first syllable of «برادەر» isn't cut
        const val HANGOVER = 48_000 // 3 s of quiet ends a command (owner's rule: older speakers pause)
        const val STILL = 64_000 // the same 3 s in a noisy room: no new words; the model writes up to 1 s late
        const val LIMIT = 320_000 // 20 s without «برادەر»: start a new pass
        const val OVERLAP = 32_000 // 2 s go into both passes, so a wake word on the cut is whole in the next one
        const val LONGEST_COMMAND = 192_000 // 12 s after «برادەر» with a TV that never stops
        const val ECHO = 6_400 // 0.4 s: the app's own voice still in the room
        private const val GAP = 3_200 // 0.2 s of quiet before the first word: nobody was in the middle of a sentence
        private const val LATE_WORD = 24_000 // or 1.5 s without words (the model writes up to 1 s late)

        fun rms(block: ShortArray): Double {
            if (block.isEmpty()) return 0.0
            val sum = block.fold(0.0) { acc, s -> acc + s.toDouble() * s }
            return sqrt(sum / block.size) / 32_768
        }
    }
}
