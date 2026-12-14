package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.Text
import java.time.ZonedDateTime

/** KURMANJI: Latin letters. BADINI: Kurmanji in Arabic script. */
enum class Dialect {
    SORANI, KURMANJI, BADINI;

    companion object {
        private val badini = setOf("بیرا", "سەعەت", "سوبەهی", "سپێدێ", "ئەز", "دێ", "ئەڤرۆ", "ئینە")

        /** null when one short word can't tell (Sorani «ئەرێ» is also Badini "yes"). */
        fun of(text: String): Dialect? {
            val words = Text.words(text)
            val first = words.firstOrNull()?.codePointAt(0) ?: return null
            if (first < 0x0600) return if (Character.isAlphabetic(first)) KURMANJI else null
            if (words.size <= 1) return null
            return if ("ڤ" in text || words.any { it in badini }) BADINI else SORANI
        }
    }
}

/**
 * Every reminder reply, in each dialect. `%s` is replaced by the reminder summary or a count.
 * REVIEW: Kurmanji and Badini wording not yet checked by a native speaker.
 */
enum class Phrase(private val sorani: String, private val kurmanji: String, private val badini: String) {
    CONFIRM_SAVE("بیرت دەخەمەوە: %s. ڕاستە؟ بڵێ بەڵێ.", "Ez ê bînim bîra te: %s. Rast e? Bêje erê.", "دێ ئینمە بیرا تە: %s. ڕاستە؟ بێژە ئەرێ."),
    CONFIRM_UPDATE("بیرخستنەوەکە بگۆڕم بۆ: %s؟ بڵێ بەڵێ.", "Bîranînê biguherim bo: %s? Bêje erê.", "بیرئینانێ بگوهۆڕم بۆ: %s؟ بێژە ئەرێ."),
    CONFIRM_CANCEL("ئەم بیرخستنەوەیە بسڕمەوە: %s؟ بڵێ بەڵێ.", "Vê bîranînê jê bibim: %s? Bêje erê.", "ڤێ بیرئینانێ ژێ ببەم: %s؟ بێژە ئەرێ."),
    SCHEDULED("باشە، لە بیرم دەبێت.", "Baş e, ez ê ji bîr nekim.", "باشە، دێ ژ بیر نەکەم."),
    CANCELLED("باشە، بیرخستنەوەکە سڕایەوە.", "Baş e, bîranîn hat jêbirin.", "باشە، بیرئینان هاتە ژێبرن."),
    NOTHING_CHANGED("هیچ نەگۆڕا.", "Tiştek nehat guhertin.", "چ نەهاتە گوهۆڕین."),
    EXPIRED("کاتەکەی بەسەرچوو، هیچ نەگۆڕا.", "Dem derbas bû, tiştek nehat guhertin.", "دەم بۆری، چ نەهاتە گوهۆڕین."),
    ALLOW_NOTIFICATIONS(
        "تکایە لە ڕێکخستنەکانی مۆبایلەکەت ڕێگە بە ئاگادارکردنەوە بدە.",
        "Ji kerema xwe di mîhengên telefonê de destûrê bide agahdariyan.",
        "هیڤیە د ڕێکخستنێن مۆبایلێ دا دەستویرێ بدە ئاگەهداریان.",
    ),
    FUTURE_TIME("ئەو کاتە ڕابردووە. کاتێکی تر بڵێ.", "Ew dem derbas bûye. Demeke din bêje.", "ئەو دەمە بۆریە. دەمەکێ دی بێژە."),
    PAST_TIME("کاتەکەی ڕابردووە", "dem derbas bûye", "دەم بۆریە"),
    TIME_UNCLEAR("کاتەکەم تێنەگەیشت، هیچ نەگۆڕا.", "Min dem fêm nekir, tiştek nehat guhertin.", "من دەم تێنەگەهشت، چ نەهاتە گوهۆڕین."),
    NO_MATCH("بیرخستنەوەیەکی وام نەدۆزییەوە.", "Min bîranînek wisa nedît.", "من بیرئینانەکا وەسا نەدیت."),
    WHICH_NUMBER("کامیان؟ ژمارەکەی بڵێ.", "Kîjan? Hejmarê bêje.", "کیژ؟ ژمارێ بێژە."),
    EDIT_HELP(
        "کاتێکی نوێ بڵێ، بۆ نموونە «سبەی سەعات نۆی بەیانی»، یان «ڕۆژانە»، یان «ناو» و ناوێکی نوێ.",
        "Demeke nû bêje, mînak «sibê saet neh», an «rojane», an «nav» û navekî nû.",
        "دەمەکێ نوو بێژە، بۆ نموونە «سوبەهی سەعەت نەهـ»، یان «ڕۆژانە»، یان «ناڤ» و ناڤەکێ نوو.",
    ),
    NOTIFICATION_TITLE("بیرخستنەوە", "Bîranîn", "بیرئینان"),
    YOUR_REMINDERS("ئەمانە بیرخستنەوەکانتن:", "Ev bîranînên te ne:", "ئەڤە بیرئینانێن تەنە:"),
    NO_REMINDERS("هیچ بیرخستنەوەیەکت نییە.", "Tu bîranînên te tune ne.", "چ بیرئینانێن تە نینن."),
    CONFIRM_CANCEL_ALL(
        "هەموو بیرخستنەوەکانت بسڕمەوە؟ %s دانەن. بڵێ بەڵێ.",
        "Hemû bîranînên te jê bibim? %s hene. Bêje erê.",
        "هەمی بیرئینانێن تە ژێ ببەم؟ %s دانەنە. بێژە ئەرێ.",
    ),
    CANCELLED_ALL("باشە، هەموو بیرخستنەوەکان سڕانەوە.", "Baş e, hemû bîranîn hatin jêbirin.", "باشە، هەمی بیرئینان هاتنە ژێبرن."),
    DUPLICATE("ئەم بیرخستنەوەیەت پێشتر هەیە، دووبارەم نەکردەوە.", "Ev bîranîn jixwe heye, min dubare nekir.", "ئەڤ بیرئینانە یا هەی، من دووبارە نەکر.");

    fun text(dialect: Dialect): String = when (dialect) {
        Dialect.SORANI -> sorani
        Dialect.KURMANJI -> kurmanji
        Dialect.BADINI -> badini
    }

    fun text(dialect: Dialect, value: String): String = text(dialect).replace("%s", value)
}

/** Dates and clock times said the way people say them: «سبەی سەعات ٥ی ئێوارە». */
object KurdishTime {
    private val weekdays = mapOf( // index 0 = Sunday
        Dialect.SORANI to listOf("یەکشەممە", "دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە"),
        Dialect.KURMANJI to listOf("Yekşem", "Duşem", "Sêşem", "Çarşem", "Pêncşem", "În", "Şemî"),
        Dialect.BADINI to listOf("یەکشەمب", "دووشەمب", "سێشەمب", "چارشەمب", "پێنجشەمب", "ئەینی", "شەمبی"),
    )
    private val soraniMonths = listOf(
        "کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم",
    )
    private val kurmanjiMonths = listOf("Çile", "Sibat", "Adar", "Nîsan", "Gulan", "Hezîran", "Tîrmeh", "Tebax", "Îlon", "Cotmeh", "Mijdar", "Berfanbar")

    fun digits(text: String, dialect: Dialect) = if (dialect == Dialect.KURMANJI) text else Text.easternDigits(text)

    private fun weekday(date: ZonedDateTime, dialect: Dialect) = weekdays.getValue(dialect)[date.dayOfWeek.value % 7]

    fun clock(date: ZonedDateTime, dialect: Dialect): String {
        val h12 = if (date.hour % 12 == 0) 12 else date.hour % 12
        val time = digits(if (date.minute == 0) "$h12" else "$h12:${date.minute.toString().padStart(2, '0')}", dialect)
        val part = when (date.hour) {
            in 5..11 -> listOf("بەیانی", "sibehê", "سپێدێ")
            in 12..14 -> listOf("نیوەڕۆ", "nîvro", "نیڤرۆ")
            in 15..19 -> listOf("ئێوارە", "êvarê", "ئێڤارێ")
            else -> listOf("شەو", "şevê", "شەڤێ")
        }
        return when (dialect) {
            Dialect.SORANI -> "سەعات ${time}ی ${part[0]}"
            Dialect.KURMANJI -> "saet $time ${part[1]}"
            Dialect.BADINI -> "سەعەت $time ${part[2]}"
        }
    }

    fun fullDate(date: ZonedDateTime, dialect: Dialect): String {
        val weekday = weekday(date, dialect)
        if (dialect == Dialect.KURMANJI) return "$weekday, ${date.dayOfMonth} ${kurmanjiMonths[date.monthValue - 1]} ${date.year}"
        return "$weekday، " + digits("${date.dayOfMonth}", dialect) + "ی ${soraniMonths[date.monthValue - 1]}ی " + digits("${date.year}", dialect)
    }

    fun `when`(date: ZonedDateTime, frequency: Frequency, dialect: Dialect, now: ZonedDateTime): String {
        val time = clock(date, dialect)
        val weekday = weekday(date, dialect)
        val i = dialect.ordinal
        return when (frequency) {
            Frequency.DAILY -> listOf("هەموو ڕۆژێک", "her roj", "هەمی ڕۆژان")[i] + " " + time
            Frequency.WEEKLY -> listOf("هەموو ${weekday}یەک", "her $weekday", "هەر $weekday")[i] + " " + time
            Frequency.ONCE -> {
                val days = java.time.temporal.ChronoUnit.DAYS.between(now.toLocalDate(), date.withZoneSameInstant(now.zone).toLocalDate())
                val day = when (days) {
                    0L -> listOf("ئەمڕۆ", "îro", "ئەڤرۆ")[i]
                    1L -> listOf("سبەی", "sibê", "سوبەهی")[i]
                    in 2L..6L -> weekday
                    else -> fullDate(date, dialect)
                }
                "$day $time"
            }
        }
    }
}
