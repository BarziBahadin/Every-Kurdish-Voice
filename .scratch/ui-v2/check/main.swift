// Checks for Design A's logic. Run from the repo root:
// swiftc ios/EveryKurdishVoice/DesignA.swift ios/EveryKurdishVoice/Theme.swift .scratch/ui-v2/check/main.swift -o /tmp/ui-v2-check && /tmp/ui-v2-check
import Foundation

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

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
