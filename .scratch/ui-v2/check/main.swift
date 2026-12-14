// Checks for Design A's logic. Run from the repo root:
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

// The main screen shows one card at a time, in the order the app worked before Design A.
var s = HomeCard.State()
check("idle shows the start hint", HomeCard.pick(s) == .idle)
s.callMessage = "پەیوەندی بە دایکم بکەم؟"; s.callConfirming = true
check("a call question wins over idle", HomeCard.pick(s) == .call)
s.reminderMessage = "بیرخەرەوە دانرا"
check("call before reminder", HomeCard.pick(s) == .call)
s.recording = true
check("listening hides the replies", HomeCard.pick(s) == .listening)
s.recording = false; s.busy = true
check("the question stays while the spoken answer is written down", HomeCard.pick(s) == .call)
s = HomeCard.State(); s.busy = true
check("working while writing it down", HomeCard.pick(s) == .working)
s.reminderMessage = "x"
check("a reminder reply stays while busy", HomeCard.pick(s) == .reminder)
// History and Reminders stay one tap away: in the rows, or in the toolbar when the rows are hidden.
s = HomeCard.State()
check("rows on the idle screen", HomeCard.showsRows(s))
s.callConfirming = true
check("no rows during a question, so the toolbar has them", !HomeCard.showsRows(s))
s = HomeCard.State(); s.reminderMessage = "x"; s.answer = "y"
check("reminder before answer", HomeCard.pick(s) == .reminder)
s = HomeCard.State(); s.answer = "y"
check("answer", HomeCard.pick(s) == .answer)
s = HomeCard.State(); s.error = "Allow microphone access"
check("error when nothing else", HomeCard.pick(s) == .error)
s.answer = "y"
check("a reply wins over an old error", HomeCard.pick(s) == .answer)
// Family photos only when the person can act on them (not mid-question or while listening).
s = HomeCard.State()
check("family shown when idle", HomeCard.showsFamily(s))
s.callConfirming = true
check("family hidden during a question", !HomeCard.showsFamily(s))
s = HomeCard.State(); s.recording = true
check("family hidden while listening", !HomeCard.showsFamily(s))

// Live text: the newest word is still forming (drawn in gold); the words before it are settled.
check("live text: last word is forming", LiveWords.split("سبەی بیرم بخەرەوە") == ("سبەی بیرم ", "بخەرەوە"))
check("live text: one word is all forming", LiveWords.split("سبەی") == ("", "سبەی"))
check("live text: a trailing space settles the word", LiveWords.split("سبەی بیرم ") == ("سبەی بیرم ", ""))
check("live text: empty", LiveWords.split("") == ("", ""))
check("live text: Kurmanji too", LiveWords.split("Sibê saet deh") == ("Sibê saet ", "deh"))

// Family photos: no tile alone on a row, and photos never wider than their column.
check("family: Help and four family fit one row at default text", HomeContent<EmptyView>.columns(5, size: .large) == 5)
check("family: four to a row otherwise", HomeContent<EmptyView>.columns(3, size: .large) == 4 && HomeContent<EmptyView>.columns(8, size: .large) == 4)
check("family: five drops to four from xLarge", HomeContent<EmptyView>.columns(5, size: .xLarge) == 4)
check("family: three to a row at xxLarge and xxxLarge", HomeContent<EmptyView>.columns(5, size: .xxLarge) == 3 && HomeContent<EmptyView>.columns(4, size: .xxxLarge) == 3)
check("family: two to a row at the accessibility sizes", HomeContent<EmptyView>.columns(5, size: .accessibility1) == 2)

// De-AI pass (owner, 2026-12-14: "looks heavily AI-generated"): flat cards, natural alignment. (Gold outside the orb
// can't compile: there is no Color.gold any more, only Color.orbGold.)
// These read the app's own source files (run from the repo root).
func source(_ name: String) -> String { (try? String(contentsOfFile: "ios/EveryKurdishVoice/\(name)", encoding: .utf8)) ?? "" }
let views = ["DesignA.swift", "EveryKurdishVoiceApp.swift", "Reminders.swift"].map(source)
func uses(_ pattern: String, in text: String) -> Int { text.components(separatedBy: pattern).count - 1 }
check("source files found", views.allSatisfy { !$0.isEmpty })
check("no drop shadows in views", views.allSatisfy { uses(".shadow(", in: $0) == 0 })
check("no gradients in views", views.allSatisfy { uses("Gradient(", in: $0) + uses(".gradient", in: $0) == 0 })
check("the shared views don't centre text", uses(".multilineTextAlignment(.center)", in: source("DesignA.swift")) == 0)

// v5 teal: WCAG contrast, measured. Known values from the WCAG formula: white on black 21:1, #767676 on white 4.54:1.
check("contrast of white on black is 21", abs(Palette.contrast(0xFFFFFF, 0x000000) - 21) < 0.01)
check("contrast of #767676 on white is 4.54", abs(Palette.contrast(0x767676, 0xFFFFFF) - 4.54) < 0.01)
check("contrast is the same both ways", Palette.contrast(0x2E2A85, 0xFFFFFF) == Palette.contrast(0xFFFFFF, 0x2E2A85))
check("every colour pair is listed", Palette.pairs.count >= 28)  // 28 since the de-AI pass
for pair in Palette.pairs {
    let ratio = Palette.contrast(pair.fg, pair.bg)
    check(String(format: "AA %@: %.2f ≥ %.1f", pair.name, ratio, pair.min), ratio >= pair.min)
}

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
