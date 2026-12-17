package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.Text
import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.answers.KurdishDate
import org.everykurdishvoice.core.answers.Place
import org.everykurdishvoice.core.answers.PrayerTimes
import org.everykurdishvoice.core.answers.hijri
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.PhoneNumber
import org.everykurdishvoice.core.commands.CommandId.*
import org.everykurdishvoice.core.commands.CommandStore.Alarm
import org.everykurdishvoice.core.commands.CommandStore.Change
import org.everykurdishvoice.core.commands.CommandStore.Note
import org.everykurdishvoice.core.commands.CommandStore.Records
import org.everykurdishvoice.core.commands.CommandStore.Timers
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import org.everykurdishvoice.core.commands.VoiceCommands.Companion.encoded
import org.everykurdishvoice.core.commands.VoiceCommands.Context
import org.everykurdishvoice.core.commands.VoiceCommands.Device
import org.everykurdishvoice.core.commands.VoiceCommands.Located
import org.everykurdishvoice.core.commands.VoiceCommands.Opening
import org.everykurdishvoice.core.commands.VoiceCommands.Outcome
import org.everykurdishvoice.core.commands.VoiceCommands.Permission
import org.everykurdishvoice.core.commands.VoiceCommands.Question
import org.everykurdishvoice.core.commands.VoiceCommands.Scheduled
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.Frequency
import org.everykurdishvoice.core.reminders.KurdishTime
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.roundToLong
import kotlin.math.sin

/**
 * The commands that answer, write down, time or show a place: the second half of iOS `VoiceCommands`.
 * It speaks through [talk], which owns the conversation and its questions.
 */
internal class CommandAnswers(
    private val talk: VoiceCommands,
    private val store: CommandStore,
    private val device: Device,
    private val now: () -> ZonedDateTime,
) {
    /** Where the phone was last found, for prayer and sun times. In memory only; Erbil without it. */
    private var lastPlace: Place? = null
    /** The whole sentence, for times, years and countries. */
    private var heard = ""

    private val latin get() = talk.latin
    private val dialect get() = if (latin) Dialect.KURMANJI else Dialect.SORANI
    private fun say(sorani: String, kurmanji: String) = talk.say(sorani, kurmanji)
    private fun add(more: String) { talk.message += more }
    private fun n(number: Number) = KurdishTime.digits("$number", dialect)
    private fun when_(time: ZonedDateTime) = KurdishTime.`when`(time, Frequency.ONCE, dialect, now())
    private fun when_(millis: Long) = when_(at(millis))
    private fun clock(time: ZonedDateTime) = KurdishTime.clock(time, dialect)
    private fun fullDate(date: LocalDate) = KurdishTime.fullDate(date.atStartOfDay(now().zone), dialect)
    private fun at(millis: Long) = Instant.ofEpochMilli(millis).atZone(now().zone)
    private fun millis(time: ZonedDateTime) = time.toInstant().toEpochMilli()
    private val today get() = now().toLocalDate()

    suspend fun run(id: CommandId, rest: String, heard: String, context: Context): Outcome {
        this.heard = heard
        if (id in USES_FILE && !store.load()) {
            say("نەمتوانی نووسراوەکانت بخوێنمەوە. مۆبایلەکە بکەرەوە و دووبارە هەوڵ بدەوە.", "Min nikarî tomarên te bixwînim. Dîsa biceribîne.")
            return Outcome.Handled
        }
        val records = store.records
        when (id) {
            // Notes and shopping
            WriteNote -> {
                val text = trimmed(rest, setOf("کە", "ku", "تکایە"))
                if (text.isEmpty()) say("چی بنووسم؟ بڵێ: تێبینی بنووسە، پاشان قسەکەت.", "Çi binivîsim? Bêje: not binivîse, paşê gotina xwe.")
                else save("نووسیم: $text.", "Min nivîsî: $text.") { it.copy(notes = it.notes + note(text)) }
            }
            ShowNotes -> if (records.notes.isEmpty()) noNotes() else {
                say("تێبینییەکانت:", "Notên te:")
                add(records.notes.takeLast(10).reversed().joinToString("") { "\n${it.text} (${when_(it.date)})" })
            }
            DeleteNote -> records.notes.lastOrNull()?.let {
                talk.put(Question.DeleteNote(it), "ئەم تێبینییە بسڕمەوە: ${it.text}؟", "Vê notê jê bibim: ${it.text}?")
            } ?: noNotes()
            AddToList -> {
                val items = KurdishNumbers.parts(trimmed(rest)).map { trimmed(it) }.filter { it.isNotEmpty() }
                val names = items.joinToString("، ")
                if (items.isEmpty()) say("چی بخەمە لیستەکە؟ بڵێ: نان بخەرە لیستەکەم.", "Çi têxim lîsteyê? Bêje: nan têxe lîsteya min.")
                else save("خستمە لیستەکەت: $names.", "Min xist lîsteyê: $names.") { it.copy(list = it.list + items) }
            }
            ShowList -> if (records.list.isEmpty()) listIsEmpty() else {
                say("لیستەکەت:\n", "Lîsteya te:\n")
                add(records.list.joinToString("\n"))
            }
            ClearList -> if (records.list.isEmpty()) listIsEmpty()
            else talk.put(Question.ClearList, "هەموو لیستەکەت بسڕمەوە؟", "Hemû lîsteyê jê bibim?")

            // Health: written down and read back as said. Never judged: this is not medical advice.
            WritePressure -> write(rest, "پەستانی خوێنم بنووسە ١٢٠ لەسەر ٨٠", "tansiyona min binivîse 120 ser 80") { records, note -> records.copy(pressure = records.pressure + note) }
            WriteSugar -> write(rest, "شەکرەکەم بنووسە ١١٠", "şekirê min binivîse 110") { records, note -> records.copy(sugar = records.sugar + note) }
            ShowPressure -> show(records.pressure, "پەستانی خوێنت", "Tansiyona te")
            ShowSugar -> show(records.sugar, "شەکرەکەت", "Şekirê te")
            TookMedicine -> if (isAboutSomethingElse(rest)) {
                talk.offer(listOf(choice(TookMedicine, "دەرمانەکەم خوارد"), choice(DidTakeMedicine, "دەرمانم خواردووە؟")))
            } else {
                save("نووسیم: ${when_(now())} دەرمانت خوارد.", "Min nivîsî: te ${when_(now())} derman xwar.") { it.copy(medicine = it.medicine + millis(now())) }
            }
            DidTakeMedicine -> {
                val times = records.medicine.map(::at).filter { it.toLocalDate() == today }.map(::clock)
                if (times.isEmpty()) say("ئەمڕۆ هیچم تۆمار نەکردووە. نازانم خواردووتە یان نا.", "Îro min tiştek tomar nekiriye. Ez nizanim te xwariye an na.")
                else say("ئەمڕۆ پێت گوتم دەرمانت خواردووە: ${times.joinToString("، ")}.", "Îro te got te derman xwariye: ${times.joinToString(", ")}.")
            }
            DrankWater, WaterToday -> {
                val count = records.water.count { at(it).toLocalDate() == today }
                when {
                    id == DrankWater && isAboutSomethingElse(rest) ->
                        talk.offer(listOf(choice(DrankWater, "ئاوم خواردەوە"), choice(WaterToday, "چەند ئاوم خواردووەتەوە؟")))
                    id == DrankWater -> save(
                        "نووسیم. ئەمڕۆ ${n(count + 1)} جار ئاوت خواردووەتەوە.", "Min nivîsî. Îro te ${n(count + 1)} caran av vexwariye.",
                    ) { it.copy(water = it.water + millis(now())) }
                    count == 0 -> say("ئەمڕۆ هیچ ئاوێکم تۆمار نەکردووە.", "Îro min av tomar nekiriye.")
                    else -> say("ئەمڕۆ ${n(count)} جار ئاوت خواردووەتەوە.", "Îro te ${n(count)} caran av vexwariye.")
                }
            }

            // Reminders
            Today -> {
                val items = context.reminders.mapNotNull { item -> occurrence(item, today)?.let { item.title to it } }.sortedBy { it.second }
                if (items.isEmpty()) say("ئەمڕۆ هیچ بیرخستنەوەیەکت نییە.", "Îro tu bîranîn tune ye.") else {
                    say("ئەمڕۆ ئەمانەت هەیە:", "Îro:")
                    add(items.joinToString("") { (title, time) -> "\n$title، ${clock(time)}" })
                }
                return Outcome.App(AppAction.TodayReminders)
            }
            DoctorVisit -> {
                val words = listOf("دکتۆر", "دکتور", "پزیشک", "نۆژدار", "doktor", "bijîşk")
                val visit = context.reminders.filter { item -> KurdishText.letters(item.title.lowercase()).let { title -> words.any { it in title } } }
                    .mapNotNull { item -> next(item)?.let { item.title to it } }.minByOrNull { it.second }
                if (visit == null) say("هیچ بیرخستنەوەیەکی دکتۆر نییە.", "Tu bîranîna doktor tune ye.")
                else say("${visit.first}، ${when_(visit.second)}.", "${visit.first}, ${when_(visit.second)}.")
            }

            // Timers
            SetTimer -> setAlarm(wake = false)
            WakeMe -> setAlarm(wake = true)
            StopTimer -> stopTimer()
            TimeLeft -> timeLeft()
            Stopwatch -> {
                val start = store.timers.stopwatch
                if (start != null) {
                    val passed = span(sinceSeconds(start))
                    say("هێشتا دەژمێرم: $passed تێپەڕیوە.", "Ez hîn dijmêrim: $passed derbas bû.")
                } else if (store.changeTimers { it.copy(stopwatch = millis(now())) }) {
                    say("دەستم کرد بە ژماردنی کات. بۆ وەستان بڵێ: تایمەرەکە بوەستێنە.", "Min dest bi jimartinê kir. Ji bo rawestanê bêje: tîmerê rawestîne.")
                } else failedToSave()
            }

            // Prayer and sun
            NextPrayer, UntilPrayer -> prayer(until = id == UntilPrayer)
            Sunrise, Sunset -> sun(rise = id == Sunrise)
            Qibla -> qibla()

            // Dates
            Tomorrow -> fullDate(today.plusDays(1)).let { say("سبەی $it.", "Sibê $it.") }
            Yesterday -> fullDate(today.minusDays(1)).let { say("دوێنێ $it بوو.", "Duh $it bû.") }
            UntilNewroz -> {
                val days = daysTo(next { it.monthValue == 3 && it.dayOfMonth == 21 })
                if (days == 0L) say("ئەمڕۆ نەورۆزە! نەورۆزت پیرۆز بێت.", "Îro Newroz e! Newroza te pîroz be.")
                else say("${n(days)} ڕۆژ ماوە بۆ نەورۆز، ٢١ی ئازار.", "${n(days)} roj mane ji bo Newrozê, 21 Adarê.")
            }
            Ramadan -> if (hijri(today).second == 9) say("ئێستا ڕەمەزانە. ڕەمەزانت پیرۆز بێت.", "Niha Remezan e. Remezana te pîroz be.")
            else holy("ڕەمەزان", "Remezan", nextHijri(1, 9))
            Eid -> {
                val fitr = nextHijri(1, 10)
                val adha = nextHijri(10, 12)
                if (fitr < adha) holy("جەژنی ڕەمەزان", "Cejna Remezanê", fitr) else holy("جەژنی قوربان", "Cejna Qurbanê", adha)
            }
            UntilFriday -> {
                val days = daysTo(next { it.dayOfWeek == DayOfWeek.FRIDAY })
                if (days == 0L) say("ئەمڕۆ هەینییە.", "Îro în e.") else say("${n(days)} ڕۆژ ماوە بۆ هەینی.", "${n(days)} roj mane ji bo înê.")
            }
            Month -> say("مانگی ${n(today.monthValue)}. ئەمڕۆ ${fullDate(today)}.", "Meha ${n(today.monthValue)}. Îro ${fullDate(today)}.")
            Season -> {
                // The Kurdish year starts at Newroz, so its months fall exactly into the four seasons.
                val season = (KurdishDate.of(today).month - 1) / 3
                say("ئێستا ${listOf("بەهار", "هاوین", "پاییز", "زستان")[season]}ە.", "Niha ${listOf("bihar", "havîn", "payîz", "zivistan")[season]} e.")
            }
            TimeAbroad -> timeAbroad()
            Age -> age()
            Dollars -> dollars()

            // Places: geo: opens whichever map app the phone has and starts from where the phone is.
            in NEAR -> NEAR.getValue(id).let { (query, sorani, kurmanji) ->
                say("بەدوای نزیکترین $sorani دەگەڕێم لە نەخشە.", "Ez li nexşeyê li $kurmanji ya herî nêzîk digerim.")
                openMap("geo:0,0?q=${encoded(query)}")
            }
            WhereAmI -> {
                say("لە نەخشە پیشانت دەدەم لە کوێیت.", "Ez li ser nexşeyê nîşan didim tu li ku yî.")
                openMap("https://www.google.com/maps/@?api=1&map_action=map")
            }
            GoTo -> {
                val place = trimmed(rest)
                when {
                    place.isEmpty() -> say("بۆ کوێ؟ بۆ نموونە بڵێ: بمبە بۆ هەولێر.", "Ji bo ku? Mînak bêje: min bibe Hewlêrê.")
                    place.lowercase() in HOME_WORDS -> return run(GoHome, "", heard, context)
                    else -> {
                        say("ڕێگای $place پیشان دەدەم.", "Ez riya $place nîşan didim.")
                        openMap(DIRECTIONS + encoded(place))
                    }
                }
            }
            // The app keeps one place called home itself.
            GoHome -> records.home?.let {
                say("ڕێگای ماڵەوە پیشان دەدەم.", "Ez riya malê nîşan didim.")
                openMap("$DIRECTIONS${it.latitude},${it.longitude}")
            } ?: talk.put(
                Question.SaveHome, "نازانم ماڵەکەت لە کوێیە. ئەگەر ئێستا لە ماڵەوەیت، ئێرە پاشەکەوت بکەم؟",
                "Ez nizanim mala te li ku ye. Heke tu niha li malê yî, vê derê tomar bikim?",
            )
            SearchGoogle, SearchYouTube -> {
                val words = trimmed(rest)
                if (words.isEmpty()) say("بەدوای چیدا بگەڕێم؟ هەموو ڕستەکە پێکەوە بڵێ.", "Li çi bigerim? Hemû hevokê bi hev re bêje.") else {
                    say("دەگەڕێم بەدوای $words.", "Ez li $words digerim.")
                    if (id == SearchGoogle) talk.open(Opening.Link("https://www.google.com/search?q=${encoded(words)}"), "گووگڵ نەکرایەوە.", "Google venebû.")
                    else talk.open(Opening.Link("https://www.youtube.com/results?search_query=${encoded(words)}"), "یوتیوب نەکرایەوە.", "YouTube venebû.")
                }
            }

            // The phone
            IsCharging -> {
                val battery = device.battery()
                val level = battery?.let { n(it.level) }
                when (battery?.charging) {
                    null -> say("نازانم شەحن دەبێت یان نا.", "Ez nizanim şarj dibe an na.")
                    true -> say("بەڵێ، بە شەحنەوەیە. پاتری لە سەدا ${level}ە.", "Erê, li ser şarjê ye. Batarya ji sedî $level e.")
                    false -> say("نەخێر، بە شەحنەوە نییە. پاتری لە سەدا ${level}ە.", "Na, ne li ser şarjê ye. Batarya ji sedî $level e.")
                }
            }
            // The app has no network permission on purpose, so it shows the phone's own internet page instead of guessing.
            IsOnline -> if (device.offline()) say("نەخێر، ئینتەرنێت نییە.", "Na, înternet tune ye.") else if (talk.needsUnlocked()) {
                say("من خۆم ناچمە سەر ئینتەرنێت. لێرە دەیبینیت.", "Ez bi xwe naçim ser înternetê. Li vir dibînî.")
                talk.open(Opening.InternetSettings, "ڕێکخستنەکان نەکرانەوە.", "Mîheng venebûn.")
            }
            FreeSpace -> {
                val gigabytes = device.freeSpace()?.let { it / 1_000_000_000 }
                when (gigabytes) {
                    null -> say("نازانم چەند بۆشایی ماوە.", "Ez nizanim çend cih maye.")
                    0L -> say("کەمتر لە ١ گێگابایت بۆشایی ماوە.", "Kêmtir ji 1 gîgabayt cih maye.")
                    else -> say("نزیکەی ${n(gigabytes)} گێگابایت بۆشایی ماوە.", "Nêzîkî ${n(gigabytes)} gîgabayt cih maye.")
                }
            }
            EmergencyNumbers -> {
                say("ژمارەی فریاکەوتن: ١١٢", "Hejmara lezgîn: 112")
                context.book.emergency?.let { add("\n${it.name}: ${KurdishTime.digits(PhoneNumber.dialable(it.phone), dialect)}") }
            }
            Undo -> undo()

            // The app's own screens
            ShowCommands -> return app(AppAction.CommandList, "ئەمە هەموو فەرمانەکانن. بۆ نموونە بڵێ: نزیکترین دەرمانخانە.", "Ev hemû ferman in. Mînak bêje: WhatsAppê veke.")
            FamilyPhotos -> return app(AppAction.FamilyPhotos, "ئەمە خێزانەکەتە.", "Ev malbata te ye.")
            ShowHistory -> return app(AppAction.History, "ئەمە مێژووەکەیە.", "Ev dîrok e.")
            BiggerText -> return app(AppAction.BiggerText, "نووسینەکەم گەورەتر کرد.", "Min nivîs mezintir kir.")
            SmallerText -> return app(AppAction.SmallerText, "نووسینەکەم بچووکتر کرد.", "Min nivîs biçûktir kir.")
            DarkScreen -> return app(AppAction.DarkScreen, "شاشەکەم ڕەش کرد.", "Min ekran reş kir.")
            LightScreen -> return app(AppAction.LightScreen, "شاشەکەم سپی کرد.", "Min ekran spî kir.")
            ListenAgain -> return app(AppAction.ListenAgain, "", "")
            ChangeDialect -> return app(AppAction.ChangeDialect, "شێوەزارەکەت هەڵبژێرە.", "Zaravayê xwe hilbijêre.")
            DialPad -> return app(AppAction.DialPad, "ژمارەکە بنووسە.", "Hejmarê binivîse.")
            FindPhone -> return app(AppAction.FindPhone, "من لێرەم!", "Ez li vir im!")
            CopyText, ShareText -> {
                val text = context.transcript
                if (text.isEmpty()) say("هێشتا هیچ قسەیەک نییە.", "Hîn tu gotin tune ye.")
                else if (id == CopyText) return app(AppAction.Copy(text), "قسەکەتم کۆپی کرد.", "Min gotina te kopî kir.")
                else talk.put(Question.Share(text), "ئەمە بنێرم: «$text»؟", "Vê bişînim: «$text»?")
            }
            else -> return Outcome.NotMine // unreachable: every other command is in VoiceCommands, and the tests cover all 100
        }
        return Outcome.Handled
    }

    /** After «بەڵێ». */
    suspend fun confirmed(question: Question) {
        when (question) {
            is Question.DeleteNote -> save("تێبینییەکەم سڕییەوە.", "Min not jê bir.") { it.copy(notes = it.notes - question.note) }
            Question.ClearList -> save("لیستەکەم سڕییەوە.", "Min lîste vala kir.") { it.copy(list = emptyList()) }
            Question.SaveHome -> locate()?.let { place ->
                save("ئێرەم وەک ماڵەکەت پاشەکەوت کرد. دواتر بڵێ: بمبە بۆ ماڵەوە.", "Min ev der wek mala te tomar kir.") {
                    it.copy(home = CommandStore.Home(place.latitude, place.longitude))
                }
            }
            Question.CancelWake -> {
                store.timers.wake?.let { device.cancelAlarm(it.id) }
                if (store.changeTimers { it.copy(wake = null) }) say("زەنگی هەستانم لابرد.", "Min alarma şiyarbûnê rakir.") else failedToSave()
            }
            Question.Undo -> undone()
            else -> error("handled in VoiceCommands")
        }
    }

    /** The place, or null after saying why there is none. */
    suspend fun locate(): Place? {
        if (device.wouldAsk(Permission.LOCATION) && !talk.needsUnlocked()) return null
        when (val located = talk.waitFor { device.locate() }) {
            is Located.At -> return located.place.also { lastPlace = it }
            Located.Denied -> say("ڕێگە بدە بە شوێن لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide cih.")
            Located.Failed -> say("شوێنەکەت نەدۆزرایەوە. دووبارە هەوڵ بدەوە.", "Cihê te nehat dîtin. Dîsa biceribîne.")
        }
        return null
    }

    private fun noNotes() = say("هیچ تێبینییەک نییە.", "Tu not tune ye.")
    private fun listIsEmpty() = say("لیستەکەت بەتاڵە.", "Lîsteya te vala ye.")

    private fun choice(id: CommandId, title: String) = CommandMatch(CommandSpec(id, title, emptyList<List<String>>()), "", 0.0)

    /** «دەرمانەکەی دایکم خوارد», «دوێنێ دەرمانەکەم خوارد»: not the person's own dose now, so it must not be written down. */
    private fun isAboutSomethingElse(rest: String) = CallMatcher.words(rest).any { it !in VoiceCommands.FILLER && it !in SMALL_WORDS }

    private fun app(action: AppAction, sorani: String, kurmanji: String): Outcome {
        when (action) {
            AppAction.BiggerText, AppAction.SmallerText, AppAction.DarkScreen, AppAction.LightScreen, is AppAction.Copy -> store.forgetChange()
            else -> Unit
        }
        say(sorani, kurmanji)
        return Outcome.App(action)
    }

    /** Without the small words around it: «بۆ هەولێر» → «هەولێر». */
    private fun trimmed(text: String, small: Set<String> = VoiceCommands.FILLER) =
        text.split(Regex("[\\s\\p{Z}]+")).filter { it.isNotEmpty() }.dropWhile { it.lowercase() in small }.dropLastWhile { it.lowercase() in small }.joinToString(" ")

    // The local file

    private fun note(text: String) = Note(text, millis(now()))
    private fun failedToSave() = say("نەمتوانی پاشەکەوتی بکەم.", "Min nikarî tomar bikim.")

    private fun save(sorani: String, kurmanji: String, edit: (Records) -> Records): Boolean {
        val saved = store.load() && store.change(edit)
        if (saved) say(sorani, kurmanji) else failedToSave()
        return saved
    }

    fun forgetHome() = save("ماڵەکەتم لەبیر کرد.", "Min mala te ji bîr kir.") { it.copy(home = null) }

    private fun write(rest: String, sorani: String, kurmanji: String, edit: (Records, Note) -> Records) {
        val text = rest.trim()
        if (KurdishNumbers.all(text).isEmpty()) return say("ژمارەکە بڵێ، بۆ نموونە: $sorani.", "Hejmarê bêje, mînak: $kurmanji.")
        save("نووسیم: $text.", "Min nivîsî: $text.") { edit(it, note(text)) }
    }

    private fun show(log: List<Note>, sorani: String, kurmanji: String) {
        if (log.isEmpty()) return say("هیچ نووسراوێک نییە بۆ $sorani.", "Ji bo $kurmanji tiştek nehatiye nivîsîn.")
        say("$sorani:", "$kurmanji:")
        add(log.takeLast(5).reversed().joinToString("") { "\n${it.text} (${when_(it.date)})" })
    }

    // Undo

    private fun nothingToUndo() = say("هیچ گۆڕانکارییەک نییە بۆ گەڕاندنەوە.", "Tu guherîn tune ye.")

    private fun undone() {
        if (store.undo()) say("باشە، دوایین گۆڕانکاریم گەڕاندەوە.", "Baş e, min guherîna dawî vegerand.") else failedToSave()
    }

    /** Only the very last change. Putting something back happens at once; taking something away is a deletion, so it asks. */
    private fun undo() {
        when (val change = store.last) {
            null -> nothingToUndo()
            Change.Timer -> if (live(store.timers.timer) != null) stopTimer() else nothingToUndo()
            Change.Wake -> live(store.timers.wake)?.let(::askCancelWake) ?: nothingToUndo()
            is Change.Edit -> {
                val (sorani, kurmanji) = added(change.before) ?: return undone()
                if (talk.needsUnlocked()) talk.put(Question.Undo, "ئەمە بسڕمەوە: $sorani؟", "Vê jê bibim: $kurmanji?") // it may read a note aloud
            }
        }
    }

    /** What undoing would delete, in words. */
    private fun added(before: Records): Pair<String, String>? {
        val current = store.records
        return when {
            current.notes.size > before.notes.size -> current.notes.last().text.let { it to it }
            current.list.size > before.list.size -> current.list.drop(before.list.size).joinToString("، ").let { it to it }
            current.pressure.size > before.pressure.size -> current.pressure.last().text.let { "پەستانی خوێن $it" to "tansiyon $it" }
            current.sugar.size > before.sugar.size -> current.sugar.last().text.let { "شەکر $it" to "şekir $it" }
            current.medicine.size > before.medicine.size -> "تۆماری خواردنی دەرمان" to "tomara derman"
            current.water.size > before.water.size -> "تۆماری ئاو خواردنەوە" to "tomara avê"
            current.home != null && before.home == null -> "شوێنی ماڵەوە" to "cihê malê"
            current.birthYear != null && before.birthYear == null -> "ساڵی لەدایکبوون" to "sala jidayikbûnê"
            current.dinarsPer100Dollars != null && before.dinarsPer100Dollars == null -> "نرخی دۆلار" to "nirxê dolar"
            else -> null
        }
    }

    // Timers and the wake-up alarm

    private fun sinceSeconds(start: Long) = (millis(now()) - start) / 1000.0
    private fun running(alarm: Alarm?) = alarm?.takeIf { it.end > millis(now()) }
    /** Still to come, or ringing now. */
    private fun live(alarm: Alarm?) = running(alarm) ?: alarm?.takeIf { device.isRinging(it.id) }

    /** One timer and one wake-up alarm at a time: a new one replaces the old one, after it is safely set. */
    private suspend fun setAlarm(wake: Boolean) {
        val length = if (wake) null else KurdishNumbers.seconds(heard)
        val end = length?.let { now().plusSeconds(it.roundToLong()) } ?: (if (wake) wakeTime() else clockTime())
            ?: return if (wake) say("سەعات چەند هەڵتبستێنم؟ بڵێ: سەعات ٧ هەڵمبستێنە.", "Saet çendan te şiyar bikim? Bêje: saet 7 min şiyar bike.")
            else say("بۆ چەند خولەک؟ بڵێ: تایمەر بۆ ١٠ خولەک دابنێ.", "Ji bo çend deqeyan? Bêje: tîmerê ji bo 10 deqeyan deyne.")
        val title = if (wake) (if (latin) "Dema şiyarbûnê ye" else "کاتی هەستانە") else if (latin) "Dem qediya" else "کاتەکە تەواو بوو"
        val alarm = Alarm(VoiceCommands.newId(), millis(end), title)
        if (device.wouldAsk(Permission.ALARM) && !talk.needsUnlocked()) return
        var scheduled: Scheduled? = null
        try {
            talk.waitFor { device.schedule(alarm).also { scheduled = it } }
        } catch (stopped: Exception) {
            if (scheduled == Scheduled.DONE) device.cancelAlarm(alarm.id)
            throw stopped
        }
        when (scheduled) {
            Scheduled.DENIED -> return say("ڕێگە بدە بە زەنگەکان لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide alarman.")
            Scheduled.DONE -> Unit
            else -> return say("زەنگەکە دانەنرا. دووبارە هەوڵ بدەوە.", "Alarm nehat danîn. Dîsa biceribîne.")
        }
        val old = live(if (wake) store.timers.wake else store.timers.timer)
        if (!store.changeTimers(if (wake) Change.Wake else Change.Timer) { if (wake) it.copy(wake = alarm) else it.copy(timer = alarm) }) {
            device.cancelAlarm(alarm.id) // an alarm nobody could stop by voice is worse than none
            return failedToSave()
        }
        old?.let { device.cancelAlarm(it.id) }
        when {
            wake -> say("${when_(end)} هەڵتدەستێنم، تەنها یەک جار.", "Ez ê te ${when_(end)} şiyar bikim, tenê carekê.")
            length != null -> say("تایمەرم دانا بۆ ${span(length)}.", "Min tîmer danî: ${span(length)}.")
            else -> say("تایمەرم دانا بۆ ${when_(end)}.", "Min tîmer danî: ${when_(end)}.")
        }
        if (old != null) add(if (latin) " Yê berê hat rakirin." else " ئەوەی پێشووم لابرد.")
    }

    private fun clockTime(): ZonedDateTime? =
        ReminderParser.parse("بیرخەرەوە " + KurdishNumbers.tokens(heard).joinToString(" "), now())?.date?.atZone(now().zone)

    /** Like a reminder's time, but a bare "at 7" means the morning: nobody asks to be woken at 7 in the evening without saying so. */
    private fun wakeTime(): ZonedDateTime? {
        val words = ReminderParser.words(heard).keys
        if (words.any { it in LATER_WORDS }) KurdishNumbers.seconds(heard)?.let { return now().plusSeconds(it.roundToLong()) }
        val date = clockTime() ?: return null
        val saysPart = words.any { word -> DAY_PARTS.any(word::startsWith) }
        val says24 = words.any { (it.substringBefore(":").toIntOrNull() ?: ReminderParser.number(it) ?: 0) in 13..23 }
        if (saysPart || says24 || date.hour < 16) return date
        val morning = date.minusHours(12)
        return if (morning > now()) morning else morning.plusDays(1)
    }

    private fun timeLeft() {
        val timer = store.timers.timer
        val start = store.timers.stopwatch
        val running = running(timer)
        when {
            timer != null && device.isRinging(timer.id) -> say("کاتەکە تەواو بوو.", "Dem qediya.")
            running != null -> span((running.end - millis(now())) / 1000.0).let { say("$it ماوە.", "$it maye.") }
            start != null -> span(sinceSeconds(start)).let { say("$it تێپەڕیوە.", "$it derbas bû.") }
            else -> noTimer()
        }
    }

    private fun noTimer() = say("هیچ تایمەرێک نییە.", "Tu tîmer tune ye.")

    private fun stopTimer() {
        val timers = store.timers
        val ringing = listOfNotNull(timers.timer, timers.wake).filter { device.isRinging(it.id) }
        val timer = running(timers.timer)
        val wake = running(timers.wake)
        fun change(edit: (Timers) -> Timers) = store.changeTimers(edit = edit).also { if (!it) failedToSave() }
        when {
            ringing.isNotEmpty() -> { // silence it first; the file only helps us remember
                ringing.forEach { device.cancelAlarm(it.id) }
                store.changeTimers { saved -> saved.copy(timer = saved.timer?.takeIf { it !in ringing }, wake = saved.wake?.takeIf { it !in ringing }) }
                say("زەنگەکەم وەستاند.", "Min zengil rawestand.")
            }
            timer != null -> if (change { it.copy(timer = null) }) {
                device.cancelAlarm(timer.id)
                say("تایمەرەکەم وەستاند.", "Min tîmer rawestand.")
            }
            timers.stopwatch != null -> if (change { it.copy(stopwatch = null) }) {
                span(sinceSeconds(timers.stopwatch)).let { say("وەستا: $it.", "Rawestiya: $it.") }
            }
            wake != null -> askCancelWake(wake)
            else -> noTimer()
        }
    }

    private fun askCancelWake(wake: Alarm) =
        talk.put(Question.CancelWake, "زەنگی هەستان لابەم، ${when_(wake.end)}؟", "Alarma şiyarbûnê rakim, ${when_(wake.end)}?")

    /** «٣ خولەک و ٢٠ چرکە»; from one hour up, whole minutes. */
    private fun span(length: Double): String {
        var seconds = max(0, length.roundToLong())
        if (seconds >= 3600) seconds = (seconds / 60.0).roundToLong() * 60
        val parts = listOf(
            Triple(seconds / 3600, "کاتژمێر", "saet"), Triple(seconds / 60 % 60, "خولەک", "deqe"), Triple(seconds % 60, "چرکە", "saniye"),
        ).filter { it.first > 0 }.map { (count, sorani, kurmanji) -> "${n(count)} ${if (latin) kurmanji else sorani}" }
        return parts.joinToString(if (latin) " û " else " و ").ifEmpty { if (latin) "0 saniye" else "٠ چرکە" }
    }

    // Reminders

    private fun occurrence(item: Reminder, date: LocalDate): ZonedDateTime? {
        val first = at(item.at)
        if (item.frequency == Frequency.ONCE) return first.takeIf { it.toLocalDate() == date }
        if (item.frequency == Frequency.WEEKLY && first.dayOfWeek != date.dayOfWeek || date < first.toLocalDate()) return null
        val time = date.atTime(first.hour, first.minute).atZone(first.zone)
        return time.takeIf { item.end == null || millis(it) < item.end }
    }

    private fun next(item: Reminder): ZonedDateTime? {
        val first = at(item.at)
        if (item.frequency == Frequency.ONCE) return first.takeIf { it > now() }
        val from = maxOf(first, now()).toLocalDate()
        return (0L..7L).firstNotNullOfOrNull { days -> occurrence(item, from.plusDays(days))?.takeIf { it > now() } }
    }

    // Prayer, sun, qibla

    /** Dawn, noon, afternoon, sunset and night as hours; not finite where the formula has no answer (far north). */
    private fun hours(date: LocalDate) = PrayerTimes.hours(date.atStartOfDay(now().zone), lastPlace ?: PrayerTimes.ERBIL)
    private fun time(date: LocalDate, hour: Double) = date.atStartOfDay(now().zone).plusMinutes((hour * 60).roundToLong())
    private val whose get() = if (lastPlace != null) "" else if (latin) " (ji bo Hewlêrê)" else " (بۆ هەولێر)"

    private fun prayer(until: Boolean) {
        val names = if (latin) listOf("Sibê", "Nîvro", "Esr", "Êvar", "Şev") else listOf("بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان")
        val all = listOf(today, today.plusDays(1)).flatMap { date ->
            val hours = hours(date)
            if (hours.all { it.isFinite() }) names.zip(hours.map { time(date, it) }) else emptyList<Pair<String, ZonedDateTime>>()
        }
        val (name, time) = all.firstOrNull { it.second > now() } ?: return noSun()
        if (until) {
            val left = span(ceil((millis(time) - millis(now())) / 60_000.0) * 60)
            say("$left ماوە بۆ بانگی $name$whose.", "$left maye ji bo nimêja $name$whose.")
        } else say("بانگی داهاتوو: $name، ${when_(time)}$whose.", "Nimêja din: $name, ${when_(time)}$whose.")
    }

    private fun sun(rise: Boolean) {
        val time = listOf(today, today.plusDays(1)).firstNotNullOfOrNull { date ->
            val hours = hours(date)
            // The noon and sunset prayers are solar noon and sunset; sunrise is as long before noon as sunset is after.
            val hour = if (rise) 2 * hours[1] - hours[3] else hours[3]
            if (hour.isFinite()) time(date, hour).takeIf { it > now() } else null
        } ?: return noSun()
        if (rise) say("خۆر هەڵدێت: ${when_(time)}$whose.", "Roj hildê: ${when_(time)}$whose.")
        else say("خۆر ئاوا دەبێت: ${when_(time)}$whose.", "Roj diçe ava: ${when_(time)}$whose.")
    }

    private fun noSun() = say("ببورە، ناتوانم کاتەکە بۆ ئەو شوێنە حیساب بکەم.", "Bibore, ez nikarim demê ji bo wî cihî hesab bikim.")

    private suspend fun qibla() {
        val here = locate() ?: return
        val rad = Math.PI / 180
        val meccaLatitude = 21.4225 * rad
        val latitude = here.latitude * rad
        val turn = (39.8262 - here.longitude) * rad
        val angle = atan2(
            sin(turn) * cos(meccaLatitude),
            cos(latitude) * sin(meccaLatitude) - sin(latitude) * cos(meccaLatitude) * cos(turn),
        ) / rad
        val degrees = (angle + 360) % 360
        val names = if (latin) listOf("bakur", "rojhilat", "başûr", "rojava") else listOf("باکوور", "ڕۆژهەڵات", "باشوور", "ڕۆژئاوا")
        val nearest = (degrees / 90).roundToInt()
        val off = degrees - nearest * 90
        val main = names[nearest % 4]
        val side = names[(nearest + if (off > 0) 1 else 3) % 4]
        val (sorani, kurmanji) = when {
            abs(off) < 5 -> main to main
            abs(off) <= 30 -> "$main، کەمێک بەرەو $side" to "$main, hinekî ber bi $side"
            else -> "نێوان $main و $side" to "navbera $main û $side"
        }
        val shown = n(degrees.roundToInt() % 360)
        say("قیبلە: $sorani. لەسەر قیبلەنما $shown پلە.", "Qible: $kurmanji. Li ser pûsûlayê $shown pile.")
    }

    // Dates

    /** The next such day, today included. */
    private fun next(fits: (LocalDate) -> Boolean): LocalDate = generateSequence(today) { it.plusDays(1) }.first(fits)
    private fun nextHijri(day: Int, month: Int) = next { date -> hijri(date).let { it.first == day && it.second == month } }
    private fun daysTo(date: LocalDate) = ChronoUnit.DAYS.between(today, date)

    /** Ramadan and Eid depend on seeing the moon, so the date can move. */
    private fun holy(sorani: String, kurmanji: String, date: LocalDate) {
        val days = daysTo(date)
        if (days == 0L) return say("بەپێی ڕۆژژمێر، ئەمڕۆ ${sorani}ە. لەوانەیە ڕۆژێک جیاواز بێت.", "Li gor salnameyê îro $kurmanji e. Dibe ku rojekê cuda be.")
        say(
            "$sorani: ${fullDate(date)}، ${n(days)} ڕۆژی ماوە. لەوانەیە ڕۆژێک جیاواز بێت.",
            "$kurmanji: ${fullDate(date)}, ${n(days)} roj mane. Dibe ku rojekê cuda be.",
        )
    }

    private fun timeAbroad() {
        // One spelling for letters the models mix up: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی.
        fun plain(text: String) = SpokenTime.plain(Text.foldLatin(KurdishText.letters(text.lowercase())))
        val words = CallMatcher.words(heard).map(::plain)
        val country = COUNTRIES.firstOrNull { country -> country.names.any { name -> words.any { it.startsWith(plain(name)) } } }
            ?: return say("کام وڵات؟ بۆ نموونە بڵێ: لە ئەڵمانیا سەعات چەندە؟", "Kîjan welat? Mînak bêje: li Almanya saet çend e?")
        val clock = clock(now().withZoneSameInstant(ZoneId.of(country.zone)))
        say("ئێستا لە ${country.city ?: country.names[0]}: $clock.", "Niha li ${country.kurmanji}: $clock.")
    }

    private fun age() {
        val year = today.year.toLong()
        val said = KurdishNumbers.all(heard).lastOrNull { it in year - 120..year }
        if (said != null && !save("", "") { it.copy(birthYear = said) }) return
        val born = store.records.birthYear ?: return say(
            "ساڵی لەدایکبوونت نازانم. بۆ نموونە بڵێ: لە ١٩٥٠ لەدایکبووم، تەمەنم چەندە؟",
            "Ez sala jidayikbûna te nizanim. Mînak bêje: ez di 1950 de ji dayik bûm, ez çend salî me?",
        )
        say("لە ${n(born)} لەدایکبوویت. ئەمساڵ دەبیتە ${n(year - born)} ساڵ.", "Tu di ${n(born)} de ji dayik bûyî. Îsal tu dibî ${n(year - born)} salî.")
    }

    /** "The dollar is 150,000" saves a rate; "20 dollars to dinars" uses it. The app never looks a rate up. */
    private fun dollars() {
        val highest = KurdishNumbers.all(heard).maxOrNull()
        val rate = store.records.dinarsPer100Dollars
        if (ReminderParser.words(heard).keys.any { word -> listOf("نرخ", "بەهای", "nirx", "biha").any(word::startsWith) }) {
            // People quote the rate for 100 dollars (150,000, or just 150) or for one (1,500).
            val per100 = when (highest) {
                in 100L until 1000L -> highest!! * 1000
                in 1000L until 10_000L -> highest!! * 100
                in 10_000L until 1_000_000L -> highest
                else -> null
            }
            if (per100 != null) {
                save("باشە، ١٠٠ دۆلار بە ${amount(per100)} دینار.", "Baş e, 100 dolar ${amount(per100)} dînar e.") { it.copy(dinarsPer100Dollars = per100) }
                return
            }
        } else if (rate != null) {
            val dollars = highest ?: 100
            if (dollars > 1_000_000_000) return say("ئەو ژمارەیە زۆر گەورەیە.", "Ew hejmar pir mezin e.")
            val dinars = amount(dollars * rate / 100)
            return say(
                "${amount(dollars)} دۆلار دەکاتە $dinars دینار، بە نرخی پاشەکەوتکراو: ١٠٠ دۆلار بە ${amount(rate)}.",
                "${amount(dollars)} dolar dike $dinars dînar, bi nirxê tomarkirî: 100 dolar ${amount(rate)}.",
            )
        }
        say("نرخی دۆلارم پێ بڵێ، بۆ نموونە: نرخی سەد دۆلار ١٥٠ هەزار دینارە.", "Nirxê dolar bêje, mînak: nirxê sed dolar 150 hezar dînar e.")
    }

    /** «١٥٠ هەزار», easier to hear and read than ١٥٠٠٠٠. */
    private fun amount(number: Long): String =
        listOf(Triple(number / 1_000_000, " ملیۆن", " mîlyon"), Triple(number / 1000 % 1000, " هەزار", " hezar"), Triple(number % 1000, "", ""))
            .filter { it.first > 0 }.joinToString(if (latin) " û " else " و ") { (count, sorani, kurmanji) -> n(count) + if (latin) kurmanji else sorani }
            .ifEmpty { n(0) }

    private suspend fun openMap(uri: String) = talk.open(Opening.Link(uri), "نەخشە نەکرایەوە.", "Nexşe venebû.")

    /** [names]: Sorani first, then other ways to say it. [city]: said when a country has several time zones. */
    private class Country(val kurmanji: String, val zone: String, vararg val names: String, val city: String? = null)

    private companion object {
        /** Only these read or write the local file; the rest work even when it can't be opened. */
        val USES_FILE = setOf(
            GoHome, SetTimer, TookMedicine, DidTakeMedicine, WakeMe, StopTimer, TimeLeft, WriteNote, ShowNotes, DeleteNote,
            AddToList, ShowList, ClearList, WritePressure, ShowPressure, WriteSugar, ShowSugar, DrankWater, WaterToday,
            Age, Stopwatch, Dollars, Undo,
        )
        const val DIRECTIONS = "https://www.google.com/maps/dir/?api=1&destination="
        val HOME_WORDS = setOf("ماڵەوە", "ماڵ", "ماڵێ", "mal", "malê")
        val NEAR = mapOf(
            NearPharmacy to Triple("pharmacy", "دەرمانخانە", "dermanxane"), NearHospital to Triple("hospital", "نەخۆشخانە", "nexweşxane"),
            NearMosque to Triple("mosque", "مزگەوت", "mizgeft"), NearShop to Triple("grocery", "دوکان", "dikan"),
            NearPetrol to Triple("gas station", "بەنزینخانە", "benzînxane"), NearBakery to Triple("bakery", "نانەواخانە", "nanpêjxane"),
            NearBank to Triple("bank", "بانک", "bank"), NearDoctor to Triple("doctor", "دکتۆر", "doktor"),
            NearRestaurant to Triple("restaurant", "چێشتخانە", "xwaringeh"), NearPark to Triple("park", "پارک", "park"),
        )
        val SMALL_WORDS = setOf(
            "ئێستا", "هەر", "ئەمڕۆ", "تازە", "وا", "بەڵێ", "ئا", "خۆم", "برادەر", "پەرداخێک", "پەرداخ", "niha", "îro", "erê", "xwe", "bradar",
        )
        val LATER_WORDS = setOf("دوای", "پاش", "لەدوای", "لەپاش", "تر", "دیکە", "pisti")
        val DAY_PARTS = listOf(
            "بەیانی", "سپێدە", "سپێدێ", "نیوەڕۆ", "ئێوار", "ئێڤار", "شەو", "شەڤ", "ئەمشەو", "ئێمشەڤ", "عەسر", "sibeh", "evar", "sev", "isev", "nivro",
        )
        /** Where a country has several time zones, its largest Kurdish or main city. */
        val COUNTRIES = listOf(
            Country("Almanya", "Europe/Berlin", "ئەڵمانیا", "almanya", "elmanya"), Country("Swêd", "Europe/Stockholm", "سوید", "siwêd", "swêd"),
            Country("Brîtanya", "Europe/London", "بەریتانیا", "ئینگلتەرا", "ئینگلیز", "لەندەن", "brîtanya", "îngilîstan", "london"),
            Country("Holenda", "Europe/Amsterdam", "هۆڵەندا", "holenda", "holland"), Country("Norwêc", "Europe/Oslo", "نەرویج", "نۆرویج", "norwêc"),
            Country("Danîmarka", "Europe/Copenhagen", "دانیمارک", "danîmarka"), Country("Fînlanda", "Europe/Helsinki", "فینلەندا", "فینلاند", "fînlanda"),
            Country("Fransa", "Europe/Paris", "فەڕەنسا", "fransa", "ferensa"), Country("Awistirya", "Europe/Vienna", "نەمسا", "awistirya", "nemsa"),
            Country("Swîsre", "Europe/Zurich", "سویسرا", "swîsre"), Country("Belçîka", "Europe/Brussels", "بەلجیکا", "بەلژیکا", "belçîka"),
            Country("Îtalya", "Europe/Rome", "ئیتاڵیا", "îtalya"), Country("Yewnanistan", "Europe/Athens", "یۆنان", "yewnanistan", "yûnan"),
            Country("Tirkiye", "Europe/Istanbul", "تورکیا", "tirkiye", "turkiye"), Country("Îran", "Asia/Tehran", "ئێران", "îran"),
            Country("Sûriye", "Asia/Damascus", "سوریا", "sûriye"), Country("Siûdî", "Asia/Riyadh", "سعودیە", "سعودیا", "siûdî"),
            Country("Îmarat", "Asia/Dubai", "ئیمارات", "دوبەی", "dubai", "îmarat"),
            Country("Rûsya (Mosko)", "Europe/Moscow", "ڕووسیا", "rûsya", city = "ڕووسیا (مۆسکۆ)"),
            Country("Amerîka (New York)", "America/New_York", "نیویۆرک", "ئەمریکا", "ئەمەریکا", "amerîka", "emrîka", city = "ئەمریکا (نیویۆرک)"),
            Country("Kanada (Toronto)", "America/Toronto", "کەنەدا", "kanada", city = "کەنەدا (تۆرۆنتۆ)"),
            Country("Awistralya (Sydney)", "Australia/Sydney", "ئوسترالیا", "australya", "awistralya", city = "ئوسترالیا (سیدنی)"),
        )
    }
}
