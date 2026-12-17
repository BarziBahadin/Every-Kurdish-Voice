package org.everykurdishvoice.core.commands

import java.util.TreeMap
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min

/**
 * Picks the fixed command a person meant, even when the speech model got letters wrong.
 * Port of iOS `CommandMatcher`, line by line so both phones do the same (checked by IosParityTest).
 *
 * 1. The constructor cuts every phrase into letter trigrams and sorts them.
 * 2. [match] votes with the trigrams it finds.
 * 3. Only the [Limits.candidates] best commands get the exact comparison, a weighted edit distance. Words with «نە»,
 *    «نا» or «مە» in them are also compared with the negated forms: "don't open" must never open.
 */
class CommandMatcher(private val specs: List<CommandSpec>, private val limits: Limits = Limits()) {
    /** Tuned on iOS, see the bench in .scratch/voice-commands/matcher. Change them there first. */
    data class Limits(
        /** Commands that get the exact comparison. */
        val candidates: Int = 48,
        /** Lowest score (0…1) to act at once. */
        val run: Double = 0.72,
        val carefulRun: Double = 0.78,
        /** Lowest fit of the slot words when the rest of the sentence is free. */
        val freeRun: Double = 0.78,
        /** How far ahead of the second command the best must be. */
        val margin: Double = 0.04,
        val carefulMargin: Double = 0.07,
        /** How much worse a command may fit and still win by explaining words the best one calls free. */
        val fuller: Double = 0.15,
        /** Lowest score to offer a command as a button, and how far behind the best it may be. */
        val choose: Double = 0.66,
        val freeChoose: Double = 0.72,
        val behind: Double = 0.20,
        /** Lowest fit of a single slot: below this it wasn't said. */
        val slot: Double = 0.50,
        /** The same, to act at once. */
        val runSlot: Double = 0.60,
        /** Lowest fit of a negated verb to rule its word out for every command, not only its own. */
        val denied: Double = 0.80,
        /** What words outside the slots cost, as a share of the sentence. */
        val leftover: Double = 0.80,
        val freeLeftover: Double = 0.05,
        /** What every further piece costs when the free words are in several places. */
        val scattered: Double = 0.16,
        /** Free words a message may have. Other commands need [freeRun], also to be offered, when there are more. */
        val nameWords: Int = 5,
    )

    private class Use(val spec: Int, val slot: Int)

    private class Phrase(
        val letters: List<Int>,
        /** True where a word of the phrase starts. */
        val starts: List<Boolean>,
        /** Length without the Kurdish ending of its last word. */
        val stem: Int,
        val gramWeight: Double,
        val uses: List<Use>,
        /** The phrase with one of its words negated, which means the opposite: «مەکەرەوە» for «بکەرەوە». */
        val negated: List<Phrase> = emptyList(),
    ) {
        /** «ئەز نە باشم» is meant negated. */
        val hasNegationWord = starts.indices.any { i ->
            starts[i] && Letters.isNegationWord(letters.subList(i, (i + 1..starts.lastIndex).firstOrNull { starts[it] } ?: letters.size))
        }
        /** A word of it begins like a negation: «نان», «مەغازە», "nexweş". */
        val looksNegated = (0 until starts.lastIndex).any { starts[it] && !starts[it + 1] && Letters.isNegation(letters[it], letters[it + 1]) }
    }

    /** Letters [from] until [to] of the sentence read as a phrase of [length] letters. */
    private class Span(val from: Int, val to: Int, val cost: Double, val length: Int) {
        val fit = 1 - cost / length
        fun beats(other: Span) = cost + 0.3 <= other.cost && fit > other.fit
        fun overlaps(other: Span) = from < other.to && other.from < to
    }

    private class Found(val match: CommandMatch, val claimed: Set<Int>, val fit: Double, val weakest: Double, val freeWords: Int)

    private val phrases: List<Phrase>
    /** Phrase numbers for every slot of every command. */
    private val slots: List<List<List<Int>>>
    /** Letters of the longest way to say each command. */
    private val longest: List<Int>
    /** Trigram in the high half, phrase number in the low half, sorted. */
    private val postings: LongArray

    init {
        val numbers = HashMap<List<Int>, Int>()
        val found = mutableListOf<Pair<Said, MutableList<Use>>>()
        slots = specs.mapIndexed { s, spec ->
            spec.slots.mapIndexed { k, words ->
                words.mapNotNull { word ->
                    val said = Said.of(word)
                    if (said.letters.isEmpty()) return@mapNotNull null
                    val number = numbers.getOrPut(said.spaced) { found += said to mutableListOf(); found.lastIndex }
                    found[number].second += Use(s, k)
                    number
                }
            }
        }
        longest = slots.map { command -> command.sumOf { slot -> slot.maxOfOrNull { found[it].first.letters.size } ?: 0 } }
        val grams = found.map { grams(it.first.spaced) }
        postings = grams.flatMapIndexed { n, list -> list.map { (it shl 32) or n.toLong() } }.sorted().toLongArray()
        // A trigram many phrases share, as in «بکەرەوە», says less than a rare one.
        phrases = found.mapIndexed { n, (said, uses) ->
            Phrase(
                said.letters, said.starts, said.stem,
                gramWeight = grams[n].sumOf { gram -> range(gram).let { weight(it.last - it.first + 1, found.size) } },
                uses = uses,
                negated = Letters.negated(said.letters, said.starts).map { (letters, starts) ->
                    Phrase(letters, starts, letters.size - said.letters.size + said.stem, 0.0, emptyList())
                },
            )
        }
    }

    fun match(text: String): CommandResult {
        val said = Said.of(text)
        if (said.letters.isEmpty()) return CommandResult.None
        val spans = HashMap<Int, List<Span>>()
        val candidates = candidates(said)
        val denied = HashMap<Int, List<Span>>()
        if (said.negations.isNotEmpty()) {
            for (phrase in candidates.flatMapTo(LinkedHashSet()) { slots[it].flatten() }) denied[phrase] = denials(phrases[phrase], said)
        }
        // A word that is clearly the negation of one command's verb isn't a misheard word of another.
        val clear = denied.values.flatten().filter { it.fit >= limits.denied }
        val all = candidates.mapNotNull { compare(it, said, denied, clear, spans) }
            .sortedWith(compareByDescending<Found> { it.match.score }.thenByDescending { it.claimed.size })
            .distinctBy { key(it.match.spec) } // one command may have several specs
            .toMutableList()
        var best = all.firstOrNull() ?: return CommandResult.None
        // Free words must not swallow a command that explains them: "take me home" is not a place called home.
        if (best.match.spec.takesRest) {
            val first = best
            val fuller = all.indexOfFirst {
                it.match.score >= max(limits.choose, first.match.score - limits.fuller) &&
                    it.claimed.size >= first.claimed.size + 2 && (first.claimed - it.claimed).size <= 1
            }
            if (fuller >= 0) {
                best = all.removeAt(fuller)
                all.add(0, best)
            }
        }

        // A command whose words are only part of the best one's is no rival: "show numbers" in "show emergency numbers".
        val second = all.drop(1).firstOrNull {
            (it.claimed - best.claimed).size > 1 || it.claimed.size + 2 > best.claimed.size ||
                best.match.spec.careful && it.match.score > best.match.score
        }
        val spec = best.match.spec
        val run = if (spec.careful) limits.carefulRun else limits.run
        val needed = max(run, if (spec.takesRest) limits.freeRun else 0.0)
        if (best.fit >= needed && best.weakest >= limits.runSlot && best.match.score >= run &&
            best.match.score - (second?.match?.score ?: 0.0) >= (if (spec.careful) limits.carefulMargin else limits.margin)
        ) return CommandResult.Run(best.match)
        val close = all.filter {
            it.match.score >= limits.choose && it.match.score >= best.match.score - limits.behind &&
                (!it.match.spec.takesRest || it.fit >= (if (it.freeWords > limits.nameWords) limits.freeRun else limits.freeChoose))
        }
        return if (close.isEmpty()) CommandResult.None else CommandResult.Choose(close.take(3).map { it.match })
    }

    private fun key(spec: CommandSpec) = spec.id?.key ?: spec.canonical ?: spec.title

    // Step 2, the vote

    private fun candidates(said: Said): List<Int> {
        val hits = TreeMap<Int, Double>()
        for (gram in grams(said.spaced)) {
            val range = range(gram)
            val weight = weight(range.last - range.first + 1, phrases.size)
            for (i in range) hits.merge((postings[i] and 0xFFFF_FFFF).toInt(), weight, Double::plus)
        }
        val votes = TreeMap<Int, DoubleArray>()
        for ((number, hit) in hits) {
            val phrase = phrases[number]
            for (use in phrase.uses) {
                // Long speech is dictation, unless the command takes free words.
                if (!specs[use.spec].takesRest && said.letters.size > 2 * longest[use.spec] + 6) continue
                val vote = votes.getOrPut(use.spec) { DoubleArray(slots[use.spec].size) }
                vote[use.slot] = max(vote[use.slot], hit / phrase.gramWeight)
            }
        }
        // `votes` is in catalogue order, and the sort keeps that order between equal votes.
        return votes.map { (spec, vote) -> spec to vote.sum() / vote.size }.sortedByDescending { it.second }.take(limits.candidates).map { it.first }
    }

    private fun weight(count: Int, total: Int) = ln(1 + total.toDouble() / max(count, 1))

    /** The different trigrams of " word word ", with look-alike letters written as one. */
    private fun grams(spaced: List<Int>): Set<Long> {
        val s = spaced.map { Letters.folded[it].toLong() }
        return (0..s.size - 3).mapTo(LinkedHashSet()) { (s[it] shl 14) or (s[it + 1] shl 7) or s[it + 2] }
    }

    private fun range(gram: Long): IntRange {
        fun first(value: Long): Int = postings.binarySearch(value).let { if (it < 0) -it - 1 else it }
        return first(gram shl 32) until first((gram + 1) shl 32)
    }

    // Step 3, the exact comparison

    private fun compare(number: Int, said: Said, denied: Map<Int, List<Span>>, clear: List<Span>, spans: MutableMap<Int, List<Span>>): Found? {
        val spec = specs[number]
        val alone = slots[number].size == 1
        val choices = slots[number].map { slot ->
            // "Don't open" is not "open": a negated form that fits better rules the slot out.
            val opposite = slot.flatMap { denied[it].orEmpty() }
            val here = slot.flatMap { n ->
                val phrase = phrases[n]
                spans.getOrPut(n) { find(phrase, said) }.filter { span ->
                    when {
                        !phrase.hasNegationWord && said.negationWord(span.from, span.to, alone) -> false
                        // «نان» and «مەنیە» only look negated: nothing but their own negation counts.
                        phrase.looksNegated -> denied[n].orEmpty().none { it.beats(span) }
                        else -> !said.negatedBefore(span.from) && opposite.none { it.beats(span) } &&
                            clear.none { it.overlaps(span) && it.beats(span) }
                    }
                }
            }
            if (here.isEmpty()) return null
            // Between equal fits, the one that explains more of the sentence.
            here.sortedByDescending { it.fit + 0.01 * it.length }.take(6)
        }
        if (choices.isEmpty()) return null

        class Best(val score: Double, val fit: Double, val weakest: Double, val claims: List<Span>)
        var best: Best? = null
        fun pick(slot: Int, claims: List<Span>, cost: Double, length: Int, weakest: Double) {
            if (slot == choices.size) {
                var fit = 1 - cost / length
                if (fit <= (best?.score ?: -1.0)) return
                val rest = said.rest(claims)
                val left = rest.letters.toDouble() / said.letters.size
                // Free words are one piece, before, after or between the command's own words.
                // For a message they are a name, perhaps "on WhatsApp".
                if (spec.takesRest && spec.careful && rest.words > limits.nameWords) return
                if (spec.takesRest) fit -= limits.scattered * max(0, rest.pieces - 1)
                val score = max(0.0, fit - left * (if (spec.takesRest) limits.freeLeftover else limits.leftover))
                if (score > (best?.score ?: -1.0)) best = Best(score, fit, weakest, claims)
                return
            }
            for (span in choices[slot]) if (claims.none { it.overlaps(span) }) {
                pick(slot + 1, claims + span, cost + span.cost, length + span.length, min(weakest, span.fit))
            }
        }
        pick(0, emptyList(), 0.0, 0, 1.0)
        val chosen = best ?: return null
        val rest = said.rest(chosen.claims)
        return Found(
            CommandMatch(spec, rest.text, chosen.score), chosen.claims.flatMapTo(HashSet()) { it.from until it.to },
            chosen.fit, chosen.weakest, rest.words,
        )
    }

    /** Where a negated form of the phrase may have been said. Only looks around words with «نە», «نا», «مە» in them. */
    private fun denials(phrase: Phrase, said: Said): List<Span> {
        val reach = phrase.starts.count { it } - 1
        return said.negations.flatMap { word ->
            val (near, offset) = said.around(word, reach)
            phrase.negated.flatMap { form ->
                find(form, near, glued = 0.2).map { Span(it.from + offset, it.to + offset, it.cost, it.length) }
            }
        }
    }

    /**
     * Where the phrase may have been said: the cheapest places that don't overlap, at most three.
     * [glued] is what it costs to start in the middle of a word.
     */
    private fun find(phrase: Phrase, said: Said, glued: Double? = null): List<Span> {
        val p = phrase.letters
        val t = said.letters
        val m = t.size
        val cutWord = if (p.size < 4) 1.2 else 0.6 // glued to the next word; a short word inside a long one is chance
        // cost[j]: cheapest way to read the first i letters of the phrase so that they end at letter j.
        val cost = DoubleArray(m + 1) { j -> if (j == m || said.starts[j]) 0.0 else glued ?: cutWord }
        val start = IntArray(m + 1) { it }
        var stemCost = cost.copyOf()
        var stemStart = start.copyOf()
        for (i in 1..p.size) {
            val letter = p[i - 1]
            var diagonal = cost[0]
            var diagonalStart = start[0]
            cost[0] += Letters.drop[letter]
            for (j in 1..m) {
                val heard = t[j - 1]
                // A word split in two, or two words written as one.
                val spacing = if (i > 1 && phrase.starts[i - 1] != said.starts[j - 1]) 0.3 else 0.0
                var value = diagonal + Letters.swap[(letter shl 7) or heard] + spacing
                var from = diagonalStart
                if (cost[j] + Letters.drop[letter] < value) { value = cost[j] + Letters.drop[letter]; from = start[j] }
                if (cost[j - 1] + Letters.drop[heard] < value) { value = cost[j - 1] + Letters.drop[heard]; from = start[j - 1] }
                diagonal = cost[j]
                diagonalStart = start[j]
                cost[j] = value
                start[j] = from
            }
            if (i == phrase.stem) { stemCost = cost.copyOf(); stemStart = start.copyOf() }
        }
        val ends = mutableListOf<Span>()
        for (j in 1..m) {
            val tail = when (said.after[j]) { null -> 0.0; true -> 0.2; false -> cutWord }
            fun add(value: Double, from: Int) {
                if (from < j) Span(from, j, value + tail, p.size).let { if (it.fit >= limits.slot) ends += it }
            }
            add(cost[j], start[j])
            add(stemCost[j] + 0.3, stemStart[j])
        }
        // A little more cost is fine if it leaves fewer letters of the word over.
        val kept = mutableListOf<Span>()
        for (span in ends.sortedBy { it.cost - 0.05 * (it.to - it.from) }) if (kept.size < 3 && kept.none { it.overlaps(span) }) kept += span
        return kept
    }

    /** A sentence as letters without spaces, and where its words start. */
    private class Said(
        val letters: List<Int>,
        val starts: List<Boolean>,
        /** The word each letter belongs to. */
        val word: List<Int>,
        /** " word word " */
        val spaced: List<Int>,
        private val shown: List<String>,
        /** What follows the first j letters in their word: null nothing, true a Kurdish ending, false something else. */
        val after: List<Boolean?>,
    ) {
        /** Words with a negation in them, at the start or inside: «نەخوارد», «هەڵمەستێنە», "veneke". */
        val negations: List<Int> = (0 until letters.lastIndex).filter { !starts[it + 1] && Letters.isNegation(letters[it], letters[it + 1]) }
            .map { word[it] }.distinct()

        /** True when letter [i] follows a negation inside its word. */
        fun negatedBefore(i: Int): Boolean {
            if (starts[i]) return false
            val head = (i - 1 downTo 0).firstOrNull { starts[it] } ?: return false
            return Letters.isNegation(letters.subList(head, i))
        }

        /**
         * True when «نە», «مە» or "ne" is a word of its own right before these letters or between their words.
         * As the first word of the sentence it means "no", unless the command is [alone] with its one slot.
         */
        fun negationWord(from: Int, to: Int, alone: Boolean): Boolean {
            val first = word[from]
            return (first - 1 until word[to - 1]).any { number ->
                number >= 0 && (number > 0 || alone || first == 0) &&
                    Letters.isNegationWord(letters.subList(word.indexOf(number), word.lastIndexOf(number) + 1))
            }
        }

        /** The word and up to [reach] words on both sides, and how many letters come before them. */
        fun around(number: Int, reach: Int): Pair<Said, Int> {
            val from = word.indexOfFirst { it >= number - reach }
            val to = word.indexOfLast { it <= number + reach } + 1
            val near = Said(letters.subList(from, to), starts.subList(from, to), word.subList(from, to), spaced, shown, after.subList(from, to) + null)
            return near to from
        }

        /** Letters up to the Kurdish ending of the last word; at least three stay. */
        val stem: Int get() {
            val first = word.indexOf(word.last())
            return (first + 3 until letters.size).firstOrNull { letters.subList(it, letters.size) in Letters.endings } ?: letters.size
        }

        class Rest(val text: String, val letters: Int, val words: Int, val pieces: Int)

        /** The words nobody claimed. What is left of a claimed word counts only if it is more than an ending. */
        fun rest(claims: List<Span>): Rest {
            val words = mutableListOf<String>()
            var count = 0
            var pieces = 0
            var from = 0
            for ((start, stop) in claims.sortedBy { it.from }.map { it.from to it.to } + (letters.size to letters.size)) {
                var i = from
                val before = count
                while (i < start) {
                    var end = i + 1
                    while (end < start && !starts[end]) end++
                    val glued = i > 0 && !starts[i]
                    val part = glued || (end < letters.size && !starts[end])
                    val tail = glued && letters.subList(i, end) in Letters.endings
                    if (!part || end - i > 2 && !tail) {
                        words += shown.subList(i, end).joinToString("")
                        count += end - i
                    }
                    i = end
                }
                if (count > before) pieces++
                from = stop
            }
            return Rest(words.joinToString(" "), count, words.size, pieces)
        }

        companion object {
            fun of(text: String): Said {
                val all = Letters.characters(text)
                fun isNumber(i: Int) = all.getOrNull(i)?.let { it[0].isDigit() } == true
                val letters = mutableListOf<Int>()
                val starts = mutableListOf<Boolean>()
                val word = mutableListOf<Int>()
                val spaced = mutableListOf(0)
                val shown = mutableListOf<String>()
                var number = -1
                var inWord = false
                for ((i, c) in all.withIndex()) {
                    val betweenDigits = isNumber(i - 1) && isNumber(i + 1) // 7:30
                    if (!c[0].isLetterOrDigit() && !(betweenDigits && !c[0].isWhitespace())) {
                        if (inWord) spaced += 0
                        inWord = false
                        continue
                    }
                    if (!inWord) number++
                    val code = Letters.code(c)
                    letters += code
                    spaced += code
                    starts += !inWord
                    word += number
                    shown += c
                    inWord = true
                }
                if (inWord) spaced += 0
                val after = arrayOfNulls<Boolean>(letters.size + 1)
                var end = letters.size
                for (j in letters.indices.reversed()) {
                    if (starts[j]) end = j else after[j] = letters.subList(j, end) in Letters.endings
                }
                return Said(letters, starts, word, spaced, shown, after.asList())
            }
        }
    }
}
