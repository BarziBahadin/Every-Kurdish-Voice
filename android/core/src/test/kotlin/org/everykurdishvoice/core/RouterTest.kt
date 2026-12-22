package org.everykurdishvoice.core

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.CommandResult
import org.everykurdishvoice.core.commands.CommandStore
import org.everykurdishvoice.core.commands.HealthRecord
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.asWritten
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.ReminderStore
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import java.io.File
import java.nio.file.Files
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Routing order as on iOS: calling, then reminders, then fixed answers. */
class RouterTest {
    private var now = ZonedDateTime.of(2026, 12, 14, 20, 5, 0, 0, ZoneId.of("Asia/Baghdad"))
    private val saved = mutableListOf<Reminder>()
    private val folder = Files.createTempDirectory("router").toFile()
    @AfterEach fun cleanUp() { folder.deleteRecursively() }

    private val phone = object : VoiceCommands.Device {
        val opened = mutableListOf<VoiceCommands.Opening>()
        var alarms = 0
        override fun unlocked() = true
        override fun wouldAsk(permission: VoiceCommands.Permission) = false
        override suspend fun allowCamera() = true
        override suspend fun locate() = VoiceCommands.Located.Failed
        override suspend fun schedule(alarm: CommandStore.Alarm) = VoiceCommands.Scheduled.DONE.also { alarms += 1 }
        override fun cancelAlarm(id: String) = Unit
        override fun cancelAllAlarms() = true
        override fun isRinging(id: String) = false
        override suspend fun contacts() = emptyList<Person>()
        override fun battery() = null
        override fun offline() = false
        override fun freeSpace() = null
        override fun volume(): Int? = null
        override suspend fun open(what: VoiceCommands.Opening) = opened.add(what)
    }

    private val router = Router(
        calls = CallConversation(book = FamilyBook().link(Person("ئارام", "0750111"), Role.SON), contacts = { emptyList() }),
        reminders = ReminderConversation(object : ReminderStore {
            override fun all() = saved.toList()
            override fun save(reminder: Reminder) { saved += reminder }
            override fun remove(ids: Collection<String>) { saved.removeAll { it.id in ids } }
        }, clock = { now }),
        answers = QuickAnswer(),
        commands = VoiceCommands(CommandMatcher(CommandCatalog.all)::match, File(folder, "commands.json"), phone, { now }),
        clock = { now },
    )

    private fun say(text: String) = runBlocking { router.handle(text) }

    /** From .scratch/voice-commands/routing/main.swift: medicine questions and deleting health notes, with the real matcher. */
    @Test
    fun `no dose without a yes, and one health note can be deleted`() {
        val commands = router.commands
        for (s in listOf(
            "دەرمانم خوارد؟", "دەرمانم خوارد", "دەرمانەکەم خوارد", "ئایا دەرمانم خوارد", "ئایا دەرمانەکەم خوارد", "دەرمانم خوارد یان نا", "ئەرێ دەرمانم خوارد", "حەبەکەم خوارد",
            "gelo min dermanê xwe xwar", "ma min dermanê xwe xwar", "min derman xwar", "min niha dermanê xwe xwar",
        )) {
            say(s)
            assertTrue(commands.healthRecords.isEmpty(), "no dose without a yes: «$s» ${commands.message}")
            commands.clear()
        }
        for (s in listOf("ئێستا دەرمانم خوارد", "ئێستا دەرمانەکەم خوارد")) {
            say(s); assertEquals(1, commands.healthRecords.size, "logged at once: «$s» ${commands.message}")
            commands.deleteAll()
        }
        say("دەرمانەکەم خوارد"); say("بەڵێ")
        assertEquals(listOf(HealthRecord.Kind.MEDICINE), commands.healthRecords.map { it.kind }, "a yes logs it: ${commands.message}")
        for (s in listOf("دەرمانەکەم بسڕەوە", "تۆماری دەرمانەکەم بسڕەوە", "سڕینەوەی تۆماری دەرمان", "دەرمانەکەم بسرەوە", "tomara dermanê min jê bibe")) {
            say(s); assertTrue(commands.confirming, "delete one: «$s» ${commands.message}"); commands.clear()
        }
        for (s in listOf("لیستەکەم بسڕەوە", "دوایین تێبینی بسڕەوە", "شەکر لە لیستەکەم بسڕەوە", "بیرخستنەوەی دەرمان بسڕەوە")) {
            val found = commands.find(s)
            if (found is CommandResult.Run) assertTrue(found.match.spec.title != "سڕینەوەی تۆمار", "not a health note: «$s»")
        }
    }

    @Test
    fun `a call is confirmed before dialling`() {
        val ask = say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(HistoryAction.CALL, ask.history)
        assertNull(ask.dial)
        assertTrue(router.confirming)
        assertEquals("0750111", say("بەڵێ").dial?.number)
    }

    @Test
    fun `a dropped question is answered as a new request, or the drop is said`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals("ئێستا سەعات ٨:٠٥ی شەوە.", say("کاتژمێر چەندە؟").reply)
        assertTrue(!router.waiting)
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals("تێنەگەیشتم، پەیوەندی نەکرا.", say("ئەمڕۆ هەوا خۆشە").reply)
        say("بیرم بخەرەوە سەعات ٩ دەرمانەکەم بخۆم")
        assertEquals("هیچ نەگۆڕا.", say("ئەمڕۆ هەوا خۆشە").reply)
        assertTrue(saved.isEmpty())
    }

    @Test
    fun `a reminder, then a fixed answer, then plain text`() {
        assertEquals(HistoryAction.REMINDER, say("بیرم بخەرەوە سەعات ٩ دەرمانەکەم بخۆم").history)
        say("بەڵێ")
        assertEquals(1, saved.size)
        val time = say("کاتژمێر چەندە؟")
        assertEquals(HistoryAction.ANSWER, time.history)
        assertEquals("ئێستا سەعات ٨:٠٥ی شەوە.", time.reply)
        assertEquals(HistoryAction.NONE, say("ئەمڕۆ هەوا خۆشە").history)
    }

    @Test
    fun `stop returns the stop action and says nothing`() {
        val stop = say("بوەستە")
        assertEquals(Action.Stop, stop.action)
        assertEquals("", stop.reply)
    }

    @Test
    fun `repeat says the last reply of any feature`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        say("نا")
        assertEquals("باشە، پەیوەندی ناکەم.", say("دووبارەی بکەرەوە").reply)
    }

    @Test
    fun `a message asks first, then opens filled in`() {
        val ask = say("بە کوڕەکەم بڵێ من باشم")
        assertTrue(router.confirming && phone.opened.isEmpty(), ask.reply)
        assertEquals(HistoryAction.ANSWER, ask.history)
        say("بەڵێ")
        assertEquals(listOf<VoiceCommands.Opening>(VoiceCommands.Opening.Sms("0750111", "من باشم")), phone.opened)
    }

    @Test
    fun `a call request during a command question is a new request`() {
        say("بە کوڕەکەم بڵێ من باشم")
        val call = say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(HistoryAction.CALL, call.history)
        assertTrue(!router.commands.waiting && router.calls.confirming)
        assertEquals("0750111", say("بەڵێ").dial?.number)
        assertTrue(phone.opened.isEmpty())
    }

    @Test
    fun `a clear command drops a waiting call, ordinary speech drops a command question and says so`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        say("واتساپ بکەرەوە")
        assertTrue(!router.waiting && phone.opened.size == 1)
        say("بە کوڕەکەم بڵێ من باشم")
        val plain = say("ئەمڕۆ هەوا خۆشە")
        assertEquals("تێنەگەیشتم، هیچم نەکرد.", plain.reply)
        assertEquals(HistoryAction.NONE, plain.history)
        assertEquals(1, phone.opened.size)
    }

    @Test
    fun `call again asks for the last number dialled`() {
        assertNull(say("دووبارە پەیوەندی بکەرەوە").dial)
        say("پەیوەندی بە کوڕەکەم بکە"); say("بەڵێ")
        val again = say("دووبارە پەیوەندی بکەرەوە")
        assertTrue(router.confirming && again.dial == null, again.reply)
        assertEquals("0750111", say("بەڵێ").dial?.number)
    }

    @Test
    fun `copy takes the last sentence that was only written down, as it was said`() {
        say("ئەمڕۆ هەوا خۆشە")
        say("کاتژمێر چەندە؟")
        assertEquals(VoiceCommands.AppAction.Copy("ئەمڕۆ هەوا خۆشە"), say("قسەکەم کۆپی بکە").app)
    }

    @Test
    fun `a misheard reminder from real speech is repaired first`() {
        assertEquals(HistoryAction.REMINDER, say("بیرم پخەرەوە دەدەقەیتر نان بخۆم").history)
        assertTrue(router.reminders.confirming)
    }

    @Test
    fun `a tap after 60 seconds does nothing`() {
        say("بە کوڕەکەم بڵێ من باشم")
        now = now.plusSeconds(61)
        val son = router.calls.book.callList()[0]
        assertNull(runBlocking { router.pick(son) })
        assertTrue(phone.opened.isEmpty())
    }

    // Issue 01 (2026-12-22): Help first, whatever question is open; talk is never a yes.
    @Test
    fun `help wins over a clear command and any open question`() {
        for (text in listOf("فریام کەون باش نیم", "هاریکاریا من بکە", "Alîkarî lazim e", "ez ketim", "یارمەتیم بکە")) {
            say("بە کوڕەکەم بڵێ من باشم")
            val help = say(text)
            assertTrue(router.calls.pending?.phone == "112" && !router.commands.waiting && phone.opened.isEmpty() && help.dial == null, "$text: ${help.reply}")
            // Asked in Latin letters, the question is Kurmanji (issue 05).
            assertEquals(if (text.first().code < 0x0250) "Telefonî 112 bikim?" else "پەیوەندی بە ١١٢ بکەم؟", help.reply)
            router.clear()
            say("بیرم بخەرەوە سبەی سەعات پێنج دەرمانەکەم بخۆم")
            assertTrue(router.reminders.waiting)
            say(text)
            assertTrue(router.calls.pending?.phone == "112" && !router.reminders.waiting && saved.isEmpty(), "Help over a reminder question: $text")
            router.clear()
        }
    }

    /** iOS 42661c4: «دڵم دێشێت» never opens an app or a command over the Help question. */
    @Test
    fun `a cry keeps the help question over a command`() {
        for (text in listOf("دڵم زۆر دێشێت", "سەرم زۆر دێشێت", "خوێنم لێ دێت", "ماڵەکەمان دەسووتێت", "dilê min pir diêşe", "serê min diêşe", "گڵۆپەکە هەڵکە ئاگر")) {
            say("یارمەتی")
            say(text)
            assertTrue(router.calls.pending?.phone == "112" && !router.commands.waiting && phone.opened.isEmpty(), "Help stays open: $text")
            router.clear()
        }
    }

    @Test
    fun `talk is no yes to a message question`() {
        for (text in listOf("ئێستا هەوا باشە", "تەلەڤیزیۆنەکە کپ بکە", "باشە هەوا چۆنە", "ئەرێ دایکم هات")) {
            say("بە کوڕەکەم بڵێ من باشم")
            assertTrue(router.commands.confirming)
            say(text)
            assertTrue(phone.opened.isEmpty() && !router.commands.waiting, "talk is no yes: $text")
        }
    }

    @Test
    fun `the help button asks first and a tap on a name is that person`() {
        say("بە کوڕەکەم بڵێ من باشم")
        assertEquals("پەیوەندی بە ١١٢ بکەم؟", router.askForHelp().reply)
        assertTrue(!router.commands.waiting && router.calls.pending?.phone == "112")
        assertEquals("112", say("بەڵێ").dial?.number)

        val hawar = Person("هاوار", "0750888")
        router.calls.book = router.calls.book.link(hawar, Role.SON)
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(2, router.calls.choices.size)
        assertEquals("پەیوەندی بە هاوار بکەم؟", router.pickCall(hawar)?.reply)
        assertEquals("0750888", say("بەڵێ").dial?.number)
    }

    /** From .scratch/voice-commands/routing/main.swift: a request nothing understood gets the hint, ordinary dictation never does. */
    @Test
    fun `the hint`() {
        for (s in listOf(
            "تەلەڤیزیۆنەکە بکەرەوە", "دەرگاکە دابخە", "گۆرانییەکی خۆش لێ بدە", "ڕادیۆکە بوەستێنە", "تکایە هەواڵەکانم بۆ بخوێنەوە", "دەتوانیت گۆرانی بڵێیت",
            "فیلمێکم بۆ بدۆزەرەوە", "پیشانم بدە چۆن بیکەم", "نرخی زێڕم پێم بڵێ", "پەنجەرەکە ڤەکە", "Televîzyonê veke", "Ji kerema xwe stranekê bêje", "Muzîkê vêxe", "Tu dikarî stranekê bibêjî",
        )) assertTrue(Hints.looksLikeRequest(s), "hint for «$s»")
        val ordinary = listOf(
            "ئەمڕۆ لەگەڵ براکەم چووین بۆ بازاڕ و نانمان خوارد", "دوێنێ باران زۆر باری و کەس نەچووە دەرەوە", "ئەو وێنەیەم زۆر پێ جوانە", "ئاوەکە زۆر ساردە",
            "هەوا زۆر سارد بوو و باران دەباری", "دوێنێ لەگەڵ هاوڕێکانم چووین بۆ بازاڕ", "من ئەمڕۆ زۆر ماندووم", "کچەکەم هەفتەی داهاتوو دێتەوە", "چۆنی دایە گیان", "سوپاس بۆ خوا باشم",
            "دایکم گوتی دەرگاکە دابخە", "باوکم دەڵێت ڕادیۆکە بکوژێنەوە", "سڵاو لە هەمووان بکە", "کوڕەکەم دەرگاکەی کردەوە", "دەمەوێت سبەی بچم بۆ لای دکتۆر", "نانەکە لە فڕنەکەدایە",
            "تەلەفۆنەکەم لە ماڵەوە بەجێهێشت", "ساڵی پار باخچەکەمان زۆر سەوز بوو", "نەوەکانم هەموو ڕۆژێک یاری دەکەن", "ئێمە لە گوندێکی بچووک گەورە بووین", "بەیانیان چا و پەنیر دەخۆم",
            "دەبێت دەرگاکە بکەینەوە بۆ ئەوەی هەوا بێت", "مامۆستاکە وتی کتێبەکە بخوێنەوە", "هاوسێکەمان مێوانی زۆر بوو", "بەڵێ", "نەخێر", "سبەی",
            "Ez îro bi birayê xwe re çûm bazarê", "Hewa pir sar bû", "Diya min got derî veke", "Zarok li baxçe dilîzin", "Em ê sibê herin gund", "",
        )
        for (s in ordinary) assertTrue(!Hints.looksLikeRequest(s), "no hint for «$s»")
        assertTrue(ordinary.size >= 30)
        // Through the router: only when nothing else understood it, and in the interface language.
        val hint = say("دەرگاکە دابخە")
        assertTrue(hint.hint && hint.reply == "تێنەگەیشتم چیت دەوێت. دەست لە «چی بڵێم؟» بدە.", hint.reply)
        val plain = say("ئاوەکە زۆر ساردە")
        assertTrue(!plain.hint && plain.reply.isEmpty(), plain.reply)
        assertTrue(!say("کاتژمێر چەندە؟").hint)
        assertEquals("Min fêm nekir tu çi dixwazî. «Çi bêjim?» bitikîne.", Hints.text(kurmanji = true))
    }

    /** The note when a recording stops at its longest length (iOS `Reply.limit`). */
    @Test
    fun `the limit note`() {
        assertEquals("دوای بیست و نۆ چرکە وەستام. ئەگەر ماوتە، دووبارە قسە بکە.", Hints.limit(29, kurmanji = false))
        assertEquals("Piştî bîst û neh çirkeyan min rawestand. Heke hîn heye, dîsa biaxive.", Hints.limit(29, kurmanji = true))
    }

    /** From .scratch/voice-commands/routing/main.swift: Home cancels every kind of open question; a later «بەڵێ» does nothing. */
    @Test
    fun `Home cancels every open question`() {
        router.calls.book = router.calls.book.link(Person("دایکم", "0750777"), Role.MOTHER).link(Person("ئازاد", "0750112"), Role.SON)
        for (request in listOf("پەیوەندی بە دایکم بکە", "پەیوەندی بە کوڕەکەم بکە", "یارمەتی", "بیرم بخەرەوە سەعات ٩ دەرمان بخۆم")) {
            say(request)
            assertTrue(router.waiting, "«$request» asks something")
            router.clear()
            assertTrue(!router.waiting && router.reminders.message.isEmpty() && router.reminders.draft == null, "Home cancels «$request»")
            for (yes in listOf("بەڵێ", "یەکەم")) assertNull(say(yes).dial, "«$yes» after Home: «$request»")
            assertTrue(saved.isEmpty(), "nothing saved after Home: «$request»")
        }
    }

    /** The yes and no buttons send the words of the question that is open. */
    @Test
    fun `the answer buttons follow the question`() {
        say("telefonî kurê min bike")
        assertEquals(listOf("Erê", "Na"), router.yesNo)
        assertEquals("0750111", say(router.yesNo[0]).dial?.number)
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(listOf("بەڵێ", "نەخێر"), router.yesNo)
    }

    // «ئەمە ڕاستە» and a saved correction: the text on the result screen is a new request. Port of iOS .scratch/voice-commands/routing/main.swift.

    private var shown = ""
    private fun hear(text: String) = say(text).also { shown = it.reply }
    private fun fix(text: String) = runBlocking { router.correct(text, shown) }!!.also { shown = it.reply }
    private val plain = "هەوا زۆر سارد بوو و باران دەباری"

    @Test
    fun `a corrected command runs once`() {
        hear("تایمەرم زۆر جوانە")
        assertEquals(0, phone.alarms)
        fix("تایمەر بۆ ١٠ خولەک دابنێ")
        assertEquals(1, phone.alarms)
        assertTrue(fix("تایمەر بۆ ١٠ خولەک دابنێ").again, "a second tap doesn't run it again")
        assertEquals(1, phone.alarms)
    }

    @Test
    fun `corrected reminders, calls and Help ask first`() {
        hear(plain)
        assertTrue(router.offers(plain), "the button is there for text the app didn't act on")
        fix("بیرم بخەرەوە سەعات ٩ دەرمان بخۆم")
        assertTrue(router.reminders.confirming && saved.isEmpty(), "a corrected reminder asks first")

        hear(plain)
        assertNull(fix("پەیوەندی بە کوڕەکەم بکە").dial)
        assertTrue(router.calls.confirming, "a corrected call asks first")
        assertTrue(!router.offers("پەیوەندی بە کوڕەکەم بکە"), "no button once the app understood")
        val again = fix("پەیوەندی بە کوڕەکەم بکە ")
        assertTrue(again.again && again.dial == null && router.calls.confirming, "the button is never the «بەڵێ»")

        hear("یارمەتی")
        assertNull(fix("فریام بکەون").dial)
        assertTrue(router.calls.confirming, "corrected Help asks again")
    }

    @Test
    fun `confirmed plain text says it is saved, and is finished`() {
        hear(plain)
        val done = fix(plain)
        assertEquals(CorrectionTexts.saved(kurmanji = false), done.reply)
        assertTrue(done.hint && !done.again && !router.waiting)
        assertTrue(!router.offers(plain), "confirmed dictation is finished")
        assertTrue(fix(plain).again, "and doesn't run a third time")
    }

    @Test
    fun `a corrected yes answers nothing, and a correction replaces the question`() {
        for (open in listOf("پەیوەندی بە کوڕەکەم بکە", "یارمەتی", "بیرم بخەرەوە سەعات ٩ دەرمان بخۆم", "بە کوڕەکەم بڵێ من باشم")) {
            hear(open)
            assertTrue(router.waiting, "«$open» asks")
            val yes = fix("بەڵێ")
            assertTrue(!router.waiting && yes.dial == null && saved.isEmpty(), "a corrected «بەڵێ» doesn't answer «$open»")
            hear(open)
            fix("پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە")
            assertTrue(router.calls.confirming && router.calls.pending?.phone != "0750111" && !router.reminders.waiting && !router.commands.waiting, "the correction replaces the question of «$open»")
            router.clear()
        }
    }

    @Test
    fun `what the misheard command already did is said, not done again`() {
        val wrong = "تێبینی بنووسە نان"
        val right = "تێبینی بنووسە نانی گەرم"
        val reply = hear(wrong).reply
        assertTrue(fix(wrong).again && reply.isNotEmpty(), "a note is written once")
        val corrected = fix(right)
        assertTrue(corrected.reply.startsWith(CorrectionTexts.earlier(false, reply)) && router.commands.message != reply, "told what was done before: ${corrected.reply}")
        val back = fix(wrong)
        assertEquals(CorrectionTexts.earlier(false, reply), back.reply, "going back to the old text doesn't do it twice")
        assertTrue(back.again)
    }

    @Test
    fun `only spacing or keyboard letters is the same text`() {
        val text = ReviewedText()
        text.run("دایكم  هات،باش بوو")
        assertEquals(ReviewedText.Step.SayAgain, text.step("دایکم هات، باش بوو "), "same words")
        for ((a, b) in listOf("دەخولەک" to "دە خولەک", "سەعات 530" to "سەعات 5:30", "دەرمانەکەم خوارد" to "دەرمانەکەم خوارد؟")) {
            text.run(a)
            assertEquals(ReviewedText.Step.Run, text.step(b), "«$b» corrects «$a»")
        }
        text.run(plain); text.answered = false
        assertTrue(text.offers(plain, waiting = false) && !text.offers(plain, waiting = true) && text.offers("سەعات چەندە", waiting = true), "no button while its own choices are shown")
    }

    @Test
    fun `typed text that is a request stays as typed, the rest is repaired`() {
        val matcher = CommandMatcher(CommandCatalog.all)
        for (s in listOf("بیرم بخەرەوە سەعات ٥، دەرمانەکەم بخۆم", "تایمەر بۆ ١٠ خولەک دابنێ", "بیرخستنەوەکانم پیشان بدە", "دە خولەک چاوەڕێم کرد")) {
            assertEquals(s, asWritten(s, matcher.match(s), now), "as typed")
        }
        assertTrue(ReminderParser.parse(asWritten("بیرم پخەرەوە دەدەقەیتر نانی گەرم بخۆم", CommandResult.None, now), now)?.date != null, "one word corrected, the rest still misheard")
    }

    // The seven fixes from the iPhone review (iOS 513949e, 2bcea5d).
    private val eight = "بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم"
    private val nine = "بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی دەرمان بخۆم"
    private fun tap(text: String) = runBlocking { router.handle(text, tapped = true) }

    @Test
    fun `correcting a saved reminder tells that the first is still there, and it can be deleted`() {
        for (yes in listOf(::tap, ::say)) {
            saved.clear(); router.clear()
            say(eight)
            assertNull(router.stillThere)
            val done = yes("بەڵێ").reply
            assertEquals(1, router.reminders.added.size, "Undo can delete it")
            assertNull(router.stillThere, "not corrected yet")
            val asked = runBlocking { router.correct(nine, done) }!!
            assertTrue(router.reminders.confirming)
            val note = router.stillThere!!
            assertTrue("٨ی بەیانی" in note && "٩ی" !in note, note)
            assertEquals(note, asked.sayFirst)
            yes("بەڵێ")
            assertEquals(2, saved.size)
            assertEquals(note, router.stillThere, "as long as it is true")
            router.reminders.propose(router.firstReminders, remove = true)
            yes("بەڵێ")
            assertEquals(1, saved.size)
            assertNull(router.stillThere)
            assertTrue(router.reminders.added.isEmpty())
        }
        say("سەعات چەندە")
        assertTrue(router.firstReminders.isEmpty(), "another sentence starts fresh")
    }

    @Test
    fun `a correction belongs to its own text, also after a wake command`() {
        val wrong = "تێبینی بنووسە نام"; val right = "تێبینی بنووسە نان"
        val noted = say(wrong).reply
        val typing = router.edited()
        val other = say("سەعات چەندە").reply
        assertNull(runBlocking { router.correct(wrong, other, typing) }, "nothing was corrected")
        val outcome = runBlocking { router.correct(right, other, typing) }!!
        assertTrue(outcome.reply.startsWith(CorrectionTexts.earlier(false, noted)), outcome.reply)
    }

    @Test
    fun `a reminder saved before a wake command is still known to the correction`() {
        say(eight); tap("بەڵێ")
        val typing = router.edited()
        say("سەعات چەندە")
        runBlocking { router.correct(nine, "", typing) }
        assertTrue("٨ی بەیانی" in router.stillThere.orEmpty())
    }

    /** The hint page offers Google: never for Help, a call or an open question. */
    @Test
    fun `help, a call and an open question never get the hint page`() {
        assertTrue(say("دەرگاکە دابخە").hint)
        for (text in listOf("هاوار", "یارمەتیم بدە", "پەیوەندی بە دایکم بکە", "پەیوەندی بە شێرکۆ بکە")) {
            router.clear()
            assertTrue(!say(text).hint, text)
        }
        router.clear()
        say(eight)
        assertTrue(router.waiting)
        val outcome = say("دەرگاکە دابخە")
        assertTrue(!outcome.hint || !router.waiting, "a question still open has no hint")
    }
}
