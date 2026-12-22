package org.everykurdishvoice.core.answers

import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestFactory
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Port of `.scratch/assistant/tests/main.swift`. Fixed moment: Monday 14 December 2026, 20:05 in Erbil. */
class QuickAnswerTest {
    private val baghdad = ZoneId.of("Asia/Baghdad")
    private val now = ZonedDateTime.of(2026, 12, 14, 20, 5, 0, 0, baghdad)
    private val morning = ZonedDateTime.of(2026, 12, 14, 9, 30, 0, 0, baghdad)
    private val suli = Place(35.56, 45.44)

    private data class Case(val question: String, val expected: String?, val at: ZonedDateTime, val place: Place? = null)

    @TestFactory
    fun `fixed answers`() = listOf(
        Case("کاتژمێر چەندە؟", "ئێستا سەعات ٨:٠٥ی شەوە", now),
        Case("سەعات چەندە", "٨:٠٥", now),
        Case("ئێستا کات چەندە؟", "٨:٠٥", now),
        Case("كاتژمێر چەندە", "٩:٣٠ی بەیانییە", morning),
        Case("Saet çend e?", "Niha saet 20:05 e", now),
        Case("کاتژمێر چەندە؟", "٧:٣٠ی ئێوارەیە", ZonedDateTime.of(2026, 12, 14, 19, 30, 0, 0, baghdad)), // 19:30 is evening, as in reminders
        Case("ئەمڕۆ چ ڕۆژێکە؟", "ئەمڕۆ دووشەممەیە", now),
        Case("ئەمڕۆ کام ڕۆژە؟", "دووشەممە", now),
        Case("ئەمڕۆ چ ڕۆژێکە؟", "ئەمڕۆ هەینییە", ZonedDateTime.of(2026, 12, 18, 12, 0, 0, 0, baghdad)), // ه, not CLDR's ھ
        Case("Îro çi roj e?", "Îro duşem e", now),
        Case("ئەمڕۆ بەروار چەندە؟", "ئەمڕۆ دووشەممە، ١٤ی کانوونی یەکەمی ٢٠٢٦.", now),
        Case("یارمەتیم بدە", null, now), // emergency help belongs to Calling, never "what can you do"
        Case("ئەمڕۆ چەندی مانگە؟", "٢٠٢٦", now),
        Case("بەرواری کۆچی چەندە؟", "ئەمڕۆ بە کۆچی ٥ی ڕەجەبی ١٤٤٨ە", now),
        Case("Dîroka hicrî çi ye?", "Îro bi hicrî 5 Receb 1448 e", now),
        Case("بەرواری کوردی چەندە؟", "٢٣ی سەرماوەزی ٢٧٢٦ی کوردییە", now),
        Case("ساڵی کوردی چەندە؟", "٢٧٢٦", now),
        Case("Dîrok çi ye?", "Îro duşem, 14 Kanûn 2026 e", now),
        Case("یەک و یەک چەندە؟", "دەکاتە ٢", now),
        Case("سێ جار چوار دەکاتە چەند؟", "دەکاتە ١٢", now),
        Case("بیست و پێنج و پێنج چەندە؟", "دەکاتە ٣٠", now),
        Case("بیست و پێنج جار دوو چەندە؟", "دەکاتە ٥٠", now),
        Case("دوو سەد و پەنجا کەم پەنجا چەندە؟", "دەکاتە ٢٠٠", now),
        Case("دە دابەش چوار چەندە؟", "دەکاتە ٢٫٥", now),
        Case("١٢ × ٤ چەندە؟", "دەکاتە ٤٨", now),
        Case("7+8=?", "دەکاتە ١٥", now),
        Case("دوو و سێ جار چوار چەندە؟", "دەکاتە ١٤", now),
        Case("Yek û yek çend e?", "Dike 2", now),
        Case("12 x 3 çend e?", "Dike 36", now),
        Case("پێنج دابەش سفر چەندە؟", "بە سفر دابەش ناکرێت", now),
        Case("کاتی بانگ کەیە؟", "کاتی بانگی ئەمڕۆ (بۆ هەولێر): بەیانی", now),
        Case("بانگی نیوەڕۆ کەیە؟", "بانگی نیوەڕۆ سەعات", now),
        Case("بانگی ئێوارە کاتژمێر چەندە؟", "بانگی ئێوارە", now),
        Case("نوێژی بەیانی کەیە؟", "بانگی بەیانی", now, suli),
        Case("Nimêja nîvro kengî ye?", "Nimêja Nîvro saet", now),
        Case("چی دەتوانیت بکەیت؟", "دەتوانم سەعات", now),
        Case("Tu dikarî çi bikî?", "Ez dikarim", now),
        Case("پایتەختی کوردستان کوێیە؟", null, now),
        Case("بە دایکم بڵێ دێمەوە", null, now),
        Case("دوو ڕۆژ لەمەوبەر چی بوو؟", null, now),
    ).map { c ->
        DynamicTest.dynamicTest(c.question) {
            val answer = QuickAnswer().answer(c.question, c.at, c.place)?.text
            if (c.expected == null) assertNull(answer) else assertTrue(answer?.contains(c.expected) == true, "got $answer")
        }
    }

    @Test
    fun `phone commands, in order, including repeat`() {
        val answers = QuickAnswer(battery = { null })
        val commands: List<Triple<String, String, Action?>> = listOf(
            Triple("دووبارەی بکەرەوە", "هێشتا هیچم نەگوتووە", null),
            Triple("چراکە هەڵکە", "چراکە داگیرسا", Action.Torch(true)),
            Triple("لایتەکە داگیرسێنە", "چراکە داگیرسا", Action.Torch(true)),
            Triple("فلاشەکە هەڵبکە", "چراکە داگیرسا", Action.Torch(true)),
            Triple("چراکە بکوژێنەوە", "چراکە کوژایەوە", Action.Torch(false)),
            Triple("لایتەکە دابخە", "چراکە کوژایەوە", Action.Torch(false)),
            Triple("چرایێ هەلکە", "چراکە داگیرسا", Action.Torch(true)),
            Triple("لایتێ ڤەمرینە", "چراکە کوژایەوە", Action.Torch(false)),
            Triple("Çirayê veke", "Çira hate vêxistin", Action.Torch(true)),
            Triple("Çirayê vemirîne", "Çira hate girtin", Action.Torch(false)),
            Triple("شاشەکە ڕووناکتر بکە", "ڕووناکتر کرا", Action.Brightness(true)),
            Triple("ڕووناکی زیاد بکە", "ڕووناکتر کرا", Action.Brightness(true)),
            Triple("ڕووناکی شاشەکە کەم بکەرەوە", "تاریکتر کرا", Action.Brightness(false)),
            Triple("روناهیێ زێدە بکە", "ڕووناکتر کرا", Action.Brightness(true)),
            Triple("روناهیێ کێم بکە", "تاریکتر کرا", Action.Brightness(false)),
            Triple("Ronahiyê zêde bike", "Ekran ronîtir bû", Action.Brightness(true)),
            Triple("Ekranê tarîtir bike", "Ekran tarîtir bû", Action.Brightness(false)),
            Triple("کاتژمێر چەندە؟", "ئێستا سەعات", null),
            Triple("دووبارەی بکەرەوە", "ئێستا سەعات", null),
            Triple("چیت گوت؟", "ئێستا سەعات", null),
            Triple("جارەکا دی بێژە", "ئێستا سەعات", null),
            Triple("Dubare bike", "ئێستا سەعات", null),
            Triple("بوەستە", "باشە", Action.Stop),
            Triple("بەسە", "باشە", Action.Stop),
            Triple("ڕاوەستە", "باشە", Action.Stop),
            Triple("Raweste", "Baş e", Action.Stop),
            Triple("Bes e", "Baş e", Action.Stop),
            Triple("دووبارەی بکەرەوە", "ئێستا سەعات", null),
        )
        for ((said, expected, action) in commands) {
            val reply = answers.answer(said, now)
            assertTrue(reply?.text?.contains(expected) == true && reply.action == action, "$said → $reply")
        }
        // Without a battery reading there is no fixed answer, and no crash.
        assertNull(answers.answer("پاتری چەندی ماوە؟", now))
        assertNull(answers.answer("دووبارە بیرم بخەرەوە کە دەرمانەکەم بخۆم", now))
        assertNull(answers.answer("ئەو پیاوە لە بەردەم دەرگاکە ڕاوەستا و ماوەیەکی زۆر چاوەڕێی کرد", now))
    }

    /** Tricky cases from the iOS code review (2026-12-14). Each was a real wrong answer before the fix. */
    @Test
    fun `tricky cases`() {
        val answers = QuickAnswer()
        val tricky: List<Triple<String, String?, Action?>> = listOf(
            Triple("Dubare bike", "Min hîn tiştek negotiye", null),
            Triple("دووبارەی بکەرەوە", "هێشتا هیچم نەگوتووە", null),
            Triple("کاتژمێر چەندە؟", "ئێستا سەعات", null),
            Triple("گوێم لێ نەبوو، تکایە دووبارەی بکەرەوە", "ئێستا سەعات", null),
            Triple("Ji kerema xwe dubare bike", "ئێستا سەعات", null),
            Triple("٢ + ٣ چەندە؟", "دەکاتە ٥", null),
            Triple("۵ × ۴ چەندە؟", "دەکاتە ٢٠", null),
            Triple("٢٫٥ جار ٤ چەندە؟", "دەکاتە ١٠", null),
            Triple("١٠٠ دابەش ٨ چەندە؟", "دەکاتە ١٢٫٥", null),
            Triple("Demên nimêjê çi ne?", "(ji bo Hewlêrê)", null),
            Triple("کاتی نوێژ چەندە؟", "(بۆ هەولێر)", null),
            Triple("چی بەسەر هات؟", null, null),
            Triple("بانگی دایکم بکە", null, null),
            Triple("Bangî diya min bike", null, null),
            Triple("ڕووناکی شاشەکە کەمێک زیاتر بکە", "ڕووناکتر", Action.Brightness(true)),
            Triple("ئێستا مانگی چەندە؟", "کانوونی یەکەم", null),
            Triple("کاتژمێر بە کوردی چەندە؟", "ئێستا سەعات", null),
            Triple("Saet çend e?", "20:05", null),
            Triple("چی دەتوانیت بکەیت؟", "چرا", null),
        )
        for ((said, expected, action) in tricky) {
            val reply = answers.answer(said, now)
            if (expected == null) assertNull(reply, said)
            else assertTrue(reply?.text?.contains(expected) == true && reply.action == action, "$said → $reply")
        }
    }

    /** A fixed answer needs a question to the app, not only the word in the sentence (iOS 915fe98, 2026-12-22). */
    @Test
    fun `answers only a question`() {
        val answers = QuickAnswer(battery = { 50 })
        val questions = listOf(
            "سەعات", "کاتژمێر", "سەعات چەندە ئێستا", "تکایە پێم بڵێ سەعات چەندە",
            "دەزانیت سەعات چەندە", "سەعاتم پێ بڵێ", "کاتی نوێژ", "نوێژی عەسر سەعات چەندە",
            "بانگی شێوان", "کەی بانگی مەغریب دەدات", "ئەمڕۆ بەروار", "بەروار",
            "پێنج کۆ سێ دەکاتە چەند", "گڵۆپەکە هەڵکە", "تکایە دەنگەکەت نەبیستم دووبارەی بکەرەوە", "saet",
            "ji kerema xwe saet çend e", "tu dizanî saet çend e", "demên nimêjê", "nimêja êvarê",
            "kengî ezan e", "îro çi roj e", "dîroka îro", "saet çend e niha",
            "ئەڤرۆ چ ڕۆژە",
        )
        val statements = listOf(
            "سەعات پێنج لە ماڵ دەرچووم", "دوێنێ دوو سەعات چاوەڕێی پاسەکەم کرد", "چەند سەعاتێک لەوێ بووین", "پێش نوێژ",
            "نوێژم کرد", "ez ê careke din werim malê", "ew merivekî nezan e", "کوڕەکەم سەعات هەشت دەگاتە ماڵ",
            "باوکم هەموو بەیانییەک نوێژ دەکات", "دوای نوێژ نانمان خوارد", "سەعاتەکەم لە ماڵ بەجێهێشت", "ئەو پیاوە نوێژی خۆی کرد و چووە دەرەوە",
            "ئەو بەروارە بۆ من زۆر گرنگە", "لە بەرواری لەدایکبوونی کوڕەکەمدا میوانمان هەبوو", "لە مێژووی کوردیدا ساڵی سەخت زۆر بوون", "سێ کوڕ و دوو کچم هەیە چەند جوانن",
            "خەڵکەکە لە کاتی بانگدا هاتن بۆ مزگەوت و چەند کەسێک لە دەرەوە بوون", "ئەوان نازانن سەعات چەندە چونکە لەو گوندە کەس کاتژمێری نەبوو", "لایتی ئۆتۆمبێلەکە پێویستە چاک بکرێت و دەرگاکە دابخە", "saet di pêncan de ez ji malê derketim",
            "min du saetan li bendê ma", "bavê min her roj nimêj dike", "piştî nimêjê me nan xwar", "dîroka gelê kurd dirêj e",
            "ew dîrok ji bo min girîng e", "wî got saet çend e", "di wê demê de çi roj bû nayê bîra min lê hewa pir sar bû", "me li pirtûka dîrokê nihêrî",
            "سەعەت پێنجێ ئەز ژ مال دەرکەفتم", "بابێ من نڤێژ کر و چوو",
        )
        assertTrue(questions.filter { answers.peek(it, now) == null }.isEmpty(), "a question: ${questions.filter { answers.peek(it, now) == null }}")
        assertTrue(statements.filter { answers.peek(it, now) != null }.isEmpty(), "not a question: ${statements.filter { answers.peek(it, now) != null }}")
    }

    @Test
    fun `torch and brightness limits`() {
        assertEquals("ببورە، چراکە کار ناکات.", QuickAnswer.torchFailed(kurmanji = false))
        assertEquals("Bibore, çira naxebite.", QuickAnswer.torchFailed(kurmanji = true))
        assertEquals(1.0, QuickAnswer.nextBrightness(0.9, up = true), 0.001)
        assertEquals(1.0, QuickAnswer.nextBrightness(1.0, up = true), 0.001)
        assertEquals(0.05, QuickAnswer.nextBrightness(0.1, up = false), 0.001)
        assertEquals(0.25, QuickAnswer.nextBrightness(0.5, up = false), 0.001)
    }

    @Test
    fun `battery level is read out`() {
        assertEquals("پاترییەکەت لە سەدا ٨٠ی ماوە.", QuickAnswer(battery = { 80 }).answer("پاتری چەندی ماوە؟", now)?.text)
    }

    @Test
    fun `Erbil prayer times within 2 minutes of an independent timetable`() {
        // pray.zone, 18 Dec 2025: 05:37 12:02 14:34 16:52 18:19
        val reference = listOf(5 + 37.0 / 60, 12 + 2.0 / 60, 14 + 34.0 / 60, 16 + 52.0 / 60, 18 + 19.0 / 60)
        val computed = PrayerTimes.hours(ZonedDateTime.of(2025, 12, 18, 12, 0, 0, 0, baghdad), PrayerTimes.ERBIL)
        reference.zip(computed).forEach { (r, c) -> assertTrue(abs(r - c) * 60 <= 2, "off by ${abs(r - c) * 60} min") }
    }

    @Test
    fun `Kurdish solar date`() {
        assertEquals(KurdishDate(23, 9, 2726), KurdishDate.of(now.toLocalDate()))
        assertEquals(KurdishDate(1, 1, 2726), KurdishDate.of(java.time.LocalDate.of(2026, 3, 21)))
    }

    /** From .scratch/assistant/tests/main.swift: «repeat» must not read out on a locked phone what was answered while it was unlocked. */
    @Test
    fun `locked repeat`() {
        var locked = false
        val answers = QuickAnswer(unlocked = { !locked })
        answers.lastReply = "تێبینییەکانت: کلیلەکە لای ئازادە"
        locked = true
        assertEquals("سەرەتا مۆبایلەکە بکەرەوە.", answers.answer("دووبارەی بکەرەوە", now)?.text, "locked: a private reply is not repeated")
        assertEquals("Pêşî telefonê veke.", answers.answer("careke din bibêje", now)?.text, "locked, Kurmanji")
        locked = false
        assertTrue(answers.answer("دووبارەی بکەرەوە", now)?.text.orEmpty().contains("کلیلەکە"), "unlocked again: it is")
        locked = true
        answers.lastReply = "ئێستا سەعات ٩ی بەیانییە."
        assertTrue(answers.answer("دووبارەی بکەرەوە", now)?.text.orEmpty().contains("٩"), "locked: what was said while locked is repeated")
    }
}
