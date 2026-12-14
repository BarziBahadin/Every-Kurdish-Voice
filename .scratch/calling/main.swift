// Self-check for CallMatcher. Run from the repo root:
// swiftc EveryKurdishVoice/Calling.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
let book = [
    Person(name: "دایکم", phone: "1"), Person(name: "Baba", phone: "2"), Person(name: "کوڕەکەم ئارام", phone: "3"),
    Person(name: "کچەکەم", phone: "4"), Person(name: "خوشکم", phone: "5"), Person(name: "Bira Rêbîn", phone: "6"),
    Person(name: "ئازاد ئەحمەد", phone: "7"), Person(name: "ئازاد کەریم", phone: "8"), Person(name: "دراوسێ", phone: "9"),
    Person(name: "نەوەکەم", phone: "10"), Person(name: "کاکە شێرزاد", phone: "11"), Person(name: "دادە نەسرین", phone: "12"),
    Person(name: "Bapîr", phone: "13"), Person(name: "نەنە", phone: "14"), Person(name: "مامە ڕەشید", phone: "15"),
    Person(name: "خاڵۆ", phone: "16"), Person(name: "ژنەکەم", phone: "17"),
]
// (sentence, expected phones; [] means no call or no match)
let cases: [(String, [String])] = [
    ("پەیوەندی بە دایکم بکە", ["1"]),
    ("پەیوەندی بە دایکمەوە بکە", ["1"]),
    ("برادەر تەلەفۆن بۆ دایکم بکە", ["1"]),
    ("telefonî dayika min bike", ["1"]),
    ("gazî diya min bike", ["1"]),
    ("تەلەفۆن بۆ باوکم بکە", ["2"]),
    ("zengî bavê min lêxe", ["2"]),
    ("تەلەفۆنێ بۆ بابێ من بکە", ["2"]),
    ("پەیوەندی بە کوڕەکەمەوە بکە", ["3"]),
    ("telefonî kurê min bike", ["3"]),
    ("پەیوەندی بە کچەکەم بکە", ["4"]),
    ("telefonî keça min bike", ["4"]),
    ("پەیوەندی بە خوشکەکەم بکە", ["5"]),
    ("telefonî xwişka min bike", ["5", "12"]),  // two sisters, neither saved as "xwişk" → "کامیان؟"
    ("پەیوەندی بە براکەم بکە", ["6", "11"]),  // two brothers, neither saved as "برا" → "کامیان؟"
    ("telefonî birayê min bike", ["6"]),
    ("پەیوەندی بە ئازاد ئەحمەد بکە", ["7"]),
    ("پەیوەندی بە ئازاد بکە", ["7", "8"]),
    ("پەیوەندی بە دراوسێکەم بکە", ["9"]),
    ("پەیوەندی بە دراوسێ بکە", ["9"]),
    ("پەیوەندی بە نەوەکەم بکە", ["10"]),
    ("برادەر کاتژمێر چەندە", []),        // not a call
    ("پەیوەندی بە برادەرەکەم بکە", []),  // wake word is not "brother"
    ("پەیوەندی بە پوورم بکە", []),        // aunt not in the book
    // Round 2: ring, WhatsApp, nicknames, more family words
    ("زەنگ لە کوڕەکەم بدە", ["3"]),
    ("زەنگێک بۆ کچەکەم لێبدە", ["4"]),
    ("بانگی دایکم بکە", ["1"]),
    ("lêxe bavê min", ["2"]),
    ("لە واتساپ پەیوەندی بە دایکمەوە بکە", ["1"]),
    ("واتسئاپ بۆ کوڕەکەم بکە", ["3"]),
    ("bi whatsappê telefonî keça min bike", ["4"]),
    ("پەیوەندی بە کاکەم بکە", ["11"]),     // saved as «کاکە», not «برا»
    ("پەیوەندی بە کاکە شێرزاد بکە", ["11"]),
    ("پەیوەندی بە دادەم بکە", ["12"]),
    ("پەیوەندی بە ئەحمەد بکە", ["7"]),       // surname alone
    ("پەیوەندی بە شێرزاد بکە", ["11"]),
    ("تەلەفۆن بۆ باپیرم بکە", ["13"]),
    ("telefonî bapîrê min bike", ["13"]),
    ("پەیوەندی بە نەنەم بکە", ["14"]),
    ("پەیوەندی بە مامەم بکە", ["15"]),
    ("telefonî apo bike", ["15"]),
    ("پەیوەندی بە خاڵۆم بکە", ["16"]),
    ("پەیوەندی بە ژنەکەم بکە", ["17"]),
    ("telefonî jina min bike", ["17"]),
    ("ڕەشید چۆنە", []),                    // a name but no call word
]
// Numbers: (sentence, expected number or nil)
let numbers: [(String, String?)] = [
    ("پەیوەندی بە ٠٧٥٠١٢٣٤٥٦٧ بکە", "07501234567"),
    ("پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە", "07501234567"),
    ("پەیوەندی بە ۰۷۷۰۱۲۳۴۵۶۷ بکە", "07701234567"),
    ("تەلەفۆن بۆ 0750 123 4567 بکە", "07501234567"),
    ("پەیوەندی بە سفر حەوت پێنج سفر یەک دوو سێ چوار پێنج شەش حەوت بکە", "07501234567"),
    ("telefonî sifir heft pênc sifir yek du sê çar pênc şeş heft bike", "07501234567"),
    ("تەلەفۆنێ بۆ سفر حەفت پێنج سفر یەک دو سێ چار پێنج شەش حەفت بکە", "07501234567"),
    ("پەیوەندی بە دایکم بکە", nil),
    ("پەیوەندی بە سێ کەس بکە", nil),       // too short to be a number
]
for (text, want) in numbers where CallMatcher.number(in: text) != want {
    failed += 1; print("FAIL number", text, "got", CallMatcher.number(in: text) ?? "nil")
}
for text in ["لە واتساپ پەیوەندی بە دایکمەوە بکە", "bi whatsappê telefonî keça min bike"] where !CallMatcher.isWhatsApp(text) {
    failed += 1; print("FAIL whatsapp", text)
}
if CallMatcher.isWhatsApp("پەیوەندی بە دایکم بکە") { failed += 1; print("FAIL whatsapp on plain call") }
var failed = 0
for (text, want) in cases {
    let got = CallMatcher.isCall(text) ? CallMatcher.find(text, in: book).map(\.phone) : []
    if got != want { failed += 1; print("FAIL", text, "want", want, "got", got) }
}
// Answers: true yes, false no/cancel, nil unclear or silent (never dials)
let answers: [(String, Bool?)] = [
    ("بەڵێ", true), ("بەڵی", true), ("ئا", true), ("ئەرێ", true), ("ها", true), ("باشە", true), ("ئا بەڵێ بیکە", true),
    ("erê", true), ("belê", true), ("ê", true), ("temam", true), ("بەڵێ، پەیوەندی بکە", true),
    ("نا", false), ("نەخێر", false), ("نە", false), ("مەکە", false), ("بەسە", false), ("na", false), ("nexêr", false),
    ("neke", false), ("betal", false), ("بیوەستێنە", false), ("بەڵێ نا", false), ("نا نا مەکە", false),
    ("", nil), ("   ", nil), ("ئەم", nil), ("کێ", nil), ("ناو", nil),
]
for (text, want) in answers where CallMatcher.answer(text) != want {
    failed += 1; print("FAIL answer", "«\(text)»", "got", String(describing: CallMatcher.answer(text)))
}
print(failed == 0 ? "ALL \(cases.count + numbers.count + answers.count + 3) PASS" : "\(failed) FAILED")
