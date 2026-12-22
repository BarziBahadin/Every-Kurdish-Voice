package org.everykurdishvoice.core.calling

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text

/** Pure Kurdish matching for calls. Port of iOS `CallMatcher` (Calling.swift). */
object CallMatcher {
    val whatsAppWords = listOf("واتساپ", "واتسئاپ", "وەتساپ", "واتس", "whatsapp", "watsap", "wetsap", "wats")

    /** Words that mean "call" in Sorani, Kurmanji (both scripts), Hawrami and Southern Kurdish. */
    val callWords = listOf(
        "پەیوەندی", "تەلەفۆن", "تەلیفۆن", "زەنگ", "بانگ", "telefon", "têlefon", "zeng", "bigere", "lêxe", "lêde", "گازی", "gazî",
    ) + whatsAppWords

    /** Family words. The first entry is said back; the rest are dialect forms and names a contact may be saved under. */
    val relations: List<List<String>> = listOf(
        listOf("دایک", "دایە", "دەیک", "دێ", "دیا", "دالگ", "dayik", "dayk", "dê", "diya", "daye", "mum", "mom", "mama", "mother"),
        listOf("باوک", "باب", "بابە", "باوە", "bav", "bab", "babe", "baba", "dad", "father"),
        listOf("کوڕ", "کور", "kur", "son"),
        listOf("کچ", "keç", "kiç", "daughter"),
        listOf("خوشک", "خویشک", "خوەیشک", "دادە", "xwişk", "xwîşk", "xweh", "dade", "sister"),
        listOf("برا", "کاک", "bira", "kak", "brother"),
        listOf("نەوە", "nevî", "grandson", "granddaughter"),
        listOf("دراوسێ", "جیران", "cîran", "neighbour", "neighbor"),
        listOf("باپیر", "bapîr", "grandpa", "grandfather"),
        listOf("داپیر", "نەنە", "dapîr", "nene", "grandma", "grandmother"),
        listOf("مام", "ئاپ", "apo", "uncle"),
        listOf("خاڵ", "خاڵۆ", "خال", "xal", "xalo"),
        listOf("پوور", "پور", "مەت", "met", "metê", "aunt"),
        // «خێزان», «هاوسەر», hevser mean "spouse": the user's gender picks wife or husband.
        listOf("ژن", "خێزان", "هاوسەر", "jin", "hevser", "wife"),
        listOf("مێرد", "خێزان", "هاوسەر", "mêr", "hevser", "husband"),
    )

    const val EMERGENCY_NUMBER = "112"

    /** Spoken digits: Sorani, Kurmanji (both scripts). Index is the digit. */
    private val digitWords = listOf(
        listOf("سفر", "صفر", "sifir", "sifr"), listOf("یەک", "yek"), listOf("دوو", "دو", "du", "dû"), listOf("سێ", "sê"),
        listOf("چوار", "چار", "çar"), listOf("پێنج", "pênc"), listOf("شەش", "şeş"), listOf("حەوت", "حەفت", "heft"),
        listOf("هەشت", "heşt"), listOf("نۆ", "نەه", "neh"),
    )

    /** Endings a family word or name may carry: «دایکم», «دایکمەوە», «کوڕەکەم», "bavê", «برایێ». */
    internal val endings = setOf(
        "", "م", "ت", "ی", "ە", "ەم", "مان", "تان", "یان", "ەکە", "ەکەم", "ەکەت", "ەکەی", "ەکەمان",
        "ەوە", "مەوە", "تەوە", "یەوە", "ەکەوە", "ەکەمەوە", "مانەوە",
        "کە", "کەم", "کەت", "کەی", "کەمان", "کەوە", "کەمەوە",
        "ا", "ێ", "یێ", "یا", "a", "ê", "ya", "yê", "m",
    )

    internal val yesWords = setOf(
        "بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئا", "ئەرێ", "ئەڕێ", "ها", "هە", "ئێ", "باشە", "تەواو", "تەمام",
        "erê", "ere", "belê", "beli", "ê", "temam", "baş", "yes", "ok", "okay",
    )
    internal val noWords = setOf(
        "نەخێر", "نەخیر", "نا", "نەء", "نەع", "نابێ", "نابێت", "مەکە", "مەکەرە", "بەسە", "واز", "نامەوێت", "نامەوێ",
        "پاشگەزبوومەوە", "هەڵیوەشێنەوە", "بیوەستێنە", "na", "nexêr", "nexer", "neke", "betal", "naxwazim", "no", "cancel", "stop",
    )

    /** What may follow a yes. Anything else is talk that happens to start with «باشە» or «ئەرێ». */
    private val withYes = setOf(
        "بکە", "بیکە", "بکەن", "بیکەن", "bike", "bikin", "e", "ە", "بە", "بۆ", "بۆی", "ب", "پێوە", "پێی", "لێ", "لێبدە", "لێدە", "بدە",
        "lê", "jê", "re", "wî", "wê", "bi", "bide", "تکایە", "kerema", "ji", "xwe", "زوو", "خێرا", "zû", "ئێستا", "نوکە", "niha", "دەی", "de",
        "دایبنێ", "دابنێ", "دانێ", "بیسڕەوە", "بسڕەوە", "بینێرە", "بنێرە", "deyne", "bişîne", "ڕاستە", "وایە", "rast", "دەمەوێت", "dixwazim", "دخوازم",
    )

    fun normalize(text: String): String = KurdishText.letters(text.lowercase())

    fun words(text: String): List<String> = Text.words(normalize(text))

    /** True when [word] is [root] plus an allowed ending, so «برادەر» (the wake word) is not «برا». */
    fun word(word: String, isRoot: String): Boolean =
        word.startsWith(isRoot) && word.removePrefix(isRoot) in endings

    fun isCall(text: String): Boolean {
        if (isReminder(text)) return false
        val said = words(text).filter { w -> callWords.any { w.startsWith(normalize(it)) } }
        // «بانگ» is also the call to prayer («بانگی ئێوارە»): it counts only with a person or number.
        if (said.isNotEmpty() && said.all { it.startsWith("بانگ") }) return role(text) != null || number(text) != null
        return said.isNotEmpty()
    }

    /** A reminder sentence belongs to Reminders, even if it mentions phoning or helping someone. */
    private val reminderWords = listOf("بیرم بخەرەوە", "بیرم بێنەرەوە", "بیرم بهێنەرەوە", "ئاگادارم بکەرەوە", "bîne bîra", "bîra min", "بینە بیرا")

    fun isReminder(text: String): Boolean {
        val said = words(text).joinToString(" ")
        return reminderWords.any { normalize(it) in said }
    }

    // Help. When in doubt it asks: a wrong question costs a «نەخێر», a missed cry can cost a life.
    // The word lists are written as [loose] leaves them: ر for ڕ, ل for ڵ, one و, Latin e i u without a hat.

    /** Help nouns, as prefixes: Sorani, Kurmanji, Badini. */
    private val helpNouns = listOf("یارمەتی", "هاوکاری", "هاریکاری", "ئالیکاری", "alikar", "arikari")
    private val cryNouns = listOf("فریا", "هاوار", "هەوار", "hawar", "hewar", "imdat", "ئیمدات")
    private val ambulanceNouns = listOf("ئیسعاف", "ئەمبولانس", "ambulans")
    /** "I fell": Sorani, Kurmanji, Badini, Southern Kurdish. */
    private val iFell = setOf(
        "کەوتوم", "کەوتومە", "کەوتومەتە", "کەوتم", "کەوتمە", "کەفتم", "کەفتوم", "کەفتیم", "کەفتیمە", "کەفتمە",
        "کەتم", "کەتیم", "کەتیمە", "کەتمە", "ketim", "ketime",
    )
    /** "has fallen": counts only for a family member. */
    private val hasFallen = setOf("کەوتوە", "کەوتوەتە", "کەفتوە", "کەفتیە", "کەتیە", "ketiye")
    private val fell = setOf("کەوت", "کەفت", "کەت", "ket")
    /** The word before "fell" that makes it something else: late, asleep, on the way, agreed, succeeded, failed an exam. */
    private val notFellBefore = setOf(
        "دوا", "وەدوا", "پاش", "پیش", "پێش", "رێک", "رێ", "دەر", "سەر", "وەسەر", "لێ", "کار", "بیر", "چاو", "بەر", "درەنگ", "دور", "خۆی",
        "re", "der", "ser", "pas", "paş", "pes", "dereng", "lihev", "hev", "xewe",
    )
    private val notFellAfter = setOf("رێ", "خەو", "خەوێ", "بیر", "دوای", "re", "xewe", "xew", "evine", "esqa", "eşqa", "pey", "bira", "hundir")
    /** "do it", said to someone: always a cry for help after a help noun. */
    private val doIt = setOf(
        "بدە", "بدەن", "بکە", "بکەن", "کەون", "کەوە", "بکەون", "بکەوە", "بکەڤن", "بنێرە", "بنێرن", "بخوازە", "بخوازن", "بینە", "بینن",
        "bike", "bikin", "bide", "bidin", "bisine", "bişine", "bişinin", "were", "werin",
    )
    private val need = setOf(
        "پێویستم", "پێویستمان", "پێویستە", "دەوێت", "دەوێ", "ئەوێ", "دەمەوێت", "دەمەوێ", "لازم", "لازمە", "دڤێت", "دخوازم", "دخازم",
        "lazim", "pewist", "hewce", "hewceyi", "dixwazim", "dive", "پێدڤی", "پێدڤیە", "pedivi", "hewcedariya", "pewistiya", "pewisti",
    )
    private val refuse = setOf(
        "مەدە", "مەدەن", "نەدە", "مەکە", "مەکەن", "نەکە", "نەکەن", "مەکەون", "مەکەوە", "نییە", "نیە", "ناوێت", "ناوێ", "نەڤێت", "ناڤێت",
        "ناخوازم", "ناخازم", "نادات", "نادەن", "ناکات", "ناکەن", "ناکەت", "نەدا", "نەکرد", "نەکر", "neda", "nekir", "neke", "nekin", "nede", "nedin",
        "naxwazim", "nine", "nake", "nakin", "nave",
    )
    /** Someone helps, helped or shouted: a story, not a cry. */
    private val told = setOf(
        "دا", "دام", "داین", "دایان", "داوە", "دەدات", "دەدا", "دەدەن", "دەدەم", "ئەدەم", "بدەم", "بدەین", "دەدەین",
        "کرد", "کردم", "کردین", "کردیان", "کردوە", "دەکات", "دەکا", "دەکەن", "دەکەم", "دەکرد", "بکەم",
        "کر", "کرن", "دکەت", "دکەن", "دکەم", "kir", "kirin", "dike", "dikin", "dikim", "bikim", "da", "dan",
        "کەوتم", "کەوتین", "ناکەوم", "ناکەوین", "نەکەوتم", "نەکەوتین", "دەکەوم", "دەکەوین", "بکەوم", "بکەوین",
        "هات", "هاتن", "بینی", "بینیم", "رۆیشت", "رۆی", "کار", "بو", "bu", "hat", "hatin", "dit", "cu", "çu", "kar", "dixebite",
    )
    /** Only these end a story about helping someone the app doesn't know: «یارمەتی پیاوەکەم دا». */
    private val gave = setOf(
        "دا", "دەدات", "دەدەن", "دەکات", "دەکەن", "dike", "dikin", "داوە", "دەدەم", "بدەم", "ئەدەم", "کر", "دکەم", "بکەم", "kir", "dikim", "bikim",
        "کەوتم", "کەوتین", "نەکەوتم", "نەکەوتین", "ناکەوم", "بکەوم", "دەکەوم",
    )
    private val longAgo = setOf(
        "دوێنێ", "دوێکە", "دوهی", "پێرێ", "پار", "پێرار", "کاتێک", "رابردو", "پێشو", "جارێک", "رۆژەی",
        "duh", "duhi", "do", "per", "par", "gava", "dema", "care", "carek",
    )
    private val thanks = setOf("سوپاس", "سوپاست", "دەستخۆش", "سپاس", "spas")
    private val you = setOf("تۆ", "تە", "هەوە", "ئێوە", "te", "we")
    private val linking = setOf("من", "مە", "خۆ", "بۆ", "زۆر", "زو", "min", "me", "xwe", "ji", "re", "bo", "zu")
    private val reported = setOf("وتی", "گوتی", "گۆتی", "وتم", "گوتم", "گۆت", "got", "دەلێت", "دەلێ", "dibeje", "دبێژیت")

    fun loose(word: String) = listOf("ڕ" to "ر", "ڵ" to "ل", "وو" to "و", "ê" to "e", "î" to "i", "û" to "u")
        .fold(word) { w, (from, to) -> w.replace(from, to) }

    private enum class Help { NONE, LIKELY, CLEAR }

    fun isHelp(text: String): Boolean = help(text) != Help.NONE

    /** Help that opens the Help question. "Help me call my son" is a call to the son instead. */
    fun asksForHelp(text: String): Boolean = isHelp(text) && !helpToCall(text)

    /** Said again while the Help question is open, it calls: so only words that can't be ordinary talk. */
    fun isClearHelp(text: String): Boolean {
        val said = words(text).map(::loose)
        return help(text) == Help.CLEAR && said.none { it in refuse || it in reported } && words(text).none { it in noWords }
    }

    private fun help(text: String): Help {
        if (isReminder(text)) return Help.NONE
        val raw = words(text)
        val said = raw.map(::loose)
        return said.indices.maxOfOrNull { help(said, raw, it) } ?: Help.NONE
    }

    /** What the word at [i] says about help, judged by the words around it. */
    private fun help(said: List<String>, raw: List<String>, i: Int): Help {
        val word = said[i]
        val before = said.subList(0, i)
        val after = said.subList(i + 1, said.size)
        fun starts(nouns: List<String>) = nouns.any { word.startsWith(it) }
        fun family(range: IntRange) = range.any { role(raw[it]) != null }
        fun String?.startsWithAny(vararg prefixes: String) = this != null && prefixes.any { this.startsWith(it) }
        val past = before.any { it in longAgo } ||
            (before.any { it in setOf("پێش", "beri", "بەری") } && before.any { it.startsWithAny("رۆژ", "هەفتە", "مانگ", "سال", "roj", "hefte", "meh", "sal") })

        // Fallen, or can't get up or breathe.
        if (word in iFell || word in hasFallen || word in fell) {
            val exam = before.lastOrNull().startsWithAny("تاقیکردنەو", "ئیمتیحان", "imtihan")
            val caught = before.any { it == "فریا" || it == "فریای" } && before.none { it in doIt } // "I caught the bus"
            if (past || exam || caught || before.lastOrNull()?.let { it in notFellBefore } == true ||
                after.firstOrNull()?.let { it in notFellAfter } == true || after.take(2).any { it.startsWith("دوای") }
            ) return Help.NONE
            if (word in iFell) { // "ez ketim malê" is also "I went into the house"
                val down = after.firstOrNull()?.startsWithAny("erd", "ئەرد", "خوار", "زەوی") ?: true
                return if (down && said.size <= 4) Help.CLEAR else Help.LIKELY
            }
            val ill = before.lastOrNull().startsWithAny("نەخۆش", "nexwes", "nexweş")
            val seen = before.any { it.startsWith("چاو") } // "I saw Mum"
            return if (!ill && !seen && family(0 until i) && (word in hasFallen || after.isEmpty())) Help.LIKELY else Help.NONE
        }
        if (word in setOf("ناتوانم", "ناتانم", "نەشێم", "نەشیم", "نکارم", "نیکارم", "nikarim", "nikanim")) {
            val early = said.any { it == "زو" || it == "zu" || it.startsWithAny("بەیانی", "سبە", "sibe") }
            val body = after.take(3).any { it.startsWithAny("هەستم", "هەلسم", "رابم", "rabim", "هەناس", "بێهن", "nefes", "behn") }
            return if (body && !early) Help.CLEAR else Help.NONE
        }

        val ambulance = starts(ambulanceNouns)
        val helping = starts(helpNouns)
        if (!ambulance && !helping && !starts(cryNouns)) return Help.NONE
        // "Show the emergency numbers" is a command.
        if (before.lastOrNull().startsWithAny("ژمار", "نمرە", "hejmar", "nimre")) return Help.NONE
        val rest = (i + 1 until said.size).filter { j ->
            said[j] !in linking && !family(j..j) && !(ambulance && callWords.any { raw[j].startsWith(normalize(it)) })
        }.map { said[it] }
        val verb = rest.firstOrNull() ?: ""
        val needed = said.any { it in need }
        val toMe = word.endsWith("م") || word.endsWith("مان") || after.firstOrNull() in setOf("من", "مە", "min", "me")
        if (verb in doIt) {
            val shouting = !helping && !ambulance && !word.startsWith("فریا") // «هاوار بکە» also means "shout"
            return if (!shouting && (toMe || ambulance || after.firstOrNull() == verb)) Help.CLEAR else Help.LIKELY
        }
        if (before.lastOrNull() in setOf("داوای", "daxwaza") && verb in setOf("دەکەم", "ئەکەم", "دکەم", "dikim")) return Help.LIKELY
        if (verb in refuse || verb in told || (rest.size == 2 && rest[1] in gave)) return Help.NONE
        if (verb == "ne" && rest.size > 1 && rest[1] in need) return Help.NONE
        if ((verb in need || verb == "پێویست") && rest.size > 1 && rest[1] in refuse) return Help.NONE
        // "I don't want your help", "no need to help me", "ne hewce ye".
        if (before.any { it in setOf("نامەوێت", "نامەوێ", "ناخوازم", "ناخازم", "ناکات", "naxwazim") }) return Help.NONE
        if ((0 until i - 1).any { said[it] == "ne" && said[it + 1] in need }) return Help.NONE
        // Your help: only when it is needed.
        val yours = helping && (word.endsWith("یت") || word.endsWith("یتان") || after.firstOrNull() in you)
        if (yours && (!needed || verb in setOf("دەوێت", "دەوێ", "ئەوێ"))) return Help.NONE
        if (said.any { it in thanks } || (past && rest.isNotEmpty())) return Help.NONE
        if (verb in setOf("بدات", "بکات", "بکەت") && said.any { it in setOf("خوا", "خودا", "خودێ", "xwede") }) return Help.NONE
        // «ئیسعافەکە لەوێ وەستاوە»: talk about one.
        if (ambulance && !needed && rest.lastOrNull() in told) return Help.NONE
        if (ambulance && !needed && ("ەکە" in word || "ێک" in word) && rest.isNotEmpty()) return Help.NONE
        val mine = toMe || said.any { it in setOf("پێویستم", "دەمەوێت", "دەمەوێ", "لازم", "لازمە", "دخوازم", "دخازم", "lazim", "dixwazim", "من", "min") }
        return if ((rest.isEmpty() && said.size <= 3 && !family(said.indices)) || (needed && mine && said.size <= 5)) Help.CLEAR else Help.LIKELY
    }

    /** A call to someone named in a cry: «یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم». «دایکم کەوتووە زەنگ بۆ ئیسعاف بدە» names no one to call. */
    private fun helpToCall(text: String): Boolean {
        val raw = words(text)
        if (isCall(text) && callsHawar(raw)) return true
        if (!isCall(text) || raw.any { w -> ambulanceNouns.any { loose(w).startsWith(it) } }) return false
        if (number(text) != null || says112(text)) return true
        fun calls(i: Int) = i >= 0 && callWords.any { raw[i].startsWith(normalize(it)) }
        return raw.indices.any { i ->
            i > 0 && role(raw[i]) != null && (calls(i - 1) || raw[i - 1] in setOf("بە", "بۆ", "ب", "bi", "bo") || calls(i - 2))
        }
    }

    /**
     * «پەیوەندی بە هاوار بکە»: Hawar is also a name. Only a plain "call Hawar" and nothing else; [CallConversation] asks
     * about Help when the phone knows no Hawar.
     */
    private fun callsHawar(raw: List<String>): Boolean {
        val to = setOf("بە", "بۆ", "ب", "bi", "bo", "کاک", "kak")
        val i = raw.indexOfFirst { loose(it) in setOf("هاوار", "hawar") }
        if (i <= 0) return false
        fun calls(w: String) = callWords.any { w.startsWith(normalize(it)) }
        return (raw[i - 1] in to || calls(raw[i - 1])) && raw.indices.all { it == i || raw[it] in to || calls(raw[it]) || loose(raw[it]) in doIt }
    }

    /** The two answer buttons, in words [answer] understands. */
    fun yesNo(kurmanji: Boolean) = if (kurmanji) listOf("Erê", "Na") else listOf("بەڵێ", "نەخێر")

    fun isWhatsApp(text: String) = words(text).any { w -> whatsAppWords.any { w.startsWith(it) } }

    /** «١١٢», "112", «یەک یەک دوو» or «سەد و دوازدە». */
    fun says112(text: String): Boolean {
        val said = words(text).joinToString(" ")
        return digits(text) == EMERGENCY_NUMBER ||
            listOf("سەد و دوازدە", "سەد و دوانزە", "sed û diwanzdeh", "sed u diwanzde", "سەد و دوازدەه").any { it in said }
    }

    /** Nothing but 112, alone or with a yes: "one bread, one yoghurt, two milk" holds the same digits. */
    fun isOnly112(text: String): Boolean {
        val parts = setOf("و", "û", "u", "سەد", "دوازدە", "دوازدەه", "دوانزە", "sed", "diwanzdeh", "diwanzde")
        return says112(text) && words(text).all { w ->
            w in parts || digits(w).isNotEmpty() || w in yesWords || w in withYes || callWords.any { w.startsWith(normalize(it)) }
        }
    }

    fun role(text: String, gender: Gender? = null): Role? {
        val spoken = words(text)
        return Role.choices(gender).firstOrNull { r -> spoken.any { w -> r.forms.any { word(w, normalize(it)) } } }
    }

    fun relation(text: String): List<String>? = role(text)?.forms

    /** Contacts the sentence asks for: a role linked at setup, then a family word in contact names, then a name. */
    fun find(text: String, people: List<Person>, book: FamilyBook = FamilyBook()): List<Person> {
        val spoken = words(text)
        val role = role(text, book.gender)
        role?.let { r -> book.roles[r]?.takeIf { it.isNotEmpty() }?.let { return it } }
        role?.forms?.let { forms ->
            fun savedAs(forms: List<String>) =
                people.filter { p -> words(p.name).any { w -> forms.any { word(w, normalize(it)) } } }
            // «کاکەم» prefers the contact saved as «کاکە شێرزاد» over one saved as «برا».
            val said = forms.filter { f -> spoken.any { word(it, normalize(f)) } }
            for (hits in listOf(savedAs(said), savedAs(forms))) if (hits.isNotEmpty()) return hits
        }
        val named = people.filter { p ->
            words(p.name).any { n -> n.length > 2 && relation(n) == null && spoken.any { word(it, n) } }
        }
        // Prefer people whose whole name was said («ئازاد ئەحمەد» over every «ئازاد»).
        val full = named.filter { p -> words(p.name).all { n -> spoken.any { word(it, n) } } }
        return full.ifEmpty { named }
    }

    /** A phone number said digit by digit or written (٠٧٥٠، 0750). Needs at least 7 digits. */
    fun number(text: String): String? = digits(text).takeIf { it.length >= 7 }

    fun digits(text: String): String = buildString {
        for (w in words(text)) {
            val index = digitWords.indexOfFirst { w in it }
            when {
                w.all { it.isDigit() } -> w.forEach { append(it.digitToInt()) }
                index >= 0 -> append(index)
                w == "+" || w == "plus" || w == "پلەس" -> append('+')
            }
        }
    }

    /**
     * true for yes, false for no or cancel, null when unclear or silent. Both at once counts as no: never dial on a doubt.
     * A yes is short, starts with a yes word and holds nothing that isn't part of saying yes.
     */
    fun answer(text: String): Boolean? {
        val said = words(text)
        val first = said.firstOrNull() ?: return null
        // «نە» / "ne" is a no only by itself: "ne baş im" is "I am not well".
        if (said.all { it == "نە" || it == "ne" } || first in noWords) return false
        if (said.size > 4) return null
        if (said.any { it in noWords }) return false
        val laughing = said.size > 1 && said.all { it == "ها" || it == "هە" }
        val agrees = said.all { w -> w in yesWords || w in withYes || callWords.any { w.startsWith(normalize(it)) } }
        return if (first in yesWords && agrees && !laughing) true else null
    }

    /**
     * Like [answer], for speech without «برادەر» while a question is open: only words that say yes or no. Sounds like
     * «ها» and «ئا», which a cough or a TV can make, «ئەرێ بۆ؟» ("why?"), and «باشە» ("fine"), which people say to each
     * other all day, need «برادەر». Port of iOS `CallMatcher.roomAnswer`.
     */
    fun roomAnswer(text: String): Boolean? {
        val said = words(text)
        return when (answer(text)) {
            true -> if (said[0] in sureYes && said.none { it in setOf("ئا", "ها", "هە", "ئێ", "ê", "بۆ") }) true else null
            false -> if (said.all { w -> w in noWords || w in yesWords || w in setOf("نە", "ne", "سوپاس", "spas") || callWords.any { w.startsWith(normalize(it)) } }) false else null
            null -> null
        }
    }

    private val sureYes = setOf("بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئەرێ", "ئەڕێ", "erê", "ere", "belê", "beli")

    /** Like [answer], but the name of the person asked about may be said too: «بەڵێ دایکم». */
    fun answer(text: String, naming: Person): Boolean? {
        val name = words(naming.name)
        return answer(words(text).filterNot { it in name }.joinToString(" "))
    }
}
