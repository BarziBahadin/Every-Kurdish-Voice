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
        listOf("دایک", "دایە", "دێ", "دیا", "دالگ", "dayik", "dayk", "dê", "diya", "daye", "mum", "mom", "mama", "mother"),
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

    /** "Help": Sorani, Kurmanji, Badini. Prefixes, so «فریام» and «یارمەتیم» count. */
    private val helpWords = listOf(
        "یارمەتی", "فریا", "هاوار", "هەوار", "هاریکاری", "ئالیکاری", "alîkarî", "alikari", "arîkarî", "hawar", "hewar", "imdat", "ئیمدات",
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
        "بەڵێ", "بەڵی", "بەلێ", "بەلی", "ئا", "ئەرێ", "ئەڕێ", "ها", "هە", "ئێ", "باشە", "تەواو", "تەمام", "بکە",
        "erê", "ere", "belê", "beli", "e", "ê", "temam", "baş", "yes", "ok", "okay",
    )
    private val noWords = setOf(
        "نەخێر", "نەخیر", "نا", "نە", "نەء", "نەع", "نابێ", "نابێت", "مەکە", "مەکەرە", "بەسە", "واز",
        "پاشگەزبوومەوە", "هەڵیوەشێنەوە", "بیوەستێنە", "na", "nexêr", "nexer", "ne", "neke", "betal", "no", "cancel", "stop",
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

    /** Words that mean "help" in general; «یارمەتی دایکم بدەم» ("help mum") is not an emergency. */
    private val generalHelpWords = listOf("یارمەتی", "هاریکاری", "ئالیکاری", "alîkarî", "alikari", "arîkarî")

    /** A reminder sentence belongs to Reminders, even if it mentions phoning or helping someone. */
    private val reminderWords = listOf("بیرم بخەرەوە", "بیرم بێنەرەوە", "بیرم بهێنەرەوە", "ئاگادارم بکەرەوە", "bîne bîra", "bîra min", "بینە بیرا")

    fun isReminder(text: String): Boolean {
        val said = words(text).joinToString(" ")
        return reminderWords.any { normalize(it) in said }
    }

    fun isHelp(text: String): Boolean {
        if (isReminder(text)) return false
        val help = words(text).filter { w -> helpWords.any { w.startsWith(normalize(it)) } }
        if (help.isEmpty()) return false
        val strong = help.any { w -> generalHelpWords.none { w.startsWith(normalize(it)) } }
        return strong || role(text) == null
    }

    fun isWhatsApp(text: String) = words(text).any { w -> whatsAppWords.any { w.startsWith(it) } }

    /** «١١٢», "112", «یەک یەک دوو» or «سەد و دوازدە». */
    fun says112(text: String): Boolean {
        val said = words(text).joinToString(" ")
        return digits(text) == EMERGENCY_NUMBER ||
            listOf("سەد و دوازدە", "سەد و دوانزە", "sed û diwanzdeh", "sed u diwanzde", "سەد و دوازدەه").any { it in said }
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

    /** true for yes, false for no, null when unclear or silent. Both at once is no: never dial on a doubt. */
    fun answer(text: String): Boolean? {
        val said = words(text)
        if (said.any { it in noWords }) return false
        return if (said.any { it in yesWords }) true else null
    }
}
