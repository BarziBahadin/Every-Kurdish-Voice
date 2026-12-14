// Self-check for Routing and the speak-then-dial order. Run from the repo root:
// swiftc EveryKurdishVoice/{Routing,Calling,Reminders,Assistant}.swift .scratch/reminders/MacTheme.swift .scratch/simple-ui/routing/main.swift -o /tmp/routing-check && /tmp/routing-check
import Foundation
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
    let c = Calling(); c.book.roles[.mother] = [Person(name: "دایکم", phone: "0750111")]; return c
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
print(failed == 0 ? "ALL \(cases.count + 4) PASS" : "\(failed) FAILED")
