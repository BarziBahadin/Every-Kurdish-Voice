package org.everykurdishvoice.core.commands

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.answers.Place
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import org.everykurdishvoice.core.commands.CommandId.*
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import org.everykurdishvoice.core.commands.VoiceCommands.Located
import org.everykurdishvoice.core.commands.VoiceCommands.Opening
import org.everykurdishvoice.core.commands.VoiceCommands.Outcome
import org.everykurdishvoice.core.commands.VoiceCommands.Permission
import org.everykurdishvoice.core.commands.VoiceCommands.Scheduled
import org.everykurdishvoice.core.reminders.Frequency
import org.everykurdishvoice.core.reminders.Reminder
import java.io.File
import java.net.URLDecoder
import java.nio.file.Files
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Copied from .scratch/voice-commands/actions/main.swift, with Android's ways to open things. Matching, the phone and
 * the clock are stand-ins. Expected dates were worked out by hand or with published tables, not with the app's code.
 */
class VoiceCommandsTest {
    private fun at(month: Int, day: Int, hour: Int, minute: Int = 0, year: Int = 2026) = ZonedDateTime.of(year, month, day, hour, minute, 0, 0, ZoneId.of("Asia/Baghdad"))
    private fun expect(ok: Boolean, label: String, got: Any? = "") = assertTrue(ok, "$label, got: $got")
    private fun reminder(title: String, at: ZonedDateTime, frequency: Frequency = Frequency.ONCE) = Reminder(title = title, at = at.toInstant().toEpochMilli(), frequency = frequency)

    private val folders = mutableListOf<File>()
    @AfterTest fun cleanUp() = folders.forEach { it.deleteRecursively() }

    /** One phone with its own folder. [say] is a sentence the matcher is sure about, [hear] any other sentence. */
    private inner class Phone(val folder: File = Files.createTempDirectory("commands").toFile().also { folders += it }) : VoiceCommands.Device {
        var now = at(12, 17, 11)
        val opened = mutableListOf<String>()
        var opens = true
        val table = mutableMapOf<String, CommandResult>()
        var location: Located = Located.At(Place(36.19, 44.01))
        var located = 0
        var cameraAllowed = true
        var alarmResult = Scheduled.DONE
        val alarms = mutableMapOf<String, ZonedDateTime>()
        var contacts: List<Person>? = emptyList()
        var contactsAsked = 0
        var battery: VoiceCommands.Battery? = VoiceCommands.Battery(80, true)
        var offline = false
        var context = VoiceCommands.Context()
        var unlocked = true
        var undecided = false
        var ringing = mutableSetOf<String>()
        var alarmsStick = false
        /** Runs while the phone is busy: in the middle of every permission, place, alarm or open. */
        var meanwhile: (() -> Unit)? = null
        val app = VoiceCommands({ table[it] ?: CommandResult.None }, File(folder, "commands.json"), this, { now })
        val reply get() = app.message

        override fun unlocked() = unlocked
        override fun wouldAsk(permission: Permission) = undecided
        override suspend fun allowCamera() = cameraAllowed.also { meanwhile?.invoke() }
        override suspend fun locate(): Located { located++; meanwhile?.invoke(); return location }
        override suspend fun schedule(alarm: CommandStore.Alarm): Scheduled {
            if (alarmResult == Scheduled.DONE) alarms[alarm.id] = java.time.Instant.ofEpochMilli(alarm.end).atZone(now.zone)
            meanwhile?.invoke()
            return alarmResult
        }
        override fun cancelAlarm(id: String) { alarms -= id; ringing -= id }
        override fun cancelAllAlarms(): Boolean { if (alarmsStick) return false; alarms.clear(); ringing.clear(); return true }
        override fun isRinging(id: String) = id in ringing
        override suspend fun contacts(): List<Person>? { contactsAsked++; meanwhile?.invoke(); return contacts }
        override fun battery() = battery
        override fun offline() = offline
        override fun freeSpace() = 12_400_000_000
        var volume: Int? = null
        override fun volume() = volume
        override suspend fun open(what: Opening): Boolean {
            opened += when (what) {
                is Opening.App -> "app:" + what.packages[0]
                is Opening.OwnApp -> "own:" + what.kind
                is Opening.Sms -> "sms:${what.number}&body=${what.body}"
                is Opening.Link -> URLDecoder.decode(what.uri, "UTF-8")
                is Opening.VideoCall -> "video:" + what.number
                Opening.Camera -> "camera"
                Opening.InternetSettings -> "internet"
            }
            meanwhile?.invoke()
            return opens
        }

        fun match(id: CommandId, rest: String = "", title: String = id.key) = CommandMatch(CommandSpec(id, title, emptyList()), rest, 1.0)
        suspend fun say(id: CommandId, text: String = "فەرمان", rest: String = ""): Outcome {
            table[text] = CommandResult.Run(match(id, rest))
            return app.receive(text, context).also { table -= text }
        }
        suspend fun hear(text: String) = app.receive(text, context)
    }
    private fun has(phone: Phone, vararg parts: String, label: String) = assertTrue(parts.all { it in phone.reply }, "$label, got: ${phone.reply}")

    private val son = Person("ئازاد", "0750 111 2222")
    private val mother = Person("نەسرین", "+964 770 333 4444")
    private val family = FamilyBook().link(son, Role.SON).link(mother, Role.MOTHER)

    @Test fun `Messages - always yes first, never a guessed person`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family)
        expect(p.say(SendFine, rest = "بە کوڕەکەم") == Outcome.Handled, "message is handled")
        expect(p.app.confirming && p.app.waiting && p.opened.isEmpty(), "nothing opens before «بەڵێ»")
        has(p, "ئازاد", "من باشم", label = "question names the person and the words")
        expect(p.hear("بەڵێ") == Outcome.Handled, "yes is handled")
        expect(p.opened.firstOrNull().orEmpty() == "sms:07501112222&body=من باشم", "yes opens the message", p.opened.firstOrNull().orEmpty())
        expect(!p.app.waiting && p.contactsAsked == 0, "done, and Contacts was not needed")

        p.say(SendFine, rest = "بە کوڕەکەم"); p.hear("نەخێر")
        expect(p.opened.size == 1 && !p.app.waiting, "no drops it")
        p.say(SendFine, rest = "بە کوڕەکەم"); p.hear("")
        expect(p.opened.size == 1 && !p.app.waiting, "silence drops it")
        p.say(SendFine, rest = "بە کوڕەکەم"); p.now = p.now.plusSeconds(61)
        expect(!p.app.confirming && !p.app.waiting, "the question ends by itself after 60 s")
        expect(p.hear("بەڵێ") == Outcome.NotMine && p.opened.size == 1, "yes after 60 s does nothing")
        p.say(SendFine, rest = "بە کوڕەکەم")
        expect(p.hear("پەیوەندی بە دایکم بکە") == Outcome.NotMine && p.opened.size == 1, "a call request is not a yes")
        p.say(SendFine, rest = "بە کوڕەکەم")
        p.say(OpenYouTube, "یوتیوب بکە")
        expect(p.opened.size == 2 && p.opened[1] == "app:com.google.android.youtube" && !p.app.waiting, "another command replaces the question", p.opened)
        p.say(SendFine, rest = "بە کوڕەکەم")
        expect(p.hear("یارمەتی") == Outcome.NotMine && !p.app.waiting, "a cry for help is never swallowed")

        p.say(SendFine)
        expect(p.app.people == listOf(mother, son) && !p.app.confirming && p.app.waiting, "nobody named: the linked family", p.app.people)
        p.hear("کوڕەکەم")
        expect(p.app.confirming && p.app.people.isEmpty(), "a name said picks the person")
        has(p, "ئازاد", label = "and asks about that person")
        p.hear("نا")
        p.say(SendFine)
        p.app.pick(mother)
        expect(p.app.confirming && p.opened.size == 2, "a tap still asks «بەڵێ»")
        p.hear("ئەرێ")
        expect(p.opened.lastOrNull().orEmpty().startsWith("sms:+9647703334444&body="), "mother's number", p.opened.lastOrNull().orEmpty())

        val before = p.opened.size
        p.contacts = listOf(Person(name = "شیلان ئەحمەد", phone = "0770"), Person(name = "شیلان عەلی", phone = "0771"))
        p.say(SendFine, rest = "بە شیلان")
        expect(p.app.people.size == 2 && !p.app.confirming, "two people with one name = ask which")
        p.hear("نەخێر")
        p.say(SendFine, rest = "بە دلێر")
        expect(p.app.people == listOf(mother, son), "unknown name = offer the family, never a guess")
        has(p, "نەدۆزییەوە", label = "and say the name wasn't found")
        p.contacts = null
        p.say(SendFine, rest = "بە دلێر")
        has(p, "ڕێکخستنەکان", label = "Contacts refused: say where to allow it")
        expect(p.opened.size == before, "still nothing opened")

        val alone = Phone()
        alone.say(SendFine)
        expect(alone.app.confirming && alone.app.people.isEmpty() && alone.opened.isEmpty(), "no family: asks first")
        alone.hear("بەڵێ")
        expect(alone.opened.firstOrNull().orEmpty() == "sms:&body=من باشم", "then a message without a recipient", alone.opened.firstOrNull().orEmpty())
    }

    @Test fun `WhatsApp only when allowed and said`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family)
        p.say(SendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest = "بە واتساپ بە کوڕەکەم"); p.hear("بەڵێ")
        expect(p.opened.lastOrNull().orEmpty().startsWith("sms:"), "WhatsApp said but not allowed: Messages", p.opened)
        p.context = p.context.copy(whatsAppAllowed = true)
        p.say(SendFine, rest = "بە کوڕەکەم"); p.hear("بەڵێ")
        expect(p.opened.lastOrNull().orEmpty().startsWith("sms:"), "allowed but not said: Messages")
        p.say(SendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest = "بە واتساپ بە کوڕەکەم"); p.hear("بەڵێ")
        expect(p.opened.lastOrNull().orEmpty() == "whatsapp://send?phone=9647501112222&text=من باشم", "Iraqi number, +964 rule", p.opened.lastOrNull().orEmpty())
        p.opens = false
        p.say(SendFine, "بە واتساپ بە کوڕەکەم بڵێ من باشم", rest = "بە واتساپ بە کوڕەکەم"); p.hear("بەڵێ")
        has(p, "واتساپ نەکرایەوە", label = "WhatsApp missing is said")
    }

    @Test fun `Every fixed message, in Sorani`() = runBlocking<Unit> {
        val words = listOf(
            SendCallMe to "پەیوەندیم پێوە بکە", SendOnMyWay to "لە ڕێگام", SendWhereAreYou to "لە کوێیت", SendNeedYou to "پێویستم پێتە",
            SendGoodMorning to "بەیانیت باش", SendGoodNight to "شەوت باش", SendThanks to "سوپاس", SendArrived to "گەیشتم",
            SendLate to "دوا دەکەوم", SendDinner to "نانی ئێوارە", SendBread to "نان بهێنە", SendBringMedicine to "دەرمانەکەم",
            SendAtDoctor to "دکتۆر", SendUnwell to "باش نیم", SendHowAreYou to "چۆنی", SendWhenComing to "کەی دێیت", SendComeHere to "وەرە بۆ لام",
            SendMissYou to "بیرت دەکەم", SendHappyEid to "جەژنت پیرۆز", SendHappyNewroz to "نەورۆزت پیرۆز", SendHappyBirthday to "لەدایکبوونت پیرۆز",
            SendCondolence to "سەرەخۆشی", SendGetWell to "چاک ببیتەوە", SendAtHome to "لە ماڵەوەم", SendCantTalk to "ناتوانم قسە بکەم",
            SendCallLater to "دواتر", SendPickMeUp to "بەدوامدا", SendWater to "ئاو بهێنە",
        )
        for ((id, body) in words) {
            val p = Phone()
            p.context = p.context.copy(book = family)
            p.say(id, rest = "بە دایکم")
            expect(p.opened.isEmpty(), "$id asks first")
            p.hear("بەڵێ")
            expect(p.opened.firstOrNull().orEmpty().contains(body), "$id text", p.opened.firstOrNull().orEmpty())
    }
        val k = Phone()
        k.context = k.context.copy(book = family)
        k.say(SendFine, "ji kurê min re bêje ez baş im", rest = "ji kurê min re")
        k.hear("erê")
        expect(k.opened.firstOrNull().orEmpty() == "sms:07501112222&body=Ez baş im.", "Latin request: Kurmanji message", k.opened.firstOrNull().orEmpty())
    }

    @Test fun `Location, call again, video`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family)
        p.say(SendLocation, rest = "بۆ کوڕەکەم")
        expect(p.located == 0, "no location before «بەڵێ»")
        p.hear("بەڵێ")
        expect(p.opened.firstOrNull().orEmpty().contains("query=36.19") && p.opened.firstOrNull().orEmpty().contains("44.01"), "location link", p.opened.firstOrNull().orEmpty())
        p.location = Located.Denied
        p.say(SendLocation, rest = "بۆ کوڕەکەم"); p.hear("بەڵێ")
        expect(p.opened.size == 1, "refused location opens nothing")
        has(p, "ڕێکخستنەکان", label = "and says to allow it")

        p.say(CallAgain)
        expect(p.opened.size == 1 && !p.app.waiting, "no earlier call: nothing to repeat")
        p.context = p.context.copy(lastDialled = "07501112222")
        p.say(CallAgain)
        has(p, "ئازاد", label = "call again names the person")
        expect(p.opened.size == 1, "and asks first")
        expect(p.hear("بەڵێ") == Outcome.Call(Person(name = "ئازاد", phone = "07501112222")) && p.opened.size == 1, "then the app calls, after the reply")

        p.say(VideoCall, rest = "بە دایکم")
        expect(p.opened.size == 1, "video asks first"); p.hear("بەڵێ")
        expect(p.opened.lastOrNull() == "video:+9647703334444", "video", p.opened)
        val alone = Phone()
        alone.say(VideoCall)
        expect(!alone.app.waiting && alone.opened.isEmpty(), "video needs a person")
    }

    @Test fun `Not sure, ordinary speech, older requests`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family)
        expect(p.hear("دوێنێ چووم بۆ بازاڕ") == Outcome.NotMine && p.reply.isEmpty(), "ordinary speech")
        val three = listOf(p.match(OpenWhatsApp, title = "واتساپ بکەرەوە"), p.match(OpenCamera, title = "کامێرا بکەرەوە"), p.match(AddToList, rest = "نان", title = "بخەرە لیستەکەم"))
        p.table["؟"] = CommandResult.Choose(three)
        expect(p.hear("؟") == Outcome.Handled && p.app.choices.size == 3 && p.app.waiting && !p.app.confirming, "three closest")
        expect(p.opened.isEmpty(), "nothing runs while unsure")
        p.hear("کامێرا")
        expect(p.opened == listOf("camera") && p.app.choices.isEmpty(), "a word from one title runs it")
        p.hear("؟"); p.hear("یەکەم")
        expect(p.opened == listOf("camera", "app:com.whatsapp"), "«یەکەم» runs the first", p.opened)
        p.hear("؟"); p.say(AddToList, "بیخەرە لیستەکەم")
        p.say(ShowList)
        has(p, "نان", label = "saying a choice keeps the words heard before")
        p.hear("؟"); p.hear("نەخێر")
        expect(!p.app.waiting && p.opened.size == 2, "no closes the choices")
        p.hear("؟"); p.app.pick(three[0], p.context)
        expect(p.opened.size == 3, "a tap runs it")
        // Asked in Kurmanji: Kurmanji titles, said or tapped, and a request for the older code stays Kurmanji.
        val light = CommandMatch(CommandSpec(title = "چراکە هەڵکە", slots = emptyList(), canonical = "چراکە هەڵکە", kurmanji = "Çirayê vêxe"), "", 1.0)
        val camera = CommandMatch(CommandSpec(OpenCamera, "کامێرا بکەرەوە", emptyList(), kurmanji = "Kamera veke"), "", 1.0)
        p.table["tiştek"] = CommandResult.Choose(listOf(light, camera)); p.table["چی"] = CommandResult.Choose(listOf(light, camera))
        p.hear("tiştek")
        expect("Çirayê vêxe" in p.reply && "چرا" !in p.reply && p.app.yesNo == listOf("Erê", "Na"), "Kurmanji choices", p.reply)
        expect(p.hear("Çirayê") == Outcome.Reroute("Çirayê vêxe"), "a Kurmanji word picks, and stays Kurmanji", p.reply)
        p.hear("چی")
        expect("چراکە هەڵکە" in p.reply && p.app.yesNo == listOf("بەڵێ", "نەخێر"), "Sorani choices", p.reply)
        expect(p.app.pick(light, p.context) == Outcome.Reroute("چراکە هەڵکە"), "Sorani stays Sorani")
        p.table["؟"] = CommandResult.Choose(listOf(p.match(SendFine, rest = "بە کوڕەکەم")))
        p.hear("؟"); p.app.pick(p.app.choices[0], p.context)
        expect(p.app.confirming && p.opened.size == 3, "a tapped message still asks «بەڵێ»")
        p.app.clear()
        expect(!p.app.waiting, "clear")
        val old = CommandSpec(title = "چرا", slots = emptyList(), canonical = "چراکە هەڵکە")
        p.table["چرا هەلکا"] = CommandResult.Run(CommandMatch(old, "", 1.0))
        expect(p.hear("چرا هەلکا") == Outcome.Reroute("چراکە هەڵکە"), "older request is rerouted")
    }

    @Test fun `Notes, list and health - one local file`() = runBlocking<Unit> {
        val p = Phone()
        val file = File(p.folder, "commands.json")
        p.say(WriteNote)
        expect(!file.exists(), "an empty note writes nothing")
        p.say(ShowNotes); has(p, "نییە", label = "no notes yet")
        p.say(DeleteNote); expect(!p.app.waiting, "no note to delete: no question")
        p.say(WriteNote, rest = "کە کلیلەکە لای ئازادە"); p.say(WriteNote, rest = "بۆ دکتۆر بچم")
        p.say(ShowNotes); has(p, "کلیلەکە لای ئازادە", "بۆ دکتۆر بچم", label = "notes as said")
        p.say(DeleteNote)
        has(p, "بۆ دکتۆر بچم", label = "the question shows the last note")
        p.say(ShowNotes); has(p, "بۆ دکتۆر بچم", label = "not deleted before «بەڵێ»")
        p.say(DeleteNote); p.hear("بەڵێ"); p.say(ShowNotes)
        expect(!p.reply.contains("بۆ دکتۆر بچم") && p.reply.contains("کلیلەکە"), "only the last note is deleted", p.reply)
        p.say(Undo); p.say(ShowNotes); has(p, "بۆ دکتۆر بچم", label = "undo brings it back")
        p.say(Undo); has(p, "نییە", label = "undo works once")

        p.say(AddToList, rest = "نان و شیر"); p.say(AddToList, rest = "٢ کیلۆ شەکر")
        p.say(ShowList); has(p, "نان", "شیر", "٢ کیلۆ شەکر", label = "shopping list")
        expect(!p.reply.contains("نان و شیر"), "two things are two lines", p.reply)
        p.say(ClearList); p.hear("نا"); p.say(ShowList); has(p, "شیر", label = "no keeps the list")
        p.say(ClearList); p.hear("بەڵێ"); p.say(ShowList); has(p, "بەتاڵ", label = "yes empties it")
        p.say(ClearList); expect(!p.app.waiting, "empty list: no question")

        p.say(WritePressure, rest = ""); p.say(ShowPressure); has(p, "نییە", label = "no numbers: nothing written")
        p.say(WritePressure, rest = "١٨٠ لەسەر ١١٠")
        expect(p.reply == "نووسیم: ١٨٠ لەسەر ١١٠.", "pressure is repeated, not judged", p.reply)
        p.say(ShowPressure); has(p, "١٨٠ لەسەر ١١٠", "ئەمڕۆ سەعات ١١ی بەیانی", label = "pressure")
        p.say(WriteSugar, rest = "سەد و چل"); p.say(ShowSugar); has(p, "سەد و چل", label = "sugar as said")

        p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "no record is not a no")
        p.say(TookMedicine, "ئێستا دەرمانەکەم خوارد", rest = "ئێستا"); p.now = p.now.plusSeconds(3600); p.say(DidTakeMedicine)
        has(p, "سەعات ١١ی بەیانی", label = "taken at 11")
        p.say(DrankWater); p.say(DrankWater); p.say(WaterToday); has(p, "٢", label = "two glasses")
        p.now = at(12, 18, 9)
        p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "yesterday's medicine doesn't count")
        p.say(WaterToday); expect(!p.reply.contains("٢"), "yesterday's water doesn't count", p.reply)

        val again = Phone(folder = p.folder)
        again.say(ShowSugar); has(again, "سەد و چل", label = "kept after a restart")
        file.writeText("broken")
        val damaged = Phone(folder = p.folder)
        damaged.say(ShowSugar); has(damaged, "نییە", label = "damaged file: starts empty")
        damaged.say(DrankWater)
        val aside = p.folder.listFiles()!!.filter { "damaged" in it.name }
        expect(aside.size == 1 && aside[0].readText() == "broken", "damaged file kept aside", aside)

        val locked = Phone(folder = p.folder)
        file.setReadable(false)
        locked.say(DrankWater); has(locked, "نەمتوانی", label = "unreadable file: says so")
        file.setReadable(true)
        locked.say(WaterToday); has(locked, "١", label = "and it was not overwritten")
    }

    @Test fun `Timers, alarms`() = runBlocking<Unit> {
        val p = Phone()
        p.say(TimeLeft); has(p, "نییە", label = "no timer")
        p.say(SetTimer, "تایمەر دابنێ"); expect(p.alarms.isEmpty() && !p.reply.isEmpty(), "no time heard: asks for it")
        val spans = listOf(
            "تایمەر بۆ ١٠ خولەک دابنێ" to 600, "تایمەر بۆ بیست و پێنج خولەک دابنێ" to 1500, "تایمەر بۆ سەعاتێک و نیو دابنێ" to 5400,
            "تایمەر بۆ ١ کاتژمێر و ٣٠ خولەک" to 5400, "تایمەر بۆ نیو سەعات" to 1800, "تایمەر ٣٠ چرکە" to 30, "تایمەر بۆ ٩٠ خولەک" to 5400,
            "tîmerê ji bo 10 deqeyan deyne" to 600, "تایمەر بۆ سەعات ٥ دابنێ" to 21600,
        )
        for ((text, seconds) in spans) {
            p.say(SetTimer, text)
            expect(p.alarms.size == 1 && p.alarms.values.firstOrNull() == p.now.plusSeconds(seconds.toLong()), text, p.alarms.values)
    }
        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); has(p, "١٠ خولەک", label = "timer reply")
        p.now = p.now.plusSeconds(180)
        p.say(TimeLeft); has(p, "٧ خولەک", label = "seven minutes left")
        p.say(StopTimer); expect(p.alarms.isEmpty(), "timer stopped")

        p.now = at(12, 17, 11)
        val wakes = listOf(
            "سەعات ٧ هەڵمبستێنە" to at(12, 18, 7), "سەعات حەوت و نیو هەڵمبستێنە" to at(12, 18, 7, 30), "سەعات ٥ی ئێوارە هەڵمبستێنە" to at(12, 17, 17),
            "سبەی سەعات ٦ هەڵمبستێنە" to at(12, 18, 6), "دوای ٣٠ خولەک هەڵمبستێنە" to at(12, 17, 11, 30), "saet 7 min şiyar bike" to at(12, 18, 7),
            "سەعات ٢ هەڵمبستێنە" to at(12, 17, 14),
        )
        for ((text, date) in wakes) {
            p.say(WakeMe, text)
            expect(p.alarms.size == 1 && p.alarms.values.firstOrNull() == date, text, p.alarms.values)
    }
        p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); has(p, "سبەی سەعات ٧ی بەیانی", label = "wake-up is said back")
        p.say(WakeMe, "هەڵمبستێنە"); expect(p.alarms.size == 1, "no time: nothing changes")
        p.say(StopTimer); expect(p.alarms.size == 1 && p.app.confirming, "the wake-up alarm is not dropped without «بەڵێ»")
        p.hear("بەڵێ"); expect(p.alarms.isEmpty(), "then it is")
        p.alarmResult = Scheduled.DENIED
        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); has(p, "ڕێکخستنەکان", label = "alarms refused")
        p.say(TimeLeft); has(p, "نییە", label = "and no timer is claimed")

        p.say(Stopwatch); p.now = p.now.plusSeconds(200)
        p.say(TimeLeft); has(p, "٣ خولەک و ٢٠ چرکە", label = "counted 3:20")
        p.say(StopTimer); has(p, "٣ خولەک و ٢٠ چرکە", label = "stopped at 3:20")
        p.say(StopTimer); has(p, "نییە", label = "nothing left to stop")
    }

    @Test fun `Today and the doctor`() = runBlocking<Unit> {
        val p = Phone()
        expect(p.say(Today) == Outcome.App(AppAction.TodayReminders), "today opens the list")
        has(p, "هیچ", label = "nothing today")
        p.say(DoctorVisit); has(p, "نییە", label = "no doctor's visit")
        p.context = p.context.copy(reminders = listOf(reminder("بچم بۆ لای دکتۆر", at(12, 20, 10)), reminder("دەرمان بخۆم", at(12, 1, 20), Frequency.DAILY),
                               reminder("مزگەوت", at(12, 18, 12), Frequency.WEEKLY)))
        p.say(Today)
        expect(p.reply.contains("دەرمان بخۆم") && !p.reply.contains("دکتۆر") && !p.reply.contains("مزگەوت"), "only today's", p.reply)
        p.say(DoctorVisit); has(p, "یەکشەممە سەعات ١٠ی بەیانی", label = "visit on Sunday 20 December")
    }

    @Test fun `Prayer, sun and dates - 17 December 2026 is a Thursday, 8 Rajab 1448`() = runBlocking<Unit> {
        val p = Phone()
        p.say(NextPrayer); has(p, "نیوەڕۆ", "١٢", "هەولێر", label = "noon prayer next")
        p.say(UntilPrayer); has(p, "١ کاتژمێر", label = "one hour to it")
        p.say(Sunset); has(p, "٤:٥١", "هەولێر", label = "sunset")
        p.say(Sunrise); has(p, "سبەی", "٧:", label = "sunrise has passed: tomorrow's")
        p.now = at(12, 17, 5); p.say(Sunrise); has(p, "ئەمڕۆ", "٧:٠٩", label = "sunrise today")
        p.now = at(12, 17, 23); p.say(NextPrayer); has(p, "بەیانی", "سبەی", label = "after the night prayer: tomorrow's dawn")
        p.now = at(12, 17, 11); p.say(Qibla)
        p.say(NextPrayer); expect(!p.reply.contains("هەولێر"), "own place: no note about Erbil")
        p.say(Qibla); has(p, "باشوور", "ڕۆژئاوا", "١٩٥", label = "qibla from Erbil is 195°")
        p.location = Located.At(Place(59.33, 18.07))
        p.say(Qibla); has(p, "١٤٨", label = "qibla from Stockholm is 148°")
        p.location = Located.Denied; p.say(Qibla); has(p, "ڕێکخستنەکان", label = "qibla without location")

        p.say(Tomorrow); has(p, "هەینی، ١٨ی کانوونی یەکەمی ٢٠٢٦", label = "tomorrow")
        p.say(Yesterday); has(p, "چوارشەممە، ١٦ی", label = "yesterday")
        p.say(UntilNewroz); has(p, "٩٤ ڕۆژ", label = "94 days to 21 March")
        p.say(Ramadan); has(p, "٨ی شوبات", "٥٣ ڕۆژ", "ڕۆژێک", label = "Ramadan 1448")
        p.say(Eid); has(p, "جەژنی ڕەمەزان", "٩ی ئازار", "ڕۆژێک", label = "Eid al-Fitr 1448")
        p.say(UntilFriday); has(p, "١ ڕۆژ", label = "Friday is tomorrow")
        p.say(Month); has(p, "١٢", "کانوونی یەکەم", label = "month")
        p.say(Season); has(p, "پاییز", label = "autumn until 21 December")
        p.say(TimeAbroad, "لە ئەڵمانیا سەعات چەندە؟"); has(p, "ئەڵمانیا", "سەعات ٩ی بەیانی", label = "Germany is 2 h behind in winter")
        p.say(TimeAbroad, "لە ئەلمانیا سەعات چەندە"); has(p, "سەعات ٩ی", label = "spelled with ل")
        p.say(TimeAbroad, "لەوێ سەعات چەندە"); has(p, "وڵات", label = "asks which country")
        p.say(Age, "تەمەنم چەندە"); has(p, "١٩٥٠", label = "asks for the birth year with an example")
        p.say(Age, "لە هەزار و نۆسەد و پەنجا لەدایکبووم، تەمەنم چەندە"); has(p, "٧٦", label = "1950 → 76 this year")
        p.say(Age, "تەمەنم چەندە"); has(p, "٧٦", label = "year remembered")
        p.now = at(3, 21, 9, year = 2027); p.say(UntilNewroz); has(p, "ئەمڕۆ نەورۆزە", label = "Newroz itself")
        p.now = at(2, 20, 9, year = 2027); p.say(Ramadan); has(p, "ئێستا ڕەمەزانە", label = "during Ramadan")
        p.now = at(12, 17, 11)
        p.say(Tomorrow, "sibê çi roj e"); has(p, "În, 18", label = "Latin request, Kurmanji reply")
    }

    @Test fun `Maps and other apps`() = runBlocking<Unit> {
        val p = Phone()
        for ((id, query) in listOf(NearPharmacy to "pharmacy", NearHospital to "hospital", NearMosque to "mosque", NearShop to "grocery",
                            NearPetrol to "gas station", NearBakery to "bakery", NearBank to "bank", NearDoctor to "doctor",
                            NearRestaurant to "restaurant", NearPark to "park", NearDentist to "dentist", NearOptician to "optician", NearPolice to "police station",
                            NearCafe to "cafe", NearHotel to "hotel", NearToilet to "public toilet", NearBusStation to "bus station", NearButcher to "butcher",
                            NearGreengrocer to "greengrocer", NearMechanic to "car repair", NearBarber to "barber", NearExchange to "currency exchange")) {
            p.say(id)
            expect(p.opened.lastOrNull().orEmpty() == "geo:0,0?q=$query", "$id", p.opened.lastOrNull().orEmpty())
    }
        p.say(GoTo, rest = "بۆ هەولێر"); expect(p.opened.lastOrNull().orEmpty() == "https://www.google.com/maps/dir/?api=1&destination=هەولێر", "go to Erbil", p.opened.lastOrNull().orEmpty())
        p.say(WhereAmI); expect(p.opened.lastOrNull() == "https://www.google.com/maps/@?api=1&map_action=map", "where am I", p.opened.lastOrNull() ?: "")
        p.opens = false; p.say(NearBank); has(p, "نەکرایەوە", label = "Maps missing is said"); p.opens = true

        val before = p.opened.size
        p.say(GoHome); expect(p.app.confirming && p.opened.size == before && p.located == 0, "home unknown: asks first")
        p.hear("نا"); p.say(GoHome); expect(p.app.confirming, "no saves nothing")
        p.hear("بەڵێ"); expect(p.located == 1 && p.opened.size == before, "home saved here")
        p.say(GoHome); expect(p.opened.lastOrNull() == "https://www.google.com/maps/dir/?api=1&destination=36.19,44.01", "directions home", p.opened.lastOrNull() ?: "")
        p.app.forgetHome(); p.say(GoHome); expect(p.app.confirming, "home can be forgotten")
        p.app.clear()
        p.say(SaveHome); expect(p.app.confirming && !p.app.knowsHome, "«this is my home» asks: it replaces the old one")
        p.hear("بەڵێ"); expect(p.app.knowsHome, "then saves it")

        val opened = p.opened.size
        p.say(FindCar); expect(p.opened.size == opened, "no car saved: the map stays shut"); has(p, "نازانم", label = "and says so")
        p.location = Located.Failed; p.say(SaveCar); p.say(FindCar); expect(p.opened.size == opened, "no place found: nothing saved")
        p.location = Located.At(Place(36.2, 44.02)); p.say(SaveCar); has(p, "ئۆتۆمبێل", label = "car saved")
        p.location = Located.At(Place(35.5, 45.4)); p.say(FindCar)
        val walk = "https://www.google.com/maps/dir/?api=1&destination=36.2,44.02&travelmode=walking"
        expect(p.opened.last() == walk, "walks back to the car", p.opened.last())
        p.say(SaveCar); p.say(Undo); expect(!p.app.confirming, "undo puts the old place back at once"); p.say(FindCar)
        expect(p.opened.last() == walk, "the first place again", p.opened.last())

        for ((id, link) in listOf(OpenWhatsApp to "app:com.whatsapp", OpenYouTube to "app:com.google.android.youtube", OpenFacebook to "app:com.facebook.katana", OpenMessenger to "app:com.facebook.orca",
                           OpenViber to "app:com.viber.voip", OpenInstagram to "app:com.instagram.android", OpenTikTok to "app:com.zhiliaoapp.musically", OpenTelegram to "app:org.telegram.messenger", OpenSnapchat to "app:com.snapchat.android",
                           OpenGoogleMaps to "app:com.google.android.apps.maps", OpenTranslate to "app:com.google.android.apps.translate", OpenCalendar to "own:CALENDAR", OpenPhotos to "own:GALLERY",
                           OpenMusic to "own:MUSIC", OpenMessages to "own:MESSAGING", OpenEmail to "own:EMAIL", OpenBrowser to "https:")) {
            p.say(id); expect(p.opened.lastOrNull().orEmpty().startsWith(link), "$id", p.opened.lastOrNull() ?: "")
    }
        p.opens = false; p.say(OpenViber); expect(p.reply == "ڤایبەر نەکرایەوە.", "app missing is said, without guessing why", p.reply); p.opens = true
        p.say(SearchGoogle, rest = "نرخی زێڕ"); expect(p.opened.lastOrNull().orEmpty() == "https://www.google.com/search?q=نرخی زێڕ", "Google", p.opened.lastOrNull().orEmpty())
        p.say(SearchYouTube, rest = "حەسەن زیرەک"); expect(p.opened.lastOrNull().orEmpty() == "https://www.youtube.com/results?search_query=حەسەن زیرەک", "YouTube search", p.opened.lastOrNull().orEmpty())
        val count = p.opened.size; p.say(SearchGoogle); expect(p.opened.size == count && !p.reply.isEmpty(), "nothing to search for: asks")
    }

    @Test fun `The phone and the app's own screens`() = runBlocking<Unit> {
        val p = Phone()
        p.say(OpenCamera); expect(p.opened == listOf("camera"), "camera"); p.opened.clear()
        expect(p.say(Selfie) == Outcome.App(AppAction.Selfie), "selfie")
        expect(p.say(Magnify) == Outcome.App(AppAction.Magnifier), "magnifier")
        p.cameraAllowed = false
        expect(p.say(Magnify) == Outcome.Handled, "camera refused"); has(p, "ڕێکخستنەکان", label = "and says to allow it")

        p.say(IsCharging); has(p, "٨٠", label = "charging"); val charging = p.reply
        p.battery = VoiceCommands.Battery(80, false); p.say(IsCharging); expect(p.reply != charging, "not charging is different")
        p.say(IsOnline); expect(p.opened == listOf("internet"), "the phone's own page shows whether it is online"); p.opened.clear()
        p.offline = true; p.say(IsOnline); has(p, "نییە", label = "offline for certain"); expect(p.opened.isEmpty(), "and opens nothing")
        p.say(FreeSpace); has(p, "١٢ گێگابایت", label = "free space")
        p.say(EmergencyNumbers); has(p, "١١٢", label = "112")
        p.context = p.context.copy(book = p.context.book.copy(emergency = son)); p.say(EmergencyNumbers, "ژمارەکانی فریاکەوتن پیشان بدە"); has(p, "١١٢", "ئازاد", "٠٧٥٠", label = "and the family's contact")
        expect(p.opened.isEmpty() && !p.app.waiting, "showing numbers calls nobody")

        for ((id, action) in listOf(FamilyPhotos to AppAction.FamilyPhotos, ShowHistory to AppAction.History, BiggerText to AppAction.BiggerText, SmallerText to AppAction.SmallerText,
                             DarkScreen to AppAction.DarkScreen, LightScreen to AppAction.LightScreen, ListenAgain to AppAction.ListenAgain, ChangeDialect to AppAction.ChangeDialect,
                             DialPad to AppAction.DialPad, FindPhone to AppAction.FindPhone, NormalText to AppAction.NormalText, OpenSettings to AppAction.Settings,
                             KeepScreenOn to AppAction.KeepScreenOn, LetScreenSleep to AppAction.LetScreenSleep)) {
            expect(p.say(id) == Outcome.App(action), "$id")
    }
        p.volume = 35; p.say(Volume); has(p, "٣٥", "دوگمە", label = "how loud, and which button changes it")
        p.volume = null; p.say(Volume); expect(p.reply.contains("دوگمە") && !p.reply.contains("سەدا"), "unknown volume isn't invented", p.reply)
        expect(p.say(CopyText) == Outcome.Handled, "nothing to copy")
        p.context = p.context.copy(transcript = "سڵاو")
        expect(p.say(CopyText) == Outcome.App(AppAction.Copy("سڵاو")), "copy")
        expect(p.say(ShareText) == Outcome.Handled && p.app.confirming, "share asks first")
        expect(p.hear("بەڵێ") == Outcome.App(AppAction.Share("سڵاو")), "then shares")

        p.say(Dollars, "١٠٠ دۆلار بکە بە دینار"); has(p, "نرخ", label = "no rate yet: asks for it")
        p.say(Dollars, "نرخی سەد دۆلار سەد و پەنجا هەزارە"); p.say(Dollars, "٢٠ دۆلار بکە بە دینار")
        has(p, "٣٠ هەزار", label = "20 dollars at 150,000 per hundred")
        p.say(Dollars, "نرخی دۆلار ١٤٥٠"); p.say(Dollars, "سەد دۆلار بکە بە دینار"); has(p, "١٤٥ هەزار", label = "a rate per dollar")
        expect(p.say(ShowCommands) == Outcome.App(AppAction.CommandList) && p.reply.length < 120 && !p.reply.isEmpty(), "the list of commands is a screen", p.reply)
    }

    @Test fun `Only the person's own dose and glass is logged`() = runBlocking<Unit> {
        val p = Phone()
        p.say(TookMedicine, "دەرمانەکەی دایکم خوارد", rest = "دایکم")
        expect(p.app.choices.map { it.spec.id } == listOf(TookMedicine, DidTakeMedicine), "mum took hers: ask which", p.app.choices.map { it.spec.id })
        p.hear("نا"); p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "nothing was logged")
        p.say(TookMedicine, "ئێستا دەرمانەکەم خوارد", rest = "ئێستا"); p.say(DidTakeMedicine)
        has(p, "سەعات ١١", label = "small words are fine")
        val q = Phone()
        q.say(TookMedicine, "دوێنێ دەرمانەکەم خوارد", rest = "دوێنێ"); q.app.pick(q.app.choices[0], q.context)
        has(q, "نووسیم", label = "a tap on the choice logs it")
        q.say(DrankWater, "دایکم ئاوی خواردەوە", rest = "دایکم"); expect(q.app.choices.size == 2, "the same for water")
    }

    // From .scratch/voice-commands/actions/main.swift (issue 07).
    @Test fun `A question is never a dose - the recogniser writes no question mark`() = runBlocking<Unit> {
        for (text in listOf("دەرمانم خوارد؟", "ئایا دەرمانم خوارد", "ئایا دەرمانەکەم خوارد", "دەرمانم خوارد یان نا", "ئەرێ من دەرمانێ خۆ خوار", "gelo min dermanê xwe xwar", "ma min dermanê xwe xwar")) {
            val p = Phone()
            p.say(TookMedicine, text, rest = if (text.startsWith("ئایا")) "ئایا" else "")
            expect(!p.app.waiting && (p.reply.contains("نازانم") || p.reply.contains("nizanim")), "a question gets an answer: $text", p.reply)
            p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "and logs nothing: $text")
        }
        for (text in listOf("دەرمانم خوارد", "دەرمانەکەم خوارد", "min dermanê xwe xwar")) {
            val p = Phone()
            p.say(TookMedicine, text)
            expect(p.app.confirming, "statement or question? It asks: $text", p.reply)
            p.hear("نەخێر"); p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "no logs nothing: $text")
            p.now = p.now.plusSeconds(30); p.say(TookMedicine, text); p.now = p.now.plusSeconds(40)
            p.hear("بەڵێ"); expect(p.reply.contains("١١") || p.reply.contains("11"), "yes logs it: $text", p.reply)
            p.say(DidTakeMedicine); has(p, "سەعات ١١ی بەیانی.", label = "once, at the time it was said: $text")
        }
        val p = Phone()
        p.say(TookMedicine, "ئێستا دەرمانم خوارد", rest = "ئێستا"); expect(!p.app.waiting && p.reply.contains("نووسیم"), "«now» is no question", p.reply)
        p.say(DrankWater, "ئایا ئاوم خواردەوە", rest = "ئایا"); has(p, "هیچ ئاوێکم تۆمار نەکردووە", label = "the same for water")
        p.say(TookMedicine, "ئایا دایکم دەرمانی خوارد", rest = "ئایا دایکم"); expect(p.app.choices.size == 2, "a question about mum isn't answered with my dose", p.reply)
    }

    @Test fun `Health stays private on a locked phone`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(reminders = listOf(reminder("بچم بۆ لای دکتۆر", at(12, 20, 10))))
        p.unlocked = false
        for (id in listOf(DoctorVisit, DidTakeMedicine)) {
            p.say(id); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە.", "locked: $id", p.reply)
        }
        p.say(TookMedicine, "ئێستا دەرمانەکەم خوارد", rest = "ئێستا"); expect(p.reply == "نووسیم.", "locked: only «saved»", p.reply)
        p.say(TookMedicine, "ئایا دەرمانم خوارد", rest = "ئایا"); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە.", "locked: the question too", p.reply)
        p.unlocked = true
        p.say(DidTakeMedicine); has(p, "سەعات ١١", label = "and it was saved")
    }

    @Test fun `Deleting one health note, and everything`() = runBlocking<Unit> {
        val p = Phone()
        p.hear("شەکرەکەم بسڕەوە"); has(p, "هیچ تۆمارێک نییە", label = "nothing to delete"); expect(!p.app.waiting, "and no question")
        p.say(WritePressure, rest = "١٢٠ لەسەر ٨٠"); p.say(WritePressure, rest = "١٨ لەسەر ١١"); p.say(WriteSugar, rest = "١١٠")
        p.hear("پەستانی خوێنم بسڕەوە")
        expect(p.app.confirming && p.reply.contains("١٨ لەسەر ١١") && !p.reply.contains("١٢٠"), "asks about the newest, by its value", p.reply)
        p.hear("نەخێر"); expect(p.app.healthRecords.size == 3, "no keeps it")
        p.hear("پەستانی خوێنم بسڕەوە"); p.hear("بەڵێ"); p.say(ShowPressure)
        expect(p.reply.contains("١٢٠ لەسەر ٨٠") && !p.reply.contains("١٨ لەسەر"), "yes deletes only that one", p.reply)
        p.hear("بیسڕەوە"); has(p, "١٢٠ لەسەر ٨٠", label = "right after hearing it, «بیسڕەوە» is enough"); expect(p.app.confirming, "and still asks")
        p.hear("نا"); expect(p.hear("بیسڕەوە") == Outcome.NotMine, "later it means nothing here")
        p.say(ShowSugar); p.now = p.now.plusSeconds(61); expect(p.hear("سڕینەوە") == Outcome.NotMine, "nor after a minute")
        p.say(TookMedicine, "ئێستا دەرمانم خوارد"); p.say(DidTakeMedicine); p.hear("سڕینەوە"); p.hear("بەڵێ")
        p.say(DidTakeMedicine); has(p, "هیچم تۆمار نەکردووە", label = "a dose logged by mistake can go")
        p.say(Age, "لە ١٩٥٠ لەدایکبووم تەمەنم چەندە"); p.hear("ساڵی لەدایکبوونم بسڕەوە"); has(p, "١٩٥٠", label = "the birth year is named")
        p.hear("بەڵێ"); p.say(Age, "تەمەنم چەندە"); has(p, "نازانم", label = "and forgotten")
        p.hear("şekirê min jê bibe"); has(p, "şekir ١١٠", label = "Kurmanji")
        p.hear("na")
        p.unlocked = false; p.hear("شەکرەکەم بسڕەوە"); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە." && !p.app.waiting, "locked: it would read the value aloud", p.reply); p.unlocked = true
        for (text in listOf("شەکر لە لیستەکەم بسڕەوە", "بیرخستنەوەی دەرمانەکەم بسڕەوە", "تێبینی دەرمان بسڕەوە", "بیسڕەوە", "دوێنێ شەکرمان کڕی", "یارمەتی")) {
            expect(p.hear(text) == Outcome.NotMine, "not a health note: $text", p.reply)
        }

        p.say(WritePressure, rest = "١٣٠ لەسەر ٨٥")
        expect(p.app.healthRecords.map { it.kind } == listOf(HealthRecord.Kind.PRESSURE, HealthRecord.Kind.PRESSURE, HealthRecord.Kind.SUGAR), "Settings lists them, newest first", p.app.healthRecords)
        val old = p.app.healthRecords[1]
        p.folder.setWritable(false)
        expect(!p.app.delete(old) && old in p.app.healthRecords, "full phone: not deleted, and it says so")
        p.hear("شەکرەکەم بسڕەوە"); p.hear("بەڵێ"); has(p, "نەمتوانی", label = "by voice too")
        p.folder.setWritable(true)
        expect(p.app.delete(old) && old !in p.app.healthRecords && p.app.healthRecords.size == 2, "any one of them can go")

        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); p.say(WriteNote, rest = "کلیل")
        p.alarms["lost"] = p.now.plusSeconds(60) // one the app lost track of
        p.alarmsStick = true; expect(!p.app.deleteAll(), "an alarm that stays is reported")
        p.alarmsStick = false; expect(p.app.deleteAll() && p.alarms.isEmpty(), "every alarm goes", p.alarms)
        expect(p.folder.listFiles()!!.isEmpty(), "and the file")
        p.say(ShowNotes); has(p, "نییە", label = "nothing comes back"); p.say(Undo); has(p, "نییە", label = "not by undo either")
        p.say(WriteNote, rest = "نوێ"); p.say(ShowNotes); has(p, "نوێ", label = "and new notes work")
    }

    @Test fun `clear stops work in progress`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family)
        p.meanwhile = { p.app.clear() }
        p.say(SendLocation, rest = "بۆ کوڕەکەم")
        expect(p.hear("بەڵێ") == Outcome.Cancelled && p.located == 1 && p.opened.isEmpty(), "cleared while locating: nothing is sent", p.opened)
        expect(p.say(SetTimer, "تایمەر بۆ ١٠ خولەک") == Outcome.Cancelled && p.alarms.isEmpty(), "cleared while setting a timer: no alarm stays", p.alarms)
        expect(p.say(Selfie) == Outcome.Cancelled, "cleared while asking for the camera")
        expect(p.say(SendFine, rest = "بە دلێر") == Outcome.Cancelled && !p.app.waiting, "cleared while reading Contacts")
        expect(p.say(Qibla) == Outcome.Cancelled, "cleared while locating for the qibla")
        p.opens = false
        expect(p.say(OpenViber) == Outcome.Cancelled && !p.reply.contains("نەکرایەوە"), "cleared while opening an app: says nothing more", p.reply)
        p.say(GoHome); expect(p.hear("بەڵێ") == Outcome.Cancelled && !p.app.knowsHome, "cleared while saving home")
        p.meanwhile = null; p.opens = true
        val wait = Phone()
        wait.meanwhile = { wait.meanwhile = null; wait.app.interrupt() }
        expect(wait.say(OpenYouTube) == Outcome.Cancelled && wait.opened.size == 1, "a newer sentence silences the old one")
    }

    @Test fun `An alarm that is ringing`() = runBlocking<Unit> {
        val p = Phone()
        p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); p.say(SetTimer, "تایمەر بۆ ١٠ خولەک")
        p.now = p.now.plusSeconds(601); p.ringing = p.alarms.filter { it.value <= p.now }.keys.toMutableSet()
        expect(p.ringing.size == 1, "the timer rings")
        p.say(StopTimer)
        expect(p.ringing.isEmpty() && p.alarms.size == 1 && !p.app.waiting, "stopped; the wake-up alarm is not touched or offered", p.reply)
        p.now = at(12, 18, 7, 1); p.ringing = p.alarms.keys.toMutableSet()
        p.say(StopTimer); expect(p.alarms.isEmpty() && !p.app.waiting, "a ringing wake-up stops without «بەڵێ»", p.reply)
    }

    @Test fun `Phone locked or app in the background`() = runBlocking<Unit> {
        val p = Phone()
        p.context = p.context.copy(book = family); p.context = p.context.copy(transcript = "سڵاو")
        p.say(WriteNote, rest = "کلیل"); p.say(AddToList, rest = "نان")
        p.say(WritePressure, rest = "١٢٠ لەسەر ٨٠"); p.say(WriteSugar, rest = "١١٠")
        p.unlocked = false
        val blocked = listOf(
            OpenWhatsApp, OpenCamera, Selfie, Magnify, GoHome, GoTo, NearBank, WhereAmI, SendFine, SendLocation, VideoCall, ShareText,
            FamilyPhotos, ShowHistory, DialPad, ChangeDialect, ShowCommands, Today, SearchGoogle, SearchYouTube,
            ShowNotes, ShowList, ShowPressure, ShowSugar, DeleteNote, Undo,
            SendMissYou, NearPolice, OpenPhotos, OpenMessages, OpenSettings, FindCar, SaveHome,
        )
        for (id in blocked) {
            expect(p.say(id, rest = if (id == SendFine) "بە کوڕەکەم" else "هەولێر") == Outcome.Handled && p.reply == "سەرەتا مۆبایلەکە بکەرەوە.", "locked: $id", p.reply)
    }
        expect(p.opened.isEmpty() && !p.app.waiting && p.located == 0, "and nothing else happened", p.opened)
        p.say(Tomorrow); has(p, "هەینی", label = "locked: spoken answers work")
        expect(p.say(ListenAgain) == Outcome.Handled, "locked: the microphone button needs the screen")
        expect(p.say(FindPhone) == Outcome.App(AppAction.FindPhone), "locked: a lost phone can still ring")
        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک"); expect(p.alarms.size == 1, "locked: a timer works once alarms are allowed")
        p.undecided = true
        p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); expect(p.alarms.size == 1, "locked: no permission question")
        has(p, "سەرەتا مۆبایلەکە بکەرەوە", label = "but the reason")
        p.say(Qibla); expect(p.located == 0, "locked: no location question")
        p.unlocked = true; p.say(SendFine, rest = "بە کوڕەکەم"); p.unlocked = false
        p.hear("بەڵێ"); expect(p.opened.isEmpty(), "locked between the question and «بەڵێ»"); has(p, "سەرەتا", label = "says so")
    }

    @Test fun `Undo`() = runBlocking<Unit> {
        val p = Phone()
        p.say(WriteNote, rest = "کلیل لای ئازادە"); p.say(Undo)
        expect(p.app.confirming, "undoing an added note asks"); has(p, "کلیل لای ئازادە", label = "and says which")
        p.hear("نا"); p.say(ShowNotes); has(p, "کلیل", label = "no keeps it")
        p.say(Undo); p.hear("بەڵێ"); p.say(ShowNotes); has(p, "نییە", label = "yes removes it")
        p.say(AddToList, rest = "نان"); p.say(AddToList, rest = "شیر"); p.say(Undo)
        expect(p.reply.contains("شیر") && !p.reply.contains("نان"), "names only the last item", p.reply)
        p.hear("نا")
        p.say(ClearList); p.hear("بەڵێ"); p.say(Undo)
        expect(!p.app.confirming, "restoring asks nothing"); p.say(ShowList); has(p, "نان", "شیر", label = "the list is back")
        p.say(WritePressure, rest = "١٢٠ لەسەر ٨٠"); p.say(Undo); has(p, "١٢٠ لەسەر ٨٠", label = "a reading is named"); p.hear("نا")

        p.say(WriteNote, rest = "کلیل"); p.say(SetTimer, "تایمەر بۆ ١٠ خولەک"); p.say(Undo)
        expect(p.alarms.isEmpty() && !p.app.waiting, "the timer was the last thing")
        p.say(Undo); expect(!p.app.waiting, "not the note before it")
        p.say(ShowNotes); has(p, "کلیل", label = "the note stays")
        p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); p.say(Undo)
        expect(p.alarms.size == 1 && p.app.confirming, "a wake-up asks"); p.hear("بەڵێ"); expect(p.alarms.isEmpty(), "then goes")
        p.say(WriteNote, rest = "دووەم"); p.say(DarkScreen); p.say(Undo)
        expect(!p.app.waiting, "after another change the note is not the last thing")
    }

    @Test fun `More dates, prayer times and religious days`() = runBlocking<Unit> {
        val p = Phone()
        p.say(DayAfterTomorrow); has(p, "شەممە، ١٩ی کانوونی یەکەم", label = "the day after tomorrow")
        for ((text, day) in listOf("١٥ی ئازار چ ڕۆژێکە" to "دووشەممە، ١٥ی ئازاری ٢٠٢٧", "بیست و پێنجی کانوونی یەکەم چ ڕۆژێکە" to "هەینی، ٢٥ی کانوونی یەکەمی ٢٠٢٦",
                            "یەکی کانوونی دووەم چ ڕۆژێکە" to "هەینی، ١ی کانوونی دووەمی ٢٠٢٧", "15ê Adarê çi roj e" to "Duşem, 15 Adar 2027")) {
            p.say(WeekdayOf, text); has(p, day, label = text)
        }
        for (text in listOf("چ ڕۆژێکە", "٣١ی نیسان چ ڕۆژێکە")) { p.say(WeekdayOf, text); has(p, "بۆ نموونە", label = "no such date: $text") }
        p.say(DayOrNight); has(p, "ڕۆژە", label = "11 in the morning")
        p.now = at(12, 17, 20); p.say(DayOrNight); has(p, "شەوە", label = "8 in the evening")
        p.now = at(12, 17, 11)
        p.say(UntilNewYear); has(p, "١٥ ڕۆژ", label = "1 January")

        // 1448: Mawlid was in August 2026, so the next ones are in 1449; the new year is 6 June 2027.
        p.say(EidFitr); has(p, "جەژنی ڕەمەزان", "٩ی ئازار", "ڕۆژێک جیاواز", label = "Eid al-Fitr")
        p.say(EidAdha); has(p, "جەژنی قوربان", "١٦ی ئایار", "ڕۆژێک جیاواز", label = "Eid al-Adha, not the nearer Eid")
        p.say(Arafah); has(p, "عەرەفە", "١٥ی ئایار", label = "the day before it")
        p.say(HijriNewYear); has(p, "٦ی حوزەیران", label = "1 Muharram 1449")
        p.say(Ashura); has(p, "١٥ی حوزەیران", label = "10 Muharram")
        p.say(Mawlid); has(p, "ئابی ٢٠٢٧", label = "12 Rabi al-awwal")
        p.say(Iftar); has(p, "٤:٥١", "هەولێر", label = "iftar is sunset")
        p.say(Suhoor); has(p, "سبەی", "بەیانی", label = "suhoor ends at the next dawn prayer")

        p.say(SaveBirthday, "لەدایکبوونی کچەکەم بنووسە", rest = "کچەکەم"); p.say(Birthdays); has(p, "نییە", label = "no date heard: nothing saved")
        p.say(SaveBirthday, "لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار", rest = "کچەکەم ١٥ی ئازار"); has(p, "کچەکەم", "١٥ی ئازار", label = "birthday saved")
        p.say(SaveBirthday, "لەدایکبوونی ئازاد بنووسە ٢٠ی کانوونی یەکەم", rest = "ئازاد ٢٠ی کانوونی یەکەم")
        p.say(Birthdays)
        expect(p.reply.indexOf("ئازاد") < p.reply.indexOf("کچەکەم") && p.reply.contains("٣ ڕۆژ"), "the next one first", p.reply)
        p.now = at(12, 21, 9); p.say(Birthdays)
        expect(p.reply.indexOf("ئازاد") > p.reply.indexOf("کچەکەم"), "it comes back next year", p.reply)
        p.hear("لەدایکبوونەکە بسڕەوە"); has(p, "ئازاد", label = "the newest can be deleted"); p.hear("بەڵێ")
        p.say(Birthdays); expect(!p.reply.contains("ئازاد"), "and is gone", p.reply)
    }

    @Test fun `More about timers`() = runBlocking<Unit> {
        val p = Phone()
        p.say(ExtendTimer, "٥ خولەک زیاد بکە بۆ تایمەرەکە"); expect(p.alarms.isEmpty(), "no timer: none is made"); has(p, "نییە", label = "and it says so")
        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک دابنێ"); p.now = p.now.plusSeconds(180)
        p.say(ExtendTimer, "تایمەرەکە زیاد بکە"); expect(p.alarms.values.firstOrNull() == at(12, 17, 11, 10), "no length: asks"); has(p, "چەند", label = "for how long")
        p.say(ExtendTimer, "٥ خولەک زیاد بکە بۆ تایمەرەکە"); expect(p.alarms.size == 1 && p.alarms.values.firstOrNull() == at(12, 17, 11, 15), "five more minutes", p.alarms)
        has(p, "١٢ خولەک", label = "says what is left now")
        // SpokenTime adds «دابنێ» to a timer with a length of time: it must still mean "more".
        p.say(SetTimer, "تایمەر ٥ خولەک زیاد بکە دابنێ"); expect(p.alarms.values.firstOrNull() == at(12, 17, 11, 20), "more, not a new timer", p.alarms)
        p.alarmResult = Scheduled.FAILED; p.say(ExtendTimer, "٥ خولەک زیاد بکە بۆ تایمەرەکە"); expect(p.alarms.values.firstOrNull() == at(12, 17, 11, 20), "a failure keeps the old one", p.alarms)
        p.alarmResult = Scheduled.DONE; p.say(Undo); expect(p.alarms.size == 1, "undo doesn't stop a timer that was only made longer")

        p.say(ShowWake); has(p, "نییە", label = "no wake-up alarm"); p.say(CancelWake); expect(!p.app.waiting, "nothing to cancel")
        p.say(WakeMe, "سەعات ٧ هەڵمبستێنە"); p.say(ShowWake); has(p, "سەعات ٧ی بەیانی", label = "wake-up time")
        p.say(CancelWake); expect(p.app.confirming && p.alarms.size == 2, "asks first"); p.hear("بەڵێ")
        expect(p.alarms.size == 1, "only the wake-up goes", p.alarms); p.say(ShowWake); has(p, "نییە", label = "gone")
    }

    @Test fun `Sums, units, money`() = runBlocking<Unit> {
        val p = Phone()
        val sums = listOf(
            Triple(Percent, "لە سەدا ١٠ی ٢٠٠ دەکاتە چەند", "٢٠"), Triple(Percent, "ji sedî 10 ê 200 dike çend", "20"), Triple(Percent, "٥٠ هەزار لە سەدا بیستی چەندە", "١٠ هەزار"),
            Triple(Percent, "٢٠٪ی ٢ ملیۆن", "٤٠٠ هەزار"), Triple(Percent, "لە سەدا دوو و نیوی ١٠٠", "٢.٥"),
            Triple(Discount, "لە سەدا ٢٠ داشکاندن لە ٥٠ هەزار چەندە", "٤٠ هەزار"), Triple(Split, "١٠٠ هەزار بەسەر ٤ کەس دابەش بکە", "٢٥ هەزار"), Triple(Split, "١٠٠ بەسەر ٣ کەس دابەش بکە", "٣٣.٣٣"),
            Triple(Zakat, "زەکاتی ١٠ ملیۆن چەندە", "٢٥٠ هەزار"), Triple(Zakat, "زەکاتی ملیۆنێک چەندە", "٢٥ هەزار"),
            Triple(Miles, "٥ میل چەند کیلۆمەترە", "٨.٠٥"), Triple(Miles, "١٠ کیلۆمەتر چەند میلە", "٦.٢١"), Triple(Miles, "چەند کیلۆمەترە ٥ میل", "٨.٠٥"),
            Triple(Pounds, "١٠ پاوند چەند کیلۆیە", "٤.٥٤"), Triple(Pounds, "٧٠ کیلۆ چەند پاوندە", "١٥٤.٣٢"),
            Triple(Fahrenheit, "١٠٠ فەهرەنهایت چەند سیلیزییە", "٣٧.٧٨"), Triple(Fahrenheit, "٣٧ پلەی سیلیزی چەند فەهرەنهایتە", "٩٨.٦"),
            Triple(Mithqal, "٣ مسقاڵ چەند گرامە", "١٥"), Triple(Mithqal, "نیو مسقاڵ چەند گرامە", "٢.٥"), Triple(Mithqal, "٢٠ گرام چەند مسقاڵە", "٤"),
            Triple(Donum, "٢ دۆنم چەند مەترە", "٥ هەزار"), Triple(Donum, "٣ و نیو دۆنم چەند مەترە", "٨ هەزار و ٧٥٠"), Triple(Donum, "2.5 donim çend metre ye", "6 hezar û 250"),
        )
        for ((id, text, answer) in sums) { p.say(id, text); expect((" " + p.reply).contains(" $answer ") || p.reply.contains(" $answer."), text, p.reply) }
        has(p, "2500", label = "says which donum")
        p.say(Miles, "2.05 میل چەند کیلۆمەترە"); has(p, "٢.٠٥ میل", "٣.٣ کیلۆمەتر", label = "a zero after the point counts")
        for ((id, text) in listOf(Percent to "لە سەدا چەندە", Discount to "داشکاندن چەندە", Split to "پارەکە دابەش بکە", Split to "١٠٠ هەزار بەسەر ٠ کەس دابەش بکە", Zakat to "زەکات چەندە")) {
            p.say(id, text); has(p, "بۆ نموونە", label = "numbers missing: $text")
        }
        p.say(Euros, "سەد یۆرۆ بکە بە دینار"); has(p, "نرخ", label = "no euro rate yet")
        p.say(Dollars, "نرخی سەد دۆلار ١٥٠ هەزار دینارە"); p.say(Euros, "سەد یۆرۆ بکە بە دینار"); has(p, "نرخ", label = "the dollar's rate isn't the euro's")
        p.say(Euros, "نرخی سەد یۆرۆ ١٧٠ هەزارە"); p.say(Euros, "١٠ یۆرۆ بکە بە دینار"); has(p, "١٧ هەزار دینار", label = "euros")
        p.say(Dollars, "٣٠٠ هەزار دینار چەند دۆلارە"); has(p, "٢٠٠ دۆلار", label = "dinars to dollars")
        p.say(Dollars, "دوو ملیۆن دینار دەکاتە چەند دۆلار"); has(p, "١ هەزار و ٣٣٣.٣٣ دۆلار", label = "a million")
        p.say(Undo); expect(p.app.confirming, "the euro rate can be undone"); has(p, "یۆرۆ", label = "by name")
    }

    @Test fun `More health notes - written and read back as said, never judged`() = runBlocking<Unit> {
        val p = Phone()
        val notes = listOf(
            listOf(WriteWeight, ShowWeight) to ("٧٠ کیلۆ" to HealthRecord.Kind.WEIGHT), listOf(WriteTemperature, ShowTemperature) to ("سی و هەشت و نیو" to HealthRecord.Kind.TEMPERATURE), listOf(WritePain, ShowPain) to ("ئەژنۆم زۆر" to HealthRecord.Kind.PAIN),
            listOf(WriteSleep, ShowSleep) to ("٦ سەعات" to HealthRecord.Kind.SLEEP), listOf(WriteSteps, ShowSteps) to ("٣ هەزار" to HealthRecord.Kind.STEPS), listOf(WritePulse, ShowPulse) to ("٧٢" to HealthRecord.Kind.PULSE),
            listOf(WriteDoctorQuestion, ShowDoctorQuestions) to ("چەند بڕۆم" to HealthRecord.Kind.QUESTION), listOf(WriteBloodGroup, ShowBloodGroup) to ("ئۆ پۆزەتیڤ" to HealthRecord.Kind.BLOOD),
        )
        p.say(HealthSummary); has(p, "نییە", label = "no health notes yet")
        p.say(ShareHealth); expect(!p.app.waiting, "nothing to share")
        for ((ids, said) in notes) {
            val (write, show) = ids
            val (text, kind) = said
            p.say(show); has(p, "نییە", label = "$show: nothing yet")
            p.say(write); p.say(show); has(p, "نییە", label = "$write without words saves nothing")
            p.say(write, rest = text); expect(p.reply == "نووسیم: $text.", "$write repeats, never judges", p.reply)
            p.say(show); has(p, text, "ئەمڕۆ سەعات ١١ی بەیانی", label = "$show")
            expect(p.app.healthRecords.any { it.kind == kind && it.text == text }, "$kind is under Health notes in Settings")
            p.hear("بیسڕەوە"); has(p, text, label = "«بیسڕەوە» right after hearing $kind"); expect(p.app.confirming, "asks"); p.hear("نا")
        }
        for (id in listOf(WriteWeight, WriteSleep, WriteSteps, WritePulse, WriteTemperature)) {
            val count = p.app.healthRecords.size
            p.say(id, rest = "زۆر"); expect(p.app.healthRecords.size == count, "$id needs a number", p.reply)
        }
        p.say(WriteBloodGroup, rest = "ئەی نێگەتیڤ"); p.say(ShowBloodGroup); expect(!p.reply.contains("ئۆ پۆزەتیڤ") && p.reply.contains("ئەی نێگەتیڤ"), "one blood group only", p.reply)
        p.say(WriteBloodGroup, rest = "بی"); p.say(Undo); expect(!p.app.waiting, "undo brings the old one back"); p.say(ShowBloodGroup); has(p, "ئەی نێگەتیڤ", label = "back")
        p.say(WriteWeight, rest = "٧١ کیلۆ"); p.say(Undo); has(p, "٧١ کیلۆ", label = "undo names the weight"); p.hear("بەڵێ")
        p.say(ShowWeight); expect(p.reply.contains("٧٠") && !p.reply.contains("٧١"), "and only that one goes", p.reply)
        for ((text, kind) in listOf("کێشەکەم بسڕەوە" to HealthRecord.Kind.WEIGHT, "ئازارەکەم بسڕەوە" to HealthRecord.Kind.PAIN, "هەنگاوەکانم بسڕەوە" to HealthRecord.Kind.STEPS, "گرووپی خوێنم بسڕەوە" to HealthRecord.Kind.BLOOD, "xewa min jê bibe" to HealthRecord.Kind.SLEEP)) {
            p.hear(text); expect(p.app.confirming, "delete by name: $text", p.reply); p.hear("بەڵێ")
            expect(p.app.healthRecords.none { it.kind == kind }, "gone: $kind")
        }
        p.say(WritePressure, rest = "١٢٠ لەسەر ٨٠"); p.say(WritePressure, rest = "١٣٠ لەسەر ٨٥")
        p.say(HealthSummary); expect(p.reply.contains("١٣٠ لەسەر ٨٥") && !p.reply.contains("١٢٠ لەسەر") && p.reply.contains("٧٢"), "the newest of each kind", p.reply)
        expect(p.say(ShareHealth) == Outcome.Handled && p.app.confirming && !p.reply.contains("١٣٠"), "sharing asks, without reading it all aloud", p.reply)
        val text = ((p.hear("بەڵێ") as Outcome.App).action as AppAction.Share).text
        expect(text.contains("١٣٠ لەسەر ٨٥") && text.contains("١٢٠ لەسەر ٨٠") && text.contains("٧٢"), "the share sheet gets the notes", text)
        p.unlocked = false
        for (id in listOf(ShowWeight, ShowTemperature, ShowPain, ShowSleep, ShowSteps, ShowPulse, ShowDoctorQuestions, ShowBloodGroup, HealthSummary, ShareHealth)) {
            p.say(id); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە." && !p.app.waiting, "locked: $id", p.reply)
        }
        p.unlocked = true
        expect(p.app.deleteAll() && p.app.healthRecords.isEmpty(), "and Delete everything takes them all")
    }

    @Test fun `Lists, notes, things, debts and spending`() = runBlocking<Unit> {
        val p = Phone()
        p.say(ShareList); expect(!p.app.waiting, "empty list: nothing to send"); p.say(RemoveFromList, rest = "نان"); expect(!p.app.waiting, "nothing to take off")
        p.say(AddToList, rest = "نان و شیر و شەکر"); p.say(RemoveFromList, rest = "شەکرەکە")
        has(p, "شەکر", label = "names what goes"); expect(p.app.confirming && !p.reply.contains("نان"), "asks first", p.reply)
        p.hear("نا"); p.say(ShowList); has(p, "شەکر", label = "no keeps it")
        p.say(RemoveFromList, rest = "شەکرەکە"); p.hear("بەڵێ"); p.say(ShowList); expect(p.reply.contains("نان") && p.reply.contains("شیر") && !p.reply.contains("شەکر"), "one thing goes", p.reply)
        p.say(RemoveFromList, rest = "هێلکە"); expect(!p.app.waiting, "not on the list"); has(p, "هێلکە", "نییە", label = "said so")
        p.say(RemoveFromList); expect(!p.app.waiting, "asks what")
        p.say(ClearList, "نان لە لیستەکەم بسڕەوە", rest = "نان لە"); has(p, "نان", label = "«clear» with one thing named means that thing"); expect(!p.reply.contains("هەموو"), "not the whole list", p.reply)
        p.hear("نا"); p.say(RemoveFromList, rest = "نان"); p.hear("بەڵێ"); p.say(Undo); expect(!p.app.waiting, "undo puts it back"); p.say(ShowList); has(p, "نان", label = "back")
        p.say(ShareList); expect(p.app.confirming, "sending the list asks"); expect(p.hear("بەڵێ") == Outcome.App(AppAction.Share("نان\nشیر")), "then the share sheet", p.reply)

        for (id in listOf(ReadLastNote, FindNote, ShareNote, ClearNotes)) { p.say(id, rest = "کلیل"); expect(!p.app.waiting && p.reply.contains("نییە"), "no notes: $id", p.reply) }
        p.say(WriteNote, rest = "کلیلەکە لای ئازادە"); p.say(WriteNote, rest = "سبەی میوان دێن")
        p.say(ReadLastNote); expect(p.reply.contains("میوان") && !p.reply.contains("کلیل"), "only the last", p.reply)
        p.say(FindNote, rest = "دەربارەی کلیل"); expect(p.reply.contains("ئازاد") && !p.reply.contains("میوان"), "the one about the key", p.reply)
        p.say(FindNote, rest = "پارە"); has(p, "نەدۆزییەوە", label = "none about money"); p.say(FindNote); expect(!p.reply.contains("ئازاد"), "asks what to look for", p.reply)
        p.say(ShareNote); expect(p.app.confirming, "sending a note asks"); expect(p.hear("بەڵێ") == Outcome.App(AppAction.Share("سبەی میوان دێن")), "the last note")
        p.say(ClearNotes); expect(p.app.confirming, "all notes: asks"); has(p, "٢", label = "and says how many"); p.hear("نەخێر"); p.say(ReadLastNote); has(p, "میوان", label = "no keeps them")
        p.say(ClearNotes); p.hear("بەڵێ"); p.say(ShowNotes); has(p, "نییە", label = "yes deletes them"); p.say(Undo); p.say(ShowNotes); has(p, "میوان", "کلیل", label = "undo brings them back")

        p.say(WhereThing, "کلیلەکەم لە کوێ دانا", rest = "کلیلەکەم"); has(p, "نازانم", label = "not told yet")
        p.say(RememberThing); expect(!p.reply.contains("دەبێت:"), "nothing to remember: asks", p.reply)
        p.say(RememberThing, rest = "کلیلەکە لەسەر مێزەکەیە"); p.say(RememberThing, rest = "پاسپۆرتەکە لە کەوانتەرەکەدایە"); p.say(RememberThing, rest = "کلیلەکە لە گیرفانمدایە")
        p.say(WhereThing, "کلیلەکەم لە کوێ دانا", rest = "کلیلەکەم"); expect(p.reply.contains("گیرفان") && !p.reply.contains("مێز") && !p.reply.contains("پاسپۆرت"), "the newest about the key", p.reply)
        p.say(WhereThing, "پاسپۆرتم لە کوێیە"); has(p, "کەوانتەر", label = "without free words the sentence itself is searched")
        p.say(WhereThing, "چاویلکەکەم لە کوێ دانا", rest = "چاویلکەکەم"); has(p, "نازانم", label = "never guesses")

        p.say(ShowDebts); has(p, "نییە", label = "no debts"); p.say(DeleteDebt); expect(!p.app.waiting, "none to delete")
        p.say(WriteDebt, rest = "ئازاد"); p.say(ShowDebts); has(p, "نییە", label = "a debt needs an amount")
        p.say(WriteDebt, rest = "ئازاد ٥٠ هەزار"); p.say(WriteDebt, rest = "شیلان بیست هەزار"); p.say(ShowDebts); has(p, "ئازاد ٥٠ هەزار", "شیلان بیست هەزار", label = "debts as said")
        p.say(DeleteDebt); has(p, "شیلان", label = "names the last"); p.hear("بەڵێ"); p.say(ShowDebts); expect(p.reply.contains("ئازاد") && !p.reply.contains("شیلان"), "one paid", p.reply)

        p.say(ShowSpending); has(p, "نییە", label = "nothing spent"); p.say(WriteSpending, rest = "نان"); p.say(ShowSpending); has(p, "نییە", label = "needs an amount")
        p.now = at(11, 30, 10); p.say(WriteSpending, rest = "٩٩ هەزار بۆ جل"); p.now = at(12, 17, 11)
        p.say(WriteSpending, rest = "١٠ هەزار بۆ نان"); p.say(WriteSpending, rest = "پێنج هەزار بۆ ٢ شیر"); p.say(ShowSpending)
        expect(p.reply.contains("١٥ هەزار") && !p.reply.contains("٩٩"), "this month's sum", p.reply)
        p.say(DeleteSpending); has(p, "پێنج هەزار", label = "the last spending"); p.hear("بەڵێ"); p.say(ShowSpending); has(p, "١٠ هەزار", label = "the rest stays")
        expect(p.app.healthRecords.isEmpty(), "none of this is a health note", p.app.healthRecords)
        p.unlocked = false
        for (id in listOf(ShareList, RemoveFromList, ReadLastNote, FindNote, ShareNote, ClearNotes, WhereThing, ShowDebts, DeleteDebt, ShowSpending, DeleteSpending, Birthdays)) {
            p.say(id, rest = "کلیل"); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە." && !p.app.waiting, "locked: $id", p.reply)
        }
    }

    @Test fun `About me and my family`() = runBlocking<Unit> {
        val p = Phone()
        p.say(ShowMyNumber); has(p, "نازانم", label = "own number unknown"); p.say(SaveMyNumber, rest = "نازانم"); p.say(ShowMyNumber); has(p, "نازانم", label = "no digits, nothing saved")
        p.say(SaveMyNumber, "ژمارەی خۆم بنووسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧", rest = "٠٧٥٠ ١٢٣ ٤٥ ٦٧"); p.say(ShowMyNumber); has(p, "٠٧٥٠١٢٣٤٥٦٧", label = "own number")
        p.say(ShowAddress); has(p, "نازانم", label = "address unknown"); p.say(SaveAddress); expect(!p.reply.contains("نووسیم"), "asks for it")
        p.say(SaveAddress, rest = "هەولێر گەڕەکی ئازادی"); p.say(SaveAddress, rest = "سلێمانی"); p.say(ShowAddress); expect(p.reply.contains("سلێمانی") && !p.reply.contains("هەولێر"), "one address", p.reply)
        p.hear("ناونیشانەکەم بسڕەوە"); has(p, "سلێمانی", label = "can be deleted"); p.hear("بەڵێ"); p.say(ShowAddress); has(p, "نازانم", label = "and is gone")
        p.say(FamilyNames); has(p, "ڕێکخستنەکان", label = "no family yet: where to add it")
        p.context = p.context.copy(book = family)
        p.say(FamilyNames); has(p, "ئازاد", "نەسرین", label = "names")
        p.say(FamilyNumber, "ژمارەی کوڕەکەم چەندە", rest = "کوڕەکەم"); expect(p.reply.contains("ئازاد") && p.reply.contains("٠٧٥٠١١١٢٢٢٢") && !p.reply.contains("نەسرین"), "my son's number", p.reply)
        p.say(FamilyNumber, "ژمارەی براکەم چەندە", rest = "براکەم"); expect(!p.reply.contains("٠٧٥٠"), "not in the family list: no guess", p.reply)
        expect(p.opened.isEmpty() && !p.app.waiting, "nobody is called")
        p.unlocked = false
        for (id in listOf(ShowMyNumber, ShowAddress, FamilyNames, FamilyNumber)) { p.say(id, rest = "کوڕەکەم"); expect(p.reply == "سەرەتا مۆبایلەکە بکەرەوە.", "locked: $id", p.reply) }
    }

    @Test fun `Small pleasant things`() = runBlocking<Unit> {
        val p = Phone()
        p.say(RiddleAnswer); has(p, "مەتەڵ", label = "no riddle asked yet")
        for (id in listOf(Proverb, Riddle, Story)) {
            val said = List(3) { p.say(id); p.reply }
            expect(said.toSet().size == 3 && said.none { it.isEmpty() }, "$id: a new one every time", said)
        }
        p.say(Riddle); val riddle = p.reply; p.say(RiddleAnswer); expect(p.reply != riddle && p.reply.contains("وەڵام"), "its answer", p.reply)
        p.say(Proverb, "gotineke pêşiyan bêje"); expect(KurdishText.isKurmanji(p.reply), "Kurmanji proverb", p.reply)
        repeat(20) { p.say(Dice); expect("١٢٣٤٥٦".count { it in p.reply } == 1, "one to six", p.reply) }
        val sides = List(60) { p.say(Coin); p.reply }.toSet()
        expect(sides.size == 2, "both sides of a coin", sides)
    }

    @Test fun `Home for Settings`() = runBlocking<Unit> {
        val p = Phone()
        p.say(GoHome); p.hear("بەڵێ")
        val fresh = Phone(folder = p.folder)
        expect(fresh.app.knowsHome, "knowsHome reads the file itself")
        p.folder.setWritable(false)
        expect(!fresh.app.forgetHome() && fresh.reply.contains("نەمتوانی") && fresh.app.knowsHome, "a failed save is reported", fresh.reply)
        p.folder.setWritable(true)
        expect(fresh.app.forgetHome() && !fresh.app.knowsHome, "then it works")
    }

    @Test fun `after a restart of the phone the alarms still to come are known`() = runBlocking<Unit> {
        val p = Phone()
        p.say(SetTimer, "تایمەر بۆ ١٠ خولەک"); p.say(WakeMe, "سەعات ٧ هەڵمبستێنە")
        val fresh = Phone(folder = p.folder)
        assertEquals(listOf("کاتەکە تەواو بوو", "کاتی هەستانە"), fresh.app.alarms().map { it.title })
        fresh.now = fresh.now.plusMinutes(11)
        assertEquals(listOf("کاتی هەستانە"), fresh.app.alarms().map { it.title })
    }

    @Test fun `a file from before the new notes still opens`() = runBlocking<Unit> {
        val folder = Files.createTempDirectory("commands").toFile().also { folders += it }
        File(folder, "commands.json").writeText("""{"records":{"notes":[{"text":"کلیل","date":1}],"pressure":[{"text":"١٢٠ لەسەر ٨٠","date":1}],"home":{"latitude":36.0,"longitude":44.0}},"timers":{}}""")
        val p = Phone(folder)
        p.say(WriteWeight, rest = "٧٠ کیلۆ")
        for (words in listOf("کلیل" to ShowNotes, "١٢٠ لەسەر ٨٠" to ShowPressure, "٧٠ کیلۆ" to ShowWeight)) { Phone(folder).let { it.say(words.second); has(it, words.first, label = "kept") } }
        expect(Phone(folder).app.knowsHome, "home too")
    }

    @Test fun `every command does something`() = runBlocking<Unit> {
        for (id in CommandId.entries) {
            val p = Phone()
            val outcome = p.say(id)
            expect(outcome != Outcome.NotMine && (p.reply.isNotEmpty() || id == ListenAgain), id.key, outcome)
        }
    }
}
