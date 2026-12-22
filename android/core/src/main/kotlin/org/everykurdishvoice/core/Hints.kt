package org.everykurdishvoice.core

import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.speech.SpokenText
import org.everykurdishvoice.core.speech.Voice

/** What the app says when it didn't understand a request, or stopped a recording. Port of iOS `Routing.looksLikeRequest` and `Reply.hint`/`.limit`. */
object Hints {
    /** Verbs that tell the app to do something, as [CallMatcher.loose] leaves them. In Kurdish they end the sentence. */
    private val doIt = setOf(
        "بکەرەوە", "بکەوە", "بکە", "پیشان بدە", "پیشانم بدە", "نیشان بدە", "نیشانم بدە", "دابنێ", "دابخە", "بنێرە", "بنوسە", "بسرەوە", "بگەرێ",
        "بوەستێنە", "هەلکە", "بکوژێنەوە", "لێ بدە", "لێبدە", "بخوێنەوە", "بژمێرە", "بخەرەوە", "بگۆرە", "بدۆزەرەوە", "پێم بلێ",
        "ڤەکە", "بنڤیسە", "نیشا من بدە", "veke", "bike", "nişan bide", "deyne", "bişine", "binivise", "bigere", "bixwine", "rawestine", "vexe", "vemirine", "bibine", "ji min re beje",
    )
    /** How a request to the app starts. */
    private val asking = listOf(
        "تکایە", "دەتوانیت", "دەتوانی", "ئەتوانی", "پێم بلێ", "پیشانم بدە", "نیشانم بدە", "بۆم بکە", "بۆم بکەرەوە", "هیڤیە",
        "ji kerema xwe", "tu dikari", "ji min re beje", "nişani min bide",
    )
    /** Someone else's words, or a greeting to pass on. */
    private val told = setOf("وتی", "وتم", "گوتی", "گوتم", "گۆتی", "گۆت", "دەلێت", "دەلێ", "دەیگوت", "دەیوت", "سلاو", "سەلام", "got", "gotin", "dibeje", "silav")

    /** Nothing matched, but it sounds like a request: then the app hints at «چی بڵێم؟». Short, with the plain "do it" verb at the end. */
    fun looksLikeRequest(text: String): Boolean {
        val words = CallMatcher.words(text).map(CallMatcher::loose)
        if (words.size !in 2..8 || words.any { it in told }) return false
        val said = words.joinToString(" ") + " "
        return asking.any { said.startsWith("$it ") } || (1..3).any { n -> words.takeLast(n).joinToString(" ") in doIt }
    }

    /** It names the button «چی بڵێم؟» as the screen does. Kurmanji not yet checked by a native speaker. */
    fun text(kurmanji: Boolean) =
        if (kurmanji) "Min fêm nekir tu çi dixwazî. «Çi bêjim?» bitikîne." else "تێنەگەیشتم چیت دەوێت. دەست لە «چی بڵێم؟» بدە."

    /** The recording reached its longest length, in [seconds]. */
    fun limit(seconds: Int, kurmanji: Boolean) =
        if (kurmanji) "Piştî ${SpokenText.words(seconds, Voice.KURMANJI)} çirkeyan min rawestand. Heke hîn heye, dîsa biaxive."
        else "دوای ${SpokenText.words(seconds, Voice.SORANI)} چرکە وەستام. ئەگەر ماوتە، دووبارە قسە بکە."
}
