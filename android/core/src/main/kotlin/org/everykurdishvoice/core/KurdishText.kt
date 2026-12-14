package org.everykurdishvoice.core

/**
 * The one place that turns Arabic-keyboard look-alikes into Kurdish letters, for every matcher
 * (calling, wake word, answers, reminders, spoken text). Port of iOS `KurdishText`. Order matters:
 * ه plus a zero-width non-joiner is ە, so that pair is replaced before the joiners are removed; ھ first of all.
 */
object KurdishText {
    private val lookAlikes = listOf(
        "ھ" to "ه", "ه‌" to "ە", "ي" to "ی", "ى" to "ی", "ك" to "ک", "ة" to "ە",
        "‌" to "", "‍" to "", "ـ" to "",
    )

    fun letters(text: String): String = Text.replaceAll(text, lookAlikes)
}
