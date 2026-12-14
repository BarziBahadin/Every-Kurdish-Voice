// Self-check for CallMatcher. Run from the repo root:
// swiftc EveryKurdishVoice/Calling.swift .scratch/calling/main.swift -o /tmp/calling-check && /tmp/calling-check
let book = [
    Person(name: "دایکم", phone: "1"), Person(name: "Baba", phone: "2"), Person(name: "کوڕەکەم ئارام", phone: "3"),
    Person(name: "کچەکەم", phone: "4"), Person(name: "خوشکم", phone: "5"), Person(name: "Bira Rêbîn", phone: "6"),
    Person(name: "ئازاد ئەحمەد", phone: "7"), Person(name: "ئازاد کەریم", phone: "8"), Person(name: "دراوسێ", phone: "9"),
    Person(name: "نەوەکەم", phone: "10"),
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
    ("telefonî xwişka min bike", ["5"]),
    ("پەیوەندی بە براکەم بکە", ["6"]),
    ("telefonî birayê min bike", ["6"]),
    ("پەیوەندی بە ئازاد ئەحمەد بکە", ["7"]),
    ("پەیوەندی بە ئازاد بکە", ["7", "8"]),
    ("پەیوەندی بە دراوسێکەم بکە", ["9"]),
    ("پەیوەندی بە دراوسێ بکە", ["9"]),
    ("پەیوەندی بە نەوەکەم بکە", ["10"]),
    ("برادەر کاتژمێر چەندە", []),        // not a call
    ("پەیوەندی بە برادەرەکەم بکە", []),  // wake word is not "brother"
    ("پەیوەندی بە مامم بکە", []),         // uncle not in the book
]
var failed = 0
for (text, want) in cases {
    let got = CallMatcher.isCall(text) ? CallMatcher.find(text, in: book).map(\.phone) : []
    if got != want { failed += 1; print("FAIL", text, "want", want, "got", got) }
}
for yes in ["بەڵێ", "erê", "ئا بەڵێ"] where !CallMatcher.isYes(yes) { failed += 1; print("FAIL yes", yes) }
for no in ["نەخێر", "na"] where CallMatcher.isYes(no) || !CallMatcher.isNo(no) { failed += 1; print("FAIL no", no) }
print(failed == 0 ? "ALL \(cases.count) PASS" : "\(failed) FAILED")
