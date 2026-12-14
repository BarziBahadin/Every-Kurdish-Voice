package org.everykurdishvoice.core

/** The five Kurdish varieties, Sorani first (the default). Port of iOS `KurdishVariety`. */
enum class KurdishVariety(
    /** Shown in Settings, each in its own words. */
    val title: String,
    /** Interface language. Badini uses the Kurmanji interface, as on iOS. */
    val code: String,
) {
    SORANI("سۆرانی", "ckb"),
    KURMANJI("Kurmancî", "kmr"),
    BADINI("بادینی", "kmr"),
    SOUTHERN("کوردیی باشووری", "sdh"),
    HAWRAMI("هەورامی", "hac");

    /** Arabic-script interfaces run right to left; the Kurmanji interface is Latin. */
    val rtl: Boolean get() = code != "kmr"

    companion object {
        /** A saved choice ([name], lower case), or Sorani. */
        fun of(saved: String?): KurdishVariety = entries.firstOrNull { it.name.lowercase() == saved } ?: SORANI
    }
}
