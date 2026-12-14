// Run: swiftc -o /tmp/qa EveryKurdishVoice/Assistant.swift .scratch/assistant/tests/main.swift && TZ=Asia/Baghdad /tmp/qa
// Fixed moment: Monday 14 December 2026, 20:05 in Erbil (UTC+3).
import Foundation

let now = ISO8601DateFormatter().date(from: "2026-12-14T17:05:00Z")!
let morning = ISO8601DateFormatter().date(from: "2026-12-14T06:30:00Z")!
let baghdad = TimeZone(identifier: "Asia/Baghdad")!
let suli: QuickAnswer.Place = (35.56, 45.44)

// (question, expected text in the answer; nil = must NOT be a fixed answer)
let cases: [(String, String?, Date, QuickAnswer.Place?)] = [
    // Time
    ("کاتژمێر چەندە؟", "ئێستا کاتژمێر ٨:٠٥ی شەوە", now, nil),
    ("سەعات چەندە", "٨:٠٥", now, nil),
    ("ئێستا کات چەندە؟", "٨:٠٥", now, nil),
    ("كاتژمێر چەندە", "٩:٣٠ی بەیانییە", morning, nil),
    ("Saet çend e?", "Niha saet 8:05 e", now, nil),
    // Weekday
    ("ئەمڕۆ چ ڕۆژێکە؟", "ئەمڕۆ دووشەممەیە", now, nil),
    ("ئەمڕۆ کام ڕۆژە؟", "دووشەممە", now, nil),
    ("Îro çi roj e?", "Îro duşem e", now, nil),
    // Dates
    ("ئەمڕۆ بەروار چەندە؟", "١٤", now, nil),
    ("ئەمڕۆ چەندی مانگە؟", "٢٠٢٦", now, nil),
    ("بەرواری کۆچی چەندە؟", "ئەمڕۆ بە کۆچی ٥ی ڕەجەبی ١٤٤٨ە", now, nil),
    ("Dîroka hicrî çi ye?", "Îro bi hicrî 5 Receb 1448 e", now, nil),
    ("بەرواری کوردی چەندە؟", "٢٣ی سەرماوەزی ٢٧٢٦ی کوردییە", now, nil),
    ("ساڵی کوردی چەندە؟", "٢٧٢٦", now, nil),
    ("Dîrok çi ye?", "Îro duşem, 14 Kanûn 2026 e", now, nil),
    // Maths
    ("یەک و یەک چەندە؟", "دەکاتە ٢", now, nil),
    ("سێ جار چوار دەکاتە چەند؟", "دەکاتە ١٢", now, nil),
    ("بیست و پێنج و پێنج چەندە؟", "دەکاتە ٣٠", now, nil),
    ("بیست و پێنج جار دوو چەندە؟", "دەکاتە ٥٠", now, nil),
    ("دوو سەد و پەنجا کەم پەنجا چەندە؟", "دەکاتە ٢٠٠", now, nil),
    ("دە دابەش چوار چەندە؟", "دەکاتە ٢٫٥", now, nil),
    ("١٢ × ٤ چەندە؟", "دەکاتە ٤٨", now, nil),
    ("7+8=?", "دەکاتە ١٥", now, nil),
    ("دوو و سێ جار چوار چەندە؟", "دەکاتە ١٤", now, nil),
    ("Yek û yek çend e?", "Dike 2", now, nil),
    ("12 x 3 çend e?", "Dike 36", now, nil),
    ("پێنج دابەش سفر چەندە؟", "بە سفر دابەش ناکرێت", now, nil),
    // Prayer times (Erbil by default, or the phone's place)
    ("کاتی بانگ کەیە؟", "کاتی بانگی ئەمڕۆ (بۆ هەولێر): بەیانی", now, nil),
    ("بانگی نیوەڕۆ کەیە؟", "بانگی نیوەڕۆ کاتژمێر", now, nil),
    ("بانگی ئێوارە کاتژمێر چەندە؟", "بانگی ئێوارە", now, nil),
    ("نوێژی بەیانی کەیە؟", "بانگی بەیانی", now, suli),
    ("Nimêja nîvro kengî ye?", "Nimêja Nîvro saet", now, nil),
    // Help
    ("چی دەتوانیت بکەیت؟", "دەتوانم کاتژمێر", now, nil),
    ("Tu dikarî çi bikî?", "Ez dikarim", now, nil),
    // Not fixed: must go elsewhere
    ("پایتەختی کوردستان کوێیە؟", nil, now, nil),
    ("بە دایکم بڵێ دێمەوە", nil, now, nil),
    ("دوو ڕۆژ لەمەوبەر چی بوو؟", nil, now, nil),
]

var failed = 0
for (question, expected, date, place) in cases {
    let answer = QuickAnswer.answer(question, now: date, place: place, timeZone: baghdad)
    let ok = expected.map { answer?.contains($0) ?? false } ?? (answer == nil)
    if !ok { failed += 1 }
    print(ok ? "✓" : "✗", question, "→", answer ?? "nil")
}

// Prayer times for Erbil against an independent timetable (pray.zone, 18 Dec 2025: 05:37 12:02 14:34 16:52 18:19).
var cal = Calendar(identifier: .gregorian); cal.timeZone = baghdad
let reference = [5 + 37.0 / 60, 12 + 2.0 / 60, 14 + 34.0 / 60, 16 + 52.0 / 60, 18 + 19.0 / 60]
let computed = QuickAnswer.prayerTimes(on: ISO8601DateFormatter().date(from: "2025-12-18T09:00:00Z")!, at: QuickAnswer.erbil, calendar: cal)
for (r, c) in zip(reference, computed) where abs(r - c) * 60 > 2 { failed += 1; print("✗ prayer time off by \(Int(abs(r - c) * 60)) min") }
print("Erbil 18 Dec 2025 computed:", computed.map { String(format: "%d:%02d", Int($0), Int((($0 - Double(Int($0))) * 60).rounded())) })

print("\(cases.count + 5 - failed)/\(cases.count + 5) passed")
exit(failed == 0 ? 0 : 1)
