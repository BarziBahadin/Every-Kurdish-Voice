import Foundation
// Prints every Sorani reply phrase as JSON lines: the words a listener should hear ("heard"),
// and the exact text the voice gets ("voice"). Used by .scratch/tts/phrase_check.py.
let sorani = VoiceVariety.sorani
// Key words must be heard: the hour of a reminder, every digit of a phone number, the day and month.
var keys: [String: [String]] = [:]
var phrases: [(String, String)] = [
    ("listening", Reply.listening.text(sorani)), ("wait", Reply.wait.text(sorani)), ("done", Reply.done.text(sorani)),
    ("cancelled", Reply.cancelled.text(sorani)), ("notUnderstood", Reply.notUnderstood.text(sorani)),
    ("notFound", Reply.notFound.text(sorani)),
    ("confirm", Reply.confirm("بیرم بخەرەوە دەرمانەکەم بخۆم").text(sorani)),
    ("calling", Reply.calling("کوڕەکەت").text(sorani)),
    ("reminderDue", Reply.reminderDue("دەرمانەکەت").text(sorani)),
]
for (h, m) in [(9, 30), (17, 45), (13, 0), (7, 15), (22, 0), (6, 10)] {
    phrases.append(("reminderSet \(h):\(m)", Reply.reminderSet(hour: h, minute: m).text(sorani)))
    keys["reminderSet \(h):\(m)"] = [Reply.words(h % 12 == 0 ? 12 : h % 12, sorani)]
}
for (name, written) in [("phone", "ژمارەکەی 07501234567."), ("date", "ئەمڕۆ: 14/12/2026."), ("count", "250 دینار.")] {
    phrases.append((name, SpokenText.spoken(written, sorani)))
}
// "a|b": either spelling counts. Zero is said "sifr" and the recogniser writes it سەفەر.
keys["phone"] = ["سفر|سەفەر", "حەوت", "پێنج", "یەک", "دوو", "سێ", "چوار", "شەش"]
keys["date"] = [Reply.words(14, sorani), Reply.words(12, sorani)]
for (id, heard) in phrases {
    let row: [String: Any] = ["id": id, "heard": heard, "voice": SpokenText.normalised(heard, sorani), "keys": keys[id] ?? []]
    print(String(data: try! JSONSerialization.data(withJSONObject: row), encoding: .utf8)!)
}
