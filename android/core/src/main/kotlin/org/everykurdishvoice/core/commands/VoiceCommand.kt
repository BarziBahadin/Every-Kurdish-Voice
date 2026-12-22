package org.everykurdishvoice.core.commands

import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json

/**
 * The fixed spoken commands (spec: .scratch/voice-commands/spec.md), in the spec's order. Port of iOS `VoiceCommandID`.
 * The words are in `voice-commands.json`, the matching in [CommandMatcher], the effects in [VoiceCommands].
 */
@Serializable(with = CommandId.ByKey::class)
enum class CommandId {
    // 1–5 asked for by the owner
    OpenWhatsApp, OpenCamera, GoHome, SetTimer, SendFine,
    // 6–13 family and messages
    SendCallMe, SendOnMyWay, SendWhereAreYou, SendNeedYou, SendLocation, CallAgain, VideoCall, FamilyPhotos,
    // 14–19 medicine and alarms
    TookMedicine, DidTakeMedicine, WakeMe, StopTimer, TimeLeft, Today,
    // 20–26 prayer and dates
    NextPrayer, UntilPrayer, Qibla, Tomorrow, UntilNewroz, Ramadan, Eid,
    // 27–32 notes and shopping
    WriteNote, ShowNotes, DeleteNote, AddToList, ShowList, ClearList,
    // 33–38 places
    NearPharmacy, NearHospital, NearMosque, NearShop, NearPetrol, WhereAmI,
    // 39–44 other apps
    OpenYouTube, OpenFacebook, OpenMessenger, OpenViber, OpenInstagram, OpenTikTok,
    // 45–55 the phone and this app
    Selfie, IsCharging, IsOnline, FreeSpace, BiggerText, SmallerText, DarkScreen, LightScreen, CopyText, ShareText, ShowHistory,
    // 56–65 more messages
    SendGoodMorning, SendGoodNight, SendThanks, SendArrived, SendLate, SendDinner, SendBread, SendBringMedicine, SendAtDoctor, SendUnwell,
    // 66–72 health notes
    WritePressure, ShowPressure, WriteSugar, ShowSugar, DrankWater, WaterToday, DoctorVisit,
    // 73–81 more time
    Yesterday, Month, Season, Sunrise, Sunset, TimeAbroad, Age, UntilFriday, Stopwatch,
    // 82–87 more places
    NearBakery, NearBank, NearDoctor, NearRestaurant, NearPark, GoTo,
    // 88–91 more apps
    OpenTelegram, OpenSnapchat, SearchGoogle, SearchYouTube,
    // 92–100 more help with the phone
    Magnify, FindPhone, DialPad, EmergencyNumbers, ListenAgain, ChangeDialect, Dollars, ShowCommands, Undo,
    // 101–114 more messages
    SendHowAreYou, SendWhenComing, SendComeHere, SendMissYou, SendHappyEid, SendHappyNewroz, SendHappyBirthday, SendCondolence,
    SendGetWell, SendAtHome, SendCantTalk, SendCallLater, SendPickMeUp, SendWater,
    // 115–129 more places
    NearDentist, NearOptician, NearPolice, NearCafe, NearHotel, NearToilet, NearBusStation, NearButcher, NearGreengrocer,
    NearMechanic, NearBarber, NearExchange, SaveCar, FindCar, SaveHome,
    // 130–138 more apps, without 130 (weather): no intent opens a weather app on every Android phone
    OpenCalendar, OpenPhotos, OpenMusic, OpenMessages, OpenEmail, OpenGoogleMaps, OpenTranslate, OpenBrowser,
    // 139–143 more help with the phone
    Volume, KeepScreenOn, LetScreenSleep, NormalText, OpenSettings,
    // 144–149 dates
    DayAfterTomorrow, WeekdayOf, DayOrNight, UntilNewYear, SaveBirthday, Birthdays,
    // 150–157 religious days
    EidFitr, EidAdha, Mawlid, Ashura, Arafah, HijriNewYear, Iftar, Suhoor,
    // 158–160 timers and alarms
    ExtendTimer, ShowWake, CancelWake,
    // 161–170 sums, units and money
    Percent, Discount, Split, Zakat, Miles, Pounds, Fahrenheit, Mithqal, Donum, Euros,
    // 171–188 health notes
    WriteWeight, ShowWeight, WriteTemperature, ShowTemperature, WritePain, ShowPain, WriteSleep, ShowSleep, WriteSteps,
    ShowSteps, WritePulse, ShowPulse, WriteDoctorQuestion, ShowDoctorQuestions, WriteBloodGroup, ShowBloodGroup, HealthSummary,
    ShareHealth,
    // 189–202 notes, lists, debts and spending
    RemoveFromList, ShareList, ReadLastNote, FindNote, ShareNote, ClearNotes, RememberThing, WhereThing, WriteDebt, ShowDebts,
    DeleteDebt, WriteSpending, ShowSpending, DeleteSpending,
    // 203–208 about me and my family
    SaveMyNumber, ShowMyNumber, SaveAddress, ShowAddress, FamilyNames, FamilyNumber,
    // 209–214 small pleasant things
    Proverb, Riddle, RiddleAnswer, Story, Dice, Coin;

    /** The iOS name: "openWhatsApp". */
    val key get() = name.replaceFirstChar { it.lowercaseChar() }

    object ByKey : KSerializer<CommandId> {
        private val byKey = entries.associateBy { it.key }
        override val descriptor = PrimitiveSerialDescriptor("CommandId", PrimitiveKind.STRING)
        override fun deserialize(decoder: Decoder) = byKey.getValue(decoder.decodeString())
        override fun serialize(encoder: Encoder, value: CommandId) = encoder.encodeString(value.key)
    }
}

/** One thing a person can ask for and the ways of saying it. */
@Serializable
data class CommandSpec(
    /**
     * null for a request the app already had (time, torch, "call my son"): [canonical] is then the exact
     * sentence the older code understands, so a misheard request still reaches it.
     */
    val id: CommandId? = null,
    /** Sorani words for the button when the app isn't sure. */
    val title: String,
    /** Every slot must be heard, in any order; the words of a slot all count (dialects, synonyms, scripts). */
    val slots: List<List<String>>,
    /** The command takes free words, such as the text of a note or a place name. */
    val takesRest: Boolean = false,
    /** Contacts someone, deletes something or logs a dose: it needs a closer match. */
    val careful: Boolean = false,
    /** Words that often come with it and change nothing: «لێرە» in "is there a bank here?". Leaving them over costs nothing. */
    val may: List<String> = emptyList(),
    /** Words that mean it is something else: «تێبینی» (note) is never a message. */
    val unless: List<String> = emptyList(),
    val canonical: String? = null,
    /** Kurmanji words for the button. NOT CHECKED by a native speaker. */
    val kurmanji: String? = null,
) {
    fun title(kurmanji: Boolean): String = if (kurmanji) this.kurmanji ?: title else title
    /** false for a command only the iPhone can do. */
    val here get() = id != null || canonical != null
}

/** [rest]: the words that belong to no slot, as the person said them. [score]: 0…1. */
data class CommandMatch(val spec: CommandSpec, val rest: String, val score: Double)

sealed interface CommandResult {
    /** Clearly this one. */
    data class Run(val match: CommandMatch) : CommandResult
    /** Not sure: the closest, best first, at most three. */
    data class Choose(val matches: List<CommandMatch>) : CommandResult
    /** Ordinary speech. */
    data object None : CommandResult
}

/**
 * The words for every command, copied from iOS `VoiceCommandCatalog.swift` by tools/command-export/export.sh.
 * Never edit `voice-commands.json` by hand: change the Swift file and export again.
 */
object CommandCatalog {
    @Serializable data class Group(private val title: String, private val kurmanji: String, val specs: List<CommandSpec>) {
        fun title(kurmanji: Boolean) = if (kurmanji) this.kurmanji else title
    }
    @Serializable private class Exported(val groups: List<Group>, val otherWays: List<CommandSpec>, val useful: List<String>)

    private val exported by lazy {
        val text = checkNotNull(CommandCatalog::class.java.getResourceAsStream("/voice-commands.json")) { "voice-commands.json is missing" }
            .bufferedReader().use { it.readText() }
        Json.decodeFromString(Exported.serializer(), text)
    }
    /** What "What can I say?" shows, in this order: every command once. */
    val groups get() = exported.groups
    /** The first things to try. */
    val useful: List<CommandSpec> by lazy { groups.flatMap { it.specs }.let { all -> exported.useful.map { title -> all.first { it.title == title } } } }
    /** For the matcher: also a second word order or verb for some commands. */
    val all: List<CommandSpec> by lazy { groups.flatMap { it.specs } + exported.otherWays }
}
