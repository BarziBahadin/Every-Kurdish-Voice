// Checks for the main screen's logic and colours. Run from the repo root:
// swiftc ios/EveryKurdishVoice/DesignA.swift ios/EveryKurdishVoice/Theme.swift .scratch/ui-v2/check/main.swift -o /tmp/ui-v2-check && /tmp/ui-v2-check
import Foundation
import SwiftUI

var failures = 0
func check(_ name: String, _ ok: Bool) { if !ok { failures += 1 }; print(ok ? "ok   \(name)" : "FAIL \(name)") }

// Kurdish in Arabic script needs room for ە ێ ۆ above and below the line; Latin Kurmanji needs less.
let size: CGFloat = 28
check("Sorani gets at least 30% line spacing", KurdishType.lineSpacing("پەیوەندی بە دایکم بکە", size: size) >= size * 0.3)
check("Kurmanji Latin gets less", KurdishType.lineSpacing("Telefonî dayika min bike", size: size) < KurdishType.lineSpacing("دایکم", size: size))
check("mixed text counts as Arabic script", KurdishType.lineSpacing("iPhone ئایفۆن", size: size) >= size * 0.3)
check("spacing grows with the text size", KurdishType.lineSpacing("دایکم", size: 40) > KurdishType.lineSpacing("دایکم", size: 20))

// The main screen: one thing at a time.
typealias S = MainScreen.State
func shows(_ name: String, _ s: S, _ want: MainScreen) { let got = MainScreen.pick(s); check("\(name): \(want)\(got == want ? "" : ", got \(got)")", got == want) }
shows("nothing said", S(), .home)
shows("listening hides every reply", S(recording: true, callMessage: "x", callConfirming: true), .listening)
shows("a call question", S(callMessage: "x", callConfirming: true), .question)
shows("a call question wins over a reminder", S(callMessage: "x", callConfirming: true, reminderMessage: "y"), .question)
shows("the question stays while the spoken answer is written down", S(busy: true, callMessage: "x", callConfirming: true), .question)
shows("which person?", S(callMessage: "x", callChoosing: true), .choice)
shows("a refused call", S(callMessage: "x"), .message)
shows("a reminder question", S(reminderMessage: "x", reminderConfirming: true, reminderWaiting: true), .question)
shows("morning or evening?", S(reminderMessage: "x", reminderWaiting: true), .choice)
shows("a saved reminder", S(reminderMessage: "x", reminderDone: true), .done)
shows("writing it down", S(busy: true, answer: "old"), .working)
shows("a command question", S(answer: "x", answerConfirming: true, answerChoosing: true), .question)
shows("three closest commands", S(answer: "x", answerChoosing: true), .choice)
shows("an answer wins over the text and an old error", S(hasText: true, answer: "x", error: "y"), .message)
shows("not understood", S(hasText: true, answer: "x", hinting: true), .notUnderstood)
shows("an error", S(error: "x"), .error)
shows("plain dictation", S(hasText: true), .text)
shows("the text behind a reply", S(hasText: true, showsText: true, answer: "x"), .text)
shows("the text never hides a question", S(hasText: true, showsText: true, callMessage: "x", callConfirming: true), .question)
shows("the text never hides a choice", S(hasText: true, showsText: true, answer: "x", answerChoosing: true), .choice)
shows("no text to show", S(showsText: true, answer: "x"), .message)

// A tapped reminder waits for an open question or recording, and then nothing older covers it.
shows("a tapped reminder", S(tapped: true), .reminder)
shows("over an old call message", S(tapped: true, callMessage: "x"), .reminder)
shows("over an answer, an error and the text", S(tapped: true, hasText: true, showsText: true, answer: "x", error: "y"), .reminder)
shows("not over a recording", S(recording: true, tapped: true), .listening)
shows("not while words are written down", S(busy: true, tapped: true), .working)
shows("not over a call question", S(tapped: true, callMessage: "x", callConfirming: true), .question)
shows("not over «which person?»", S(tapped: true, callMessage: "x", callChoosing: true), .choice)
shows("not over a reminder question", S(tapped: true, reminderMessage: "x", reminderConfirming: true, reminderWaiting: true), .question)
shows("not over a command question", S(tapped: true, answer: "x", answerConfirming: true, answerChoosing: true), .question)

// Speak starts recording when its sound has ended. Help, Home or an answer tapped meanwhile wins.
MainActor.assumeIsolated {
    var ended: [@Sendable () -> Void] = [], started = 0
    Chime.play = { ended.append($0) }
    func end() { ended.removeFirst()(); RunLoop.main.run(until: .now + 0.05) }
    Chime.start { started += 1 }; Chime.start { started += 1 }
    check("a double tap on Speak starts once", ended.count == 1); end()
    check("Speak starts after its sound", started == 1)
    Chime.start { started += 1 }; Chime.cancel(); end()
    check("Help during the sound: no recording", started == 1)
    Chime.start { started += 1 }; Chime.cancel(); Chime.start { started += 1 }; end()
    check("the cancelled sound doesn't start the next one early", started == 1); end()
    check("the next Speak works", started == 2)
}

// Button size in Settings: six steps, saved as -2...3 (0 is the size of the design), as Android does.
check("six button sizes", ButtonSize.steps.map(ButtonSize.scale) == [0.7, 0.85, 1, 1.15, 1.3, 1.5])
check("each has a name", ButtonSize.steps.map(ButtonSize.name).count == 6 && ButtonSize.name(0) == "Normal")
check("the default is 1", ButtonSize.scale(0) == 1)
check("a damaged button size falls back to 1", [-3, 4, 99, .min, .max].allSatisfy { ButtonSize.scale($0) == 1 && ButtonSize.valid($0) == 0 })
MainActor.assumeIsolated {
    let store = UserDefaults(suiteName: "ekv-button-size-check")!
    store.set("big", forKey: ButtonSize.key)
    check("so does one that is no number", ButtonSize.scale(AppStorage(wrappedValue: 0, ButtonSize.key, store: store).wrappedValue) == 1)
    store.removePersistentDomain(forName: "ekv-button-size-check")
}
check("no button height below 48, and 60 from the normal size on", ButtonSize.steps.allSatisfy { ButtonSize.height(40, ButtonSize.scale($0)) == ($0 < 0 ? 48 : 60) })
check("heights grow in proportion", ButtonSize.height(64, 1.5) == 96)

// Text size in Settings: the same saved steps as the voice commands, from -2 to 6 around the phone's own size.
check("text size keeps its key", TextSizeStep.key == "textSizeStep")
check("text steps on a normal phone", TextSize.steps(phone: .large) == -2...6)
let phones = DynamicTypeSize.allCases
check("every step looks different, on every phone", phones.allSatisfy { phone in
    let sizes = TextSize.steps(phone: phone).map { "\(TextSize.size(phone: phone, step: $0)) \(TextSize.scale($0))" }
    return Set(sizes).count == sizes.count
})
check("no dead steps at the largest", TextSize.steps(phone: .accessibility5) == -2...0 && TextSize.steps(phone: .accessibility3) == -2...2)
check("two smaller steps on every phone", phones.allSatisfy { TextSize.steps(phone: $0).lowerBound == -2 })
check("0 is the phone's own size", phones.allSatisfy { TextSize.size(phone: $0, step: 0) == $0 })
check("a step by voice beyond the slider still counts", TextSize.size(phone: .large, step: 8) == .accessibility5 && TextSize.size(phone: .large, step: -3) == .xSmall)
check("the slider shows it at its end", TextSize.position(8, phone: .large) == 6 && TextSize.position(-4, phone: .large) == -2 && TextSize.position(3, phone: .large) == 3)
check("and keeps it until it is moved", TextSize.moved(8, to: 6, phone: .large) == 8 && TextSize.moved(8, to: 5, phone: .large) == 5)
check("damaged values don't crash", TextSize.size(phone: .large, step: .max) == .accessibility5 && TextSize.size(phone: .large, step: .min) == .xSmall)

// The app's own button views, measured at each size.
MainActor.assumeIsolated {
    func height(_ scale: CGFloat, _ view: some View) -> CGFloat {
        NSHostingController(rootView: view.environment(\.buttonScale, scale)).sizeThatFits(in: CGSize(width: 335, height: 5000)).height
    }
    let buttons: [(String, (CGFloat) -> CGFloat)] = [
        ("Speak", { height($0, MainButton(kind: .speak, title: "Speak")) }),
        ("Speak on a sheet", { height($0, MainButton(kind: .add, title: "New reminder").environment(\.mainHeight, 84)) }),
        ("busy", { height($0, MainButton(kind: .busy, title: "Writing it down…")) }),
        ("the second button", { height($0, SecondButton(title: Text("Speak again"), icon: "mic.fill") {}) }),
        ("the line in its place", { height($0, SecondHint(title: "Say your reply")) }),
        ("a quiet button", { height($0, QuietButton(title: "History", icon: "clock") {}) }),
        ("yes and no", { height($0, YesNoButtons(answers: ["بەڵێ", "نەخێر"], calls: true) { _ in }) }),
        ("an option", { height($0, OptionRow(icon: "phone.fill", title: Text("Call").big(27)) {}) }),
        ("an option on a small phone", { height($0, OptionRow(icon: "phone.fill", title: Text("Call").big(27)) {}.environment(\.mainHeight, 108)) }),
        ("the bin", { height($0, TrashButton {}) }),
        ("read aloud", { height($0, EarButton {}) }),
        ("what was heard", { height($0, SaidCard(text: "سەعات چەندە؟") {}) }),
        ("the next reminder", { height($0, NextReminder(title: "دەرمان", when: "سەعات ٥")) }),
    ]
    for (name, measure) in buttons {
        let heights = ButtonSize.steps.map { measure(ButtonSize.scale($0)) }
        check("\(name): at least 48 pt, 60 from normal on, and larger with each step \(heights.map { Int($0) })",
              heights[0] >= 48 && heights[2] >= 60 && zip(heights, heights.dropFirst()).allSatisfy { $0 < $1 })
    }
    // Beside Home on the smallest phone (335 pt), «یارمەتی» must keep its own width.
    let beside = ButtonSize.steps.map { step in
        NSHostingController(rootView: HelpButton(roomy: false) {}.fixedSize().environment(\.buttonScale, ButtonSize.scale(step))
            .environment(\.locale, Locale(identifier: "ckb"))).view.fittingSize.width
    }
    check("Help leaves room for Home \(beside.map { Int($0) })", beside.allSatisfy { $0 <= 192 })
    let help = ButtonSize.steps.map { height(ButtonSize.scale($0), HelpButton(roomy: true) {}) }
    check("Help is never smaller than it was \(help.map { Int($0) })", help[0] == help[2] && help[1] == help[2] && help[2] >= 64 && help[5] > help[2])
    let tile = ButtonSize.steps.map { height(ButtonSize.scale($0), FaceTile(face: FamilyFace(id: "1", name: "دایکم", photo: nil), warm: false) {}) }
    check("nor is a family tile \(tile.map { Int($0) })", tile[0] == tile[2] && tile[1] == tile[2] && tile[5] > tile[2])
    // iOS's own sizes below normal differ by only 3 %, so the app makes those steps clear itself.
    let words = [-2, -1, 0, 1].map { step in
        NSHostingController(rootView: Text(verbatim: "دەست لە دوگمەکە بدە").big(36).fixedSize().environment(\.textScale, TextSize.scale(step))).view.fittingSize.width
    }
    check("both smaller text steps are clearly smaller \(words.map { Int($0) })", words[0] < words[1] * 0.93 && words[1] < words[2] * 0.93 && words[2] == words[3])
}

// A tap meant for Stop must not press Yes, which appears in its place.
let start = ContinuousClock.now
var gate = TapGate()
check("taps work before anything changed", gate.allows(at: start))
gate.screenChanged(at: start)
check("a tap 0.3 s after a change is ignored", !gate.allows(at: start + .milliseconds(300)))
check("a tap 0.6 s after a change counts", gate.allows(at: start + .milliseconds(600)))
gate.screenChanged(at: start + .milliseconds(550))
check("a second change starts the wait again", !gate.allows(at: start + .milliseconds(600)))

// The saved reminder in its parts, as `Phrase.scheduled` and `Reminder.summary` write them.
let one = DoneText("باشە، لە بیرم دەبێت. «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ٥ی ئێوارە", headings: ["باشە، لە بیرم دەبێت."])
check("done: heading, what, when", one?.heading == "باشە، لە بیرم دەبێت." && one?.title == "دەرمانەکەم بخۆم" && one?.detail == "ئەمڕۆ سەعات ٥ی ئێوارە")
let latin = DoneText("Baş e, ez ê ji bîr nekim. «derman», sibê saet 9 sibehê", headings: ["Baş e, ez ê ji bîr nekim."])
check("done: Kurmanji too", latin?.title == "derman" && latin?.detail == "sibê saet 9 sibehê")
let two = DoneText("OK. «a»، ٨ و «a»، ٩", headings: ["OK."])
check("done: several reminders stay whole", two?.title == "«a»، ٨ و «a»، ٩" && two?.detail == "")
check("done: a deletion has only a heading", DoneText("سڕایەوە.", headings: ["سڕایەوە."])?.title == "")
let warned = DoneText("باشە. «دەرمان»، ٥ی ئێوارە ئاگاداربە: بێدەنگە.", headings: ["باشە."], notes: ["ئاگاداربە: بێدەنگە."])
check("done: a warning is kept apart from the time", warned?.detail == "٥ی ئێوارە" && warned?.note == "ئاگاداربە: بێدەنگە.")
check("other replies aren't done", DoneText("کاتەکەی بەسەرچوو", headings: ["سڕایەوە."]) == nil)

// Live text: the newest word is still forming (drawn in grey); the words before it are settled.
check("live text: last word is forming", LiveWords.split("سبەی بیرم بخەرەوە") == ("سبەی بیرم ", "بخەرەوە"))
check("live text: one word is all forming", LiveWords.split("سبەی") == ("", "سبەی"))
check("live text: a trailing space settles the word", LiveWords.split("سبەی بیرم ") == ("سبەی بیرم ", ""))
check("live text: empty", LiveWords.split("") == ("", ""))
check("live text: Kurmanji too", LiveWords.split("Sibê saet deh") == ("Sibê saet ", "deh"))

// De-AI pass (2026-12-14): flat cards, natural alignment.
// These read the app's own source files (run from the repo root).
func source(_ name: String) -> String { (try? String(contentsOfFile: "ios/EveryKurdishVoice/\(name)", encoding: .utf8)) ?? "" }
let views = ["DesignA.swift", "EveryKurdishVoiceApp.swift", "Reminders.swift"].map(source)
func uses(_ pattern: String, in text: String) -> Int { text.components(separatedBy: pattern).count - 1 }
check("source files found", views.allSatisfy { !$0.isEmpty })
// Help is in the frame around every screen, and nothing delays or disables it.
let app = source("EveryKurdishVoiceApp.swift")
check("Help is in the frame", uses("HelpButton(roomy: isHome, action: help)", in: source("DesignA.swift")) == 1)
// The new setting reaches every screen, and only the shared views use it.
check("the button size is set around the whole app", uses(".modifier(ButtonSizeStep())", in: source("EveryKurdishVoiceApp.swift")) == 1)
check("Settings has the text size, then the button size", app.contains("TextSizeSetting()\n                        ButtonSizeSetting()"))
check("the voice commands and the slider share one value", uses("@AppStorage(TextSizeStep.key)", in: app) == 1 && uses("@AppStorage(TextSizeStep.key)", in: source("DesignA.swift")) == 1)
check("Settings has the button size", uses("ButtonSizeSetting()", in: source("EveryKurdishVoiceApp.swift")) == 1)
check("Help isn't gated", app.contains("help: askForHelp,") && !app.contains("gated(askForHelp)"))
check("the frame isn't disabled", !app.contains(".disabled(dictation.isBusy)\n"))
check("no drop shadows in views", views.allSatisfy { uses(".shadow(", in: $0) == 0 })
check("no gradients in views", views.allSatisfy { uses("Gradient(", in: $0) + uses(".gradient", in: $0) == 0 })
check("the shared views don't centre text", uses(".multilineTextAlignment(.center)", in: source("DesignA.swift")) == 0)

// WCAG contrast, measured. Known values from the WCAG formula: white on black 21:1, #767676 on white 4.54:1.
check("contrast of white on black is 21", abs(Palette.contrast(0xFFFFFF, 0x000000) - 21) < 0.01)
check("contrast of #767676 on white is 4.54", abs(Palette.contrast(0x767676, 0xFFFFFF) - 4.54) < 0.01)
check("contrast is the same both ways", Palette.contrast(0x2E2A85, 0xFFFFFF) == Palette.contrast(0xFFFFFF, 0x2E2A85))
check("every colour pair is listed", Palette.pairs.count >= 28)
for pair in Palette.pairs {
    let ratio = Palette.contrast(pair.fg, pair.bg)
    check(String(format: "AA %@: %.2f ≥ %.1f", pair.name, ratio, pair.min), ratio >= pair.min)
}

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
