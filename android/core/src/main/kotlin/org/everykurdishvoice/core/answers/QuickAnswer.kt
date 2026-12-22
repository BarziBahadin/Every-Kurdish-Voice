package org.everykurdishvoice.core.answers

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.Phrase
import java.math.BigDecimal
import java.math.RoundingMode
import java.time.ZonedDateTime
import kotlin.math.roundToLong

/** What the app must do after speaking the reply. */
sealed interface Action {
    data class Torch(val on: Boolean) : Action
    data class Brightness(val up: Boolean) : Action
    data object Stop : Action
}

data class Reply(val text: String, val action: Action? = null)

/**
 * Fixed answers for everyday questions: no model, instant and always correct. Port of iOS `QuickAnswer`.
 * Sorani by default; Kurmanji when the question is in Latin script.
 * shortcut: Badini in Arabic script is answered in Sorani; add Badini wording when a speaker can check it.
 */
class QuickAnswer(private val battery: () -> Int? = { null }, private val unlocked: () -> Boolean = { true }) {
    /** The last reply spoken, for «دووبارە». Other features may set it too. */
    var lastReply: String? = null
        set(value) { field = value; saidLocked = !unlocked() }
    private var saidLocked = false

    /** null when the question is not a fixed one. [place] defaults to Erbil for prayer times. */
    fun answer(question: String, now: ZonedDateTime = ZonedDateTime.now(), place: Place? = null): Reply? {
        val reply = peek(question, now, place)
        // "Repeat" itself is not remembered, so a second «دووبارە» still repeats the real reply.
        if (reply != null && reply.action != Action.Stop && !isRepeat(question)) lastReply = reply.text
        return reply
    }

    /** The reply [answer] would give, without remembering it: for routing checks. */
    fun peek(question: String, now: ZonedDateTime = ZonedDateTime.now(), place: Place? = null): Reply? {
        val q = normalize(question)
        val list = q.split(' ').filter { it.isNotEmpty() }
        val words = list.toSet()
        // The Kurmanji recogniser writes Latin letters; a lone "x" is the times sign, not a letter.
        val kurmanji = words.any { w -> w != "x" && w.any { it in 'a'..'z' || it in "çêîşû" } }
        val has = { phrases: List<String> -> phrases.any { it in q } }
        val hasWord = { list: List<String> -> list.any { it in words } }
        // Requests are short; a long sentence or someone else's words are talk.
        if (!isRequest(q, list)) return arithmetic(q)?.let { fixedText(q, list, has, kurmanji, now, place)?.let(::Reply) }
        if (isRepeat(question)) {
            // On a locked phone only what was already said on a locked phone: a list read out before may be private.
            if (lastReply != null && !saidLocked && !unlocked()) return Reply(Phrase.UNLOCK_FIRST.text(if (kurmanji) Dialect.KURMANJI else Dialect.SORANI))
            return Reply(lastReply ?: if (kurmanji) "Min hîn tiştek negotiye." else "هێشتا هیچم نەگوتووە.")
        }
        return command(words.size, has, hasWord, kurmanji) ?: fixedText(q, list, has, kurmanji, now, place)?.let { Reply(it) }
    }

    private fun isRepeat(question: String): Boolean {
        val q = normalize(question)
        val list = q.split(' ').filter { it.isNotEmpty() }
        // «جارەکا دی», "careke din" also mean "once more": only alone or with "say".
        val again = listOf("جارەکا دی", "careke din").any { it in q } && (list.size <= 2 || list.size <= 5 && listOf("بێژ", "bêj").any { it in q })
        return isRequest(q, list) && (again || REPEAT.any { it in q })
    }

    private fun isRequest(q: String, list: List<String>) =
        list.size <= 9 && (list.none { it in REPORTED } || listOf("چیت گوت", "چیت وت", "te çi got").any { it in q })

    private fun command(wordCount: Int, has: (List<String>) -> Boolean, hasWord: (List<String>) -> Boolean, kurmanji: Boolean): Reply? {
        val ok = if (kurmanji) "Baş e." else "باشە."
        if (wordCount <= 3 && (hasWord(listOf("بوەستە", "ڕاوەستە", "راوەستە", "وەستە", "بەسە", "بێدەنگبە", "raweste", "bisekine")) ||
                has(listOf("بێدەنگ بە", "bes e", "bêdeng be")))
        ) {
            return Reply(ok, Action.Stop)
        }
        if (wordCount > 7) return null
        if (has(listOf("چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "flaş", "lampe"))) {
            if (has(listOf("بکوژێنەوە", "بکوژێنە", "بکوژینە", "کوژاندنەوە", "ڤەمرینە", "دابخە", "بگرە", "vemirîne", "bitefîne", "bigire"))) {
                return Reply(if (kurmanji) "Çira hate girtin." else "چراکە کوژایەوە.", Action.Torch(false))
            }
            if (has(listOf("هەڵکە", "هەڵبکە", "هەلکە", "داگیرسێنە", "بکەرەوە", "ڤەکە", "veke", "vêxe", "pêxe"))) {
                return Reply(if (kurmanji) "Çira hate vêxistin." else "چراکە داگیرسا.", Action.Torch(true))
            }
        }
        if (has(listOf("ڕووناکی", "رووناکی", "روناکی", "روناهی", "ڕووناهی", "شاشە", "ronahî", "ronahiy", "ekran"))) {
            // "Brighter" first: «کەمێک زیاتر» (a bit more) contains «کەم» (less).
            if (has(listOf("زیاد", "زیاتر", "ڕووناکتر", "روناکتر", "زێدە", "زیدە", "بەرز", "zêde", "ronîtir", "bilind"))) {
                return Reply(if (kurmanji) "Ekran ronîtir bû." else "شاشەکە ڕووناکتر کرا.", Action.Brightness(true))
            }
            if (hasWord(listOf("کەم", "کێم", "kêm")) || has(listOf("کەمتر", "تاریکتر", "نزم", "tarîtir", "nizm"))) {
                return Reply(if (kurmanji) "Ekran tarîtir bû." else "شاشەکە تاریکتر کرا.", Action.Brightness(false))
            }
        }
        return null
    }

    private fun fixedText(q: String, words: List<String>, has: (List<String>) -> Boolean, kurmanji: Boolean, now: ZonedDateTime, place: Place?): String? {
        if (has(listOf("چی دەتوانیت", "چیت پێدەکرێت", "چی دەزانیت", "چ دەکەیت", "tu dikarî çi", "çi dikarî", "tu çi dizanî"))) {
            return if (kurmanji) "Ez dikarim saet, dîrok, roj, demên nimêjê, bataryayê û hesabên hêsan ji te re bibêjim. " +
                "Herwiha çirayê vêxim, ekranê ronîtir an tarîtir bikim û gotina xwe dubare bikim."
            else "دەتوانم سەعات، بەروار، ڕۆژ، کاتی بانگ، پاتری و حیسابی ئاسانت پێ بڵێم. " +
                "هەروەها چرا هەڵدەکەم، شاشە ڕووناکتر یان تاریکتر دەکەم و قسەکەم دووبارە دەکەمەوە."
        }
        arithmetic(q)?.let { result ->
            if (!result.isFinite()) return if (kurmanji) "Li sifirê nayê parvekirin." else "بە سفر دابەش ناکرێت."
            val text = BigDecimal(result).setScale(2, RoundingMode.HALF_EVEN).stripTrailingZeros().toPlainString()
            return if (kurmanji) "Dike $text." else "دەکاتە ${sorani(text)}."
        }
        if (!asks(words)) return null
        val starts = { nouns: List<String> -> words.any { w -> nouns.any { w.startsWith(it) } } }
        // «بانگ» / "bang" also means "call (someone)": only prayer times when asked when, or a prayer is named.
        if (starts(listOf("نوێژ", "nimêj", "ezan")) ||
            starts(listOf("بانگ", "bang")) && (has(listOf("کەی", "کات", "چەند", "kengî", "çend", "saet", "dem")) || prayerIndex(q) != null)
        ) return prayerAnswer(q, kurmanji, now, place)
        if (has(listOf("پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"))) {
            val level = battery() ?: return null
            return if (kurmanji) "Bataryaya te ji sedî $level e." else "پاترییەکەت لە سەدا ${digits(level)}ی ماوە."
        }
        if (has(listOf("کۆچی", "هیجری", "hicrî", "hîcrî"))) {
            val (day, month, year) = hijri(now.toLocalDate())
            return if (kurmanji) "Îro bi hicrî $day ${HIJRI_MONTHS_KURMANJI[month - 1]} $year e."
            else "ئەمڕۆ بە کۆچی ${digits(day)}ی ${HIJRI_MONTHS[month - 1]}ی ${digits(year)}ە."
        }
        if (has(listOf("کوردی")) && has(listOf("بەروار", "ساڵ")) || has(listOf("dîroka kurdî", "sala kurdî"))) {
            val day = KurdishDate.of(now.toLocalDate())
            val month = KURDISH_MONTHS[day.month - 1]
            return if (kurmanji) "Îro ${day.day} $month, sala kurdî ${day.year} e."
            else "ئەمڕۆ ${digits(day.day)}ی ${month}ی ${digits(day.year)}ی کوردییە."
        }
        val weekday = now.dayOfWeek.value % 7 // 0 = Sunday
        if (has(listOf("چ ڕۆژێکە", "چ ڕۆژە", "کام ڕۆژە", "چ ڕۆژێکی", "çi roj", "kîjan roj"))) {
            return if (kurmanji) "Îro ${KURMANJI_DAYS[weekday]} e." else "ئەمڕۆ ${SORANI_DAYS[weekday]}یە."
        }
        // Own names, as on iOS: CLDR writes «کانونی یەکەم» and «ھەینی»; standard Sorani and the reminders don't.
        if (has(listOf("بەروار", "چەندی مانگە", "مانگی چەندە", "مانگ چەندە", "ئەمڕۆ چەندە", "dîrok", "îro çend"))) {
            return if (kurmanji) "Îro ${KURMANJI_DAYS[weekday]}, ${now.dayOfMonth} ${KURMANJI_MONTHS[now.monthValue - 1]} ${now.year} e."
            else "ئەمڕۆ ${SORANI_DAYS[weekday]}، ${digits(now.dayOfMonth)}ی ${SORANI_MONTHS[now.monthValue - 1]}ی ${digits(now.year)}."
        }
        // «چەند سەعاتێک» is "some hours": the question comes after the clock word.
        val clock = words.indexOfLast { w -> listOf("سەعات", "کاتژمێر", "saet", "seet").any { w.startsWith(it) } }
        val some = clock >= 0 && words.subList(0, clock).any { it == "چەند" || it == "çend" }
        if (clock >= 0 && !some || has(listOf("کات چەندە", "dem çi"))) {
            val time = clock(now.hour, now.minute, kurmanji)
            if (kurmanji) return "Niha saet $time e." // 24-hour: no morning/evening word needed
            val part = when (now.hour) {
                in 5..11 -> "بەیانییە"
                in 12..14 -> "نیوەڕۆیە"
                in 15..19 -> "ئێوارەیە" // same hours as KurdishTime.clock in the reminders
                else -> "شەوە"
            }
            return "ئێستا سەعات ${time}ی $part."
        }
        return null
    }

    private fun prayerAnswer(q: String, kurmanji: Boolean, now: ZonedDateTime, place: Place?): String {
        val times = PrayerTimes.hours(now, place ?: PrayerTimes.ERBIL)
        val at = { hours: Double ->
            val minutes = (hours * 60).roundToLong().toInt()
            clock(minutes / 60 % 24, minutes % 60, kurmanji)
        }
        val names = if (kurmanji) listOf("Sibê", "Nîvro", "Esr", "Êvar", "Şev") else listOf("بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان")
        val suffix = if (place != null) "" else if (kurmanji) " (ji bo Hewlêrê)" else " (بۆ هەولێر)"
        val i = prayerIndex(q)
        if (i != null) {
            return if (kurmanji) "Nimêja ${names[i]} saet ${at(times[i])} e$suffix." else "بانگی ${names[i]} سەعات ${at(times[i])}ە$suffix."
        }
        val list = names.zip(times).joinToString(if (kurmanji) ", " else "، ") { (n, t) -> "$n ${at(t)}" }
        return if (kurmanji) "Demên nimêjê îro$suffix: $list." else "کاتی بانگی ئەمڕۆ$suffix: $list."
    }

    companion object {
        private val REPEAT = listOf(
            "دووبارەی بکە", "دووبارە بیڵێ", "دووبارە بکە", "دوبارە بکە", "دووبارە بێژە", "دوبارە بێژە", "چیت گوت", "چیت وت",
            "جارێکی تر بیڵێ", "جارێکی تر بڵێ", "dubare bike", "dubare bibêje", "te çi got",
        )
        private val REPORTED = setOf("وتی", "گوتی", "گۆت", "گۆتی", "got", "gotin")

        private val QUESTION_WORDS = setOf("کەی", "کەیە", "چی", "چییە", "چیە", "چ", "کام", "کامە", "کامەیە", "کەنگی", "çi", "çiye", "kengî", "kengê", "kîjan")
        private fun isQuestion(word: String) = word in QUESTION_WORDS || listOf("چەند", "چەن", "چقا", "çend", "çiqa").any { word.startsWith(it) }
        private val TELL_ME = setOf("پێم", "بڵێ", "بێژە", "bêje", "bibêje", "بزانم")
        private val STORY = setOf(
            "کرد", "کردم", "کر", "بوو", "بووین", "بووم", "خوێند", "هات", "چوو", "دەکات", "دەکەم", "دەکەن", "دکەت", "دکەم",
            "kir", "bû", "bûn", "hat", "çû", "dike", "dikin", "dikim", "nakim", "nake", "ناکەم", "ناکات", "خوارد", "xwar",
        )
        private val BEFORE_AND_AFTER = setOf("پێش", "دوای", "پاش", "لە", "ل", "پشتی", "بەری", "piştî", "berî", "li", "di", "ji")

        /** The word asked about is in a question, or said alone: «سەعات چەندە», «کاتی بانگ». Otherwise it is only talk about it. */
        private fun asks(words: List<String>): Boolean {
            val question = words.any { isQuestion(it) || it in TELL_ME }
            if (words.any { it in STORY }) return false
            val first = words.firstOrNull()
            if (first == null || first in BEFORE_AND_AFTER) return question
            return question || words.size <= if (first.startsWith("کات") || first.startsWith("dem")) 3 else 2
        }

        /** Words a sum may hold besides numbers and operators. */
        private val SUM_WORDS = setOf("=", "+", "بە", "بکە", "دەکات", "دەکاتە", "دەبێتە", "ئەگەر", "e", "ye", "bi", "ji", "bike", "dike", "dibe", "ئێستا", "تکایە")

        // Order everywhere: dawn, noon, afternoon, sunset, night.
        private val PRAYER_KEYS = listOf(
            listOf("بەیانی", "فەجر", "sibê", "spêde"), listOf("نیوەڕۆ", "nîvro"), listOf("عەسر", "esr", "ikindî"),
            listOf("ئێوارە", "مەغریب", "شێوان", "êvar", "mexrib"), listOf("خەوتنان", "عیشا", "şev", "eşa"),
        )
        private fun prayerIndex(q: String) = PRAYER_KEYS.indexOfFirst { k -> k.any { it in q } }.takeIf { it >= 0 }

        /** Said when the phone has no torch. */
        fun torchFailed(kurmanji: Boolean) = if (kurmanji) "Bibore, çira naxebite." else "ببورە، چراکە کار ناکات."

        /** Said when the screen brightness can't be changed (the app is not on screen). */
        fun brightnessFailed(kurmanji: Boolean) = if (kurmanji) "Bibore, ez nikarim ronahiyê biguherim." else "ببورە، ناتوانم ڕووناکی بگۆڕم."

        /** One step brighter or darker, kept within 5%…100% so the screen never goes black. */
        fun nextBrightness(from: Double, up: Boolean) = (from + if (up) 0.25 else -0.25).coerceIn(0.05, 1.0)

        private val NUMBER_WORDS = mapOf(
            "سفر" to 0.0, "یەک" to 1.0, "دوو" to 2.0, "دو" to 2.0, "سێ" to 3.0, "چوار" to 4.0, "پێنج" to 5.0, "شەش" to 6.0,
            "حەوت" to 7.0, "هەشت" to 8.0, "نۆ" to 9.0, "دە" to 10.0, "یازدە" to 11.0, "دوازدە" to 12.0, "سیازدە" to 13.0,
            "سێزدە" to 13.0, "چواردە" to 14.0, "پازدە" to 15.0, "شازدە" to 16.0, "حەڤدە" to 17.0, "هەڤدە" to 17.0,
            "هەژدە" to 18.0, "نۆزدە" to 19.0, "بیست" to 20.0, "سی" to 30.0, "چل" to 40.0, "پەنجا" to 50.0, "شەست" to 60.0,
            "حەفتا" to 70.0, "هەشتا" to 80.0, "نەوەد" to 90.0, "سەد" to 100.0, "هەزار" to 1000.0,
            "sifir" to 0.0, "yek" to 1.0, "du" to 2.0, "sê" to 3.0, "çar" to 4.0, "pênc" to 5.0, "şeş" to 6.0, "heft" to 7.0,
            "heşt" to 8.0, "neh" to 9.0, "deh" to 10.0, "yazdeh" to 11.0, "diwazdeh" to 12.0, "donzdeh" to 12.0,
            "sêzdeh" to 13.0, "çardeh" to 14.0, "pazdeh" to 15.0, "şazdeh" to 16.0, "hivdeh" to 17.0, "hejdeh" to 18.0,
            "nozdeh" to 19.0, "bîst" to 20.0, "sî" to 30.0, "çil" to 40.0, "pêncî" to 50.0, "şêst" to 60.0, "heftê" to 70.0,
            "heştê" to 80.0, "not" to 90.0, "nod" to 90.0, "sed" to 100.0, "hezar" to 1000.0,
        )
        private val OPERATORS = mapOf(
            "و" to '+', "کۆ" to '+', "زیاد" to '+', "+" to '+', "û" to '+', "zêde" to '+',
            "کەم" to '-', "لێدەرکە" to '-', "-" to '-', "kêm" to '-', "kêmî" to '-',
            "جار" to '×', "جاران" to '×', "×" to '×', "*" to '×', "x" to '×', "car" to '×', "carî" to '×',
            "دابەش" to '÷', "دابەشی" to '÷', "÷" to '÷', "/" to '÷', "parve" to '÷', "dabeş" to '÷',
        )
        private val PLAIN_NUMBER = Regex("""\d+(\.\d+)?""")

        /** «یەک و یەک چەندە؟», "12 × 4 çend e?". Null if not a sum; division by zero gives a non-finite number. */
        fun arithmetic(q: String): Double? {
            if (listOf("چەند", "çend", "=", "دەکات", "dike").none { it in q }) return null
            val spaced = buildString { for (ch in q) if (ch in "+-×*÷/=") append(" $ch ") else append(ch) }
            val numbers = mutableListOf<Double>()
            val ops = mutableListOf<Char>()
            var lastWord: Double? = null
            var pendingAnd = false
            var others = 0
            for (token in spaced.split(' ').filter { it.isNotEmpty() }) {
                val value = NUMBER_WORDS[token] ?: token.takeIf { PLAIN_NUMBER.matches(it) }?.toDouble()
                val op = OPERATORS[token]
                if (value != null) {
                    val isWord = NUMBER_WORDS[token] != null
                    val last = lastWord ?: 0.0
                    if (isWord && last > 0 && !pendingAnd && (value == 100.0 || value == 1000.0) && value > last && numbers.size == ops.size + 1) {
                        numbers[numbers.size - 1] *= value // «دوو سەد» = 200
                    } else if (isWord && pendingAnd && last >= 20 && last % 10 == 0.0 && value < last) {
                        numbers[numbers.size - 1] += value; ops.removeAt(ops.size - 1) // «بیست و پێنج» = 25
                    } else if (numbers.size == ops.size) {
                        numbers += value
                    } else return null
                    lastWord = if (isWord) value else null
                    pendingAnd = false
                } else if (op != null && numbers.size == ops.size + 1) {
                    ops += op
                    pendingAnd = op == '+' && (token == "و" || token == "û")
                } else if (token !in SUM_WORDS && !isQuestion(token) && token !in TELL_ME) {
                    others++
                }
            }
            // «سێ کوڕ و دوو کچم هەیە»: numbers of something are no sum.
            if (ops.isEmpty() || numbers.size != ops.size + 1 || others > 0) return null
            // × and ÷ before + and -.
            val terms = mutableListOf(numbers[0])
            val signs = mutableListOf<Char>()
            for ((op, n) in ops.zip(numbers.drop(1))) {
                when (op) {
                    '×' -> terms[terms.size - 1] *= n
                    '÷' -> terms[terms.size - 1] /= n
                    else -> { terms += n; signs += op }
                }
            }
            var total = terms[0]
            for ((sign, n) in signs.zip(terms.drop(1))) total += if (sign == '+') n else -n
            return total
        }

        private val SORANI_DAYS = listOf("یەکشەممە", "دووشەممە", "سێشەممە", "چوارشەممە", "پێنجشەممە", "هەینی", "شەممە")
        private val SORANI_MONTHS = listOf(
            "کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم",
        )
        private val KURMANJI_DAYS = listOf("yekşem", "duşem", "sêşem", "çarşem", "pêncşem", "în", "şemî")
        private val KURMANJI_MONTHS = listOf("Çile", "Sibat", "Adar", "Nîsan", "Gulan", "Hezîran", "Tîrmeh", "Tebax", "Îlon", "Cotmeh", "Mijdar", "Kanûn")
        private val HIJRI_MONTHS = listOf(
            "موحەڕەم", "سەفەر", "ڕەبیعی یەکەم", "ڕەبیعی دووەم", "جەمادی یەکەم", "جەمادی دووەم", "ڕەجەب", "شەعبان", "ڕەمەزان", "شەوال", "زولقەعدە", "زولحیججە",
        )
        private val HIJRI_MONTHS_KURMANJI = listOf(
            "Muherem", "Sefer", "Rebîulewel", "Rebîulaxir", "Cemaziyelewel", "Cemaziyelaxir", "Receb", "Şeban", "Remezan", "Şewal", "Zîlqede", "Zîlhicce",
        )
        internal val KURDISH_MONTHS = listOf(
            "خاکەلێوە", "بانەمەڕ", "جۆزەردان", "پووشپەڕ", "گەلاوێژ", "خەرمانان", "ڕەزبەر", "گەڵاڕێزان", "سەرماوەز", "بەفرانبار", "ڕێبەندان", "ڕەشەمە",
        )

        private fun normalize(text: String): String = KurdishText.letters(text.lowercase()).map { ch ->
            when (ch) {
                in '٠'..'٩' -> '0' + (ch - '٠')
                in '۰'..'۹' -> '0' + (ch - '۰')
                '٫' -> '.' // Kurdish decimal mark: «٢٫٥»
                '؟', '?', '،', ',', '!' -> ' '
                else -> ch
            }
        }.joinToString("")

        /** Sorani: "h:mm" in 12-hour time with Eastern digits. Kurmanji: "HH:mm", 24-hour. */
        private fun clock(hour: Int, minute: Int, kurmanji: Boolean): String {
            val mm = minute.toString().padStart(2, '0')
            if (kurmanji) return "${hour.toString().padStart(2, '0')}:$mm"
            return Text.easternDigits("${if (hour % 12 == 0) 12 else hour % 12}:$mm")
        }

        private fun digits(n: Int) = Text.easternDigits(n.toString())
        private fun sorani(ascii: String) = Text.easternDigits(ascii).replace('.', '٫')
    }
}
