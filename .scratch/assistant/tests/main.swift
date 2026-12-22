// Run: swiftc -o /tmp/qa ios/EveryKurdishVoice/Assistant.swift ios/EveryKurdishVoice/KurdishText.swift .scratch/assistant/tests/main.swift && TZ=Asia/Baghdad /tmp/qa
// Fixed moment: Monday 14 December 2026, 20:05 in Erbil (UTC+3).
import Foundation

let now = ISO8601DateFormatter().date(from: "2026-12-14T17:05:00Z")!
let morning = ISO8601DateFormatter().date(from: "2026-12-14T06:30:00Z")!
let half7pm = ISO8601DateFormatter().date(from: "2026-12-14T16:30:00Z")!
let baghdad = TimeZone(identifier: "Asia/Baghdad")!
let suli: QuickAnswer.Place = (35.56, 45.44)

// (question, expected text in the answer; nil = must NOT be a fixed answer)
let cases: [(String, String?, Date, QuickAnswer.Place?)] = [
    // Time
    ("کاتژمێر چەندە؟", "ئێستا سەعات ٨:٠٥ی شەوە", now, nil),
    ("سەعات چەندە", "٨:٠٥", now, nil),
    ("ئێستا کات چەندە؟", "٨:٠٥", now, nil),
    ("كاتژمێر چەندە", "٩:٣٠ی بەیانییە", morning, nil),
    ("Saet çend e?", "Niha saet 20:05 e", now, nil),
    ("کاتژمێر چەندە؟", "٧:٣٠ی ئێوارەیە", half7pm, nil),   // 19:30 is evening, as in reminders
    // Weekday
    ("ئەمڕۆ چ ڕۆژێکە؟", "ئەمڕۆ دووشەممەیە", now, nil),
    ("ئەمڕۆ کام ڕۆژە؟", "دووشەممە", now, nil),
    ("ئەمڕۆ چ ڕۆژێکە؟", "ئەمڕۆ هەینییە", ISO8601DateFormatter().date(from: "2026-12-18T09:00:00Z")!, nil), // ه, not CLDR's ھ
    ("Îro çi roj e?", "Îro duşem e", now, nil),
    // Dates
    ("ئەمڕۆ بەروار چەندە؟", "ئەمڕۆ دووشەممە، ١٤ی کانوونی یەکەمی ٢٠٢٦.", now, nil),
    ("یارمەتیم بدە", nil, now, nil),   // emergency help belongs to Calling, never "what can you do"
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
    ("بانگی نیوەڕۆ کەیە؟", "بانگی نیوەڕۆ سەعات", now, nil),
    ("بانگی ئێوارە کاتژمێر چەندە؟", "بانگی ئێوارە", now, nil),
    ("نوێژی بەیانی کەیە؟", "بانگی بەیانی", now, suli),
    ("Nimêja nîvro kengî ye?", "Nimêja Nîvro saet", now, nil),
    // Help
    ("چی دەتوانیت بکەیت؟", "دەتوانم سەعات", now, nil),
    ("Tu dikarî çi bikî?", "Ez dikarim", now, nil),
    // Not fixed: must go elsewhere
    ("پایتەختی کوردستان کوێیە؟", nil, now, nil),
    ("بە دایکم بڵێ دێمەوە", nil, now, nil),
    ("دوو ڕۆژ لەمەوبەر چی بوو؟", nil, now, nil),
]

var failed = 0
for (question, expected, date, place) in cases {
    let answer = QuickAnswer.answer(question, now: date, place: place, timeZone: baghdad)?.text
    let ok = expected.map { answer?.contains($0) ?? false } ?? (answer == nil)
    if !ok { failed += 1 }
    print(ok ? "✓" : "✗", question, "→", answer ?? "nil")
}

// Phone commands: (said, expected reply text, expected action). Order matters for "repeat".
typealias A = QuickAnswer.Action
QuickAnswer.lastReply = nil
let commands: [(String, String, A?)] = [
    ("دووبارەی بکەرەوە", "هێشتا هیچم نەگوتووە", nil),
    ("چراکە هەڵکە", "چراکە داگیرسا", .torch(on: true)),
    ("لایتەکە داگیرسێنە", "چراکە داگیرسا", .torch(on: true)),
    ("فلاشەکە هەڵبکە", "چراکە داگیرسا", .torch(on: true)),
    ("چراکە بکوژێنەوە", "چراکە کوژایەوە", .torch(on: false)),
    ("لایتەکە دابخە", "چراکە کوژایەوە", .torch(on: false)),
    ("چرایێ هەلکە", "چراکە داگیرسا", .torch(on: true)),          // Badini
    ("لایتێ ڤەمرینە", "چراکە کوژایەوە", .torch(on: false)),        // Badini
    ("Çirayê veke", "Çira hate vêxistin", .torch(on: true)),
    ("Çirayê vemirîne", "Çira hate girtin", .torch(on: false)),
    ("شاشەکە ڕووناکتر بکە", "ڕووناکتر کرا", .brightness(up: true)),
    ("ڕووناکی زیاد بکە", "ڕووناکتر کرا", .brightness(up: true)),
    ("ڕووناکی شاشەکە کەم بکەرەوە", "تاریکتر کرا", .brightness(up: false)),
    ("روناهیێ زێدە بکە", "ڕووناکتر کرا", .brightness(up: true)),     // Badini
    ("روناهیێ کێم بکە", "تاریکتر کرا", .brightness(up: false)),      // Badini
    ("Ronahiyê zêde bike", "Ekran ronîtir bû", .brightness(up: true)),
    ("Ekranê tarîtir bike", "Ekran tarîtir bû", .brightness(up: false)),
    ("پاتری چەندی ماوە؟", "", nil),   // Mac has no battery reading: must not crash; iPhone answers
    ("کاتژمێر چەندە؟", "ئێستا سەعات", nil),
    ("دووبارەی بکەرەوە", "ئێستا سەعات", nil),
    ("چیت گوت؟", "ئێستا سەعات", nil),
    ("جارەکا دی بێژە", "ئێستا سەعات", nil),                       // Badini
    ("Dubare bike", "ئێستا سەعات", nil),
    ("بوەستە", "باشە", .stop),
    ("بەسە", "باشە", .stop),
    ("ڕاوەستە", "باشە", .stop),
    ("Raweste", "Baş e", .stop),
    ("Bes e", "Baş e", .stop),
    ("دووبارەی بکەرەوە", "ئێستا سەعات", nil),                     // "stop" is not what gets repeated
    ("دووبارە بیرم بخەرەوە کە دەرمانەکەم بخۆم", "", nil),          // a reminder, not "repeat": must not be fixed
    ("ئەو پیاوە لە بەردەم دەرگاکە ڕاوەستا و ماوەیەکی زۆر چاوەڕێی کرد", "", nil), // long sentence, not "stop"
]
for (said, expected, action) in commands {
    let reply = QuickAnswer.answer(said, now: now, timeZone: baghdad)
    let ok = expected.isEmpty ? (said.contains("پاتری") || reply == nil) : (reply?.text.contains(expected) ?? false) && reply?.action == action
    if !ok { failed += 1 }
    print(ok ? "✓" : "✗", said, "→", reply.map { "\($0.text) \($0.action.map { "\($0)" } ?? "")" } ?? "nil")
}

// Tricky cases from code review (2026-12-14). Each line was a real wrong answer before the fix.
QuickAnswer.lastReply = nil
let tricky: [(String, String?, A?)] = [
    // "repeat" with no previous reply, both languages
    ("Dubare bike", "Min hîn tiştek negotiye", nil),
    ("دووبارەی بکەرەوە", "هێشتا هیچم نەگوتووە", nil),
    // polite or longer "repeat"
    ("کاتژمێر چەندە؟", "ئێستا سەعات", nil),
    ("گوێم لێ نەبوو، تکایە دووبارەی بکەرەوە", "ئێستا سەعات", nil),
    ("Ji kerema xwe dubare bike", "ئێستا سەعات", nil),
    // maths with Kurdish and Persian digits, Kurdish decimal mark
    ("٢ + ٣ چەندە؟", "دەکاتە ٥", nil),
    ("۵ × ۴ چەندە؟", "دەکاتە ٢٠", nil),
    ("٢٫٥ جار ٤ چەندە؟", "دەکاتە ١٠", nil),
    ("١٠٠ دابەش ٨ چەندە؟", "دەکاتە ١٢٫٥", nil),
    // prayer times without location permission: Erbil, and it says so
    ("Demên nimêjê çi ne?", "(ji bo Hewlêrê)", nil),
    ("کاتی نوێژ چەندە؟", "(بۆ هەولێر)", nil),
    // must NOT trigger
    ("چی بەسەر هات؟", nil, nil),                     // بەسەر is not «بەسە» (stop)
    ("بانگی دایکم بکە", nil, nil),                    // "call my mum", not prayer times
    ("Bangî diya min bike", nil, nil),
    // wrong intent before the fix
    ("ڕووناکی شاشەکە کەمێک زیاتر بکە", "ڕووناکتر", .brightness(up: true)),
    ("ئێستا مانگی چەندە؟", "کانوونی یەکەم", nil),       // Gregorian month, not Hijri
    ("کاتژمێر بە کوردی چەندە؟", "ئێستا سەعات", nil),  // time, not the Kurdish calendar
    ("Saet çend e?", "20:05", nil),                     // Kurmanji: 24-hour, no AM/PM ambiguity
    ("چی دەتوانیت بکەیت؟", "چرا", nil),                 // help lists the phone commands too
]
for (said, expected, action) in tricky {
    let reply = QuickAnswer.answer(said, now: now, timeZone: baghdad)
    let ok = expected.map { (reply?.text.contains($0) ?? false) && reply?.action == action } ?? (reply == nil)
    if !ok { failed += 1 }
    print(ok ? "✓" : "✗", said, "→", reply.map { "\($0.text) \($0.action.map { "\($0)" } ?? "")" } ?? "nil")
}

// A fixed answer needs a question to the app, not only the word in the sentence (2026-12-22).
let questions = [
    "سەعات", "کاتژمێر", "سەعات چەندە ئێستا", "تکایە پێم بڵێ سەعات چەندە", "دەزانیت سەعات چەندە", "سەعاتم پێ بڵێ", "کاتی نوێژ", "نوێژی عەسر سەعات چەندە", "بانگی شێوان", "کەی بانگی مەغریب دەدات",
    "ئەمڕۆ بەروار", "بەروار", "پێنج کۆ سێ دەکاتە چەند", "گڵۆپەکە هەڵکە", "تکایە دەنگەکەت نەبیستم دووبارەی بکەرەوە",
    "saet", "ji kerema xwe saet çend e", "tu dizanî saet çend e", "demên nimêjê", "nimêja êvarê", "kengî ezan e", "îro çi roj e", "dîroka îro", "saet çend e niha", "ئەڤرۆ چ ڕۆژە",
]
let statements = [
    "سەعات پێنج لە ماڵ دەرچووم", "دوێنێ دوو سەعات چاوەڕێی پاسەکەم کرد", "چەند سەعاتێک لەوێ بووین", "پێش نوێژ", "نوێژم کرد", "ez ê careke din werim malê", "ew merivekî nezan e", "کوڕەکەم سەعات هەشت دەگاتە ماڵ", "باوکم هەموو بەیانییەک نوێژ دەکات", "دوای نوێژ نانمان خوارد", "سەعاتەکەم لە ماڵ بەجێهێشت",
    "ئەو پیاوە نوێژی خۆی کرد و چووە دەرەوە", "ئەو بەروارە بۆ من زۆر گرنگە", "لە بەرواری لەدایکبوونی کوڕەکەمدا میوانمان هەبوو", "لە مێژووی کوردیدا ساڵی سەخت زۆر بوون", "سێ کوڕ و دوو کچم هەیە چەند جوانن",
    "خەڵکەکە لە کاتی بانگدا هاتن بۆ مزگەوت و چەند کەسێک لە دەرەوە بوون", "ئەوان نازانن سەعات چەندە چونکە لەو گوندە کەس کاتژمێری نەبوو", "لایتی ئۆتۆمبێلەکە پێویستە چاک بکرێت و دەرگاکە دابخە",
    "saet di pêncan de ez ji malê derketim", "min du saetan li bendê ma", "bavê min her roj nimêj dike", "piştî nimêjê me nan xwar", "dîroka gelê kurd dirêj e", "ew dîrok ji bo min girîng e", "wî got saet çend e",
    "di wê demê de çi roj bû nayê bîra min lê hewa pir sar bû", "me li pirtûka dîrokê nihêrî", "سەعەت پێنجێ ئەز ژ مال دەرکەفتم", "بابێ من نڤێژ کر و چوو",
]
for (list, want) in [(questions, true), (statements, false)] {
    for said in list where QuickAnswer.knows(said) != want { failed += 1; print("✗", want ? "a question:" : "not a question:", said) }
}
var extraChecks = 0
func check(_ name: String, _ ok: Bool) { extraChecks += 1; if !ok { failed += 1; print("✗", name) } }
// Routing asks "is this a fixed question?" before calling; asking must not change what "repeat" says.
QuickAnswer.lastReply = "ئێستا پەیوەندی بە دایکت دەکەم."
check("knows() is true for a fixed question", QuickAnswer.knows("کاتژمێر چەندە؟"))
check("knows() is false for a call", !QuickAnswer.knows("پەیوەندی بە دایکم بکە"))
check("knows() leaves repeat memory alone", QuickAnswer.lastReply == "ئێستا پەیوەندی بە دایکت دەکەم.")

// Locked phone: «repeat» must not read out what was answered while it was unlocked, such as the notes.
var locked = false
QuickAnswer.unlocked = { !locked }
QuickAnswer.lastReply = "تێبینییەکانت: کلیلەکە لای ئازادە"
locked = true
check("locked: a private reply is not repeated", QuickAnswer.answer("دووبارەی بکەرەوە")?.text == "سەرەتا مۆبایلەکە بکەرەوە.")
check("locked, Kurmanji", QuickAnswer.answer("careke din bibêje")?.text == "Pêşî telefonê veke.")
locked = false
check("unlocked again: it is", QuickAnswer.answer("دووبارەی بکەرەوە")?.text.contains("کلیلەکە") == true)
locked = true
QuickAnswer.lastReply = "ئێستا سەعات ٩ی بەیانییە."
check("locked: what was said while locked is repeated", QuickAnswer.answer("دووبارەی بکەرەوە")?.text.contains("٩") == true)
locked = false

// Torch with no camera, both languages; brightness stays within 5%…100%.
let torchChecks: [(String?, String?)] = [
    (QuickAnswer.Action.setTorch(on: true, camera: nil, kurmanji: false), "ببورە، چراکە کار ناکات."),
    (QuickAnswer.Action.setTorch(on: true, camera: nil, kurmanji: true), "Bibore, çira naxebite."),
]
let brightnessChecks: [(Double, Double)] = [
    (QuickAnswer.Action.nextBrightness(from: 0.9, up: true), 1.0),
    (QuickAnswer.Action.nextBrightness(from: 1.0, up: true), 1.0),
    (QuickAnswer.Action.nextBrightness(from: 0.1, up: false), 0.05),
    (QuickAnswer.Action.nextBrightness(from: 0.5, up: false), 0.25),
]
for (got, want) in torchChecks where got != want { failed += 1; print("✗ torch without camera →", got ?? "nil") }
for (got, want) in brightnessChecks where abs(got - want) > 0.001 { failed += 1; print("✗ brightness", got, "≠", want) }

// Prayer times for Erbil against an independent timetable (pray.zone, 18 Dec 2025: 05:37 12:02 14:34 16:52 18:19).
var cal = Calendar(identifier: .gregorian); cal.timeZone = baghdad
let reference = [5 + 37.0 / 60, 12 + 2.0 / 60, 14 + 34.0 / 60, 16 + 52.0 / 60, 18 + 19.0 / 60]
let computed = QuickAnswer.prayerTimes(on: ISO8601DateFormatter().date(from: "2025-12-18T09:00:00Z")!, at: QuickAnswer.erbil, calendar: cal)
for (r, c) in zip(reference, computed) where abs(r - c) * 60 > 2 { failed += 1; print("✗ prayer time off by \(Int(abs(r - c) * 60)) min") }
print("Erbil 18 Dec 2025 computed:", computed.map { String(format: "%d:%02d", Int($0), Int((($0 - Double(Int($0))) * 60).rounded())) })

let total = cases.count + commands.count + tricky.count + torchChecks.count + brightnessChecks.count + extraChecks + 5 + questions.count + statements.count
print("\(total - failed)/\(total) passed")
exit(failed == 0 ? 0 : 1)
