package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.commands.KurdishNumbers
import org.everykurdishvoice.core.commands.Letters
import org.everykurdishvoice.core.wake.WakeWord
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.abs

/**
 * Repairs what the speech model gets wrong in reminder and timer requests, before anything reads them:
 * «بیرم پخەرەوە دەدەقەیتر نان بخۆم» → «بیرم بخەرەوە دە دەقەی تر نان بخۆم». Port of iOS `SpokenTime`.
 * It changes nothing unless it hears "remind me", or a timer together with a length of time, so dictation stays as said.
 */
object SpokenTime {
    private val reminders = listOf(
        "بیرم" to "بخەرەوە", "بیرم" to "بخەرۆ", "بیرم" to "بخەوە", "بیرم" to "بهێنەرەوە",
        "یادم" to "بخەرەوە", "یادم" to "بخەرۆ", "ئاگادارم" to "بکەرەوە", "ئاگادارم" to "بکەرۆ",
    )
    private val units = listOf("خولەک", "دەقە", "دەقیقە", "سەعات")
    private val numbers = listOf(
        "یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "یانزە", "دوازدە", "دوانزە",
        "پازدە", "بیست", "سی", "چل", "پەنجا", "نیو",
    ).sortedByDescending { it.length }

    /** Stop, cancel, how much is left, don't: not a new timer. */
    private val otherwise = listOf("وەست", "ڕاگر", "راگر", "کوژ", "لابە", "لادە", "بسڕ", "بسر", "ماوە", "چەند", "مەنێ", "مەنی")

    fun repair(text: String): String {
        // The Help rules skip a reminder, so writing «بیرم بخەرەوە» right would hide a cry for help beside it.
        if (CallMatcher.asksForHelp(text)) return text
        val words = Text.words(ReminderParser.written(KurdishText.letters(text))) { it == ':' }
        remindMe(words)?.let { return finished(it) }
        val timer = words.firstOrNull(::isTimer) ?: run {
            if (ReminderParser.parse(text) == null && ReminderCommand.parse(text) == null) return text
            val fixed = numbers(clocks(words))
            return if (fixed == words) text else fixed.joinToString(" ")
        }
        val (fixed, found) = times(numbers(words, timer = true))
        val at = fixed.indexOf(timer)
        if (!found || at < 0) return text
        // A timer with a length of time is clear without "set", and that verb is often misheard.
        val set = if (words.any { word -> otherwise.any { it in word } }) emptyList() else listOf("دابنێ")
        return (fixed.take(at) + "تایمەر" + fixed.drop(at + 1) + set).joinToString(" ")
    }

    /** A reminder request with its times written right. */
    private fun finished(asked: List<String>) = times(numbers(clocks(asked))).first.joinToString(" ")

    // Misheard "remind me"

    /** Compared without spaces, because the models also split and join words. */
    private val requests = listOf(
        listOf("بیرم", "بخەرەوە"), listOf("یادم", "بخەرەوە"), listOf("ئاگادارم", "بکەرەوە"), listOf("بینە", "بیرا", "من"), listOf("bîne", "bîra", "min"), listOf("bîra", "min", "bîne"),
    )
    /** Sounds like a request and is none: I thought, remembered, forgot; it reminded me; don't remind me; bring it to me. */
    private val noRequest = listOf(
        "بیرم کردەوە", "بیرم کردوە", "بیرم کردووەتەوە", "بیرم لێ کردەوە", "بیرم هاتەوە", "بیرم دێتەوە", "بیرم کەوتەوە", "بیرم دەکەوێتەوە", "بیرم چووەوە", "بیرم چوو",
        "بیرم خستەوە", "بیرم خستمەوە", "بیرم دەخاتەوە", "بیرم مەخەرەوە", "بیرم نەخەرەوە", "یادم کردەوە", "یادم هاتەوە", "یادم مەخەرەوە", "ئاگادارم مەکەرەوە", "ئاگادارم کردەوە", "سەرم بخەرەوە",
        "mebîne bîra min", "nebîne bîra min", "neyne bîra min", "tîne bîra min", "dîne bîra min", "bînim bîra min", "hate bîra min", "tê bîra min", "anî bîra min", "bîne ber min", "bîne bi min", "bîne birayê min",
    ).map { it.replace(" ", "") }

    private class Asked(val from: Int, val to: Int, val request: List<String>, val cost: Double) {
        val count get() = to - from
    }

    /** The words with «بیرم بخەرەوە» written right, or null when nobody asked for a reminder. */
    private fun remindMe(said: List<String>): List<String>? {
        if (said.size > 60) return null // shortcut: a longer text is dictation; the parser still finds an exact request
        val words = unglued(said)
        fun fixed(from: Int, to: Int, request: List<String>) = words.take(from) + request + words.drop(to)
        val near = mutableListOf<Asked>()
        val denied = mutableSetOf<Int>()
        for (start in words.indices) for (end in start + 1 until minOf(start + 6, words.size + 1)) {
            val joined = words.subList(start, end).joinToString("").lowercase()
            if (joined.length !in 7..18) continue
            val latin = isLatin(joined)
            val best = requests.filter { isLatin(it[0]) == latin }.map { Asked(start, end, it, misheard(joined, it.joinToString(""))) }.minBy { it.cost }
            if (best.cost == 0.0) return fixed(start, end, best.request)
            if (best.cost < 0.3) near += best
            val other = noRequest.filter { isLatin(it) == latin && abs(it.length - joined.length) <= 2 }.minOfOrNull { misheard(joined, it) }
            if (other != null && other <= 0.1 && other < best.cost) denied += start until end
        }
        // A few words more or less around «بیرم مەخەرەوە» are still "don't remind me".
        near.removeAll { n -> (n.from until n.to).any { it in denied } }
        var best = near.minByOrNull { it.cost }
        // "Bêyî ne bîra min": the whole of it, not only "ne bîra min".
        val least = best?.cost
        if (least != null && least > 0.1) best = near.filter { it.cost <= least + 0.05 }.maxWith(compareBy<Asked> { it.count }.thenByDescending { it.cost })
        if (best != null && best.cost <= 0.1) return fixed(best.from, best.to, best.request)
        for (i in 0 until words.lastIndex) {
            if (words[i + 1].startsWith("مە") || words[i + 1].startsWith("نە")) continue // "don't remind me"
            for ((first, second) in reminders) {
                val wrong = distance(words[i], first)
                if (wrong > 1 || wrong + distance(words[i + 1], second) > 2) continue
                return fixed(i, i + 2, listOf(first, if (first == "ئاگادارم") "بکەرەوە" else "بخەرەوە"))
            }
        }
        // Less alike: only with a time. "birayê min" (my brother) is nearer to "bîra min" than any Sorani word is to «بیرم بخەرەوە».
        if (best == null || best.cost > (if (isLatin(best.request[0])) 0.17 else 0.3) || ReminderCommand.parse(words.joinToString(" ")) != null) return null
        val asked = fixed(best.from, best.to, best.request)
        val timed = clocks(asked).any { word -> key(word).let { it in ReminderParser.clockMarkers || ReminderParser.unitSeconds(it) != null } }
        return asked.takeIf { timed || ReminderParser.parse(finished(asked))?.date != null }
    }

    /** «ئێوارەبیرم بخەرەوە», «بیرم بخەرەوەکراسەکەم»: the request joined to the word beside it. */
    private fun unglued(words: List<String>): List<String> {
        val out = mutableListOf<String>()
        for ((i, word) in words.withIndex()) {
            val first = listOf("بیرم", "یادم").firstOrNull { word.endsWith(it) && word.length >= it.length + 2 }
            val last = listOf("بخەرەوە", "بکەرەوە").firstOrNull { word.startsWith(it) && word.length >= it.length + 3 }
            if (first != null && word != "لەبیرم" && i + 1 < words.size && misheard(words[i + 1], "بخەرەوە") <= 0.3) out += listOf(word.dropLast(first.length), first)
            else if (last != null && out.lastOrNull() in listOf("بیرم", "یادم", "ئاگادارم")) out += listOf(last, word.drop(last.length))
            else out += word
        }
        return out
    }

    // Misheard clock words

    private val quarters = listOf("چارەک", "çaryek")
    private val lengths = listOf(
        "خولەک", "خولەکی", "دەقە", "دەقەی", "دەقیقە", "دەقیقەی", "سەعات", "سەعاتی", "deqe", "deqeyan", "deqeyên", "deqîqe", "deqîqeyan", "saet", "saetê", "saetan", "saetên",
    )
    /** Real words that begin with a half or sound like a quarter: noon, midnight, between, butter, a tea. */
    private val notHalf = listOf("نیوەڕۆ", "نیوەشەو", "نیوان", "نیوە", "nîvro", "nîvişk", "nîvek", "nîvê şevê", "nîveşev", "nîvco")
    private val notQuarter = setOf("çayek", "çayekê")
    private val later = setOf("تر", "دیکە", "din")

    /** Half or quarter past, when a word is near enough to one. */
    private fun part(heard: String): String? {
        val said = heard.lowercase()
        if (said in notQuarter) return null
        return (listOf("نیو", "nîv") + quarters).firstOrNull { misheard(said, it) <= 0.21 }
    }

    /** Sounds like a half or a quarter, but the parser doesn't know the word: then it gives no time and the app asks. */
    internal fun maybePart(said: String) =
        said !in notQuarter && notHalf.none { said.startsWith(it) } && (listOf("نیو", "nîv") + quarters).any { misheard(said, it) < 0.33 }

    private fun key(word: String) = ReminderParser.words(word).keys.firstOrNull() ?: ""

    /** Corrects the words around the number: «سەعات», «نیو», «چارەک», «خولەک», also split or joined. Only for a reminder. */
    private fun clocks(said: List<String>): List<String> {
        val w = said.toMutableList()
        fun key(i: Int) = if (i in w.indices) key(w[i]) else ""
        fun isNumber(i: Int) = key(i).any { it.isDigit() } || KurdishNumbers.value(key(i)) != null
        fun isHour(i: Int) = ReminderParser.number(key(i))?.let { it < 24 } == true
        fun isAnd(i: Int) = key(i) in and
        fun isLater(i: Int) = key(i) in later
        fun replace(from: Int, count: Int, with: List<String>) { repeat(count) { w.removeAt(from) }; w.addAll(from, with) }
        /** «دوای», with only numbers between. */
        fun isAfter(at: Int): Boolean {
            var i = at - 1
            while (isNumber(i) || isAnd(i)) i -= 1
            return key(i) in ReminderParser.relativePrepositions
        }

        /** «حەوتوونیو», «چواروونی و», "şeş ûnîv": how many words from [i] on are the hour, «و» and the half or quarter, and those words. */
        fun past(i: Int): Pair<Int, List<String>>? {
            var best: Pair<Int, List<String>>? = null
            var least = 1.0
            for (n in 1..4) {
                if (i + n > w.size) break
                val joined = w.subList(i, i + n).joinToString("").lowercase()
                val latin = isLatin(joined)
                val and = if (latin) "û" else "و"
                for (hour in hours) for (name in ways.getValue(hour)) {
                    if (isLatin(name) != latin) continue
                    for (part in if (latin) listOf("nîv", "çaryek") else listOf("نیو", "چارەک")) {
                        val whole = name + and + part
                        val cost = misheard(joined, whole)
                        // A lost «و» stays unclear: «سەعات نۆ نیو حەب» may be half a pill.
                        if (cost > 0.15 || cost * maxOf(joined.length, whole.length) > 0.9 || cost >= least || misheard(joined, name + part) <= cost) continue
                        best = n to listOf(name, and, part)
                        least = cost
                    }
                }
            }
            return best
        }

        // Lengths: «دوای نێو سەعات», "deh de qeyan", "nîv sa tê".
        var i = 0
        while (++i < w.size) {
            val halves = part(w[i - 1])?.let { it !in quarters } == true
            val numbered = isNumber(i - 1)
            if (!numbered && !halves) continue
            val after = isAfter(if (numbered) i else i - 1)
            var count = 0
            var word = ""
            var least = 1.0
            for (n in 3 downTo 1) {
                if (i + n > w.size || n > 1 && isNumber(i + n)) continue // "deh deqe yan panzdeh": "yan" is "or"
                val joined = w.subList(i, i + n).joinToString("").lowercase()
                val near = lengths.minBy { misheard(joined, it) }
                val cost = misheard(joined, near)
                if (cost >= least || cost != 0.0 && (cost > 0.21 || !(after || isLater(i + n)) || ReminderParser.unitSeconds(key(i)) != null)) continue
                count = n; word = near; least = cost
            }
            if (count == 0) continue
            if (least > 0 || count > 1) replace(i, count, listOf(word))
            if (halves && !numbered && (after || isLater(i + 1))) w[i - 1] = if (isLatin(w[i - 1])) "nîv" else "نیو"
        }

        // «سەهات شەش», "set neh": a word like «سەعات» right before an hour, when nothing else says «سەعات».
        if (w.indices.none { key(it) in ReminderParser.clockMarkers }) for (i in 0 until w.lastIndex) {
            if (isNumber(i) && key(i) != "sed" || isNumber(i - 1)) continue
            val heard = w[i].lowercase()
            val latin = isLatin(heard)
            val cost = (if (latin) listOf("saet") else listOf("سەعات", "سەعاتی", "ساعت", "کاتژمێر")).minOf { misheard(heard, it) }
            if (cost > 0.5) continue
            val hour = if (isHour(i + 1)) w[i + 1] else nearest(w[i + 1], hours, 0.17)?.word
            val past = if (hour == null) past(i + 1) else null
            if (hour == null && past == null || ReminderParser.unitSeconds(key(i + 2)) != null || ReminderParser.dayUnit(key(i + 2)) != null || key(i + 2) in setOf("جار", "car", "caran")) continue
            // «ser» (on) and other real words only when half or quarter past follows: nothing else is said like that.
            if (cost > (if (latin) 0.41 else 0.26) && past == null && !(isAnd(i + 2) && i + 3 < w.size && (part(w[i + 3]) ?: glued(w[i + 3])) != null)) continue
            w[i] = if (latin) "saet" else "سەعات"
            if (hour != null) w[i + 1] = hour
            break
        }

        i = -1
        while (++i < w.size) {
            if (key(i) !in ReminderParser.clockMarkers || i + 1 >= w.size || isNumber(i - 1)) continue
            if (isHour(i + 1)) {
                if (isAnd(i + 2) && i + 3 < w.size) {
                    val cut = if (i + 4 < w.size && w[i + 4].length <= 2 && !isAnd(i + 4) && !isNumber(i + 4)) part(w[i + 3] + w[i + 4]) else null
                    val whole = part(w[i + 3])
                    if (cut != null && whole != w[i + 3]) replace(i + 3, 2, listOf(cut))
                    else if (whole != null) w[i + 3] = whole
                    else glued(w[i + 3])?.let { replace(i + 3, 1, it.toList()) }
                    continue
                }
                if (key(i + 2) in setOf("کەم", "kem") && i + 3 < w.size) {
                    val part = part(w[i + 3])
                    if (part in quarters) { w[i + 3] = part!!; continue }
                }
            }
            past(i + 1)?.let { (count, words) -> replace(i + 1, count, words) }
        }
        return w
    }

    /** "nîvavê" → "nîv" and "avê": half past, joined to the first word of the task. */
    private fun glued(word: String): Pair<String, String>? {
        val low = word.lowercase()
        if (notHalf.any { low.startsWith(it) }) return null
        val part = (listOf("نیو", "nîv") + quarters).firstOrNull { low.startsWith(it) && low.length >= it.length + 3 } ?: return null
        return part to word.drop(part.length)
    }

    // Misheard numbers

    /** Every way to say a number, Sorani and Kurmanji. The first of each script is what the parser gets. */
    private val ways: Map<Int, List<String>> = mapOf(
        1 to listOf("یەک", "yek"), 2 to listOf("دوو", "دو", "du"), 3 to listOf("سێ", "sê"), 4 to listOf("چوار", "چار", "çar"), 5 to listOf("پێنج", "pênc"),
        6 to listOf("شەش", "şeş"), 7 to listOf("حەوت", "حەفت", "heft"), 8 to listOf("هەشت", "heşt"), 9 to listOf("نۆ", "نەه", "neh"), 10 to listOf("دە", "دەه", "deh"),
        11 to listOf("یازدە", "یانزە", "یانزدە", "yazdeh", "yanzdeh"), 12 to listOf("دوازدە", "دوانزە", "دوانزدە", "diwanzdeh", "dwanzdeh", "donzdeh"),
        13 to listOf("سیازدە", "سێزدە", "سیانزە", "sêzdeh"), 14 to listOf("چواردە", "çardeh"), 15 to listOf("پازدە", "پانزە", "پانزدە", "panzdeh", "panze"),
        16 to listOf("شازدە", "شانزە", "şanzdeh"), 17 to listOf("حەڤدە", "hivdeh"), 18 to listOf("هەژدە", "hejdeh"), 19 to listOf("نۆزدە", "nozdeh"),
        20 to listOf("بیست", "bîst"), 30 to listOf("سی", "sî"), 40 to listOf("چل", "çil"), 50 to listOf("پەنجا", "pêncî"), 60 to listOf("شەست", "şest"),
    )
    private val half = listOf("نیو", "نیم", "nîv", "niv")
    private val and = setOf("و", "û", "u")
    private val hours = (1..12).toList()

    private class Near(val value: Int, val word: String)

    /**
     * The number a word was meant to be, or null when none is near enough or two are about equally near.
     * Measured on real mistakes and 4,700 ordinary words: .scratch/voice-commands/real/.
     */
    private fun nearest(heard: String, numbers: Collection<Int>, limit: Double): Near? {
        val said = heard.lowercase()
        if (said in half) return null // «سەعات نیو» is not nine
        val ranked = numbers.map { n -> n to ways.getValue(n).minOf { misheard(said, it) } }.sortedBy { it.second }
        if (ranked[0].second > limit || ranked[1].second - ranked[0].second < 0.1) return null
        return Near(ranked[0].first, ways.getValue(ranked[0].first).first { isLatin(it) == isLatin(said) })
    }

    /** How badly a whole word was misheard, with the models' own letter mistakes: 0 the same, 1 nothing alike. Counted per letter as Swift does. */
    private fun misheard(said: String, word: String): Double {
        val a = codes(said)
        val b = spelled.getOrPut(word) { codes(word) }
        val row = DoubleArray(b.size + 1)
        for (j in b.indices) row[j + 1] = row[j] + Letters.drop[b[j]]
        for (x in a) {
            var previous = row[0]
            row[0] += Letters.drop[x]
            for (j in b.indices) {
                val above = row[j + 1]
                row[j + 1] = minOf(above + Letters.drop[x], row[j] + Letters.drop[b[j]], previous + Letters.swap[(x shl 7) or b[j]])
                previous = above
            }
        }
        return row[b.size] / maxOf(a.size, b.size, 1)
    }

    private fun codes(word: String) = Letters.characters(word).map(Letters::code).toIntArray()
    /** The words compared with, from the fixed lists here: a sentence needs tens of thousands of comparisons. */
    private val spelled = ConcurrentHashMap<String, IntArray>()

    private fun isLatin(word: String) = word.codePointAt(0) < 0x0600

    /**
     * Corrects misheard numbers, only where nothing but a number fits: before «خولەک», «کاتژمێر», «ڕۆژ», and after «سەعات».
     * A timer starts at once, so there the word must be nearer. What stays unclear is left as heard: then the app asks.
     */
    private fun numbers(said: List<String>, timer: Boolean = false): List<String> {
        val limit = if (timer) 0.15 else 0.25
        val w = said.toMutableList()
        fun key(i: Int) = if (i in w.indices) ReminderParser.words(w[i]).keys.firstOrNull() ?: "" else ""
        fun isNumber(i: Int) = key(i).any { it.isDigit() } || KurdishNumbers.value(key(i)) != null
        fun isHour(i: Int) = key(i).any { it.isDigit() } || ReminderParser.number(key(i))?.let { it < 24 } == true
        fun replace(from: Int, to: Int, with: List<String>) { repeat(to - from + 1) { w.removeAt(from) }; w.addAll(from, with) }

        for (i in 1 until w.size) {
            if ((ReminderParser.unitSeconds(key(i)) ?: 900.0) == 900.0 && ReminderParser.dayUnit(key(i)) == null) continue
            if (isNumber(i - 1) || listOf("ێک", "ek").any { key(i).endsWith(it) }) continue
            var start = i - 1
            while (start > 1 && w[start - 1] in and && (isNumber(start - 2) || ReminderParser.unitSeconds(key(start - 2)) != null)) start -= 2
            // Anywhere else it may be the title: «سەعات ٥ چەند خولەک پیاسە بکەم».
            if (!(timer || start < i - 1 || key(start - 1) in ReminderParser.relativePrepositions || key(i + 1) in listOf("تر", "دیکە", "din"))) continue
            nearest(w[i - 1], ways.keys, limit)?.let { w[i - 1] = it.word }
        }

        var i = -1
        while (++i < w.size) {
            if (key(i) !in ReminderParser.clockMarkers) {
                // «کاتژمێریازە», «کاتژمێریان زەو»: written as one word.
                val marker = listOf("سەعات", "کاتژمێر", "saet").firstOrNull { key(i).startsWith(it) && w[i].length >= it.length + 3 }
                if (marker != null) {
                    val rest = w[i].drop(marker.length)
                    val hour = nearest(rest, hours, limit)
                    val joined = if (hour == null && i + 1 < w.size) nearest(rest + w[i + 1], hours, 0.15) else null
                    if (hour != null) replace(i, i, listOf(marker, hour.word))
                    else if (joined != null) replace(i, i + 1, listOf(marker, joined.word))
                    else continue
                } else if (distance(w[i], "سەعات") <= 1 && isHour(i + 1)) w[i] = "سەعات" // «ساعات»
                else continue
            }
            if (i + 1 >= w.size || isNumber(i - 1) || key(i - 1) in half) continue // «دوای دوو سەعات» is a length
            if (!isHour(i + 1)) {
                val hour = nearest(w[i + 1], hours, limit)
                val next = (i + 2 until i + 5).firstOrNull(::isHour)
                if (next != null) {
                    // Said again, clearer: «دووعەمزە دووعامزەخ دوازدە». The last one counts, if the others sound like it.
                    val meant = ReminderParser.number(key(next))
                    if ((i + 1 until next).all { nearest(w[it], hours, 0.6)?.value == meant }) repeat(next - i - 1) { w.removeAt(i + 1) }
                    else if (next == i + 2 && hour != null) continue // two different hours: ask
                }
                if (!isHour(i + 1)) {
                    val joined = if (hour == null && i + 2 < w.size) nearest(w[i + 1] + w[i + 2], hours, 0.15) else null
                    if (hour != null) w[i + 1] = hour.word
                    else if (joined != null) replace(i + 1, i + 2, listOf(joined.word))
                    else continue
                }
            }
            if (i + 3 < w.size && w[i + 2] in and && half.any { misheard(w[i + 3].lowercase(), it) <= 0.1 }) {
                w[i + 3] = if (isLatin(w[i + 3])) "nîv" else "نیو"
            }
        }
        return w
    }

    /** «تایمەر», «پایمەر», «تایمەرێکم»: one wrong letter, and an ending. */
    private fun isTimer(word: String) = (5..7).any { word.length >= it && word.length - it <= 4 && distance(word.take(it), "تایمەر") <= 1 }

    /** Splits and corrects lengths of time: «دەخولەک» → «دە خولەک», «دە دەقیتر» → «دە دەقەی تر». True when there was one. */
    private fun times(words: List<String>): Pair<List<String>, Boolean> {
        val out = mutableListOf<String>()
        var found = false
        var i = 0
        while (i < words.size) {
            val numberBefore = out.lastOrNull()?.let { last -> last in numbers || last.all { it.isDigit() } } ?: false
            val next = words.getOrNull(i + 1)
            var read = length(words[i], numberBefore)
            var used = 1
            // The model can also cut a word in two: «خووڵە ک».
            if (read == null && next != null && next.length <= 2 && next !in numbers && next != "و" && next != "تر") {
                read = length(words[i] + next, numberBefore)
                if (read != null) used = 2
            }
            if (read != null) found = true
            out += read ?: listOf(words[i])
            i += used
        }
        return out to found
    }

    private fun length(word: String, numberBefore: Boolean): List<String>? {
        val later = word.endsWith("تر") && word.length > 5
        val body = if (later) word.dropLast(2) else word
        fun unit(said: String) = units.firstOrNull { u -> said.firstOrNull() == u.first() && listOf(u, u + "ی").any { distance(said, it) <= 1 } }
        fun written(unit: String) = if (later) listOf(unit + "ی", "تر") else listOf(unit)
        unit(body)?.let { return if (numberBefore || later) written(it) else null }
        for (number in numbers) if (body.startsWith(number)) {
            // «دەسەڵات» is power, not ten hours.
            unit(body.drop(number.length))?.takeIf { it != "سەعات" || it in body }?.let { return listOf(number) + written(it) }
        }
        return null
    }

    private fun distance(a: String, b: String) = WakeWord.distance(plain(a), plain(b))

    /** Letters the models swap freely count as the same: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی. */
    internal fun plain(word: String) = word.replace('ڵ', 'ل').replace('ڕ', 'ر').replace('ۆ', 'و').replace('ێ', 'ی')
}
