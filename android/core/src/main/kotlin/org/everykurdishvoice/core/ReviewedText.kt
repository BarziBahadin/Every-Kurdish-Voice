package org.everykurdishvoice.core

/**
 * The text on the result screen, and whether «ئەمە ڕاستە» or a saved correction still has something to do.
 * A new recording starts a new one. Port of iOS `ReviewedText`.
 */
class ReviewedText {
    sealed interface Step {
        data object Run : Step
        /** The app has just done this: only its reply is said again. */
        data object SayAgain : Step
        /** Done before a later correction, with the reply it got then. */
        data class Done(val reply: String) : Step
    }

    private var last = ""
    /** The app understood [last], or already said that it is no request. */
    var answered = false
    private val kept = mutableMapOf<String, String>()
    private var earlier: String? = null

    /** [text] is being carried out now. It counts as answered meanwhile, so a second tap does nothing. */
    fun run(text: String) {
        last = key(text)
        answered = true
    }

    /** [last] changed something that stays, such as a note or a timer. */
    fun keep(reply: String) {
        answered = true
        kept[last] = reply
        earlier = reply
    }

    /** Once: what the app did for the text before this correction. */
    fun takeEarlier(): String? = earlier.also { earlier = null }

    fun step(text: String): Step {
        val key = key(text)
        if (key == last && answered) return Step.SayAgain
        return kept[key]?.let(Step::Done) ?: Step.Run
    }

    /** Whether the button helps. [waiting]: the app shows the closest commands for [last], so those are the buttons to tap. */
    fun offers(text: String, waiting: Boolean) = step(text) == Step.Run && !(waiting && key(text) == last)

    private companion object {
        /** The screen may tidy letters and the spaces around punctuation: that is no correction. */
        fun key(text: String) = KurdishText.letters(text)
            .map { if (it.isWhitespace()) " " else if (it.category.code.startsWith("P")) " $it " else "$it" }.joinToString("")
            .split(' ').filter { it.isNotEmpty() }.joinToString(" ")
    }
}
