package org.everykurdishvoice.core.answers

import org.everykurdishvoice.core.Text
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
class QuickAnswer(private val battery: () -> Int? = { null }) {
    /** The last reply spoken, for «دووبارە». Other features may set it too. */
    var lastReply: String? = null

    /** null when the question is not a fixed one. [place] defaults to Erbil for prayer times. */
    fun answer(question: String, now: ZonedDateTime = ZonedDateTime.now(), place: Place? = null): Reply? {
        val q = normalize(question)
        val kurmanji = q.any { (it in 'a'..'z' && it != 'x') || it in "çêîşû" }
        val has = { words: List<String> -> words.any { it in q } }
        val wordCount = q.split(' ').count { it.isNotEmpty() }
        if (wordCount <= 4 && has(listOf("دووبارە", "دوبارە", "چیت گوت", "چیت وت", "جارێکی تر بیڵێ", "جارەکا دی", "dubare", "careke din", "te çi got"))) {
            return Reply(lastReply ?: if (kurmanji) "Min hîn tiştek negotiye." else "هێشتا هیچم نەگوتووە.")
        }
        val reply = command(q, wordCount, has, kurmanji) ?: fixedText(q, has, kurmanji, now, place)?.let { Reply(it) }
        if (reply != null && reply.action != Action.Stop) lastReply = reply.text
        return reply
    }

    private fun command(q: String, wordCount: Int, has: (List<String>) -> Boolean, kurmanji: Boolean): Reply? {
        val ok = if (kurmanji) "Baş e." else "باشە."
        if (wordCount <= 3 && has(listOf("بوەستە", "ڕاوەستە", "راوەستە", "وەستە", "بەسە", "بێدەنگ بە", "بێدەنگبە", "raweste", "bisekine", "bes e", "bêdeng be"))) {
            return Reply(ok, Action.Stop)
        }
        if (has(listOf("چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "flaş", "lampe"))) {
            if (has(listOf("بکوژێنەوە", "بکوژێنە", "بکوژینە", "کوژاندنەوە", "ڤەمرینە", "دابخە", "بگرە", "vemirîne", "bitefîne", "bigire"))) {
                return Reply(if (kurmanji) "Çira hate girtin." else "چراکە کوژایەوە.", Action.Torch(false))
            }
            if (has(listOf("هەڵکە", "هەڵبکە", "هەلکە", "داگیرسێنە", "بکەرەوە", "ڤەکە", "veke", "vêxe", "pêxe"))) {
                return Reply(if (kurmanji) "Çira hate vêxistin." else "چراکە داگیرسا.", Action.Torch(true))
            }
        }
        if (has(listOf("ڕووناکی", "رووناکی", "روناکی", "روناهی", "ڕووناهی", "شاشە", "ronahî", "ronahiy", "ekran"))) {
            if (has(listOf("زیاد", "ڕووناکتر", "روناکتر", "زێدە", "زیدە", "بەرز", "zêde", "ronîtir", "bilind"))) {
                return Reply(if (kurmanji) "Ekran ronîtir bû." else "شاشەکە ڕووناکتر کرا.", Action.Brightness(true))
            }
            if (has(listOf("کەم", "کێم", "تاریکتر", "نزم", "kêm", "tarîtir", "nizm"))) {
                return Reply(if (kurmanji) "Ekran tarîtir bû." else "شاشەکە تاریکتر کرا.", Action.Brightness(false))
            }
        }
        return null
    }

    private fun fixedText(q: String, has: (List<String>) -> Boolean, kurmanji: Boolean, now: ZonedDateTime, place: Place?): String? {
        if (has(listOf("چی دەتوانیت", "چیت پێدەکرێت", "چی دەزانیت", "چ دەکەیت", "یارمەتیم بدە", "tu dikarî çi", "çi dikarî", "tu çi dizanî"))) {
            return if (kurmanji) "Ez dikarim saet, dîrok, roj, demên nimêjê, bataryayê û hesabên hêsan ji te re bibêjim."
            else "دەتوانم کاتژمێر، بەروار، ڕۆژ، کاتی بانگ، پاتری و حیسابی ئاسانت پێ بڵێم."
        }
        if (has(listOf("بانگ", "نوێژ", "nimêj", "bang", "ezan"))) return prayerAnswer(q, kurmanji, now, place)
        if (has(listOf("پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"))) {
            val level = battery() ?: return null
            return if (kurmanji) "Bataryaya te ji sedî $level e." else "پاترییەکەت لە سەدا ${digits(level)}ی ماوە."
        }
        arithmetic(q)?.let { result ->
            if (result.isEmpty()) return if (kurmanji) "Li sifirê nayê parvekirin." else "بە سفر دابەش ناکرێت."
            return if (kurmanji) "Dike $result." else "دەکاتە ${sorani(result)}."
        }
        if (has(listOf("کۆچی", "هیجری", "مانگی")) && has(listOf("بەروار", "چەندە", "چەندی")) || has(listOf("hicrî", "hîcrî"))) {
            val (day, month, year) = hijri(now.toLocalDate())
            return if (kurmanji) "Îro bi hicrî $day ${HIJRI_MONTHS_KURMANJI[month - 1]} $year e."
            else "ئەمڕۆ بە کۆچی ${digits(day)}ی ${HIJRI_MONTHS[month - 1]}ی ${digits(year)}ە."
        }
        if (has(listOf("کوردی")) && has(listOf("بەروار", "ساڵ", "چەندە", "چەندی")) || has(listOf("dîroka kurdî", "bi kurdî"))) {
            val day = KurdishDate.of(now.toLocalDate())
            val month = KURDISH_MONTHS[day.month - 1]
            return if (kurmanji) "Îro ${day.day} $month, sala kurdî ${day.year} e."
            else "ئەمڕۆ ${digits(day.day)}ی ${month}ی ${digits(day.year)}ی کوردییە."
        }
        val weekday = now.dayOfWeek.value % 7 // 0 = Sunday
        if (has(listOf("چ ڕۆژێکە", "چ ڕۆژە", "کام ڕۆژە", "چ ڕۆژێکی", "çi roj", "kîjan roj"))) {
            return if (kurmanji) "Îro ${KURMANJI_DAYS[weekday]} e." else "ئەمڕۆ ${SORANI_DAYS[weekday]}یە."
        }
        if (has(listOf("بەروار", "چەندی مانگە", "ئەمڕۆ چەندە", "dîrok", "îro çend"))) {
            return if (kurmanji) "Îro ${KURMANJI_DAYS[weekday]}, ${now.dayOfMonth} ${KURMANJI_MONTHS[now.monthValue - 1]} ${now.year} e."
            else "ئەمڕۆ ${SORANI_DAYS[weekday]}، ${digits(now.dayOfMonth)} ${SORANI_MONTHS[now.monthValue - 1]} ${digits(now.year)}."
        }
        if (has(listOf("سەعات", "کاتژمێر", "کات چەندە", "saet", "seet", "dem çi"))) {
            val time = clock(now.hour, now.minute, kurmanji)
            if (kurmanji) return "Niha saet $time e."
            val part = when (now.hour) {
                in 5..11 -> "بەیانییە"
                in 12..14 -> "نیوەڕۆیە"
                in 15..18 -> "ئێوارەیە"
                else -> "شەوە"
            }
            return "ئێستا کاتژمێر ${time}ی $part."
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
        val keys = listOf(
            listOf("بەیانی", "فەجر", "sibê", "spêde"), listOf("نیوەڕۆ", "nîvro"), listOf("عەسر", "esr", "ikindî"),
            listOf("ئێوارە", "مەغریب", "شێوان", "êvar", "mexrib"), listOf("خەوتنان", "عیشا", "şev", "eşa"),
        )
        val suffix = if (place != null) "" else if (kurmanji) " (ji bo Hewlêrê)" else " (بۆ هەولێر)"
        val i = keys.indexOfFirst { k -> k.any { it in q } }
        if (i >= 0) {
            return if (kurmanji) "Nimêja ${names[i]} saet ${at(times[i])} e$suffix." else "بانگی ${names[i]} کاتژمێر ${at(times[i])}ە$suffix."
        }
        val list = names.zip(times).joinToString(if (kurmanji) ", " else "، ") { (n, t) -> "$n ${at(t)}" }
        return if (kurmanji) "Demên nimêjê îro$suffix: $list." else "کاتی بانگی ئەمڕۆ$suffix: $list."
    }

    companion object {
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

        /** «یەک و یەک چەندە؟», "12 × 4 çend e?". The result as text, null if not a sum, "" for division by zero. */
        fun arithmetic(q: String): String? {
            if (listOf("چەند", "çend", "=", "دەکات", "dike").none { it in q }) return null
            val spaced = buildString { for (ch in q) if (ch in "+-×*÷/=") append(" $ch ") else append(ch) }
            val numbers = mutableListOf<Double>()
            val ops = mutableListOf<Char>()
            var lastWord: Double? = null
            var pendingAnd = false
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
                }
            }
            if (ops.isEmpty() || numbers.size != ops.size + 1) return null
            // × and ÷ before + and -.
            val terms = mutableListOf(numbers[0])
            val signs = mutableListOf<Char>()
            for ((op, n) in ops.zip(numbers.drop(1))) {
                when (op) {
                    '×' -> terms[terms.size - 1] *= n
                    '÷' -> { if (n == 0.0) return ""; terms[terms.size - 1] /= n }
                    else -> { terms += n; signs += op }
                }
            }
            var total = terms[0]
            for ((sign, n) in signs.zip(terms.drop(1))) total += if (sign == '+') n else -n
            return BigDecimal(total).setScale(2, RoundingMode.HALF_EVEN).stripTrailingZeros().toPlainString()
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
        private val KURDISH_MONTHS = listOf(
            "خاکەلێوە", "بانەمەڕ", "جۆزەردان", "پووشپەڕ", "گەلاوێژ", "خەرمانان", "ڕەزبەر", "گەڵاڕێزان", "سەرماوەز", "بەفرانبار", "ڕێبەندان", "ڕەشەمە",
        )

        private fun normalize(text: String): String = text.lowercase().map { ch ->
            when (ch) {
                in '٠'..'٩' -> '0' + (ch - '٠')
                in '۰'..'۹' -> '0' + (ch - '۰')
                'ك' -> 'ک'
                'ي', 'ى' -> 'ی'
                'ة' -> 'ە'
                '؟', '?', '،', ',', '.', '!' -> ' '
                else -> ch
            }
        }.joinToString("")

        /** "h:mm" in 12-hour time; Eastern digits for Sorani. */
        private fun clock(hour: Int, minute: Int, kurmanji: Boolean): String {
            val h = if (hour % 12 == 0) 12 else hour % 12
            val text = "$h:${minute.toString().padStart(2, '0')}"
            return if (kurmanji) text else Text.easternDigits(text)
        }

        private fun digits(n: Int) = Text.easternDigits(n.toString())
        private fun sorani(ascii: String) = Text.easternDigits(ascii).replace('.', '٫')
    }
}
