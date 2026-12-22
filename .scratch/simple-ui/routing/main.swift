// Self-check for Routing and the speak-then-dial order. Run from the repo root:
// swiftc ios/EveryKurdishVoice/{Routing,Calling,Reminders,Assistant,KurdishText,LanguageSettings,Theme,DesignA,VoiceCommand,VoiceCommands,SpokenTime,WakeWord,CommandMatcher}.swift .scratch/reminders/MacTheme.swift .scratch/simple-ui/routing/main.swift -o /tmp/routing-check && /tmp/routing-check
import Foundation
/// Never the real family file.
let noBook = FileManager.default.temporaryDirectory.appendingPathComponent("ekv-routing-\(UUID())/family.json")
/// No test may reach the Mac's own Contacts: on a fresh Mac, such as GitHub's, macOS would ask for permission and wait for ever.
@MainActor func testCalling(file: URL) -> Calling {
    let calling = Calling(file: file)
    calling.loadContacts = { contactsReached += 1; return nil }; calling.contactsNeverAsked = { false }
    return calling
}
nonisolated(unsafe) var contactsReached = 0
var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }

// (sentence, a call is waiting for «بەڵێ», calling is asked first)
let cases: [(String, Bool, Bool)] = [
    ("پەیوەندی بە دایکم بکە", false, true),
    ("بانگی دایکم بکە", false, true),
    ("یارمەتی", false, true),
    ("پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە", false, true),
    ("بەڵێ", true, true),
    ("بانگی ئێوارە کەیە؟", false, false),                         // prayer time, not a call
    ("بانگی بەیانی", false, false),
    ("بیرم بخەرەوە یارمەتی دایکم بدەم", false, false),            // reminder, not an emergency
    ("بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم", false, false),    // reminder, not a call now
    ("بیرم بخەرەوە دوای یەک خولەک پەیوەندی بە باوکم بکەم", false, false),
    ("بیرخستنەوەی پەیوەندی بە دایکم بسڕەوە", false, false),      // cancel a reminder, not a call
]
for (text, waiting, want) in cases {
    check(Routing.callingFirst(text, callWaiting: waiting) == want, "callingFirst \(text) waiting=\(waiting) want \(want)")
}

// A confirmed call is not placed until the reply has been spoken.
await MainActor.run {}
let calling = await MainActor.run { () -> Calling in
    let c = testCalling(file: noBook); c.book.roles[.mother] = [Person(name: "دایکم", phone: "0750111")]; return c
}
_ = await calling.receive("پەیوەندی بە دایکم بکە")
_ = await calling.receive("بەڵێ")
await MainActor.run {
    check(calling.outgoing?.phone == "0750111", "call waits after «بەڵێ»")
    calling.placeCall()
    check(calling.outgoing == nil && calling.lastDialled == "0750111", "placeCall dials")
}
// Cancel, Stop or a newer request drops a confirmed call that wasn't dialled yet.
_ = await calling.receive("پەیوەندی بە دایکم بکە")
_ = await calling.receive("بەڵێ")
await MainActor.run {
    calling.clear()
    check(calling.outgoing == nil, "clear() drops the confirmed call")
}

// A WhatsApp chat that won't open is reported, so the app can say it aloud.
await MainActor.run { calling.opener = { _, done in done(false) } }
UserDefaults.standard.set(true, forKey: Calling.whatsAppKey)
_ = await calling.receive("پەیوەندی بە دایکم بکە لە واتساپ")
_ = await calling.receive("بەڵێ")
let failure: String? = await withCheckedContinuation { result in
    Task { @MainActor in
        var reported: String?
        calling.placeCall { reported = $0 }
        try? await Task.sleep(for: .milliseconds(50))
        result.resume(returning: reported)
    }
}
check(failure?.contains("واتساپ") == true, "WhatsApp failure is reported: \(failure ?? "nil")")
UserDefaults.standard.removeObject(forKey: Calling.whatsAppKey)

// WhatsApp is off until the owner turns it on in Settings: the same words offer a phone call.
UserDefaults.standard.removeObject(forKey: Calling.whatsAppKey)
let phoneOnly = await MainActor.run { () -> Calling in
    let c = testCalling(file: noBook); c.book.roles[.mother] = [Person(name: "دایکم", phone: "0750111")]; return c
}
_ = await phoneOnly.receive("لە واتساپ پەیوەندی بە دایکم بکە")
await MainActor.run { check(!phoneOnly.message.contains("واتساپ"), "WhatsApp off: \(phoneOnly.message)") }
UserDefaults.standard.set(true, forKey: Calling.whatsAppKey)
await MainActor.run { phoneOnly.clear() }
_ = await phoneOnly.receive("لە واتساپ پەیوەندی بە دایکم بکە")
await MainActor.run { check(phoneOnly.message.contains("واتساپ"), "WhatsApp on: \(phoneOnly.message)") }
UserDefaults.standard.removeObject(forKey: Calling.whatsAppKey)

// Item 15: a sentence that isn't yes or no drops the question and is routed as a new request.
let asked = await MainActor.run { () -> Calling in
    let c = testCalling(file: noBook); c.book.roles[.mother] = [Person(name: "دایکم", phone: "0750111")]; return c
}
_ = await asked.receive("پەیوەندی بە دایکم بکە")
let passedOn = await asked.receive("سەعات چەندە؟")
await MainActor.run {
    check(!passedOn && !asked.waiting && asked.lastDialled == nil, "unclear answer is passed on, nothing dialled")
}
_ = await asked.receive("پەیوەندی بە دایکم بکە")
let newCall = await asked.receive("پەیوەندی بە ٠٧٥٠ ٢٢٢ ٣٣ ٤٤ بکە")
await MainActor.run { check(newCall && asked.confirming && asked.message.contains("07502223344"), "a new call replaces the old question") }

// The red Help tile asks before calling the emergency contact (or 112 when there is none).
let helper = await MainActor.run { () -> Calling in
    let c = testCalling(file: noBook); c.book.emergency = Person(name: "ئارام", phone: "0750999"); c.askForHelp(); return c
}
await MainActor.run { check(helper.confirming && helper.message.contains("ئارام"), "Help tile asks first") }
_ = await helper.receive("بەڵێ")
await MainActor.run { check(helper.outgoing?.phone == "0750999", "Help tile calls the emergency contact after «بەڵێ»") }

// One letter normaliser for every matcher; ه plus a zero-width non-joiner is ە.
check(KurdishText.letters("دايكه\u{200C}م كوردي") == "دایکەم کوردی", "letters: \(KurdishText.letters("دايكه\u{200C}م كوردي"))")

check(KurdishText.letters("ھەولێر") == "هەولێر", "ھ is h")
// A wake command heard while busy waits, then runs; an old one is dropped.
var queue = PendingWake()
queue.hold("پەیوەندی بە دایکم بکە"); queue.drop()
check(queue.take() == nil, "Help and Home drop a held command")
// An unanswered call question makes room for a tapped reminder only once its 60 s are over.
await Task { @MainActor in
    var now = ContinuousClock.now
    let calling = testCalling(file: noBook); calling.now = { now }; calling.unlocked = { true }
    calling.confirm(Person(name: "دایکم", phone: "0750777"))
    calling.dropExpired(); check(calling.confirming, "a live question stays")
    now += .seconds(61)
    calling.dropExpired(); check(!calling.waiting && calling.message.isEmpty, "an expired one goes")
}.value
// Two loads of the family at once: the older one, however slow, never overwrites the newer.
await Task { @MainActor in
    let newest = Newest()
    async let old = newest.run { try? await Task.sleep(for: .milliseconds(80)); return "0750 old" }
    try? await Task.sleep(for: .milliseconds(10))
    let new = await newest.run { "0750 new" }
    let late = await old
    check(new == "0750 new" && late == nil, "the slow old load is dropped: \(late ?? "-")")
}.value
let t0 = Date(timeIntervalSince1970: 0)
queue.hold("سەعات چەندە", at: t0)
check(queue.take(at: t0.addingTimeInterval(5))?.command == "سەعات چەندە", "queued wake runs")
check(queue.take(at: t0.addingTimeInterval(6)) == nil, "queued wake runs once")
queue.hold("پەیوەندی بە دایکم بکە", at: t0)
check(queue.take(at: t0.addingTimeInterval(31)) == nil, "stale wake dropped")
// Held again while still busy: keeps the time it was first heard, so 30 s is a real limit.
queue.hold("پەیوەندی بە دایکم بکە", at: t0)
if let held = queue.take(at: t0.addingTimeInterval(20)) { queue.hold(held.command, at: held.heard) }
check(queue.take(at: t0.addingTimeInterval(31)) == nil, "re-held wake keeps its first time")

// Asked about Mum, the user names someone else: a new request, never a yes to Mum.
let other = await MainActor.run { () -> Calling in
    let c = testCalling(file: noBook); c.book.roles[.mother] = [Person(name: "دایکم", phone: "0750111")]; return c
}
_ = await other.receive("پەیوەندی بە دایکم بکە")
_ = await other.receive("پەیوەندی بە ئەحمەد بکە")
await MainActor.run { check(other.outgoing == nil && other.lastDialled == nil, "another name is not a yes to Mum") }
_ = await other.receive("پەیوەندی بە دایکم بکە")
_ = await other.receive("بەڵێ پەیوەندی بکە")
await MainActor.run { check(other.outgoing?.phone == "0750111", "«بەڵێ پەیوەندی بکە» is still a yes") }

// The switch question: an answer that isn't yes or no drops it without remembering a "no".
let languageStore = UserDefaults(suiteName: "routing-check-language")!
languageStore.removePersistentDomain(forName: "routing-check-language")
var language = LanguageSettings(store: languageStore)
_ = language.heard(.hawrami)
check(language.heard(.hawrami) == .ask(.hawrami), "asks after two Hawrami sentences")
check(CallMatcher.answer("سەعات چەندە؟") == nil && CallMatcher.answer("بەڵێ") == true && CallMatcher.answer("na") == false, "switch answers")
language.dropSwitch()
check(language.pendingSwitch == nil, "dropped")
_ = language.heard(.hawrami)
check(language.heard(.hawrami) == .ask(.hawrami), "a dropped question can come back; only «نەخێر» is remembered")
// The status shown in Settings and on first launch, for each choice.
check(KurdishVariety.allCases.map(\.code) == ["ckb", "kmr", "kmr", "sdh", "hac"], "interface codes")

print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
