package org.everykurdishvoice.core

/**
 * Every text of acting on corrected or confirmed text, in one place, copied from iOS (`Reply.saved`, `Reply.earlier`,
 * Localizable «This is correct», «OK, do it», «Edit text»). All need a native speaker. Interface language: Kurmanji (and Badini) or Sorani
 * (Southern and Hawrami use Sorani, as on iOS).
 */
object CorrectionTexts {
    /** Confirmed text that is no request. The screen then shows «چی بڵێم؟». */
    fun saved(kurmanji: Boolean) =
        if (kurmanji) "Baş e, min nivîs tomar kir. Ev ne daxwazek e ku ez dizanim. «Çi bêjim?» bitikîne."
        else "باشە، نووسینەکەم پاشەکەوت کرد. ئەمە داوایەک نییە کە بیزانم. دەست لە «چی بڵێم؟» بدە."

    /** What the app did before the correction: [reply] is what it said then. */
    fun earlier(kurmanji: Boolean, reply: String) = if (kurmanji) "Berî rastkirinê: «$reply»" else "پێش ڕاستکردنەوەکە: «$reply»"

    /** The button that acts on the text as shown. */
    fun thisIsCorrect(kurmanji: Boolean) = if (kurmanji) "Ev rast e" else "ئەمە ڕاستە"

    /** The button that opens the text for correcting. */
    fun edit(kurmanji: Boolean) = if (kurmanji) "Nivîsê biguherîne" else "دەستکاریکردنی دەق"

    /** The button that acts on the corrected text. */
    fun doIt(kurmanji: Boolean) = if (kurmanji) "Baş e, bike" else "باشە، بیکە"
}
