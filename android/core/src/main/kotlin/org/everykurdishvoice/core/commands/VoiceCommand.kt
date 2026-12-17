package org.everykurdishvoice.core.commands

import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json

/**
 * The fixed spoken commands (spec: .scratch/voice-commands/spec.md), in the spec's order. Port of iOS `VoiceCommandID`.
 * The words are in `commands.json`, the matching in [CommandMatcher], the effects in [VoiceCommands].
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
    Magnify, FindPhone, DialPad, EmergencyNumbers, ListenAgain, ChangeDialect, Dollars, ShowCommands, Undo,    ;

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
    val canonical: String? = null,
)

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
 * The words for every command, copied from iOS `VoiceCommandCatalog.swift` by tools/ios-export/export.sh.
 * Never edit `commands.json` by hand: change the Swift file and export again.
 */
object CommandCatalog {
    val all: List<CommandSpec> by lazy {
        val text = checkNotNull(CommandCatalog::class.java.getResourceAsStream("/commands.json")) { "commands.json is missing" }
            .bufferedReader().use { it.readText() }
        Json.decodeFromString(ListSerializer(CommandSpec.serializer()), text)
    }
}
