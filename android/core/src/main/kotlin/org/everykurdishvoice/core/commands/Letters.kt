package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.calling.CallMatcher
import java.text.Normalizer

/** Letters as small numbers, and what it costs to hear one as another. Port of the letter table in iOS `CommandMatcher`. */
internal object Letters {
    private const val ALPHABET = "ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنهەوۆیێۊءأإآؤثذصضطظ" + "abcçdeêfghiîjklmnopqrsştuûvwxyz" + "٠١٢٣٤٥٦٧٨٩"
    private val codes = ALPHABET.withIndex().associate { (i, c) -> c to i + 2 }

    /** What a reader sees as one letter each: a mark or joiner stays with the letter before it, as in Swift. */
    fun characters(text: String): List<String> {
        val out = mutableListOf<String>()
        for (c in KurdishText.letters(Normalizer.normalize(text, Normalizer.Form.NFC))) {
            val attached = Character.getType(c) == Character.NON_SPACING_MARK.toInt() || c == '‌' || c == '‍'
            if (attached && out.isNotEmpty()) out[out.lastIndex] += c else out += c.toString()
        }
        return out
    }

    /** 0 is a space, 1 a letter Kurdish doesn't use. */
    fun code(character: String): Int {
        val c = character.singleOrNull() ?: return 1
        if (c.isDigit()) return codes.getValue('٠' + c.digitToInt())
        return codes[c] ?: codes[c.lowercase().first()] ?: 1
    }

    private fun codes(text: String) = text.map { code(it.toString()) }

    /**
     * Polite words, "I want", "now", "for me", little words and the Kurmanji "is": people put them around any request. By their first letter.
     * Drafts, copied from iOS. Nothing that turns a sentence around, such as "ne", may be here.
     */
    val fillers: Map<Int, List<List<List<Int>>>> by lazy {
        listOf(
            // Sorani
            "تکایە|بێ زەحمەت|بێزەحمەت|لوتفەن|لوتف بکە|دەتوانیت|دەتوانی|ئەتوانی|ئەتوانیت|دەتوانم|ئەتوانم|دەکرێت|دەکرێ|ئەکرێ|ئەگەر|دەمەوێت|دەمەوێ|ئەمەوێ|ئەمەوێت|حەز دەکەم|پێویستم بە|پێویستمە|پێویستم|داوات لێ دەکەم|هاوکارم بە|دەبێت|دەبێ|بۆم|بۆ|من|خۆم|تۆ|ئێستا|هەر ئێستا|زوو|خێرا|یەکسەر|کەمێک|تۆزێک|هەندێک|جارێک|پێم بڵێ|پێ بڵێ|پێم|پێ|بزانم|با بزانم|بزانە|دەزانیت|دەزانی|ئەزانی|سەیرکە|سەیر بکە|با|ئەرێ|ئایا|ئادەی|دەی|باشە|گیان|گیانەکەم|ئازیزم|بەڕێز|برا گیان|لێرە|لێرەدا|لەم مۆبایلە|لە مۆبایلەکەم|لەسەر مۆبایلەکەم|لە مۆبایلەکەمدا|و|کە|لە|بە|ئەم|ئەو|ئەوە|تا|هەتا|یان|ئیتر|ئینجا|لێ",
            // Kurmanji
            "ji kerema xwe|kerem bike|kerema xwe|tu dikarî|dikarî|ez dikarim|ez dixwazim|dixwazim|min divê|divê|ji min re|ji bo min|ji bo|min|xwe|ez|tu|niha|zû|de|ka|gelo|ma|hinek|hinekî|bila|bibe|pêwîst e|lazim e|bibêje min|ji min re bêje|canê min|e|ye|in|im|me|yî|î|bû|li|ji|bi|bo|û|ku|ev|vê|vî|wê|ew|ya|yê|yên|a|ê|an|na|re|li vir|vir|di|da|heta|li ser telefona min|li ser telefonê",
            // Badini
            "هیڤیە|هیڤی دکەم|تو دشێی|دشێی|ئەز دشێم|من دڤێت|تە دڤێت|دڤێت|ئەز دخوازم|بۆ من|بۆ مە|نوکە|زوی|کا|گەلۆ|پێدڤی|ژ کەرەما خۆ|خۆ|ئەز|ل|ژ|ب|د|یێ|یا|یێن|ڤێ|ڤی|ئەڤە|ڕا|یە",
            // Southern and Hawrami
            "خواهش|توانی|تۊەنی|ئەڕام|ئەڕا من|ئەڕا|ئیسە|لطفەن|خوازم|پەیم|پەی|گەرەکمەن",
        ).flatMap { it.split("|") }.map { phrase -> phrase.split(" ").map { word -> codes(word).map { folded[it] } } }.groupBy { it[0][0] }
    }

    /** One sound, two spellings: keyboards, dialects and the models mix these all the time. */
    private const val SAME = "رڕ لڵ وۆ یێ هە وۊ eê iî uû sş cç"
    /** Learned on iOS from the models' own mistakes (.scratch/voice-commands/matcher/learn_confusions.py). Everything else costs 1. */
    private val mixedUp = listOf(
        0.4 to "oû فڤ",
        0.5 to "ae bv jş uû",
        0.6 to "aê bp bw dt ei iu iê lr mn sz vw wy اە بپ تد جز جچ خق زس کگ",
        0.7 to "ai ao dl eu eî gk iû ln ئه دل رل سچ شژ ێە",
    )
    private val dropped = listOf(0.5 to "ی", 0.6 to "nîو")

    val swap: DoubleArray = DoubleArray(128 * 128) { 1.0 }.also { table ->
        for (i in 2 until 128) table[(i shl 7) or i] = 0.0
        for ((cost, pairs) in mixedUp + (0.2 to SAME)) for (pair in pairs.split(" ")) {
            val (a, b) = codes(pair)
            table[(a shl 7) or b] = cost
            table[(b shl 7) or a] = cost
        }
    }
    val drop: DoubleArray = DoubleArray(128) { 1.0 }.also { table ->
        for ((cost, letters) in dropped) for (letter in codes(letters)) table[letter] = cost
    }
    /** What one letter heard as another costs, and a lost one: also for `SpokenTime`. */
    fun swapCost(a: String, b: String) = swap[(code(a) shl 7) or code(b)]
    fun dropCost(letter: String) = drop[code(letter)]

    val folded: IntArray = IntArray(128) { it }.also { table ->
        for (pair in SAME.split(" ")) codes(pair).let { (first, last) -> table[last] = first }
    }

    private val arabicNegations = listOf("نە", "نا", "مە").map(::codes)
    private val latinNegations = listOf("ne", "na", "me").map(::codes)
    /** What stands before the negation in a verb: «هەڵمەگرە», «veneke», «ڤەنەکە». */
    private val preverbs = listOf(
        "هەڵم", "هەڵ", "دا", "ڕا", "وەر", "لێ", "پێ", "تێ", "لا", "ڤە", "هل", "ژێ", "ve", "hil", "ra", "da", "lê", "jê", "tê", "pê", "wer",
    ).map(::codes)
    /** Who did it, inside the verb: «نەمخوارد», «مەیکەرەوە». */
    private val pronouns = listOf("", "م", "ت", "ی", "مان", "تان", "یان").map(::codes)
    /** What the negation replaces: «بکە» → «مەکە», «دەکەم» → «ناکەم», "bike" → "neke". */
    private val replaced = listOf("", "ب", "دە", "b", "bi", "di").map(::codes)
    private val negationWords = listOf("نە", "مە", "ne").map { word -> codes(word).map { folded[it] } }

    fun isNegationWord(letters: List<Int>) = letters.map { folded[it] } in negationWords

    fun isNegation(a: Int, b: Int) = (arabicNegations + latinNegations).any { it[0] == a && folded[it[1]] == folded[b] }

    /** True for a negation with or without its pronoun, the start of «نەمخوارد» or «نەمانخوارد». */
    fun isNegation(letters: List<Int>): Boolean {
        if (letters.size < 2 || !isNegation(letters[0], letters[1])) return false
        // One wrong letter may follow, but «نان» is bread.
        return letters.drop(2) in pronouns || letters.size == 3 && letters[2] != code("ن") && letters[2] != code("n")
    }

    /** Every way to negate one word of a phrase. Nouns get forms too; nobody says those, so they do no harm. */
    fun negated(letters: List<Int>, starts: List<Boolean>): List<Pair<List<Int>, List<Boolean>>> {
        val latin = letters.any { it in code("a")..code("z") }
        val heads = starts.indices.filter { starts[it] }
        return heads.flatMapIndexed { k, head ->
            val end = heads.getOrElse(k + 1) { letters.size }
            val word = letters.subList(head, end)
            // «نان», «مەغازە» and "nexweş" begin like a negation already.
            if (word.size > 1 && isNegation(word[0], word[1])) return@flatMapIndexed emptyList()
            // Where the negation goes, and how many letters it replaces there.
            val cuts = listOf(0) + preverbs.filter { word.size > it.size && word.subList(0, it.size) == it }.map { it.size } +
                word.indices.filter { it >= 2 && word[it] == code("ب") } // «هەڵمبستێنە», «ڕایبگرە»
            val forms = LinkedHashSet<List<Int>>()
            for (cut in cuts) for (gone in replaced) {
                if (word.size - cut <= gone.size || word.subList(cut, cut + gone.size) != gone) continue
                val tail = word.subList(cut + gone.size, word.size)
                for (no in if (latin) latinNegations else arabicNegations) {
                    if (no[1] == code("ا") || no == codes("na")) continue
                    forms += word.subList(0, cut) + no + tail
                    // «هەڵم» + «مە» is said with one م.
                    if (cut > 0 && word[cut - 1] == no[0]) forms += word.subList(0, cut - 1) + no + tail
                }
            }
            forms.map { form ->
                (letters.subList(0, head) + form + letters.subList(end, letters.size)) to
                    (starts.subList(0, head) + List(form.size) { it == 0 } + starts.subList(end, starts.size))
            }
        }
    }

    /** Case, possession, "a/the" and the ezafe: «لیستەکەم», "lîsteya min". */
    val endings: Set<List<Int>> = (
        CallMatcher.endings + listOf(
            "ێک", "یەک", "ێکم", "ان", "ەکان", "ەکانم", "کان", "کانم", "ین", "ن", "یە", "ەم", "دا", "ەکەدا", "ەکەمدا", "ێن", "ەی",
            "e", "î", "an", "ên", "ek", "eke", "im", "in", "n", "yan", "yên", "yek", "eya", "eyê", "t", "y",
        )
    ).filter { it.isNotEmpty() }.mapTo(HashSet(), ::codes)
}
