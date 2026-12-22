package org.everykurdishvoice.core.reminders

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandId
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.CommandResult
import org.everykurdishvoice.core.commands.KurdishNumbers
import org.junit.jupiter.api.Test
import java.io.File
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Port of the "Misheard numbers" part of `.scratch/voice-commands/real/main.swift` (iOS 6aacaa9): what the speech models
 * really wrote for a number, put in a reminder. Each case's outcome is the one the iOS run gives. Thursday 17 Dec 2026, 13:20.
 */
class MisheardNumbersTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private val now = ZonedDateTime.of(2026, 12, 17, 13, 20, 0, 0, zone)
    private val failures = mutableListOf<String>()
    private fun check(ok: Boolean, what: String) { if (!ok) failures += what }
    private fun done() = assertTrue(failures.isEmpty(), failures.joinToString("\n"))

    /** The day, clock time and title of the reminder question, or "asks" when it opens the editor, or "nothing". */
    private fun asked(said: String): String {
        val r = ReminderParser.parse(SpokenTime.repair(said), now) ?: return "nothing"
        val date = r.date?.atZone(zone) ?: return "asks"
        return "${date.dayOfMonth}. ${date.hour}:${"%02d".format(date.minute)} ${r.title}"
    }

    @Test fun `three misheard twelves, a reminder at 12, tomorrow`() {
        for ((s, title) in listOf(
            "سەعات توانجە بیرم بخەرەوە ئاو بدەم بە گوڵەکان" to "ئاو بدەم بە گوڵەکان",
            "سەعات دووعەمزە دووعامزەخ دوازدە بیرم خەرەوە ئاو بدەم بە گوڵەکان" to "ئاو بدەم بە گوڵەکان",
            "سەعات دوازدە میرم خەرەوە ئاو بدەم بە گوڵەکان" to "ئاو بدەم بە گوڵەکان",
        )) check(asked(s) == "18. 12:00 $title", "twelve «$s» → ${asked(s)}")
        done()
    }

    private class Row(val heard: String, val said: String, val kind: String)
    private fun r(heard: String, said: String, kind: String) = Row(heard, said, kind)

    /** Sources: engine/evals/asr/, .scratch/{public-test,live-sorani,dialect,tts,omniasr-evaluation}/ and phone tests. */
    private val misheard = listOf(
        // Hours, Sorani
        r("کاتژمێرێک دوای نیوەڕۆ", "کاتژمێر یەک دوای نیوەڕۆ", A), r("سەعات ێک", "سەعات یەک", A),
        r("سەعات تۆ", "سەعات دوو", A), r("سەعات زوو", "سەعات دوو", A), r("سەعات دۆ", "سەعات دوو", R),
        r("سەعات سی", "سەعات سێ", R), r("سەعات سەی", "سەعات سێ", A),
        r("سەعات چواردە", "سەعات چوار", W), r("سەعات چوارە", "سەعات چوار", R), r("سەعات چوارێ", "سەعات چوار", R),
        r("سەعات پێن", "سەعات پێنج", R), r("سەعات پن", "سەعات پێنج", A), r("سەعات پێنچ", "سەعات پێنج", R), r("سەعات بێنج", "سەعات پێنج", R),
        r("سەعات پێنس", "سەعات پێنج", R), r("سەعات پێچ", "سەعات پێنج", A), r("سەعات پێش", "سەعات پێنج", A), r("سەعات پێست", "سەعات پێنج", A),
        r("سەعات شاش", "سەعات شەش", R), r("سەعات شەشو", "سەعات شەش", R), r("سەعات چەند", "سەعات شەش", A),
        r("سەعات حورس", "سەعات حەوت", A), r("سەعات حوج", "سەعات حەوت", A), r("سەعات حەود", "سەعات حەوت", R), r("سەعات حەڤ", "سەعات حەوت", A),
        r("سەعات حەفتا", "سەعات حەوت", R), r("سەعات هاوت", "سەعات حەوت", A),
        r("سەعات هەشتدا", "سەعات هەشت", A), r("سەعات شەش", "سەعات هەشت", W), r("سەعات حەوت", "سەعات هەشت", W), r("سەعات نۆ", "سەعات هەشت", W),
        r("کاتژمێر و نیو بەیانی", "کاتژمێر نۆ و نیو بەیانی", A), r("کاتژمێرن و نیو بەیانی", "کاتژمێر نۆ و نیو بەیانی", A), r("سەعات نوە", "سەعات نۆ", A),
        r("کاتژمێر دەشڵ", "کاتژمێر دە شەو", A), r("سەعات دا", "سەعات دە", A), r("سەعات دەبوو", "سەعات دە", A),
        r("کاتژمێریازە", "کاتژمێر یازدە", R), r("کاتژمێریاسە", "کاتژمێر یازدە", A), r("کاتژمێر یان زەو", "کاتژمێر یازدە", R),
        r("کات مەریازە", "کاتژمێر یازدە", A), r("کاتژمەریازە", "کاتژمێر یازدە", A), r("کاتژمێر تازە", "کاتژمێر یازدە", A),
        r("سەعات توانجە", "سەعات دوازدە", R), r("سەعات دووعەمزە", "سەعات دوازدە", A), r("سەعات دووعامزەخ", "سەعات دوازدە", A),
        r("سەعات جوانگە", "سەعات دوازدە", A), r("سەعات دۆزە", "سەعات دوازدە", A), r("ساعات دوانزە", "سەعات دوازدە", R), r("ساحات دوانزە", "سەعات دوازدە", A),
        // Half and quarter hours
        r("سەعات شەش و نێو", "سەعات شەش و نیو", R), r("سەعات حەوت و نیم", "سەعات حەوت و نیو", R), r("سەعات حەڤ و نێو", "سەعات حەوت و نیو", A),
        r("سەعات پێن و چارەک", "سەعات پێنج و چارەک", R), r("سەعات توانجە و چارەک", "سەعات دوازدە و چارەک", R),
        // Minutes
        r("سەعات حەوت و پازە خولەک", "سەعات حەوت و پازدە خولەک", R), r("سەعات حەوت و ڤیست خولەک", "سەعات حەوت و بیست خولەک", R),
        r("سەعات حەوت و ڤیس خولەک", "سەعات حەوت و بیست خولەک", A), r("سەعات حەوت و میس خولەک", "سەعات حەوت و بیست خولەک", A),
        r("سەعات حەوت و سێ خولەک", "سەعات حەوت و سی خولەک", W), r("سەعات حەوت و چلپێس خولەک", "سەعات حەوت و چل و پێنج خولەک", A),
        r("سەعات یازدە و سی و پێچ خولەک", "سەعات یازدە و سی و پێنج خولەک", A),
        r("دوای پێن خولەک", "دوای پێنج خولەک", R), r("دوای شیست خولەک", "دوای شەست خولەک", A), r("دوای شێست خولەک", "دوای شەست خولەک", R),
        r("دوای شەش خولەک", "دوای شەست خولەک", W), r("دوای بیست و پێنچ خولەک", "دوای بیست و پێنج خولەک", R), r("دوای یاخولەک", "دوای یەک خولەک", A),
    )
    /** The same in Kurmanji, Latin letters. */
    private val misheardKurmanji = listOf(
        r("saet dûr", "saet du", A), r("saet dûs", "saet du", A), r("saet sih", "saet sê", A), r("saet çi war", "saet çar", A), r("saet hev", "saet heft", A),
        r("saet şaş", "saet şeş", R), r("saet nihen", "saet neh", A), r("saet yanzdeh", "saet yazdeh", R), r("saet donzdeh", "saet diwanzdeh", R),
        r("saet du anzek", "saet diwanzdeh", W), r("saet donzdehwanan", "saet diwanzdeh", A), r("saet heft û panze deqe", "saet heft û panzdeh deqe", R),
        r("piştî sîp pênc deqeyan", "piştî sî û pênc deqeyan", A), r("piştî panze deqeyan", "piştî panzdeh deqeyan", R),
    )

    @Test fun `82 real mistakes - 30 right, 45 ask, 7 wrong, as on iOS`() {
        val score = mutableMapOf("right" to 0, "asks" to 0, "nothing" to 0, "wrong" to 0)
        for ((rows, carrier) in listOf(misheard to "بیرم بخەرەوە % نان بکڕم", misheardKurmanji to "bîne bîra min % nan bikirim")) {
            for (row in rows) {
                val want = asked(carrier.replace("%", row.said))
                val got = asked(carrier.replace("%", row.heard))
                check(':' in want, "the right words are understood: «${row.said}» → $want")
                val kind = if (got == want && ':' in want) "right" else if (got == "asks" || got == "nothing") got else "wrong"
                score[kind] = score.getValue(kind) + 1
                check(kind == row.kind, "«${row.heard}» for «${row.said}»: want ${row.kind}, got $kind ($got)")
            }
        }
        check(score == mapOf("right" to 30, "asks" to 45, "nothing" to 0, "wrong" to 7), "misheard numbers: $score")
        done()
    }

    @Test fun `where a number is not the only thing that fits, or two are possible, nothing is guessed`() {
        for (s in listOf("پەیوەندی بە دایکم بکە سەعات توانجە", "پەیوەندی بە ٠٧٥٠ پێن سەد بکە", "سەعات توانجە لە ماڵ بووم", "سەعات چەندە")) {
            check(SpokenTime.repair(s) == s, "no reminder or timer: «$s» → «${SpokenTime.repair(s)}»")
        }
        for ((s, want) in listOf(
            "بیرم بخەرەوە سەعات پێنج پێن نان بکڕم" to "17. 17:00 پێن نان بکڕم", // the title keeps its words
            "بیرم بخەرەوە سەعات پێنج ژمارەی پێن سەد بنووسم" to "17. 17:00 ژمارەی پێن سەد بنووسم",
            "بیرم بخەرەوە دوای دوو سەعات نان بکڕم" to "17. 15:20 نان بکڕم",
            "بیرم بخەرەوە سەعات پێن دوو نان بکڕم" to "asks", // five, or two?
            "بیرم بخەرەوە سەعات هەوت نان بکڕم" to "asks", // seven, or eight?
            "بیرم بخەرەوە سەعات نان بکڕم" to "asks",
            "بینە بیرا من سەعەت پێن دەرمانێ خۆ بخۆم" to "17. 17:00 دەرمانێ خۆ بخۆم",
            "بیرم بخەرەوە دوای پێچ ڕۆژ سەعات نۆ نان بکڕم" to "asks",
            "بیرم بخەرەوە دوای پێن ڕۆژ سەعات نۆ نان بکڕم" to "22. 9:00 نان بکڕم",
        )) check(asked(s) == want, "«$s» want $want, got ${asked(s)}")
        val change = ReminderCommand.parse(SpokenTime.repair("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات توانجە"))
        check(change is ReminderCommand.Change && change.query == "دەرمان" && "سەعات دوازدە" in change.to, "change by voice: $change")
        done()
    }

    @Test fun `a timer starts at once, so only a very near word counts`() {
        for ((s, want) in listOf(
            "تایمەر بۆ پێنچ خولەک دابنێ" to 300.0, "تایمەر بۆ بیست و پێنچ خولەک دابنێ" to 1500.0, "تایمەر بۆ دە خولەک دابنێ" to 600.0,
            "تایمەر بۆ پێن خولەک دابنێ" to null, "تایمەر بۆ ڤیست خولەک دابنێ" to null, "تایمەر بۆ چەند خولەک دابنێ" to null,
            "تایمەر بۆ یەک سەعات و پێچ خولەک دابنێ" to null, "تایمەر بۆ یەک سەعات و دە خولەک دابنێ" to 4200.0,
        )) {
            val got = KurdishNumbers.seconds(SpokenTime.repair(s))
            check(got == want, "timer «$s» → $got")
        }
        done()
    }

    @Test fun `ordinary speech from the scored clips stays as said`() {
        val challenge = File("../../engine/evals/asr/results/challenge-2026-12-14/outputs.json")
        val varieties = Json.parseToJsonElement(challenge.readText()).jsonObject.getValue("varieties").jsonObject
        val ordinary = varieties.values.flatMap { it.jsonObject.getValue("clips").jsonArray }
            .flatMap { clip -> listOf("reference", "prediction").map { clip.jsonObject.getValue(it).jsonPrimitive.content } }
            .filter { it.isNotEmpty() }.toSortedSet()
        check(ordinary.size >= 200, "enough ordinary sentences: ${ordinary.size}")
        val matcher = CommandMatcher(CommandCatalog.all)
        fun plain(s: String) = ReminderParser.words(s).raw
        for (s in ordinary) {
            val fixed = SpokenTime.repair(s)
            check(fixed == s, "ordinary speech changed: «$s» → «$fixed»")
            check(ReminderParser.parse(fixed, now) == null, "ordinary speech became a reminder: «$s»")
            val timed = (if (s.codePointAt(0) < 0x0600) "saet pênc " else "سەعات پێنج ") + s
            check(ReminderParser.parse(SpokenTime.repair(timed), now) == null, "ordinary speech with a time became a reminder: «$timed»")
            val found = matcher.match(fixed)
            check(!(found is CommandResult.Run && found.match.spec.id == CommandId.SetTimer), "ordinary speech set a timer: «$s»")
            // As the title of a reminder with a clear time, nothing in it is a number to repair.
            val full = (if (s.codePointAt(0) < 0x0600) "bîne bîra min saet neh " else "بیرم بخەرەوە سەعات نۆ ") + s
            check(plain(SpokenTime.repair(full)) == plain(full), "title changed: «$s» → «${SpokenTime.repair(full)}»")
        }
        // The number is missing: an ordinary word after «سەعات» may sound like an hour. iOS only reports these (13 of 4,685).
        val vocabulary = ordinary.flatMap { plain(it) }.toSortedSet()
        val taken = vocabulary.filter { word ->
            val said = if (word.codePointAt(0) < 0x0600) "bîne bîra min saet $word" else "بیرم بخەرەوە سەعات $word"
            ReminderParser.number(ReminderParser.words(word).keys[0]) == null && plain(SpokenTime.repair(said)) != plain(said)
        }
        println("ordinary: ${ordinary.size} sentences; ${taken.size} of ${vocabulary.size} words sound like an hour: ${taken.joinToString(" ")}")
        done()
    }

    private companion object {
        const val R = "right"
        const val A = "asks"
        const val W = "wrong"
    }
}
