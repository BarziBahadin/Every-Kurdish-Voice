// Which code gets a sentence: the fixed commands, or the older calling, reminder and answer code. Kurdish only.
import Foundation
var failed = 0, passed = 0
func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL \(what)") } }
let matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
func commandsFirst(_ s: String) -> Bool { Routing.commandsFirst(s, matcher.match(s), waiting: false) }

for spec in VoiceCommandCatalog.all where spec.id != nil {
    var ran = ""
    if case .run(let m) = matcher.match(spec.title) { ran = m.spec.id?.rawValue ?? m.spec.canonical ?? "" }
    check(commandsFirst(spec.title) && ran == spec.id!.rawValue, "command \(spec.id!.rawValue) «\(spec.title)» ran «\(ran)»")
}
// The sentences in docs/user-guide.md, with the words that stay free.
for (s, id, rest) in [("بە کوڕەکەم بڵێ من باشم", VoiceCommandID.sendFine, "کوڕەکەم"), ("تایمەر بۆ ١٠ خولەک دابنێ", .setTimer, "١٠ خولەک"),
                      ("نزیکترین دەرمانخانە لە کوێیە", .nearPharmacy, ""), ("پاشگەز بەرەوە", .undo, ""), ("تێبینی بنووسە تاقیکردنەوە", .writeNote, "تاقیکردنەوە")] {
    if case .run(let m) = matcher.match(s) { check(m.spec.id == id && (rest.isEmpty || m.rest.contains(rest)), "«\(s)» ran \(m.spec.title) rest «\(m.rest)»") }
    else { check(false, "«\(s)» did not run") }
}
for s in ["پەیوەندی بە دایکم بکە", "بانگی دایکم بکە", "پەیوەندی بە ئەحمەد بکە", "یارمەتی", "فریام بکەون", "پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە",
          "سەعات چەندە؟", "ئەمڕۆ چەندە؟", "بانگی ئێوارە کەیە؟", "بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم",
          "بیرم بخەرەوە سەعات پێنج دەرمانەکەم بخۆم", "بیرم بخەرەوە کامێراکە بکەمەوە", "بیرخستنەوەکانم پیشان بدە",
          "telefonî diya min bike", "Bîne bîra min saet 5 dermanê xwe vexwim",
          "دوێنێ لەگەڵ هاوڕێکانم چووین بۆ بازاڕ و هەندێک میوەمان کڕی", "هەوا زۆر سارد بوو و باران دەباری"] {
    check(!commandsFirst(s), "older code «\(s)» got \(matcher.match(s))")
}
// While a call or reminder question waits: answers stay with it, a clear new command gets through.
for (s, want) in [("بەڵێ", false), ("نەخێر", false), ("بەڵێ پەیوەندی بکە", false), ("کوڕەکەم", false), ("یەکەم", false),
                  ("سبەی سەعات نۆی بەیانی", false), ("ڕۆژانە", false), ("ناو دەرمان", false), ("erê", false), ("یارمەتی", false),
                  ("تایمەر بۆ ١٠ خولەک دابنێ", true), ("کامێرا بکەرەوە", true)] {
    check(Routing.commandsFirst(s, matcher.match(s), waiting: false, otherQuestion: true) == want, "other question open: «\(s)» want \(want)")
}
print("routing passed \(passed), failed \(failed)"); exit(failed == 0 ? 0 : 1)
