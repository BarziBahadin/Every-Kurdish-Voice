// What the speech model really wrote on the iPhone when the owner asked for these things (17 Dec 2026).
import Foundation
var failed = 0, passed = 0
func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL \(what)") } }
let matcher = CommandMatcher(specs: VoiceCommandCatalog.all)
var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: "Asia/Baghdad")!
let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 13, minute: 20))!
func show(_ r: CommandResult) -> String {
    switch r {
    case .run(let m): "run \(m.spec.title) rest «\(m.rest)» \(m.score)"
    case .choose(let m): "choose " + m.map { "\($0.spec.title) \($0.score)" }.joined(separator: " | ")
    case .none: "none"
    }
}
for (s, title) in [("بیرم بخەرۆ درمانەکەم خۆم دە دەقیتر", "درمانەکەم"), ("بیرم پخەرەوە دەدەقەیتر نان بخۆم", "نان بخۆم"),
                   ("بیرم بخەرەوە دە دەقەی تر نان بخۆم", "نان بخۆم"), ("بیرم بخەرەوە دوای دە خولەک نان بخۆم", "نان بخۆم")] {
    let r = ReminderParser.parse(SpokenTime.repair(s), now: now, calendar: calendar)
    check(r?.date == now.addingTimeInterval(600) && r?.title.contains(title) == true, "reminder «\(s)» → \(r.map { "\($0.title) \(String(describing: $0.date))" } ?? "nil")")
}
for s in ["پایمەر وە دەخولەک دەبنێ", "فایمەر بوە دە خووڵە ک دابنیە", "تایمەرێکم بەو دەنێ وە دەخولەک"] {
    check(KurdishNumbers.seconds(in: SpokenTime.repair(s)) == 600, "ten minutes in «\(s)» → \(String(describing: KurdishNumbers.seconds(in: SpokenTime.repair(s))))")
    let fixed = SpokenTime.repair(s), r = matcher.match(fixed)
    if case .run(let m) = r { check(m.spec.id == .setTimer, "timer «\(s)» → «\(fixed)» \(show(r))") } else { check(false, "timer «\(s)» → «\(fixed)» \(show(r))") }
}
for s in ["کامیەرە بکەرەوە", "کمربکر", "سەعات چەندە", "کادژmies ceندa", "gadrmiarcanda"] { print("info «\(s)» → \(show(matcher.match(s))) knows=\(QuickAnswer.knows(s))") }
for s in ["تایمەری دە خولەک بوەستێنە", "تایمەر دە خولەک دامەنێ"] {
    if case .run(let m) = matcher.match(SpokenTime.repair(s)), m.spec.id == .setTimer { check(false, "«\(s)» set a timer") } else { check(true, "") }
}
// Nothing here asks for a reminder or a timer: the words must stay as said.
for s in ["بیرم مەخەرەوە دە خولەکی تر", "بیرم لە ماڵەکەمان کردەوە", "دە خولەک چاوەڕێم کرد و ئەو نەهات", "ئێمە دەخولەک لەوێ بووین", "کامێرا بکەرەوە", "سەرم بخەوە"] {
    check(SpokenTime.repair(s) == s, "changed «\(s)» → «\(SpokenTime.repair(s))»")
}
print("real speech: passed \(passed), failed \(failed)"); exit(failed == 0 ? 0 : 1)
