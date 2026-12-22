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

    // Kurdish only (port of iOS 40e38ad): a multilingual model once wrote Russian («срачепа») for unclear speech.
    private val kurmanjiLetters = "çÇêÊîÎûÛşŞ".toSet()

    private fun isKurdish(point: Int) = point in 0x20..0x7E || point in 0x0600..0x06FF || point == 0x200C ||
        (point <= 0xFFFF && point.toChar() in kurmanjiLetters)

    /** True when every letter of [piece] can appear in Kurdish: Arabic script, Latin Kurmanji, digits, punctuation. */
    fun canWrite(piece: String): Boolean = piece.codePoints().allMatch(::isKurdish)

    /** Latin letters mean Kurmanji; the first letter decides: "15ê Adarê" too. */
    fun isKurmanji(text: String): Boolean = text.firstOrNull(Char::isLetter)?.let { it.code < 0x0600 } ?: false

    /** One flag per token of a multilingual model's vocabulary; token 0 (the CTC blank) is always allowed. */
    fun allowedTokens(pieces: List<String>): List<Boolean> = pieces.mapIndexed { i, piece -> i == 0 || canWrite(piece) }

    /**
     * Every transcript passes through here before it is shown or acted on: other scripts are dropped
     * and Arabic-keyboard ك and ي become Kurdish ک and ی. The non-joiner stays, as it shapes Sorani words.
     */
    fun transcript(raw: String): String {
        val kept = StringBuilder()
        raw.codePoints().forEach { kept.appendCodePoint(if (isKurdish(it)) it else ' '.code) }
        return kept.toString().replace('ك', 'ک').replace('ي', 'ی').replace('ى', 'ی')
            .replace(Regex(" {2,}"), " ").trim()
    }
}
