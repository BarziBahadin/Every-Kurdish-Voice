package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.KurdishText
import org.everykurdishvoice.core.answers.KurdishDate
import org.everykurdishvoice.core.answers.Place
import org.everykurdishvoice.core.answers.PrayerTimes
import org.everykurdishvoice.core.answers.hijri
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.calling.PhoneNumber
import org.everykurdishvoice.core.calling.Role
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
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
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
import kotlin.random.Random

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
    /** Which proverb, riddle and story came last, and the riddle's answer. In memory only. */
    private val told = mutableMapOf<CommandId, Int>()
    private var riddleAnswer: String? = null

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
            cannotRead()
            return Outcome.Handled
        }
        val records = store.records
        val last = records.notes.lastOrNull()
        when (id) {
            in HOLY_DAYS -> HOLY_DAYS.getValue(id).let { (names, month, day) -> holy(names.first, names.second, nextHijri(day, month)) }
            in WRITING -> WRITING.getValue(id).let { (kind, sorani, kurmanji) -> write(rest, kind, sorani, kurmanji) }
            in SHOWING -> SHOWING.getValue(id).let { (kind, sorani, kurmanji) -> show(kind, sorani, kurmanji) }
            in Conversion.all -> convert(Conversion.all.getValue(id))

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
            ReadLastNote -> last?.let { say("${it.text} (${when_(it.date)})", "${it.text} (${when_(it.date)})") } ?: noNotes()
            FindNote -> {
                val about = topics(rest)
                val found = records.notes.filter { note -> topics(note.text).any { it in about } }.takeLast(5).reversed()
                when {
                    last == null -> noNotes()
                    about.isEmpty() -> say("تێبینی دەربارەی چی؟ بۆ نموونە بڵێ: تێبینی کلیل بدۆزەرەوە.", "Not li ser çi? Mînak bêje: nîşeya kilîtê bibîne.")
                    found.isEmpty() -> say("هیچ تێبینییەکم نەدۆزییەوە دەربارەی ${trimmed(rest)}.", "Min not li ser ${trimmed(rest)} nedît.")
                    else -> { say("دۆزیمەوە:", "Min dît:"); add(found.joinToString("") { "\n${it.text} (${when_(it.date)})" }) }
                }
            }
            ShareNote -> last?.let { talk.put(Question.Share(it.text), "ئەم تێبینییە بنێرم: ${it.text}؟", "Vê notê bişînim: ${it.text}?") } ?: noNotes()
            ClearNotes -> if (last == null) noNotes() else n(records.notes.size).let {
                talk.put(Question.ClearNotes, "هەموو تێبینییەکانت بسڕمەوە؟ $it تێبینین.", "Hemû notên te jê bibim? $it not in.")
            }
            DeleteNote -> last?.let {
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
            ShareList -> if (records.list.isEmpty()) listIsEmpty() else talk.put(Question.Share(records.list.joinToString("\n")), "لیستەکەت بنێرم؟", "Lîsteya te bişînim?")
            RemoveFromList -> removeFromList(rest)
            ClearList -> if (records.list.isEmpty()) listIsEmpty()
            // «نان لە لیستەکەم بسڕەوە»: one thing, not everything.
            else if (topics(rest).any { it in records.list.map(::stem) }) removeFromList(rest)
            else talk.put(Question.ClearList, "هەموو لیستەکەت بسڕمەوە؟", "Hemû lîsteyê jê bibim?")

            RememberThing -> {
                val text = trimmed(rest, setOf("کە", "ku", "تکایە"))
                if (text.isEmpty()) say("چیم لەبیر بێت؟ بۆ نموونە بڵێ: لەبیرت بێت کلیلەکە لەسەر مێزەکەیە.", "Çi li bîra min be? Mînak bêje: bila li bîra te be kilît li ser maseyê ye.")
                else save("لەبیرم دەبێت: $text.", "Ew ê li bîra min be: $text.") { it.keep(HealthRecord.Kind.THING, note(text)) }
            }
            WhereThing -> {
                val about = topics(rest.ifEmpty { heard })
                val thing = records.log(HealthRecord.Kind.THING).lastOrNull { note -> topics(note.text).any { it in about } }
                if (thing == null) say(
                    "نازانم، پێت نەگوتووم. جاری داهاتوو بڵێ: لەبیرت بێت کلیلەکە لەسەر مێزەکەیە.",
                    "Ez nizanim, te ji min re negotiye. Cara din bêje: bila li bîra te be kilît li ser maseyê ye.",
                ) else say("پێت گوتم: ${thing.text} (${when_(thing.date)}).", "Te ji min re got: ${thing.text} (${when_(thing.date)}).")
            }
            DeleteDebt -> askToDelete(HealthRecord.Kind.DEBT)
            DeleteSpending -> askToDelete(HealthRecord.Kind.SPENDING)
            ShowSpending -> {
                val month = records.log(HealthRecord.Kind.SPENDING).filter { YearMonth.from(at(it.date)) == YearMonth.from(today) }
                if (month.isEmpty()) say("ئەم مانگە هیچ خەرجییەکی نووسراو نییە.", "Vê mehê tu xerc nehatiye nivîsîn.") else {
                    val sum = number(month.sumOf { note -> SpokenAmounts.all(note.text).maxOfOrNull { it.value } ?: 0.0 })
                    say("ئەم مانگە بەپێی نووسینەکانت $sum خەرجت کردووە:", "Li gor nivîsên te, te vê mehê $sum xerc kiriye:")
                    add(month.takeLast(5).reversed().joinToString("") { "\n${it.text}" })
                }
            }

            // The person and the family
            SaveMyNumber -> CallMatcher.number(rest)?.let { number ->
                save("نووسیم: ${phone(number)}.", "Min nivîsî: ${phone(number)}.") { it.keep(HealthRecord.Kind.NUMBER, note(PhoneNumber.dialable(number))) }
            } ?: say("ژمارەکە بڵێ، بۆ نموونە: ژمارەی خۆم بنووسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧.", "Hejmarê bêje, mînak: hejmara min a xwe binivîse 0750 123 45 67.")
            ShowMyNumber -> records.log(HealthRecord.Kind.NUMBER).lastOrNull()?.let {
                justSaid(HealthRecord.Kind.NUMBER)
                say("ژمارەی خۆت: ${phone(it.text)}.", "Hejmara te: ${phone(it.text)}.")
            } ?: say("ژمارەکەت نازانم. بڵێ: ژمارەی خۆم بنووسە، پاشان ژمارەکە.", "Ez hejmara te nizanim. Bêje: hejmara min a xwe binivîse, paşê hejmarê.")
            ShowAddress -> records.log(HealthRecord.Kind.ADDRESS).lastOrNull()?.let {
                justSaid(HealthRecord.Kind.ADDRESS)
                say("ناونیشانەکەت: ${it.text}.", "Navnîşana te: ${it.text}.")
            } ?: say("ناونیشانەکەت نازانم. بڵێ: ناونیشانم بنووسە، پاشان ناونیشانەکە.", "Ez navnîşana te nizanim. Bêje: navnîşana min binivîse, paşê navnîşanê.")
            FamilyNames, FamilyNumber -> {
                val family = Role.entries.flatMap { role -> context.book.roles[role].orEmpty().map { role to it } }
                val named = if (id == FamilyNumber) CallMatcher.find(rest, family.map { it.second }, context.book).distinctBy { PhoneNumber.dialable(it.phone) } else emptyList()
                when {
                    family.isEmpty() -> say("هێشتا کەس دیاری نەکراوە. لە ڕێکخستنەکان خێزانەکەت زیاد بکە.", "Hîn kes nehatiye hilbijartin. Di Mîhengan de malbata xwe zêde bike.")
                    id == FamilyNames -> {
                        say("خێزانەکەت:", "Malbata te:")
                        add(family.joinToString("") { (role, person) -> "\n${role.title(latin)}: ${person.name}" })
                    }
                    named.isEmpty() -> say("ژمارەی ئەو کەسەم لە خێزانەکەتدا نەدۆزییەوە.", "Min hejmara wî kesî di malbata te de nedît.")
                    else -> named.joinToString("\n") { "${it.name}: ${phone(it.phone)}" }.let { say(it, it) }
                }
            }

            // Small pleasant things
            Proverb -> another(id, Sayings.proverbs, Sayings.proverbsKurmanji).let { say(it, it) }
            Riddle -> {
                val (question, answer) = another(id, Sayings.riddles, Sayings.riddlesKurmanji)
                riddleAnswer = answer
                say("$question ئەگەر نەتزانی، بڵێ: وەڵامی مەتەڵەکە چییە؟", "$question Heke tu nizanibî, bêje: bersiva mamikê çi ye?")
            }
            RiddleAnswer -> riddleAnswer?.let { say("وەڵامەکە: $it.", "Bersiv: $it.") }
                ?: say("هێشتا مەتەڵم نەگوتووە. بڵێ: مەتەڵێکم بۆ بڵێ.", "Min hîn mamik negotiye. Bêje: mamikekê bêje.")
            Story -> another(id, Sayings.stories, Sayings.storiesKurmanji).let { say(it, it) }
            Dice -> n((1..6).random()).let { say("زارەکە: $it.", "Zar: $it.") }
            Coin -> if (Random.nextBoolean()) say("شێر.", "Şêr.") else say("خەت.", "Xet.")

            // Health: written down and read back as said. Never judged: this is not medical advice.
            HealthSummary -> {
                val all = healthRecords()
                val newest = HealthRecord.Kind.health.mapNotNull { kind -> all.firstOrNull { it.kind == kind } }
                if (newest.isEmpty()) noHealthNotes() else {
                    say("تۆمارەکانی تەندروستیت:", "Tomarên tenduristiya te:")
                    add(newest.joinToString("") { "\n" + describe(it) })
                }
            }
            ShareHealth -> {
                val all = healthRecords()
                val text = HealthRecord.Kind.health.flatMap { kind -> all.filter { it.kind == kind }.take(10) }.joinToString("\n", transform = ::describe)
                if (text.isEmpty()) noHealthNotes() else talk.put(Question.Share(text), "تۆمارەکانی تەندروستیت بنێرم؟", "Tomarên tenduristiya te bişînim?")
            }
            TookMedicine -> when {
                talk.picked -> logDose(millis(now()))
                isAboutSomethingElse(rest) -> talk.offer(listOf(choice(TookMedicine, "دەرمانەکەم خوارد", "Min dermanê xwe xwar"), choice(DidTakeMedicine, "دەرمانم خواردووە؟", "Ma min dermanê xwe xwariye?")))
                isQuestion(heard) -> return talk.run(choice(DidTakeMedicine, ""), context)
                // Without a question mark "I took it" and "did I take it?" are the same words: a wrong dose on file is dangerous.
                !saysNow(heard) -> talk.put(Question.LogDose(millis(now())), "دەرمانەکەت ئێستا خوارد؟ بینووسم؟", "Te dermanê xwe niha xwar? Binivîsim?")
                else -> logDose(millis(now()))
            }
            DidTakeMedicine -> {
                val times = records.medicine.map(::at).filter { it.toLocalDate() == today }.map(::clock)
                if (times.isNotEmpty()) justSaid(HealthRecord.Kind.MEDICINE)
                if (times.isEmpty()) say("ئەمڕۆ هیچم تۆمار نەکردووە. نازانم خواردووتە یان نا.", "Îro min tiştek tomar nekiriye. Ez nizanim te xwariye an na.")
                else say("ئەمڕۆ پێت گوتم دەرمانت خواردووە: ${times.joinToString("، ")}.", "Îro te got te derman xwariye: ${times.joinToString(", ")}.")
            }
            DrankWater, WaterToday -> {
                val count = records.water.count { at(it).toLocalDate() == today }
                if (id == DrankWater && !talk.picked && isQuestion(heard) && !isAboutSomethingElse(rest)) return talk.run(choice(WaterToday, ""), context)
                if (id == WaterToday && count > 0) justSaid(HealthRecord.Kind.WATER)
                when {
                    id == DrankWater && !talk.picked && isAboutSomethingElse(rest) ->
                        talk.offer(listOf(choice(DrankWater, "ئاوم خواردەوە", "Min av vexwar"), choice(WaterToday, "چەند ئاوم خواردووەتەوە؟", "Min çiqas av vexwar?")))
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
            // SpokenTime adds «دابنێ» to every timer with a length of time, also to "five more minutes".
            SetTimer -> if (MORE_WORDS.any { it in heard.lowercase() } && running(store.timers.timer) != null) extendTimer() else setAlarm(wake = false)
            ExtendTimer -> extendTimer()
            ShowWake -> live(store.timers.wake)?.let { say("زەنگی هەستانت: ${when_(it.end)}.", "Alarma te: ${when_(it.end)}.") } ?: noWake()
            CancelWake -> live(store.timers.wake)?.let(::askCancelWake) ?: noWake()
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
            DayAfterTomorrow -> fullDate(today.plusDays(2)).let { say("دووسبەی $it.", "Dusibe $it.") }
            WeekdayOf -> spokenDay(heard)?.let { (date) -> say("${fullDate(date)}.", "${fullDate(date)}.") }
                ?: say("چ ڕۆژێک؟ بۆ نموونە بڵێ: ١٥ی ئازار چ ڕۆژێکە؟", "Kîjan roj? Mînak bêje: 15ê Adarê çi roj e?")
            DayOrNight -> {
                val (rise, set) = sunTimes(today) ?: return Outcome.Handled.also { noSun() }
                val clock = clock(now())
                if (now() >= rise && now() < set) say("ئێستا ڕۆژە، $clock.", "Niha roj e, $clock.") else say("ئێستا شەوە، $clock.", "Niha şev e, $clock.")
            }
            UntilNewYear -> {
                val days = daysTo(next { it.dayOfYear == 1 })
                if (days == 0L) say("ئەمڕۆ سەری ساڵە! ساڵی نوێت پیرۆز بێت.", "Îro serê salê ye! Sala te ya nû pîroz be.")
                else say("${n(days)} ڕۆژ ماوە بۆ سەری ساڵ.", "${n(days)} roj mane ji bo serê salê.")
            }
            SaveBirthday -> {
                val said = spokenDay(rest)
                val name = said?.let { trimmed(it.second, VoiceCommands.FILLER + setOf("ڕۆژی", "ڕۆژ", "roja", "de", "di")) }
                when {
                    said == null -> say("ناو و ڕۆژەکەی بڵێ، بۆ نموونە: لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار.", "Nav û rojê bêje, mînak: rojbûna keça min binivîse 15ê Adarê.")
                    name.isNullOrEmpty() -> say("لەدایکبوونی کێ؟ هەموو ڕستەکە پێکەوە بڵێ.", "Rojbûna kê? Hemû hevokê bi hev re bêje.")
                    else -> dayAndMonth(said.first).let { day ->
                        // At noon, so that it stays the same day in most other time zones.
                        val note = Note(name, millis(said.first.atTime(12, 0).atZone(now().zone)))
                        save("نووسیم: لەدایکبوونی $name، $day.", "Min nivîsî: rojbûna $name, $day.") { it.keep(HealthRecord.Kind.BIRTHDAY, note) }
                    }
                }
            }
            Birthdays -> {
                val all = records.log(HealthRecord.Kind.BIRTHDAY).map { note ->
                    val born = at(note.date)
                    note.text to next { it.monthValue == born.monthValue && it.dayOfMonth == born.dayOfMonth }
                }.sortedBy { it.second }
                if (all.isEmpty()) say("هیچ لەدایکبوونێک نییە. بۆ نموونە بڵێ: لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار.", "Tu rojbûn tune ye. Mînak bêje: rojbûna keça min binivîse 15ê Adarê.") else {
                    say("لەدایکبوونەکان:", "Rojbûn:")
                    add(all.take(8).joinToString("") { (name, date) ->
                        val days = daysTo(date)
                        "\n$name: ${dayAndMonth(date)}، " + if (latin) (if (days == 0L) "îro ye" else "${n(days)} roj mane") else if (days == 0L) "ئەمڕۆیە" else "${n(days)} ڕۆژ ماوە"
                    })
                }
            }
            Iftar, Suhoor -> { // dawn ends the meal, sunset ends the fast: the times the app already gives for prayer
                val prayer = if (id == Iftar) 3 else 0
                val time = listOf(today, today.plusDays(1)).mapNotNull { prayers(it).getOrNull(prayer) }.firstOrNull { it > now() }
                when {
                    time == null -> noSun()
                    id == Iftar -> say("بەربانگ لەگەڵ بانگی ئێوارەیە: ${when_(time)}$whose.", "Fitar bi ezana êvarê re ye: ${when_(time)}$whose.")
                    else -> say("پارشێو تا بانگی بەیانییە: ${when_(time)}$whose.", "Paşîv heta ezana sibê ye: ${when_(time)}$whose.")
                }
            }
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
            Dollars -> money(records.dinarsPer100Dollars, "دۆلار", "dolar", listOf("دۆلار", "dolar")) { it, rate -> it.copy(dinarsPer100Dollars = rate) }
            Euros -> money(records.dinarsPer100Euros, "یۆرۆ", "euro", listOf("یۆرۆ", "ئیرۆ", "euro", "ewro")) { it, rate -> it.copy(dinarsPer100Euros = rate) }
            Percent, Discount -> percent(off = id == Discount)
            Split -> split()
            Zakat -> zakat()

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
            SaveHome -> talk.put(Question.SaveHome, "ئێرە وەک ماڵەکەت پاشەکەوت بکەم؟", "Vê derê wek mala te tomar bikim?")
            SaveCar -> locate()?.let { place ->
                save("شوێنی ئۆتۆمبێلەکەتم پاشەکەوت کرد. دواتر بپرسە: ئۆتۆمبێلەکەم لە کوێیە؟", "Min cihê erebeya te tomar kir. Paşê bipirse: erebeya min li ku ye?") {
                    it.copy(car = CommandStore.Home(place.latitude, place.longitude))
                }
            }
            FindCar -> records.car?.let {
                say("ڕێگای ئۆتۆمبێلەکەت پیشان دەدەم.", "Ez riya erebeya te nîşan didim.")
                openMap("$DIRECTIONS${it.latitude},${it.longitude}&travelmode=walking")
            } ?: say(
                "نازانم ئۆتۆمبێلەکەت لە کوێیە. کە داتنا، بڵێ: ئۆتۆمبێلەکەم لێرە دانا.",
                "Ez nizanim erebeya te li ku ye. Dema te danî, bêje: min erebeya xwe li vir danî.",
            )
            SearchGoogle, SearchYouTube -> {
                val words = trimmed(rest)
                if (words.isEmpty()) say("بەدوای چیدا بگەڕێم؟ هەموو ڕستەکە پێکەوە بڵێ.", "Li çi bigerim? Hemû hevokê bi hev re bêje.") else {
                    say("دەگەڕێم بەدوای $words.", "Ez li $words digerim.")
                    if (id == SearchGoogle) talk.open(Opening.Link(googleSearch(words)!!), "گووگڵ نەکرایەوە.", "Google venebû.")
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
            // Android would let the app change it, but the iPhone doesn't: both apps show the button.
            Volume -> {
                val level = device.volume()?.let { n(it) }
                say(
                    (if (level == null) "" else "دەنگەکە لە سەدا ${level}ە. ") + "بۆ گۆڕینی، دوگمەی لای مۆبایلەکە دابگرە.",
                    (if (level == null) "" else "Deng ji sedî $level e. ") + "Ji bo guhertinê, bişkoka li kêleka telefonê bitikîne.",
                )
            }
            EmergencyNumbers -> {
                say("ژمارەی فریاکەوتن: ١١٢", "Hejmara lezgîn: 112")
                context.book.emergency?.let { add("\n${it.name}: ${phone(it.phone)}") }
            }
            Undo -> undo()

            // The app's own screens
            ShowCommands -> return app(AppAction.CommandList, "ئەمە هەموو فەرمانەکانن. بۆ نموونە بڵێ: نزیکترین دەرمانخانە.", "Ev hemû ferman in. Mînak bêje: WhatsAppê veke.")
            FamilyPhotos -> return app(AppAction.FamilyPhotos, "ئەمە خێزانەکەتە.", "Ev malbata te ye.")
            ShowHistory -> return app(AppAction.History, "ئەمە مێژووەکەیە.", "Ev dîrok e.")
            BiggerText -> return app(AppAction.BiggerText, "نووسینەکەم گەورەتر کرد.", "Min nivîs mezintir kir.")
            SmallerText -> return app(AppAction.SmallerText, "نووسینەکەم بچووکتر کرد.", "Min nivîs biçûktir kir.")
            NormalText -> return app(AppAction.NormalText, "نووسینەکەم وەک خۆی لێ کردەوە.", "Min nivîs wek berê kir.")
            OpenSettings -> return app(AppAction.Settings, "ئەمە ڕێکخستنەکانن.", "Ev mîheng in.")
            KeepScreenOn -> return app(
                AppAction.KeepScreenOn, "شاشەکە هەڵکراو دەمێنێتەوە تا بەرنامەکە کراوەیە. پاتری زووتر تەواو دەبێت.",
                "Heta ku bername vekirî be, ekran jî vekirî dimîne. Batarya zûtir diqede.",
            )
            LetScreenSleep -> return app(AppAction.LetScreenSleep, "باشە، شاشەکە خۆی دەکوژێتەوە.", "Baş e, ekran bi xwe vedimire.")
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
            else -> return Outcome.NotMine // unreachable: every other command is in VoiceCommands, and the tests cover them all
        }
        return Outcome.Handled
    }

    /** After «بەڵێ». */
    suspend fun confirmed(question: Question) {
        when (question) {
            is Question.DeleteNote -> save("تێبینییەکەم سڕییەوە.", "Min not jê bir.") { it.copy(notes = it.notes - question.note) }
            Question.ClearNotes -> save("هەموو تێبینییەکانم سڕییەوە.", "Min hemû not jê birin.") { it.copy(notes = emptyList()) }
            is Question.RemoveItem -> save("«${question.item}»م لە لیستەکە لابرد.", "Min «${question.item}» ji lîsteyê derxist.") { it.copy(list = it.list - question.item) }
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
            is Question.LogDose -> logDose(question.at)
            is Question.Delete -> if (delete(question.record)) say("سڕییەوە.", "Min jê bir.") else failedToSave()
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

    private fun noHealthNotes() = say("هیچ تۆمارێکی تەندروستی نییە.", "Tu tomara tenduristiyê tune ye.")
    private fun noWake() = say("هیچ زەنگێکی هەستان نییە.", "Tu alarma şiyarbûnê tune ye.")
    private fun phone(number: String) = KurdishTime.digits(PhoneNumber.dialable(number), dialect)
    /** For a minute, a bare «بیسڕەوە» means this. */
    private fun justSaid(kind: HealthRecord.Kind) { talk.shown = kind to now().plusSeconds(60) }

    private fun removeFromList(rest: String) {
        val list = store.records.list
        val about = topics(rest)
        val item = list.firstOrNull { item -> topics(item).any { it in about } }
        when {
            list.isEmpty() -> listIsEmpty()
            about.isEmpty() -> say("چی لابەم؟ بۆ نموونە بڵێ: نان لە لیستەکەم لابە.", "Çi derxim? Mînak bêje: nan ji lîsteyê derxe.")
            item == null -> say("${trimmed(rest)} لە لیستەکەتدا نییە.", "${trimmed(rest)} di lîsteya te de tune ye.")
            else -> talk.put(Question.RemoveItem(item), "«$item» لە لیستەکەت لابەم؟", "«$item» ji lîsteyê derxim?")
        }
    }

    /** The next one of a list, starting anywhere, so nobody hears the same one twice in a row. */
    private fun <T> another(id: CommandId, sorani: List<T>, kurmanji: List<T>): T {
        val all = if (latin) kurmanji else sorani
        val next = told[id]?.plus(1) ?: all.indices.random()
        told[id] = next
        return all[next % all.size]
    }

    /** The word without "my", "the" and "a": «کلیلەکەم» and «کلیلێک» are both «کلیل». */
    private fun stem(text: String): String {
        val word = SpokenAmounts.plain(text)
        ENDINGS.firstOrNull { word.endsWith(it) && word.length >= it.length + 2 }?.let { return word.removeSuffix(it) }
        return if (word.length > 3 && word.last() in "مە") word.dropLast(1) else word
    }

    /** The words that say what a sentence is about. */
    private fun topics(text: String): Set<String> = CallMatcher.words(text).filter { it !in PLACE_WORDS && it !in VoiceCommands.FILLER }.mapTo(HashSet(), ::stem)

    private fun choice(id: CommandId, title: String, kurmanji: String = "") = CommandMatch(CommandSpec(id, title, emptyList<List<String>>(), kurmanji = kurmanji), "", 0.0)

    /** «دەرمانەکەی دایکم خوارد», «دوێنێ دەرمانەکەم خوارد»: not the person's own dose now, so it must not be written down. */
    private fun isAboutSomethingElse(rest: String) = CallMatcher.words(rest).any { it !in VoiceCommands.FILLER && it !in SMALL_WORDS }


    /** On a locked phone it says only that it was saved. */
    private fun logDose(at: Long) {
        val locked = !device.unlocked()
        save(if (locked) "نووسیم." else "نووسیم: ${when_(at)} دەرمانت خوارد.", if (locked) "Min nivîsî." else "Min nivîsî: te ${when_(at)} derman xwar.") {
            it.copy(medicine = it.medicine + at)
        }
    }

    private fun app(action: AppAction, sorani: String, kurmanji: String): Outcome {
        when (action) {
            AppAction.BiggerText, AppAction.SmallerText, AppAction.NormalText, AppAction.DarkScreen, AppAction.LightScreen,
            AppAction.KeepScreenOn, AppAction.LetScreenSleep, is AppAction.Copy -> store.forgetChange()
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
    private fun cannotRead() =
        say("نەمتوانی نووسراوەکانت بخوێنمەوە. مۆبایلەکە بکەرەوە و دووبارە هەوڵ بدەوە.", "Min nikarî tomarên te bixwînim. Dîsa biceribîne.")
    private fun failedToSave() = say("نەمتوانی پاشەکەوتی بکەم.", "Min nikarî tomar bikim.")

    private fun save(sorani: String, kurmanji: String, edit: (Records) -> Records): Boolean {
        val saved = store.load() && store.change(edit)
        if (saved) say(sorani, kurmanji) else failedToSave()
        return saved
    }

    fun forgetHome() = save("ماڵەکەتم لەبیر کرد.", "Min mala te ji bîr kir.") { it.copy(home = null) }

    private fun write(rest: String, kind: HealthRecord.Kind, sorani: String, kurmanji: String) {
        val text = rest.trim()
        when {
            KurdishNumbers.all(sorani).isNotEmpty() && KurdishNumbers.all(text).isEmpty() -> say("ژمارەکە بڵێ، بۆ نموونە: $sorani.", "Hejmarê bêje, mînak: $kurmanji.")
            trimmed(text).isEmpty() -> say("هەموو ڕستەکە پێکەوە بڵێ، بۆ نموونە: $sorani.", "Hemû hevokê bi hev re bêje, mînak: $kurmanji.")
            else -> save("نووسیم: $text.", "Min nivîsî: $text.") { it.keep(kind, note(text)) }
        }
    }

    private fun show(kind: HealthRecord.Kind, sorani: String, kurmanji: String) {
        val log = store.records.log(kind)
        if (log.isEmpty()) return say("هیچ نووسراوێک نییە بۆ $sorani.", "Ji bo $kurmanji tiştek nehatiye nivîsîn.")
        justSaid(kind)
        say("$sorani:", "$kurmanji:")
        add(log.takeLast(5).reversed().joinToString("") { "\n${it.text} (${when_(it.date)})" })
    }

    // Deleting health notes

    fun healthRecords(): List<HealthRecord> {
        if (!store.load()) return emptyList()
        val records = store.records
        val dated = HealthRecord.Kind.health.flatMap(::notes) +
            records.medicine.map { HealthRecord(HealthRecord.Kind.MEDICINE, date = it) } + records.water.map { HealthRecord(HealthRecord.Kind.WATER, date = it) }
        return listOfNotNull(records.birthYear?.let { HealthRecord(HealthRecord.Kind.BIRTH_YEAR, n(it)) }) + dated.sortedByDescending { it.date }
    }

    /** Newest first. */
    private fun notes(kind: HealthRecord.Kind) = store.records.log(kind).reversed().map { HealthRecord(kind, it.text, it.date, it) }

    fun describe(record: HealthRecord): String {
        val name = if (latin) record.kind.kurmanji else record.kind.sorani
        if (record.kind == HealthRecord.Kind.BIRTHDAY) return if (latin) "rojbûna ${record.text}" else "لەدایکبوونی ${record.text}" // its date is the birthday
        return (listOf(if (record.text.isEmpty()) name else "$name ${record.text}") + listOfNotNull(record.date?.let(::when_)))
            .joinToString(if (latin) ", " else "، ")
    }

    fun delete(record: HealthRecord): Boolean = store.load() && store.change {
        fun <T> List<T>.withoutLast(item: T?) = lastIndexOf(item).let { i -> if (i < 0) this else take(i) + drop(i + 1) }
        when (record.kind) {
            HealthRecord.Kind.MEDICINE -> it.copy(medicine = it.medicine.withoutLast(record.date))
            HealthRecord.Kind.WATER -> it.copy(water = it.water.withoutLast(record.date))
            HealthRecord.Kind.BIRTH_YEAR -> it.copy(birthYear = null)
            else -> it.with(record.kind, it.log(record.kind).withoutLast(record.note))
        }
    }

    /** «شەکرەکەم بسڕەوە», or only «بیسڕەوە» right after hearing the readings. Not one of the fixed commands, so it is found here. */
    fun deletion(text: String): CommandResult? {
        // Letters the models mix up count as one: ڕ/ر, ۆ/و, ێ/ی.
        val words = CallMatcher.words(text).map { word -> word.map { FOLD[it] ?: it }.joinToString("") }
        val phrase = " " + words.joinToString(" ") + " "
        val verb = DELETE_VERBS.firstOrNull { it in phrase }
        if (words.size > 6 || verb == null) return null
        val rest = phrase.replace(verb, " ").split(" ").filter { it.isNotEmpty() }
        // The list, the notes and reminders have their own commands.
        if (rest.any { w -> NOT_HEALTH.any(w::startsWith) }) return null
        var named = HealthRecord.Kind.entries.firstOrNull { kind -> rest.any { w -> kind.roots.any(w::startsWith) } }
        // «لەدایکبوونی کچەکەم», not «ساڵی لەدایکبوونم».
        if (named == HealthRecord.Kind.BIRTH_YEAR && rest.none { w -> YEAR_WORDS.any(w::startsWith) } && store.load() &&
            store.records.log(HealthRecord.Kind.BIRTHDAY).isNotEmpty()
        ) named = HealthRecord.Kind.BIRTHDAY
        val last = talk.shown?.takeIf { (_, until) -> !now().isAfter(until) && rest.all { it in POINTING } }?.first
        val kind = named ?: last ?: return null
        return CommandResult.Run(CommandMatch(CommandSpec(null, DELETION_TITLE, emptyList(), careful = true), kind.name, 1.0))
    }

    /** Asks about the newest one; the others can be deleted in Settings. */
    fun askToDelete(kind: HealthRecord.Kind) {
        if (!talk.needsUnlocked()) return // it reads the value aloud
        if (!store.load()) return cannotRead()
        val record = (healthRecords() + notes(kind)).firstOrNull { it.kind == kind } ?: return say("هیچ تۆمارێک نییە بۆ سڕینەوە.", "Tu tomar tune ye.")
        talk.put(Question.Delete(record), "ئەمە بسڕمەوە: ${describe(record)}؟", "Vê jê bibim: ${describe(record)}?")
    }

    /** Also the timer and wake-up alarm, and any alarm the phone still rings. False when something is still there. */
    fun deleteAll(): Boolean {
        heard = ""
        lastPlace = null
        told.clear()
        riddleAnswer = null
        if (store.load()) listOfNotNull(store.timers.timer, store.timers.wake).forEach { device.cancelAlarm(it.id) }
        val silenced = device.cancelAllAlarms()
        return store.deleteAll() && silenced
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
            current.medicine.size > before.medicine.size -> "تۆماری خواردنی دەرمان" to "tomara derman"
            current.water.size > before.water.size -> "تۆماری ئاو خواردنەوە" to "tomara avê"
            current.home != null && before.home == null -> "شوێنی ماڵەوە" to "cihê malê"
            current.car != null && before.car == null -> "شوێنی ئۆتۆمبێلەکە" to "cihê erebeyê"
            current.birthYear != null && before.birthYear == null -> "ساڵی لەدایکبوون" to "sala jidayikbûnê"
            current.dinarsPer100Dollars != null && before.dinarsPer100Dollars == null -> "نرخی دۆلار" to "nirxê dolar"
            current.dinarsPer100Euros != null && before.dinarsPer100Euros == null -> "نرخی یۆرۆ" to "nirxê euro"
            else -> HealthRecord.Kind.entries.firstOrNull { current.log(it).size > before.log(it).size }
                ?.let { describe(HealthRecord(it, current.log(it).last().text)) }?.let { it to it }
        }
    }

    // Timers and the wake-up alarm

    private fun sinceSeconds(start: Long) = (millis(now()) - start) / 1000.0
    private fun running(alarm: Alarm?) = alarm?.takeIf { it.end > millis(now()) }
    /** Still to come, or ringing now. */
    private fun live(alarm: Alarm?) = running(alarm) ?: alarm?.takeIf { device.isRinging(it.id) }

    /** One timer and one wake-up alarm at a time: a new one replaces the old one, after it is safely set. */
    private suspend fun setAlarm(wake: Boolean, later: ZonedDateTime? = null) {
        val length = if (wake) null else KurdishNumbers.seconds(heard)
        val end = later ?: length?.let { now().plusSeconds(it.roundToLong()) } ?: (if (wake) wakeTime() else clockTime())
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
        if (later != null) {
            store.forgetChange() // undoing a longer timer must not stop it
            return span((millis(end) - millis(now())) / 1000.0).let { say("زیادم کرد. $it ماوە.", "Min lê zêde kir. $it maye.") }
        }
        when {
            wake -> say("${when_(end)} هەڵتدەستێنم، تەنها یەک جار.", "Ez ê te ${when_(end)} şiyar bikim, tenê carekê.")
            length != null -> say("تایمەرم دانا بۆ ${span(length)}.", "Min tîmer danî: ${span(length)}.")
            else -> say("تایمەرم دانا بۆ ${when_(end)}.", "Min tîmer danî: ${when_(end)}.")
        }
        if (old != null) add(if (latin) " Yê berê hat rakirin." else " ئەوەی پێشووم لابرد.")
    }

    private suspend fun extendTimer() {
        val timer = running(store.timers.timer) ?: return noTimer()
        val more = KurdishNumbers.seconds(heard)
            ?: return say("چەند زیاد بکەم؟ بڵێ: ٥ خولەک زیاد بکە بۆ تایمەرەکە.", "Çiqas lê zêde bikim? Bêje: 5 deqeyan li tîmerê zêde bike.")
        setAlarm(wake = false, later = at(timer.end).plusSeconds(more.roundToLong()))
    }

    private fun clockTime(): ZonedDateTime? {
        val request = ReminderParser.parse("بیرخەرەوە " + KurdishNumbers.tokens(heard).joinToString(" "), now())
        return if (request?.others?.isEmpty() == true) request.date?.atZone(now().zone) else null // two times: no single clock time
    }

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

    /** To the minute. Empty where the formula has no answer. */
    private fun prayers(date: LocalDate) = hours(date).let { hours -> if (hours.all { it.isFinite() }) hours.map { time(date, it) } else emptyList() }

    private fun prayer(until: Boolean) {
        val names = if (latin) listOf("Sibê", "Nîvro", "Esr", "Êvar", "Şev") else listOf("بەیانی", "نیوەڕۆ", "عەسر", "ئێوارە", "خەوتنان")
        val all = listOf(today, today.plusDays(1)).flatMap { names.zip(prayers(it)) }
        val (name, time) = all.firstOrNull { it.second > now() } ?: return noSun()
        if (until) {
            val left = span(ceil((millis(time) - millis(now())) / 60_000.0) * 60)
            say("$left ماوە بۆ بانگی $name$whose.", "$left maye ji bo nimêja $name$whose.")
        } else say("بانگی داهاتوو: $name، ${when_(time)}$whose.", "Nimêja din: $name, ${when_(time)}$whose.")
    }

    /** Sunrise and sunset. */
    private fun sunTimes(date: LocalDate): Pair<ZonedDateTime, ZonedDateTime>? {
        val hours = hours(date)
        if (!hours[1].isFinite() || !hours[3].isFinite()) return null
        // The noon and sunset prayers are solar noon and sunset; sunrise is as long before noon as sunset is after.
        return time(date, 2 * hours[1] - hours[3]) to time(date, hours[3])
    }

    private fun sun(rise: Boolean) {
        val time = listOf(today, today.plusDays(1)).mapNotNull(::sunTimes).map { if (rise) it.first else it.second }.firstOrNull { it > now() } ?: return noSun()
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

    /** «١٥ی ئازار», "15ê Adarê": the next such day, and the other words of the sentence. */
    private fun spokenDay(text: String): Pair<LocalDate, String>? {
        val words = SpokenAmounts.words(text)
        val plain = words.map(SpokenAmounts::plain)
        for ((m, month) in (KurdishTime.soraniMonths + KurdishTime.kurmanjiMonths).withIndex()) {
            val names = SpokenAmounts.plain(month).split(" ")
            // «کانوونی یەکەم»: its second word was read as a number.
            fun fits(i: Int, k: Int) = plain.getOrNull(i + k)?.let { it.startsWith(names[k]) || k == 1 && it == (if (names[k].startsWith("یەک")) "1" else "2") } == true
            val i = plain.indices.firstOrNull { i -> names.indices.all { fits(i, it) } } ?: continue
            var d = i - 1
            while (d >= 0 && words[d] in DAY_ENDINGS) d--
            if (d < 0 || words[d].toIntOrNull() == null) d = i + names.size // «ئازاری ١٥»
            val day = words.getOrNull(d)?.toIntOrNull() ?: return null
            // Up to eight years without a 29 February.
            val date = (0..8).firstNotNullOfOrNull { years ->
                YearMonth.of(today.year + years, m % 12 + 1).takeIf { it.isValidDay(day) }?.atDay(day)?.takeIf { it >= today }
            } ?: return null
            val others = words.take(minOf(d, i)) + words.drop(max(d + 1, i + names.size))
            return date to others.filter { it !in DAY_ENDINGS }.joinToString(" ")
        }
        return null
    }

    /** «١٥ی ئازار» */
    private fun dayAndMonth(date: LocalDate) =
        if (latin) "${date.dayOfMonth} ${KurdishTime.kurmanjiMonths[date.monthValue - 1]}" else "${n(date.dayOfMonth)}ی ${KurdishTime.soraniMonths[date.monthValue - 1]}"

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
        val words = CallMatcher.words(heard).map(SpokenAmounts::plain)
        val country = COUNTRIES.firstOrNull { country -> country.names.any { name -> words.any { it.startsWith(SpokenAmounts.plain(name)) } } }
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
        justSaid(HealthRecord.Kind.BIRTH_YEAR)
        say("لە ${n(born)} لەدایکبوویت. ئەمساڵ دەبیتە ${n(year - born)} ساڵ.", "Tu di ${n(born)} de ji dayik bûyî. Îsal tu dibî ${n(year - born)} salî.")
    }

    // Sums, units and money

    /** The unit that follows the number is the one to change: «٥ میل چەند کیلۆمەترە», «١٠ کیلۆمەتر چەند میلە». */
    private fun convert(change: Conversion) {
        val said = SpokenAmounts.all(heard).firstOrNull()
        val backwards = said != null && isUnit(said.after, change.to, before = change.from)
        val value = said?.value ?: 1.0
        val result = number(if (backwards) change.back(value) else change.there(value))
        val names = if (latin) change.kurmanji else change.names
        val (from, to) = if (backwards) names.second to names.first else names
        say("${number(value)} $from دەکاتە $result $to." + change.note.first, "${number(value)} $from dike $result $to." + change.note.second)
    }

    /** True when a word that begins like [these] comes before one that begins like the units in [before]. */
    private fun isUnit(words: List<String>, these: List<String>, before: List<String>): Boolean {
        fun starts(word: String, units: List<String>) = units.any { SpokenAmounts.plain(word).startsWith(SpokenAmounts.plain(it)) }
        return words.firstOrNull { starts(it, before) || starts(it, these) }?.let { !starts(it, before) } == true
    }

    private fun percent(off: Boolean) {
        val all = SpokenAmounts.all(heard)
        // The share is said after «سەدا», or before «٪».
        val i = all.indexOfFirst { it.before.startsWith("سەد") || it.before.startsWith("sed") || it.after.firstOrNull() == SpokenAmounts.PERCENT }
        if (all.size != 2 || i < 0 || off && all[i].value > 100) {
            return if (off) say("هەردوو ژمارەکە بڵێ، بۆ نموونە: لە سەدا ٢٠ داشکاندن لە ٥٠ هەزار چەندە؟", "Herdu hejmaran bêje, mînak: ji sedî 20 daxistin ji 50 hezarî çend e?")
            else say("هەردوو ژمارەکە بڵێ، بۆ نموونە: لە سەدا ١٠ی ٢٠٠ دەکاتە چەند؟", "Herdu hejmaran bêje, mînak: ji sedî 10 ê 200 dike çend?")
        }
        val share = all[i].value
        val whole = all[1 - i].value
        val part = whole * share / 100
        if (off) say("${number(whole - part)} دەدەیت. ${number(part)} کەمترە.", "Tu ${number(whole - part)} didî. ${number(part)} kêmtir e.")
        else say("لە سەدا ${number(share)}ی ${number(whole)} دەکاتە ${number(part)}.", "Ji sedî ${number(share)} ê ${number(whole)} dike ${number(part)}.")
    }

    private fun split() {
        val all = SpokenAmounts.all(heard)
        val people = all.firstOrNull { amount -> PEOPLE.any { SpokenAmounts.plain(amount.after.firstOrNull().orEmpty()).startsWith(SpokenAmounts.plain(it)) } } ?: all.minByOrNull { it.value }
        if (all.size != 2 || people == null || people.value < 1 || people.value % 1 != 0.0) {
            return say("پارەکە و ژمارەی کەسەکان بڵێ، بۆ نموونە: ١٠٠ هەزار بەسەر ٤ کەس دابەش بکە.", "Pere û hejmara kesan bêje, mînak: 100 hezarî li 4 kesan parve bike.")
        }
        val each = number(all.first { it !== people }.value / people.value)
        say("بەش هەر کەسێک $each.", "Para her kesî $each.")
    }

    private fun zakat() {
        val money = SpokenAmounts.all(heard).maxOfOrNull { it.value } ?: 0.0
        if (money <= 0) return say("زەکاتی چەند؟ بۆ نموونە بڵێ: زەکاتی ١٠ ملیۆن چەندە؟", "Zekata çiqasî? Mînak bêje: zekata 10 mîlyonî çend e?")
        say(
            "لە سەدا ٢.٥ی ${number(money)} دەکاتە ${number(money / 40)}. بۆ مەرجەکانی زەکات لە مامۆستای ئایینی بپرسە.",
            "Ji sedî 2.5 ê ${number(money)} dike ${number(money / 40)}. Ji bo mercên zekatê ji mele bipirse.",
        )
    }

    /** "The dollar is 150,000" saves a rate; "20 dollars to dinars" uses it, "300,000 dinars to dollars" too. The app never looks a rate up. */
    private fun money(rate: Long?, name: String, kurmanji: String, units: List<String>, keep: (Records, Long) -> Records) {
        val numbers = SpokenAmounts.all(heard)
        val highest = numbers.maxOfOrNull { it.value }
        if (ReminderParser.words(heard).keys.any { word -> listOf("نرخ", "بەهای", "nirx", "biha").any(word::startsWith) }) {
            // People quote the rate for 100 dollars (150,000, or just 150) or for one (1,500).
            val said = highest?.toLong() ?: 0
            val per100 = when (said) {
                in 100L until 1000L -> said * 1000
                in 1000L until 10_000L -> said * 100
                in 10_000L until 1_000_000L -> said
                else -> null
            }
            if (per100 != null) {
                save("باشە، ١٠٠ $name بە ${amount(per100)} دینار.", "Baş e, 100 $kurmanji ${amount(per100)} dînar e.") { keep(it, per100) }
                return
            }
        } else if (rate != null) {
            val value = highest ?: 100.0
            if (value > 1e12) return say("ئەو ژمارەیە زۆر گەورەیە.", "Ew hejmar pir mezin e.")
            val backwards = numbers.isNotEmpty() && isUnit(numbers[0].after, listOf("دینار", "dînar"), before = units)
            val result = number(if (backwards) value * 100 / rate else value * rate / 100)
            val (from, to) = if (backwards) "دینار" to name else name to "دینار"
            val (fromK, toK) = if (backwards) "dînar" to kurmanji else kurmanji to "dînar"
            return say(
                "${number(value)} $from دەکاتە $result $to، بە نرخی پاشەکەوتکراو: ١٠٠ $name بە ${amount(rate)}.",
                "${number(value)} $fromK dike $result $toK, bi nirxê tomarkirî: 100 $kurmanji ${amount(rate)}.",
            )
        }
        say("نرخی ${name}م پێ بڵێ، بۆ نموونە: نرخی سەد $name ١٥٠ هەزار دینارە.", "Nirxê $kurmanji bêje, mînak: nirxê sed $kurmanji 150 hezar dînar e.")
    }

    /** At most two decimals: «٣٣.٣٣», «٢ هەزار و ٥٠٠». */
    private fun number(value: Double): String {
        val cents = (abs(value) * 100).roundToLong()
        if (cents >= 100_000_000_000_000_000) return n(0)
        val whole = cents / 100
        val part = cents % 100
        val decimals = if (part == 0L) "" else "." + n(part / 10) + if (part % 10 == 0L) "" else n(part % 10)
        val zero = if (whole >= 1000 && whole % 1000 == 0L && part > 0) (if (latin) " û 0" else " و ٠") else ""
        return (if (value < 0 && cents > 0) "-" else "") + (if (whole < 1000) n(whole) else amount(whole)) + zero + decimals
    }

    /** «١٥٠ هەزار», easier to hear and read than ١٥٠٠٠٠. */
    private fun amount(number: Long): String =
        listOf(Triple(number / 1_000_000, " ملیۆن", " mîlyon"), Triple(number / 1000 % 1000, " هەزار", " hezar"), Triple(number % 1000, "", ""))
            .filter { it.first > 0 }.joinToString(if (latin) " û " else " و ") { (count, sorani, kurmanji) -> n(count) + if (latin) kurmanji else sorani }
            .ifEmpty { n(0) }

    private suspend fun openMap(uri: String) = talk.open(Opening.Link(uri), "نەخشە نەکرایەوە.", "Nexşe venebû.")

    /** [names]: Sorani first, then other ways to say it. [city]: said when a country has several time zones. */
    private class Country(val kurmanji: String, val zone: String, vararg val names: String, val city: String? = null)

    companion object {
        /** What each command writes down, and an example of saying it. Those with a number in the example need one. */
        private val WRITING = mapOf(
            WritePressure to Triple(HealthRecord.Kind.PRESSURE, "پەستانی خوێنم بنووسە ١٢٠ لەسەر ٨٠", "tansiyona min binivîse 120 ser 80"),
            WriteSugar to Triple(HealthRecord.Kind.SUGAR, "شەکرەکەم بنووسە ١١٠", "şekirê min binivîse 110"),
            WriteWeight to Triple(HealthRecord.Kind.WEIGHT, "کێشم بنووسە ٧٠ کیلۆ", "kêşa min binivîse 70 kîlo"),
            WriteTemperature to Triple(HealthRecord.Kind.TEMPERATURE, "پلەی گەرمیم بنووسە ٣٧", "germahiya min binivîse 37"),
            WritePain to Triple(HealthRecord.Kind.PAIN, "ئازارەکەم بنووسە ئەژنۆم", "êşa min binivîse çoka min"),
            WriteSleep to Triple(HealthRecord.Kind.SLEEP, "خەوم بنووسە ٦ سەعات", "xewa min binivîse 6 saet"),
            WriteSteps to Triple(HealthRecord.Kind.STEPS, "هەنگاوەکانم بنووسە ٣ هەزار", "gavên min binivîse 3 hezar"),
            WritePulse to Triple(HealthRecord.Kind.PULSE, "لێدانی دڵم بنووسە ٧٢", "lêdana dilê min binivîse 72"),
            WriteDoctorQuestion to Triple(HealthRecord.Kind.QUESTION, "پرسیارێک بۆ دکتۆر بنووسە چەند بڕۆم", "pirsekê ji bo doktor binivîse çiqas bimeşim"),
            WriteBloodGroup to Triple(HealthRecord.Kind.BLOOD, "گرووپی خوێنم بنووسە ئۆ پۆزەتیڤ", "koma xwîna min binivîse O pozîtîv"),
            WriteDebt to Triple(HealthRecord.Kind.DEBT, "قەرز بنووسە ئازاد ٥٠ هەزار", "deyn binivîse Azad 50 hezar"),
            WriteSpending to Triple(HealthRecord.Kind.SPENDING, "خەرجی بنووسە ١٠ هەزار بۆ نان", "xercê binivîse 10 hezar ji bo nan"),
            SaveAddress to Triple(HealthRecord.Kind.ADDRESS, "ناونیشانم بنووسە هەولێر گەڕەکی ئازادی", "navnîşana min binivîse Hewlêr taxa Azadî"),
        )
        /** What each command reads back, and what to call it. */
        val SHOWING = mapOf(
            ShowPressure to Triple(HealthRecord.Kind.PRESSURE, "پەستانی خوێنت", "Tansiyona te"),
            ShowSugar to Triple(HealthRecord.Kind.SUGAR, "شەکرەکەت", "Şekirê te"),
            ShowWeight to Triple(HealthRecord.Kind.WEIGHT, "کێشت", "Kêşa te"),
            ShowTemperature to Triple(HealthRecord.Kind.TEMPERATURE, "پلەی گەرمیت", "Germahiya te"),
            ShowPain to Triple(HealthRecord.Kind.PAIN, "ئازارەکانت", "Êşên te"),
            ShowSleep to Triple(HealthRecord.Kind.SLEEP, "خەوت", "Xewa te"),
            ShowSteps to Triple(HealthRecord.Kind.STEPS, "هەنگاوەکانت", "Gavên te"),
            ShowPulse to Triple(HealthRecord.Kind.PULSE, "لێدانی دڵت", "Lêdana dilê te"),
            ShowDoctorQuestions to Triple(HealthRecord.Kind.QUESTION, "پرسیارەکانت بۆ دکتۆر", "Pirsên te ji bo doktor"),
            ShowBloodGroup to Triple(HealthRecord.Kind.BLOOD, "گرووپی خوێنت", "Koma xwîna te"),
            ShowDebts to Triple(HealthRecord.Kind.DEBT, "قەرزەکان", "Deyn"),
        )
        /** Sorani and Kurmanji name, month and day in the Islamic calendar. */
        private val HOLY_DAYS = mapOf(
            EidFitr to Triple("جەژنی ڕەمەزان" to "Cejna Remezanê", 10, 1),
            EidAdha to Triple("جەژنی قوربان" to "Cejna Qurbanê", 12, 10),
            Mawlid to Triple("مەولوود" to "Mewlûd", 3, 12),
            Ashura to Triple("عاشورا" to "Aşûra", 1, 10),
            Arafah to Triple("ڕۆژی عەرەفە" to "Roja Erefê", 12, 9),
            HijriNewYear to Triple("سەری ساڵی کۆچی" to "Serê sala hicrî", 1, 1),
        )
        /** Only these read or write the local file; the rest work even when it can't be opened. */
        private val USES_FILE = WRITING.keys + SHOWING.keys + setOf(
            GoHome, SetTimer, TookMedicine, DidTakeMedicine, WakeMe, StopTimer, TimeLeft, WriteNote, ShowNotes, DeleteNote,
            AddToList, ShowList, ClearList, DrankWater, WaterToday, Age, Stopwatch, Dollars, Undo, SaveCar, FindCar,
            SaveBirthday, Birthdays, ExtendTimer, ShowWake, CancelWake, Euros,
            HealthSummary, ShareHealth, ShareList, RemoveFromList, ReadLastNote, FindNote, ShareNote, ClearNotes, RememberThing, WhereThing,
            DeleteDebt, ShowSpending, DeleteSpending, SaveMyNumber, ShowMyNumber,
        )
        private val MORE_WORDS = listOf("زیاد", "زیات", "درێژ", "زێدە", "zêde", "dirêj")
        private val PEOPLE = listOf("کەس", "نەفەر", "منداڵ", "برا", "بەش", "kes", "zarok")
        private val DAY_ENDINGS = setOf("ی", "ێ", "ê", "î", "e")
        private val YEAR_WORDS = listOf("سال", "ساڵ", "تەمەن", "sal", "temen")
        /** With ێ written ی, as [stem] sees them. */
        private val ENDINGS = listOf("ەکانم", "ەکەم", "ەکان", "ەکە", "یەکە", "یک", "ەکەی")
        private val PLACE_WORDS = setOf(
            "دەربارەی", "لەسەر", "کوێ", "کوێیە", "کوێم", "دانا", "داناوە", "دامنا", "هەڵمگرت", "ku", "danî", "derbarê", "ye", "min", "کیرێ", "کیرێیە", "li",
        )
        private const val DIRECTIONS = "https://www.google.com/maps/dir/?api=1&destination="
        private val HOME_WORDS = setOf("ماڵەوە", "ماڵ", "ماڵێ", "mal", "malê")
        /** What the map searches for, and its name in Sorani and Kurmanji. */
        val NEAR = mapOf(
            NearPharmacy to Triple("pharmacy", "دەرمانخانە", "dermanxane"),
            NearHospital to Triple("hospital", "نەخۆشخانە", "nexweşxane"),
            NearMosque to Triple("mosque", "مزگەوت", "mizgeft"),
            NearShop to Triple("grocery", "دوکان", "dikan"),
            NearPetrol to Triple("gas station", "بەنزینخانە", "benzînxane"),
            NearBakery to Triple("bakery", "نانەواخانە", "nanpêjxane"),
            NearBank to Triple("bank", "بانک", "bank"),
            NearDoctor to Triple("doctor", "دکتۆر", "doktor"),
            NearRestaurant to Triple("restaurant", "چێشتخانە", "xwaringeh"),
            NearPark to Triple("park", "پارک", "park"),
            NearDentist to Triple("dentist", "پزیشکی ددان", "doktorê diranan"),
            NearOptician to Triple("optician", "چاویلکەفرۆش", "berçavkfiroş"),
            NearPolice to Triple("police station", "بنکەی پۆلیس", "polîsxane"),
            NearCafe to Triple("cafe", "چایخانە", "çayxane"),
            NearHotel to Triple("hotel", "هوتێل", "otêl"),
            NearToilet to Triple("public toilet", "تەوالێت", "tuwalet"),
            NearBusStation to Triple("bus station", "گەراج", "otogar"),
            NearButcher to Triple("butcher", "قەسابخانە", "qesab"),
            NearGreengrocer to Triple("greengrocer", "سەوزەفرۆش", "fêkîfiroş"),
            NearMechanic to Triple("car repair", "فیتەر", "mekanîk"),
            NearBarber to Triple("barber", "سەرتاشخانە", "berber"),
            NearExchange to Triple("currency exchange", "سەڕاف", "sarraf"),
        )
        private val FOLD = mapOf('ڕ' to 'ر', 'ۆ' to 'و', 'ێ' to 'ی')
        private val DELETE_VERBS = listOf(" بسرەوە ", " بیسرەوە ", " سرینەوە ", " سرینەوەی ", " jê bibe ", " ژی ببە ")
        private val NOT_HEALTH = listOf("لیست", "lîste", "تیبینی", "not", "بیرخستنەوە", "بیرئینان", "bîranîn", "تایمەر", "زەنگ")
        /** «ئەوە بسڕەوە»: words that only point at what was just read out. */
        private val POINTING = setOf("ئەوە", "ئەمە", "تومارەکە", "ئەو", "ئەم", "تومارە", "وی", "wê", "ev", "vê", "tomarê", "تکایە", "دوایین", "ya", "dawî")

        private val SMALL_WORDS = setOf(
            "ئایا", "ئەرێ", "یان", "نا", "نەء", "gelo", "ma", "an", "na",
            "ئێستا", "هەر", "ئەمڕۆ", "تازە", "وا", "بەڵێ", "ئا", "خۆم", "برادەر", "پەرداخێک", "پەرداخ", "niha", "îro", "erê", "xwe", "bradar",
        )
        private val LATER_WORDS = setOf("دوای", "پاش", "لەدوای", "لەپاش", "تر", "دیکە", "pisti")
        private val DAY_PARTS = listOf(
            "بەیانی", "سپێدە", "سپێدێ", "نیوەڕۆ", "ئێوار", "ئێڤار", "شەو", "شەڤ", "ئەمشەو", "ئێمشەڤ", "عەسر", "sibeh", "evar", "sev", "isev", "nivro",
        )
        /** Where a country has several time zones, its largest Kurdish or main city. */
        private val COUNTRIES = listOf(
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

/** The title of «شەکرەکەم بسڕەوە», which is not one of the fixed commands. */
internal const val DELETION_TITLE = "سڕینەوەی تۆمار"

internal fun saysNow(text: String) = CallMatcher.words(text).any { it in listOf("ئێستا", "تازە") }

/** «ئایا دەرمانم خوارد», «… یان نا»; the recogniser writes no question mark. */
internal fun isQuestion(text: String): Boolean {
    val words = CallMatcher.words(text)
    return text.any { it in "؟?" } || words.any { it in listOf("ئایا", "gelo") } || words.firstOrNull() in listOf("ئەرێ", "ma") ||
        listOf("یان نا", "an na").any { words.joinToString(" ").endsWith(it) }
}
