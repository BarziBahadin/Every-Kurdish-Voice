import Foundation

/// The fixed spoken commands (spec: .scratch/voice-commands/spec.md). Numbers follow the spec's list.
/// The words are in VoiceCommandCatalog, the matching in CommandMatcher, the effects in VoiceCommands.
enum VoiceCommandID: String, CaseIterable {
    // 1–5 asked for by the owner
    case openWhatsApp, openCamera, goHome, setTimer, sendFine
    // 6–13 family and messages
    case sendCallMe, sendOnMyWay, sendWhereAreYou, sendNeedYou, sendLocation, callAgain, videoCall, familyPhotos
    // 14–19 medicine and alarms
    case tookMedicine, didTakeMedicine, wakeMe, stopTimer, timeLeft, today
    // 20–26 prayer and dates
    case nextPrayer, untilPrayer, qibla, tomorrow, untilNewroz, ramadan, eid
    // 27–32 notes and shopping
    case writeNote, showNotes, deleteNote, addToList, showList, clearList
    // 33–38 places
    case nearPharmacy, nearHospital, nearMosque, nearShop, nearPetrol, whereAmI
    // 39–44 other apps
    case openYouTube, openFacebook, openMessenger, openViber, openInstagram, openTikTok
    // 45–55 the phone and this app
    case selfie, isCharging, isOnline, freeSpace, biggerText, smallerText, darkScreen, lightScreen, copyText, shareText, showHistory
    // 56–65 more messages
    case sendGoodMorning, sendGoodNight, sendThanks, sendArrived, sendLate, sendDinner, sendBread, sendBringMedicine, sendAtDoctor, sendUnwell
    // 66–72 health notes
    case writePressure, showPressure, writeSugar, showSugar, drankWater, waterToday, doctorVisit
    // 73–81 more time
    case yesterday, month, season, sunrise, sunset, timeAbroad, age, untilFriday, stopwatch
    // 82–87 more places
    case nearBakery, nearBank, nearDoctor, nearRestaurant, nearPark, goTo
    // 88–91 more apps
    case openTelegram, openSnapchat, searchGoogle, searchYouTube
    // 92–100 more help with the phone
    case magnify, findPhone, dialPad, emergencyNumbers, listenAgain, changeDialect, dollars, showCommands, undo
}

/// One thing a person can ask for and the ways of saying it.
struct CommandSpec {
    /// nil for a request the app already had (time, torch, "call my son"): `canonical` is then the exact
    /// sentence the older code understands, so a misheard request still reaches it.
    let id: VoiceCommandID?
    /// Sorani words for the button when the app isn't sure.
    let title: String
    /// Every slot must be heard, in any order. A slot is a list of words or short phrases that all count:
    /// other dialects, synonyms and scripts. [["واتساپ", "whatsapp"], ["بکەرەوە", "veke"]]
    let slots: [[String]]
    /// The command takes free words, such as the text of a note or a place name.
    var takesRest = false
    /// Contacts someone, deletes something or logs a dose: it needs a closer match. VoiceCommands decides which ask «بەڵێ».
    var careful = false
    var canonical: String? = nil
}

struct CommandMatch {
    let spec: CommandSpec
    /// The words that belong to no slot, in order, as the person said them.
    let rest: String
    /// 0…1
    let score: Double
}

enum CommandResult {
    /// Clearly this one.
    case run(CommandMatch)
    /// Not sure: the closest, best first, at most three.
    case choose([CommandMatch])
    /// Ordinary speech.
    case none
}
