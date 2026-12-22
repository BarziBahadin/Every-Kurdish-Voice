package org.everykurdishvoice.core.screen

import java.util.concurrent.atomic.AtomicInteger

/** A shaky second tap must not press the button that just took another's place. Times are milliseconds of one clock. */
class TapGuard(private val shownAt: Long) {
    fun accepts(now: Long) = now - shownAt >= 500
}

/** The first letter of a name, for a person without a photo. null when there is none, as for a bare number. */
fun initial(name: String): String? {
    val i = name.indexOfFirst(Char::isLetter)
    return if (i < 0) null else name[i].uppercase()
}

/** Live text as (settled words, the last word, which can still change). */
fun settled(words: String): Pair<String, String> {
    val text = words.trim()
    val last = text.substringAfterLast(' ')
    return text.removeSuffix(last) to last
}

/** For work that takes a while: only the newest counts. Port of iOS `Newest`, also used as its `Chime.cancel`. */
class Newest {
    private val latest = AtomicInteger()

    /** Starts new work. The answer says whether it is still the newest: ask before using the result. */
    fun next(): () -> Boolean {
        val mine = latest.incrementAndGet()
        return { mine == latest.get() }
    }

    /** Whatever is under way no longer counts. */
    fun drop() { latest.incrementAndGet() }
}

/** What the main screen shows, one at a time. */
enum class Page {
    HOME, LISTENING, WORKING, QUESTION, EDIT, REMINDER, NOT_UNDERSTOOD, DONE, CHECK;

    companion object {
        /**
         * [question]: a yes/no question the edit page isn't about. [choosing]: «کامیان؟», a sheet over the page.
         * [tapped]: a reminder's notification was tapped. A question is never hidden, and [tapped] never replaces one.
         */
        fun of(
            listening: Boolean, working: Boolean, question: Boolean, choosing: Boolean, tapped: Boolean, editing: Boolean,
            heard: String, reply: String, hint: Boolean,
        ) = when {
            listening -> LISTENING
            question -> QUESTION
            editing -> EDIT
            working -> WORKING
            tapped && !choosing -> REMINDER
            hint -> NOT_UNDERSTOOD
            reply.isNotBlank() -> DONE
            heard.isNotBlank() -> CHECK
            else -> HOME
        }
    }
}
