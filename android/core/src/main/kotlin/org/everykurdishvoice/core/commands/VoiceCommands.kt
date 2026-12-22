package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.answers.Place
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.PhoneNumber
import org.everykurdishvoice.core.calling.Role
import org.everykurdishvoice.core.commands.CommandId.*
import org.everykurdishvoice.core.reminders.Reminder
import java.io.File
import java.net.URLEncoder
import java.time.Duration
import java.time.ZonedDateTime
import java.util.UUID

/**
 * Carries out the fixed spoken commands (spec: .scratch/voice-commands/spec.md). Port of iOS `VoiceCommands`.
 * [match] finds the command; this asks «بەڵێ» before contacting someone or deleting, and does everything else at once.
 * Nothing here uses the network: maps, WhatsApp and the others are only opened.
 * Replies are Sorani, or Kurmanji when the request was in Latin letters.
 * REVIEW: Kurmanji wording not yet checked by a native speaker. shortcut: Badini requests get Sorani replies.
 */
class VoiceCommands(
    private val match: (String) -> CommandResult,
    file: File,
    private val device: Device,
    private val now: () -> ZonedDateTime = { ZonedDateTime.now() },
) {
    /** What the app knows at the moment of the request. */
    data class Context(
        val book: FamilyBook = FamilyBook(),
        /** What the person said before this command, for "copy" and "share". */
        val transcript: String = "",
        val lastDialled: String? = null,
        val reminders: List<Reminder> = emptyList(),
        val whatsAppAllowed: Boolean = false,
    )

    sealed interface Outcome {
        /** Ordinary speech. A non-empty [message] then says that an open question was dropped. */
        data object NotMine : Outcome
        data object Handled : Outcome
        /** Send this sentence through the app's older code. */
        data class Reroute(val sentence: String) : Outcome
        data class App(val action: AppAction) : Outcome
        /** Confirmed with «بەڵێ»: speak [message], then dial. */
        data class Call(val person: Person) : Outcome
        /** [interrupt] came while this was still working: say and do nothing. */
        data object Cancelled : Outcome
    }

    /** Things only the app's screen can do. [message] holds the reply to speak. */
    sealed interface AppAction {
        data object FamilyPhotos : AppAction
        data object History : AppAction
        data object BiggerText : AppAction
        data object SmallerText : AppAction
        data object DarkScreen : AppAction
        data object LightScreen : AppAction
        data class Copy(val text: String) : AppAction
        data class Share(val text: String) : AppAction
        data object ListenAgain : AppAction
        data object ChangeDialect : AppAction
        data object TodayReminders : AppAction
        data object DialPad : AppAction
        data object FindPhone : AppAction
        data object CommandList : AppAction
        data object Selfie : AppAction
        data object Magnifier : AppAction
        data object NormalText : AppAction
        data object Settings : AppAction
        data object KeepScreenOn : AppAction
        data object LetScreenSleep : AppAction
    }

    /** Something outside this app. Each is an Android intent; nothing is sent or dialled by opening it. */
    sealed interface Opening {
        /** The first of [packages] that is installed. */
        data class App(val packages: List<String>) : Opening
        /** The phone's own app of a kind: `Intent.CATEGORY_APP_` with this [kind]. */
        data class OwnApp(val kind: String) : Opening
        /** A text message, filled in. The person taps Send. An empty [number] lets them choose. */
        data class Sms(val number: String, val body: String) : Opening
        data class Link(val uri: String) : Opening
        data class VideoCall(val number: String) : Opening
        data object Camera : Opening
        data object InternetSettings : Opening
    }

    sealed interface Located {
        data class At(val place: Place) : Located
        data object Denied : Located
        data object Failed : Located
    }
    enum class Scheduled { DONE, DENIED, FAILED }
    enum class Permission { LOCATION, ALARM }
    data class Battery(val level: Int, val charging: Boolean)

    /** The phone itself. The tests replace it. */
    interface Device {
        /** False when the phone is locked or the app is in the background: nothing can be opened or shown then. */
        fun unlocked(): Boolean
        /** True when using this would show a permission question. */
        fun wouldAsk(permission: Permission): Boolean
        suspend fun allowCamera(): Boolean
        suspend fun locate(): Located
        suspend fun schedule(alarm: CommandStore.Alarm): Scheduled
        /** Also silences it while it rings. */
        fun cancelAlarm(id: String)
        /** False when one is still set. */
        fun cancelAllAlarms(): Boolean
        fun isRinging(id: String): Boolean
        /** null without permission. */
        suspend fun contacts(): List<Person>?
        fun battery(): Battery?
        /** True only when the phone certainly has no internet. Without the network permission the app can't know more. */
        fun offline(): Boolean
        /** Bytes. */
        fun freeSpace(): Long?
        /** Per cent, of the sound this app speaks with. */
        fun volume(): Int?
        suspend fun open(what: Opening): Boolean
        /** Give up waiting in [allowCamera] or [locate]. */
        fun stopWaiting() {}
    }

    var message = ""; internal set
    var choices: List<CommandMatch> = emptyList(); private set
    var people: List<Person> = emptyList(); private set

    val confirming get() = question != null && inTime
    val waiting get() = asked && inTime
    private val asked get() = question != null || choices.isNotEmpty() || people.isNotEmpty()
    private val inTime get() = askedAt?.let { Duration.between(it, now()) in Duration.ZERO..Duration.ofSeconds(60) } == true

    internal sealed interface What {
        data class Text(val text: String) : What
        data object Location : What
        data object Video : What
    }
    private class Sending(val what: What, val whatsApp: Boolean)

    /** What a «بەڵێ» will do. */
    internal sealed interface Question {
        class DeleteNote(val note: CommandStore.Note) : Question
        class Share(val text: String) : Question
        class Call(val person: Person) : Question
        data object ClearNotes : Question
        class RemoveItem(val item: String) : Question
        data object ClearList : Question
        data object SaveHome : Question
        data object CancelWake : Question
        data object Undo : Question
        class LogDose(val at: Long) : Question
        class Delete(val record: HealthRecord) : Question
    }
    private class Send(val sending: Sending, val to: Person?) : Question

    private var question: Question? = null
    /** Waits while [people] is shown. */
    private var sending: Sending? = null
    private var askedAt: ZonedDateTime? = null
    /** The sentence the command came from; a chosen command uses the sentence heard before the choice. */
    private var heard = ""
    /** Replies and buttons are Kurmanji. */
    var latin = false; private set
    /** The yes and no buttons. */
    val yesNo get() = CallMatcher.yesNo(latin)
    /** The command was chosen from the shown ones, so the sentence itself needn't be clear. */
    internal var picked = false; private set
    /** The health note just read out, and until when a bare «بیسڕەوە» means it. */
    internal var shown: Pair<HealthRecord.Kind, ZonedDateTime>? = null
    /** Changes on [interrupt] and with every new sentence: work that waited for the phone then stops, see [waitFor]. */
    @Volatile private var turn = 0
    private val store = CommandStore(file)
    private val answers = CommandAnswers(this, store, device, now)

    /** What the words mean, without doing anything: for routing. */
    fun find(text: String): CommandResult = answers.deletion(text) ?: match(text)

    /** Stops work in progress, such as a message being prepared. May be called from any thread, also while [receive] runs. */
    fun interrupt() {
        turn += 1
        device.stopWaiting()
    }

    /** Drops any open question and stops work in progress. It leaves [message] alone. */
    fun clear() {
        interrupt()
        question = null
        sending = null
        choices = emptyList()
        people = emptyList()
    }

    private class Stopped : Exception()

    /** The answer of the phone, unless [interrupt] came meanwhile. */
    internal inline fun <T> waitFor(work: () -> T): T {
        val before = turn
        val result = work()
        if (turn != before) stop()
        return result
    }
    internal fun stop(): Nothing = throw Stopped()

    private suspend fun finished(work: suspend () -> Outcome): Outcome {
        val before = turn
        return try {
            work().takeIf { turn == before } ?: Outcome.Cancelled
        } catch (e: Stopped) {
            Outcome.Cancelled
        }
    }

    /** False, after saying why, when the phone must be unlocked first. */
    internal fun needsUnlocked(): Boolean {
        if (device.unlocked()) return true
        say("سەرەتا مۆبایلەکە بکەرەوە.", "Pêşî telefonê veke.")
        return false
    }

    // Conversation

    /**
     * Silence or an empty transcript drops an open question, and so does any sentence that doesn't answer it;
     * that sentence is then a new request. An answer after 60 s is too late.
     */
    suspend fun receive(text: String, context: Context): Outcome {
        val found = find(text)
        shown = null
        picked = false
        val clearCommand = found is CommandResult.Run
        if (CallMatcher.asksForHelp(text)) { // never keep a cry for help from calling, even a clear command's words
            clear()
            message = ""
            return Outcome.NotMine
        }
        var dropped = ""
        if (asked) {
            val late = !inTime
            if (CallMatcher.words(text).isEmpty() || late) {
                clear()
                say("هیچم نەکرد.", "Min tiştek nekir.")
                if (!late) return Outcome.Handled
            } else {
                reply(text, found, clearCommand, context)?.let { return it }
                clear()
                say("تێنەگەیشتم، هیچم نەکرد.", "Min fêm nekir, min tiştek nekir.")
            }
            dropped = message
        }
        clear()
        message = ""
        when {
            found is CommandResult.Run -> {
                hear(text)
                return finished { run(found.match, context) }
            }
            found is CommandResult.Choose && found.matches.isNotEmpty() -> {
                hear(text)
                offer(found.matches.take(3))
                return Outcome.Handled
            }
        }
        message = dropped
        return Outcome.NotMine
    }

    internal fun offer(matches: List<CommandMatch>) {
        choices = matches
        askedAt = now()
        val titles = matches.joinToString("، ") { it.spec.title(latin) }
        say("کامیان؟ $titles", "Kîjan? $titles")
    }

    /** A tap on one of the [choices]. */
    suspend fun pick(match: CommandMatch, context: Context): Outcome {
        clear()
        picked = true
        message = ""
        return finished { run(match, context) }
    }

    /** A tap on one of the [people]. It still asks «بەڵێ». */
    fun pick(person: Person): Outcome {
        val sending = sending
        if (sending == null || person !in people || !inTime) return Outcome.Cancelled
        clear()
        ask(sending, person)
        return Outcome.Handled
    }

    private fun hear(text: String) {
        heard = text
        latin = KurdishText.isKurmanji(text)
    }

    /** The answer to an open question, or null when the sentence is something else. */
    private suspend fun reply(text: String, found: CommandResult, clearCommand: Boolean, context: Context): Outcome? {
        if (!clearCommand && CallMatcher.answer(text) == false) {
            clear()
            say("باشە، نایکەم.", "Baş e, ez nakim.")
            return Outcome.Handled
        }
        question?.let { question ->
            if (clearCommand || CallMatcher.answer(text) != true) return null
            clear()
            return finished { perform(question) }
        }
        if (people.isNotEmpty()) {
            if (clearCommand || CallMatcher.isCall(text)) return null
            val named = CallMatcher.find(text, people, context.book).filter { it in people }
            if (named.isEmpty()) return null
            if (named.size == 1) return pick(named[0])
            people = named
            askedAt = now()
            val names = named.joinToString("، ") { it.name }
            say("کامیان؟ $names", "Kîjan? $names")
            return Outcome.Handled
        }
        return chosen(text, found)?.let { pick(it, context) }
    }

    /** Which of the shown commands was said: its place, words from its title only, or the command itself again. */
    private fun chosen(text: String, found: CommandResult): CommandMatch? {
        fun shown(other: CommandMatch) = choices.firstOrNull { it.spec.id == other.spec.id && it.spec.canonical == other.spec.canonical }
        if (found is CommandResult.Run) return if (found.match.rest.isEmpty()) shown(found.match) else null
        val words = CallMatcher.words(text)
        if (words.size <= 2) PLACES.indexOfFirst { place -> words.any { it in place } }.let { if (it >= 0 && it < choices.size) return choices[it] }
        choices.filter { CallMatcher.words(it.spec.title + " " + it.spec.kurmanji.orEmpty()).containsAll(words) }.singleOrNull()?.let { return it }
        if (choices.size == 1 && CallMatcher.answer(text) == true) return choices[0]
        return (found as? CommandResult.Choose)?.matches?.firstOrNull()?.let(::shown)
    }

    internal fun put(question: Question, sorani: String, kurmanji: String) {
        this.question = question
        askedAt = now()
        say("$sorani بڵێ بەڵێ.", "$kurmanji Bêje erê.")
    }

    private suspend fun perform(question: Question): Outcome {
        when (question) {
            is Send -> if (needsUnlocked()) {
                store.forgetChange()
                send(question.sending, question.to)
            }
            is Question.Call -> {
                store.forgetChange()
                say("پەیوەندی دەکەم بە ${question.person.name}.", "Ez telefonî ${question.person.name} dikim.")
                return Outcome.Call(question.person)
            }
            is Question.Share -> if (needsUnlocked()) {
                store.forgetChange()
                say("هەڵبژێرە بۆ کێی دەنێریت.", "Hilbijêre ji kê re dişînî.")
                return Outcome.App(AppAction.Share(question.text))
            }
            else -> answers.confirmed(question)
        }
        return Outcome.Handled
    }

    // Messages and calls

    /** Finds who it is for. Linked family first; contacts only when someone else was named. Never guesses. */
    private suspend fun address(sending: Sending, rest: String, context: Context) {
        val family = Role.entries.flatMap { context.book.roles[it].orEmpty() }.distinctBy { PhoneNumber.dialable(it.phone) }
        val named = CallMatcher.words(rest).any { word -> word !in FILLER && CallMatcher.whatsAppWords.none(word::startsWith) }
        var found = emptyList<Person>()
        var problem = "" to ""
        if (named) {
            found = CallMatcher.number(rest)?.let { listOf(Person(it, it)) } ?: CallMatcher.find(rest, family, context.book)
            if (found.isEmpty()) {
                val contacts = waitFor { device.contacts() }
                // One person can be listed by name and by nickname.
                found = CallMatcher.find(rest, contacts.orEmpty(), context.book).distinctBy { PhoneNumber.dialable(it.phone) }
                problem = when {
                    contacts == null -> "ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان. " to "Di Mîhengan de destûrê bide navan. "
                    found.isEmpty() -> "ئەو کەسەم نەدۆزییەوە. " to "Min ew kes nedît. "
                    else -> problem
                }
            }
        }
        if (found.size == 1) return ask(sending, found[0])
        val offered = found.ifEmpty { family }.take(6)
        if (offered.isNotEmpty()) {
            this.sending = sending
            people = offered
            askedAt = now()
            val names = offered.joinToString("، ") { it.name }
            if (found.isEmpty()) say(problem.first + "بۆ کێ؟ $names", problem.second + "Ji bo kê? $names")
            else say("کامیان؟ $names", "Kîjan? $names")
        } else if (sending.what == What.Video) {
            say(problem.first + "ناوی کەسەکە بڵێ، بۆ نموونە: پەیوەندی ڤیدیۆیی بە ئازاد بکە.", problem.second + "Navê kesî bêje.")
        } else {
            ask(sending, null, problem)
        }
    }

    private fun ask(sending: Sending, person: Person?, problem: Pair<String, String> = "" to "") {
        val (appS, appK) = if (sending.whatsApp) " لە واتساپ" to " bi WhatsAppê" else "" to ""
        val (toS, toK) = person?.let { " بۆ ${it.name}" to " ji bo ${it.name}" } ?: ("" to "")
        val (sorani, kurmanji) = when (val what = sending.what) {
            is What.Text -> "نامەی «${what.text}»$toS$appS ئامادە بکەم؟" to "Peyama «${what.text}»$toK$appK amade bikim?"
            What.Location -> "شوێنەکەت$toS$appS ئامادە بکەم؟" to "Cihê te$toK$appK amade bikim?"
            What.Video -> "پەیوەندی ڤیدیۆیی بە ${person?.name.orEmpty()}$appS بکەم؟" to "Bi vîdyoyê telefonî ${person?.name.orEmpty()}$appK bikim?"
        }
        put(Send(sending, person), problem.first + sorani, problem.second + kurmanji)
    }

    /** After «بەڵێ». Messages and WhatsApp open with the words filled in; the person taps Send. */
    private suspend fun send(sending: Sending, person: Person?) {
        val number = person?.let { PhoneNumber.dialable(it.phone) }.orEmpty()
        val international = PhoneNumber.international(number)
        val body = when (val what = sending.what) {
            What.Video -> {
                say("پەیوەندی ڤیدیۆیی دەکەمەوە.", "Ez vîdyoyê vedikim.")
                // WhatsApp has no public link that starts a call: its chat opens, and the video button is one tap.
                open(
                    if (sending.whatsApp) Opening.Link("whatsapp://send?phone=$international") else Opening.VideoCall(number),
                    "پەیوەندی ڤیدیۆیی نەکرایەوە.", "Vîdyo venebû.",
                )
                return
            }
            is What.Text -> what.text
            What.Location -> {
                val place = answers.locate() ?: return
                // This link opens on every phone, also on an iPhone.
                (if (latin) "Cihê min: " else "شوێنی من: ") + "https://www.google.com/maps/search/?api=1&query=${place.latitude},${place.longitude}"
            }
        }
        say("نامەکە ئامادەیە. دوگمەی ناردن دابگرە.", "Peyam amade ye. Bişkoka şandinê bitikîne.")
        if (sending.whatsApp) {
            val phone = if (person == null) "" else "phone=$international&"
            open(Opening.Link("whatsapp://send?${phone}text=${encoded(body)}"), "واتساپ نەکرایەوە، نامەکە نەنێردرا.", "WhatsApp venebû, peyam nehat şandin.")
        } else {
            open(Opening.Sms(number, body), "نامەکان نەکرایەوە، هیچ نەنێردرا.", "Peyam venebûn, tiştek nehat şandin.")
        }
    }

    // Doing it

    internal suspend fun run(match: CommandMatch, context: Context): Outcome {
        if (match.spec.title == DELETION_TITLE) {
            answers.askToDelete(HealthRecord.Kind.valueOf(match.rest))
            return Outcome.Handled
        }
        var id = match.spec.id ?: return match.spec.canonical?.let { Outcome.Reroute(if (latin) match.spec.kurmanji ?: it else it) } ?: Outcome.NotMine
        // «ئێستا دەرمانم خوارد» looks like «ئایا دەرمانم خوارد» to the matcher.
        if (id == DidTakeMedicine && !picked && saysNow(heard) && !isQuestion(heard) &&
            listOf("خواردو", "xwariye", "خواریە").none { it in heard }
        ) id = TookMedicine
        if (id in NEED_UNLOCKED && !needsUnlocked()) return Outcome.Handled
        val whatsApp = context.whatsAppAllowed && CallMatcher.isWhatsApp(heard)
        val words = MESSAGES[id]
        when {
            words != null -> address(Sending(What.Text(if (latin) words.second else words.first), whatsApp), match.rest, context)
            id == SendLocation -> address(Sending(What.Location, whatsApp), match.rest, context)
            id == VideoCall -> address(Sending(What.Video, whatsApp), match.rest, context)
            id == CallAgain -> callAgain(context)
            id in APPS -> APPS.getValue(id).let { (sorani, kurmanji, packages) -> openApp(Opening.App(packages), sorani, kurmanji) }
            id in OWN_APPS -> OWN_APPS.getValue(id).let { (sorani, kurmanji, app) -> openApp(app, sorani, kurmanji) }
            id == OpenCamera -> {
                say("کامێرا کرایەوە.", "Kamera vebû.")
                open(Opening.Camera, "کامێرا نەکرایەوە.", "Kamera venebû.")
            }
            id == Selfie || id == Magnify -> {
                if (waitFor { device.allowCamera() }) {
                    say("کامێرا کرایەوە.", "Kamera vebû.")
                    return Outcome.App(if (id == Selfie) AppAction.Selfie else AppAction.Magnifier)
                }
                say("ڕێگە بدە بە کامێرا لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide kamerayê.")
            }
            else -> return answers.run(id, match.rest, heard, context)
        }
        return Outcome.Handled
    }

    private suspend fun openApp(app: Opening, sorani: String, kurmanji: String) {
        say("$sorani دەکەمەوە.", "Ez $kurmanji vedikim.")
        open(app, "$sorani نەکرایەوە.", "$kurmanji venebû.")
    }

    private fun callAgain(context: Context) {
        val number = context.lastDialled
        if (number.isNullOrEmpty()) {
            return say(
                "نازانم دوایین جار پەیوەندیت بە کێ کردووە. ناوەکەی بڵێ، بۆ نموونە: پەیوەندی بە ئازاد بکە.",
                "Ez nizanim te cara dawî telefonî kê kiriye. Navê wî bêje.",
            )
        }
        val digits = PhoneNumber.dialable(number)
        val name = context.book.callList().firstOrNull { PhoneNumber.dialable(it.phone) == digits }?.name ?: number
        put(Question.Call(Person(name, digits)), "دووبارە پەیوەندی بە $name بکەم؟", "Dîsa telefonî $name bikim?")
    }

    /** Opens something; the two sentences are said if it doesn't open. */
    internal suspend fun open(what: Opening, sorani: String, kurmanji: String) {
        if (!waitFor { device.open(what) }) say(sorani, kurmanji)
    }

    internal fun say(sorani: String, kurmanji: String) { message = if (latin) kurmanji else sorani }

    /** Health notes and the birth year, newest first: for Settings and «بیسڕەوە». */
    val healthRecords get() = answers.healthRecords()

    /** What a record is, in words: «پەستانی خوێن ١٢٠ لەسەر ٨٠، ئەمڕۆ سەعات ١١ی بەیانی». */
    fun describe(record: HealthRecord) = answers.describe(record)

    /** After a yes. False when it can't be saved; it is then still there. */
    fun delete(record: HealthRecord) = answers.delete(record)

    /** Everything this keeps: notes, lists, health notes, birth year, home, timers and alarms. False when something is still there. */
    fun deleteAll(): Boolean {
        clear()
        message = ""
        heard = ""
        shown = null
        return answers.deleteAll()
    }

    /** Whether the app keeps a place called home, for Settings. */
    val knowsHome get() = store.load() && store.records.home != null

    /** For Settings: home was saved in the wrong place, or the person moved. False when it couldn't be saved; [message] then says so. */
    fun forgetHome(): Boolean = answers.forgetHome()

    /** The timer and the wake-up alarm that are still to come: Android forgets alarms when the phone restarts. */
    fun alarms(): List<CommandStore.Alarm> {
        store.load()
        return listOfNotNull(store.timers.timer, store.timers.wake).filter { it.end > now().toInstant().toEpochMilli() }
    }

    internal companion object {
        fun encoded(text: String): String = URLEncoder.encode(text, "UTF-8").replace("+", "%20")
        fun newId() = UUID.randomUUID().toString()

        private val PLACES = listOf(
            setOf("یەکەم", "یەک", "yekem", "yek", "1", "١"), setOf("دووەم", "دووهەم", "دوو", "duyem", "du", "2", "٢"),
            setOf("سێیەم", "سێهەم", "سێ", "sêyem", "sê", "3", "٣"),
        )

        /** What the message says, in Sorani and Kurmanji. */
        private val MESSAGES = mapOf(
            SendFine to ("من باشم" to "Ez baş im."),
            SendCallMe to ("تکایە پەیوەندیم پێوە بکە." to "Ji kerema xwe telefonî min bike."),
            SendOnMyWay to ("وا لە ڕێگام." to "Ez di rê de me."),
            SendWhereAreYou to ("لە کوێیت؟" to "Tu li ku yî?"),
            SendNeedYou to ("پێویستم پێتە." to "Pêwîstiya min bi te heye."),
            SendGoodMorning to ("بەیانیت باش." to "Beyanî baş."),
            SendGoodNight to ("شەوت باش." to "Şev baş."),
            SendThanks to ("سوپاس." to "Spas."),
            SendArrived to ("گەیشتم." to "Ez gihîştim."),
            SendLate to ("دوا دەکەوم." to "Ez ê dereng bimînim."),
            SendDinner to ("وەرە بۆ نانی ئێوارە." to "Were şîvê."),
            SendBread to ("تکایە نان بهێنە." to "Ji kerema xwe nan bîne."),
            SendBringMedicine to ("تکایە دەرمانەکەم بهێنە." to "Ji kerema xwe dermanê min bîne."),
            SendAtDoctor to ("لای دکتۆرم." to "Ez li cem doktor im."),
            SendUnwell to ("باش نیم." to "Ez ne baş im."),
            SendHowAreYou to ("چۆنی؟" to "Tu çawa yî?"),
            SendWhenComing to ("کەی دێیت؟" to "Tu kengî têyî?"),
            SendComeHere to ("تکایە وەرە بۆ لام." to "Ji kerema xwe were cem min."),
            SendMissYou to ("بیرت دەکەم." to "Min bêriya te kiriye."),
            SendHappyEid to ("جەژنت پیرۆز بێت." to "Cejna te pîroz be."),
            SendHappyNewroz to ("نەورۆزت پیرۆز بێت." to "Newroza te pîroz be."),
            SendHappyBirthday to ("ڕۆژی لەدایکبوونت پیرۆز بێت." to "Rojbûna te pîroz be."),
            SendCondolence to ("سەرەخۆشیت لێ دەکەم." to "Serê te sax be."),
            SendGetWell to ("هیوادارم زوو چاک ببیتەوە." to "Derbasbûyî be."),
            SendAtHome to ("لە ماڵەوەم." to "Ez li malê me."),
            SendCantTalk to ("ئێستا ناتوانم قسە بکەم." to "Ez niha nikarim biaxivim."),
            SendCallLater to ("دواتر تەلەفۆنت بۆ دەکەم." to "Ez ê paşê telefonî te bikim."),
            SendPickMeUp to ("تکایە وەرە بەدوامدا." to "Ji kerema xwe were min bibe."),
            SendWater to ("تکایە ئاو بهێنە." to "Ji kerema xwe av bîne."),
        )

        /** Words around a name that are not a name. */
        val FILLER = setOf(
            "بە", "بۆ", "لە", "و", "کە", "با", "تکایە", "پێی", "پێ", "نامە", "نامەیەک", "نامەکە", "بڵێ", "بێژە",
            "بنێرە", "بکە", "من", "بەرنامەی", "ڕێگەی", "ji", "bo", "re", "ra", "min", "bi", "ku", "û", "li", "bêje", "bişîne", "peyamek",
        )

        /** Sorani and Kurmanji name, and the Android packages to try. They are also listed under <queries> in the app's manifest. */
        val APPS = mapOf(
            OpenWhatsApp to Triple("واتساپ", "WhatsApp", listOf("com.whatsapp", "com.whatsapp.w4b")),
            OpenYouTube to Triple("یوتیوب", "YouTube", listOf("com.google.android.youtube")),
            OpenFacebook to Triple("فەیسبووک", "Facebook", listOf("com.facebook.katana", "com.facebook.lite")),
            OpenMessenger to Triple("مەسنجەر", "Messenger", listOf("com.facebook.orca")),
            OpenViber to Triple("ڤایبەر", "Viber", listOf("com.viber.voip")),
            OpenInstagram to Triple("ئینستاگرام", "Instagram", listOf("com.instagram.android", "com.instagram.lite")),
            OpenTikTok to Triple("تیکتۆک", "TikTok", listOf("com.zhiliaoapp.musically", "com.ss.android.ugc.trill")),
            OpenTelegram to Triple("تێلێگرام", "Telegram", listOf("org.telegram.messenger", "org.telegram.messenger.web")),
            OpenSnapchat to Triple("سناپچات", "Snapchat", listOf("com.snapchat.android")),
            OpenGoogleMaps to Triple("گووگڵ ماپ", "Google Maps", listOf("com.google.android.apps.maps")),
            OpenTranslate to Triple("وەرگێڕی گووگڵ", "wergêra Google", listOf("com.google.android.apps.translate")),
        )

        /** Whichever calendar, gallery and so on the phone has. */
        val OWN_APPS = mapOf(
            OpenCalendar to Triple("ڕۆژژمێر", "salnameyê", Opening.OwnApp("CALENDAR")), OpenPhotos to Triple("ئەلبوومی وێنەکان", "albûma wêneyan", Opening.OwnApp("GALLERY")),
            OpenMusic to Triple("بەرنامەی گۆرانی", "muzîkê", Opening.OwnApp("MUSIC")), OpenMessages to Triple("نامەکان", "peyaman", Opening.OwnApp("MESSAGING")),
            OpenEmail to Triple("ئیمەیڵ", "emailê", Opening.OwnApp("EMAIL")), OpenBrowser to Triple("ئینتەرنێت", "înternetê", Opening.Link("https://www.google.com")),
        )

        /**
         * These open or show something, or read private notes and values aloud: only with the phone unlocked.
         * The emergency numbers, calling again, timers and "find my phone" must also work on a locked phone.
         */
        private val NEED_UNLOCKED = MESSAGES.keys + APPS.keys + OWN_APPS.keys + CommandAnswers.NEAR.keys + CommandAnswers.SHOWING.keys + setOf(
            SendLocation, VideoCall, ShareText, SearchGoogle, SearchYouTube, OpenCamera, Selfie, Magnify,
            FindCar, SaveHome, OpenSettings, Birthdays, HealthSummary, ShareHealth, ShareList, RemoveFromList, ReadLastNote, FindNote, ShareNote,
            ClearNotes, WhereThing, DeleteDebt, ShowSpending, DeleteSpending, ShowMyNumber, ShowAddress, FamilyNames, FamilyNumber,
            WhereAmI, GoTo, GoHome, FamilyPhotos, ShowHistory, DialPad, ChangeDialect, ShowCommands, Today,
            ShowNotes, ShowList, DeleteNote, DidTakeMedicine, DoctorVisit,
            ListenAgain, // not on iOS: Android gives the microphone button only to an app on screen
        )
    }
}
