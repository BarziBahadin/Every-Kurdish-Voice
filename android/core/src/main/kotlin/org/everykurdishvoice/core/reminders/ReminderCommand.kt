package org.everykurdishvoice.core.reminders

/** "What are my reminders?", "cancel the medicine reminder", "cancel all reminders", "change the medicine reminder to 6". Port of iOS `ReminderCommand`. */
sealed interface ReminderCommand {
    data object List : ReminderCommand
    data object CancelAll : ReminderCommand
    data class Cancel(val query: String) : ReminderCommand
    /** [to]: the new time when it was said with the change, else empty. */
    data class Change(val query: String, val to: String) : ReminderCommand

    companion object {
        private val nouns = listOf("بیرخستنەوە", "biranin", "بیرئینان", "ئاگادارکردنەوە")
        private val questions = setOf(
            "چین", "چییە", "چیە", "چی", "چ", "کامانەن", "کامەن", "بخوێنەوە", "بڵێ", "پیشان", "پیشانم", "هەیە", "هەن",
            "ci", "kijan", "bixwine", "bibeje", "hene", "چنە", "چنن", "بخوینە", "بێژە", "هەنە",
        )
        private val cancelWords = setOf(
            "هەڵبوەشێنەوە", "هەڵیبوەشێنەوە", "هەڵیانبوەشێنەوە", "بسڕەوە", "بیسڕەوە", "بیانسڕەوە", "لابە", "لایبە", "لایانبە",
            "هەڵوەشاندنەوە", "ڕەتکەرەوە", "betal", "rake", "jebibe", "ڕاکە", "بەتال", "ژێببە",
        )
        private val cancelPhrases = listOf(listOf("بەتاڵ", "بکەرەوە"), listOf("بەتاڵی", "بکەرەوە"), listOf("je", "bibe"), listOf("ژێ", "ببە"))
        private val changeWords = setOf(
            "بگۆڕە", "بیگۆڕە", "گۆڕە", "بگۆڕ", "بیگۆڕ", "بگوازەوە", "بیگوازەوە", "بگوهۆڕە", "بگوهۆڕ", "بگوهێڕە", "biguherine", "biguhere", "biguhure",
        )
        private val all = setOf("هەموو", "هەمووی", "هەموویان", "گشت", "گشتی", "تەواوی", "hemu", "gis", "هەمی", "هەمییان")
        private val filler = setOf(
            "ی", "بۆ", "کە", "من", "min", "ya", "yen", "یا", "یێ", "ئەو", "ew", "وێ", "تکایە", "bike", "بکە", "بکەرەوە", "bibe", "ببە",
            "ئۆڤانیا", "برادەر", "ovanya", "bradar",
        )
        private val pluralEndings = listOf("کان", "کانم", "کانت", "یەکم", "nen", "nan", "ێن")
        private val stemEndings = listOf("ەکانم", "ەکانی", "ەکان", "ەکەم", "ەکەی", "ەکەت", "ەکە", "یەکە", "ێکی", "ێک", "ەی", "ی", "م", "ێ", "ان", "an", "a", "e")

        fun parse(text: String): ReminderCommand? {
            val (raw, w) = ReminderParser.words(text)
            val noun = w.indexOfFirst { word -> nouns.any { word.startsWith(it) } }
            if (noun < 0) return null
            val verb = w.indices.lastOrNull { it > noun && w[it] in changeWords }
            if (verb != null && listOf("یەک", "ek").none { w[noun].endsWith(it) }) {
                // «… بگۆڕە بۆ سەعات ٦» or «… بۆ سەعات ٦ بگۆڕە»
                val time = if (verb < w.size - 1) verb + 1 else (noun until verb).firstOrNull { w[it] in listOf("بۆ", "bo") } ?: verb
                val name = (noun + 1 until minOf(verb, time)).filter { w[it] !in filler }.map { raw[it] }
                return Change(name.joinToString(" "), raw.drop(time).filter { it != raw[verb] }.joinToString(" "))
            }
            val used = mutableSetOf(noun)
            var cancel = false
            for (i in w.indices) if (w[i] in cancelWords) { cancel = true; used += i }
            for (phrase in cancelPhrases) {
                for (i in 0..(w.size - phrase.size)) {
                    if (w.subList(i, i + phrase.size) == phrase) { cancel = true; used += i until i + phrase.size }
                }
            }
            val plural = pluralEndings.any { w[noun].endsWith(it) }
            if (!cancel) {
                // "what are my reminders": the plural noun or a question word, and no time (a time means a new reminder)
                val asks = w.any { it in questions }
                return if ((plural || asks) && ReminderParser.parse("بیرخستنەوە $text")?.date == null) List else null
            }
            if (w.any { it in all }) return CancelAll
            val query = w.indices.filter { it !in used && w[it] !in filler }.map { raw[it] }
            return if (query.isEmpty() && plural) CancelAll else Cancel(query.joinToString(" "))
        }

        /** Reminders whose title shares a word stem with the spoken words: «دەرمانەکە» finds «دەرمانەکەم بخۆم». */
        fun matches(query: String, items: kotlin.collections.List<Reminder>): kotlin.collections.List<Reminder> {
            val wanted = ReminderParser.words(query).keys.map(::stem).filter { it.length >= 3 }.toSet()
            if (wanted.isEmpty()) return if (items.size == 1) items else emptyList()
            return items.filter { item ->
                ReminderParser.words(item.title).keys.map(::stem).any { word ->
                    wanted.any { word == it || (word.length >= 3 && it.startsWith(word)) || word.startsWith(it) }
                }
            }
        }

        private fun stem(word: String): String {
            var w = word
            while (true) {
                val ending = stemEndings.firstOrNull { w.endsWith(it) && w.length - it.length >= 3 } ?: return w
                w = w.dropLast(ending.length)
            }
        }
    }
}
