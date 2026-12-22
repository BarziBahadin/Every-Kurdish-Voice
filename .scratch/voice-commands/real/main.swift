// The kind of mistakes the speech model makes in reminders and timers.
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
// MARK: Misheard numbers

/// The day, clock time and title of the reminder question, or "asks" when it opens the editor, or "nothing".
func asked(_ said: String) -> String {
    guard let r = ReminderParser.parse(SpokenTime.repair(said), now: now, calendar: calendar) else { return "nothing" }
    guard let date = r.date else { return "asks" }
    let c = calendar.dateComponents([.day, .hour, .minute], from: date)
    return "\(c.day!). \(c.hour!):\(String(format: "%02d", c.minute!)) \(r.title)"
}
// Misheard twelves: a reminder at 12. It is 13:20, so tomorrow.
for (s, title) in [("سەعات توانجە بیرم بخەرەوە ئاو بدەم بە گوڵەکان", "ئاو بدەم بە گوڵەکان"),
                   ("سەعات دووعەمزە دووعامزەخ دوازدە بیرم خەرەوە ئاو بدەم بە گوڵەکان", "ئاو بدەم بە گوڵەکان"),
                   ("سەعات دوازدە میرم خەرەوە ئاو بدەم بە گوڵەکان", "ئاو بدەم بە گوڵەکان")] {
    check(asked(s) == "18. 12:00 \(title)", "twelve «\(s)» → \(asked(s))")
}

/// (heard, said): what the speech models wrote for a number in clips with a known text, put in a reminder.
/// Sources: engine/evals/asr/, .scratch/{public-test,live-sorani,dialect,tts,omniasr-evaluation}/ and phone tests.
let misheard: [(heard: String, said: String)] = [
    // Hours, Sorani
    ("کاتژمێرێک دوای نیوەڕۆ", "کاتژمێر یەک دوای نیوەڕۆ"), ("سەعات ێک", "سەعات یەک"),
    ("سەعات تۆ", "سەعات دوو"), ("سەعات زوو", "سەعات دوو"), ("سەعات دۆ", "سەعات دوو"),
    ("سەعات سی", "سەعات سێ"), ("سەعات سەی", "سەعات سێ"),
    ("سەعات چواردە", "سەعات چوار"), ("سەعات چوارە", "سەعات چوار"), ("سەعات چوارێ", "سەعات چوار"),
    ("سەعات پێن", "سەعات پێنج"), ("سەعات پن", "سەعات پێنج"), ("سەعات پێنچ", "سەعات پێنج"), ("سەعات بێنج", "سەعات پێنج"),
    ("سەعات پێنس", "سەعات پێنج"), ("سەعات پێچ", "سەعات پێنج"), ("سەعات پێش", "سەعات پێنج"), ("سەعات پێست", "سەعات پێنج"),
    ("سەعات شاش", "سەعات شەش"), ("سەعات شەشو", "سەعات شەش"), ("سەعات چەند", "سەعات شەش"),
    ("سەعات حورس", "سەعات حەوت"), ("سەعات حوج", "سەعات حەوت"), ("سەعات حەود", "سەعات حەوت"), ("سەعات حەڤ", "سەعات حەوت"),
    ("سەعات حەفتا", "سەعات حەوت"), ("سەعات هاوت", "سەعات حەوت"),
    ("سەعات هەشتدا", "سەعات هەشت"), ("سەعات شەش", "سەعات هەشت"), ("سەعات حەوت", "سەعات هەشت"), ("سەعات نۆ", "سەعات هەشت"),
    ("کاتژمێر و نیو بەیانی", "کاتژمێر نۆ و نیو بەیانی"), ("کاتژمێرن و نیو بەیانی", "کاتژمێر نۆ و نیو بەیانی"), ("سەعات نوە", "سەعات نۆ"),
    ("کاتژمێر دەشڵ", "کاتژمێر دە شەو"), ("سەعات دا", "سەعات دە"), ("سەعات دەبوو", "سەعات دە"),
    ("کاتژمێریازە", "کاتژمێر یازدە"), ("کاتژمێریاسە", "کاتژمێر یازدە"), ("کاتژمێر یان زەو", "کاتژمێر یازدە"),
    ("کات مەریازە", "کاتژمێر یازدە"), ("کاتژمەریازە", "کاتژمێر یازدە"), ("کاتژمێر تازە", "کاتژمێر یازدە"),
    ("سەعات توانجە", "سەعات دوازدە"), ("سەعات دووعەمزە", "سەعات دوازدە"), ("سەعات دووعامزەخ", "سەعات دوازدە"),
    ("سەعات جوانگە", "سەعات دوازدە"), ("سەعات دۆزە", "سەعات دوازدە"), ("ساعات دوانزە", "سەعات دوازدە"), ("ساحات دوانزە", "سەعات دوازدە"),
    // Half and quarter hours
    ("سەعات شەش و نێو", "سەعات شەش و نیو"), ("سەعات حەوت و نیم", "سەعات حەوت و نیو"), ("سەعات حەڤ و نێو", "سەعات حەوت و نیو"),
    ("سەعات پێن و چارەک", "سەعات پێنج و چارەک"), ("سەعات توانجە و چارەک", "سەعات دوازدە و چارەک"),
    // Minutes
    ("سەعات حەوت و پازە خولەک", "سەعات حەوت و پازدە خولەک"), ("سەعات حەوت و ڤیست خولەک", "سەعات حەوت و بیست خولەک"),
    ("سەعات حەوت و ڤیس خولەک", "سەعات حەوت و بیست خولەک"), ("سەعات حەوت و میس خولەک", "سەعات حەوت و بیست خولەک"),
    ("سەعات حەوت و سێ خولەک", "سەعات حەوت و سی خولەک"), ("سەعات حەوت و چلپێس خولەک", "سەعات حەوت و چل و پێنج خولەک"),
    ("سەعات یازدە و سی و پێچ خولەک", "سەعات یازدە و سی و پێنج خولەک"),
    ("دوای پێن خولەک", "دوای پێنج خولەک"), ("دوای شیست خولەک", "دوای شەست خولەک"), ("دوای شێست خولەک", "دوای شەست خولەک"),
    ("دوای شەش خولەک", "دوای شەست خولەک"), ("دوای بیست و پێنچ خولەک", "دوای بیست و پێنج خولەک"), ("دوای یاخولەک", "دوای یەک خولەک"),
]
/// The same in Kurmanji, Latin letters.
let misheardKurmanji: [(heard: String, said: String)] = [
    ("saet dûr", "saet du"), ("saet dûs", "saet du"), ("saet sih", "saet sê"), ("saet çi war", "saet çar"), ("saet hev", "saet heft"),
    ("saet şaş", "saet şeş"), ("saet nihen", "saet neh"), ("saet yanzdeh", "saet yazdeh"), ("saet donzdeh", "saet diwanzdeh"),
    ("saet du anzek", "saet diwanzdeh"), ("saet donzdehwanan", "saet diwanzdeh"), ("saet heft û panze deqe", "saet heft û panzdeh deqe"),
    ("piştî sîp pênc deqeyan", "piştî sî û pênc deqeyan"), ("piştî panze deqeyan", "piştî panzdeh deqeyan"),
]
var score = ["right": 0, "asks": 0, "nothing": 0, "wrong": 0]
for (rows, carrier) in [(misheard, "بیرم بخەرەوە % نان بکڕم"), (misheardKurmanji, "bîne bîra min % nan bikirim")] {
    for (heard, said) in rows {
        let want = asked(carrier.replacingOccurrences(of: "%", with: said)), got = asked(carrier.replacingOccurrences(of: "%", with: heard))
        check(want.contains(":"), "the right words are understood: «\(said)» → \(want)")
        let kind = got == want && want.contains(":") ? "right" : ["asks", "nothing"].contains(got) ? got : "wrong"
        score[kind]! += 1
        print("  \(kind)  «\(heard)» for «\(said)»" + (kind == "wrong" ? " → \(got)" : ""))
    }
}
print("misheard numbers: \(score.sorted { $0.key < $1.key })")
// Where a number is not the only thing that fits, or two are possible, nothing is guessed.
for s in ["پەیوەندی بە دایکم بکە سەعات توانجە", "پەیوەندی بە ٠٧٥٠ پێن سەد بکە", "سەعات توانجە لە ماڵ بووم", "سەعات چەندە"] {
    check(SpokenTime.repair(s) == s, "no reminder or timer: «\(s)» → «\(SpokenTime.repair(s))»")
}
for (s, want) in [("بیرم بخەرەوە سەعات پێنج پێن نان بکڕم", "17. 17:00 پێن نان بکڕم"),  // the title keeps its words
                  ("بیرم بخەرەوە سەعات پێنج ژمارەی پێن سەد بنووسم", "17. 17:00 ژمارەی پێن سەد بنووسم"),
                  ("بیرم بخەرەوە دوای دوو سەعات نان بکڕم", "17. 15:20 نان بکڕم"),
                  ("بیرم بخەرەوە سەعات پێن دوو نان بکڕم", "asks"),  // five, or two?
                  ("بیرم بخەرەوە سەعات هەوت نان بکڕم", "asks"),  // seven, or eight?
                  ("بیرم بخەرەوە سەعات نان بکڕم", "asks"),
                  ("بینە بیرا من سەعەت پێن دەرمانێ خۆ بخۆم", "17. 17:00 دەرمانێ خۆ بخۆم"),
                  ("بیرم بخەرەوە دوای پێچ ڕۆژ سەعات نۆ نان بکڕم", "asks"),
                  ("بیرم بخەرەوە دوای پێن ڕۆژ سەعات نۆ نان بکڕم", "22. 9:00 نان بکڕم")] {
    check(asked(s) == want, "«\(s)» want \(want), got \(asked(s))")
}
if case .change(let name, let time)? = ReminderCommand.parse(SpokenTime.repair("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات توانجە")) {
    check(name == "دەرمان" && time.contains("سەعات دوازدە"), "change to «\(time)»")
} else { check(false, "change by voice") }
// A timer starts at once: only a very near word counts. Otherwise the app asks for how many minutes.
for (s, want) in [("تایمەر بۆ پێنچ خولەک دابنێ", 300.0), ("تایمەر بۆ بیست و پێنچ خولەک دابنێ", 1500), ("تایمەر بۆ دە خولەک دابنێ", 600),
                  ("تایمەر بۆ پێن خولەک دابنێ", nil), ("تایمەر بۆ ڤیست خولەک دابنێ", nil), ("تایمەر بۆ چەند خولەک دابنێ", nil),
                  ("تایمەر بۆ یەک سەعات و پێچ خولەک دابنێ", nil), ("تایمەر بۆ یەک سەعات و دە خولەک دابنێ", 4200)] as [(String, Double?)] {
    let got = KurdishNumbers.seconds(in: SpokenTime.repair(s))
    check(got == want, "timer «\(s)» → \(String(describing: got))")
}

// MARK: Misheard "remind me" and clock words
// Written for these rules, not taken from recordings: other tasks and times than the end-to-end clips.

/// What the app does, in the order of `DictationSession.handle`: a reminder as in `asked`, or who else gets it.
func acts(_ said: String, confirmed: Bool = false) -> String {
    let text = confirmed ? Routing.asWritten(said, matcher.match(said)) : SpokenTime.repair(said)
    if CallMatcher.asksForHelp(text) { return Routing.callingFirst(text, callWaiting: false) ? "help" : "help lost" }
    let found = matcher.match(text)
    if Routing.commandsFirst(text, found, waiting: false) { return "command \(show(found))" }
    if Routing.callingFirst(text, callWaiting: false), CallMatcher.isCall(text) { return "call" }
    return ReminderCommand.parse(text) != nil ? "reminders" : ReminderParser.parse(text) != nil ? asked(text) : QuickAnswer.knows(text) ? "answer" : "nothing"
}
/// Without the title: the task may be misheard too.
func time(_ act: String) -> String { act.first?.isNumber == true ? act.split(separator: " ").prefix(2).joined(separator: " ") : act }

for (s, want) in [
    // "Remind me", split, joined or with wrong letters. It wins over the call or command in the task.
    ("بیرم بە خەرەوە سەعات شەش قاوەکە دابنێم", "17. 18:00 قاوەکە دابنێم"),
    ("بیرم بەخەرۆ سەعات دوو تەلەفۆن بۆ خوشکم بکەم", "17. 14:00 تەلەفۆن بۆ خوشکم بکەم"),
    ("بیرمبخەرەوە سەعات سێ پەیوەندی بە براکەم بکەم", "17. 15:00 پەیوەندی بە براکەم بکەم"),
    ("بیرم بخە رەوە سەعات حەوت زەنگ بۆ کچەکەم لێ بدەم", "17. 19:00 زەنگ بۆ کچەکەم لێ بدەم"),
    ("بی رم بخەرەوە دوای پازدە خولەک فڕنەکە بکوژێنمەوە", "17. 13:35 فڕنەکە بکوژێنمەوە"),
    ("یادم بە خەرەوە سەعات هەشت واتساپ بکەمەوە", "17. 20:00 واتساپ بکەمەوە"),
    ("ئاگادارم بکە رەوە سەعات چوار دەرگاکە دابخەم", "17. 16:00 دەرگاکە دابخەم"),
    ("سەعات حەوتی ئێوارەبیرم بخەرەوە گوڵەکان ئاو بدەم", "17. 19:00 گوڵەکان ئاو بدەم"),
    ("سبەی سەعات نۆ بیرم بخەرەوەکراسەکەم بشۆم", "18. 9:00 کراسەکەم بشۆم"),
    ("Bîn e bîra min saet çar gazî bavê xwe bikim", "17. 16:00 gazî bavê xwe bikim"),
    ("Bînebîra min saet du telefonî xwişka xwe bikim", "17. 14:00 telefonî xwişka xwe bikim"),
    ("Bîne bî ra min piştî bîst deqeyan firnê vemirînim", "17. 13:40 firnê vemirînim"),
    ("Bîne bîramin saet neh deriyê malê bigirim", "17. 21:00 deriyê malê bigirim"),
    ("Bêna bîra min saet şeş şîvê çêkim", "17. 18:00 şîvê çêkim"),
    ("Saet heft bîra min bê ne telefonî kurê xwe bikim", "17. 19:00 telefonî kurê xwe bikim"),
    ("بیرم بۆ خەرۆ سەعات شەش زەنگ بۆ براکەم لێ بدەم", "17. 18:00 زەنگ بۆ براکەم لێ بدەم"),
    ("دوای سی خولەک بی رەم خەرەوە جلەکان دەربهێنم", "17. 13:50 جلەکان دەربهێنم"),
    ("Bêyine bîra min saet çar gazî xwişka xwe bikim", "17. 16:00 gazî xwişka xwe bikim"),
    ("Bêyî ne bîra min piştî bîst deqeyan çayê vexwim", "17. 13:40 çayê vexwim"),
    // «سەعات», "saet"
    ("بیرم بخەرەوە سەهات شەش قاوە لێ بنێم", "17. 18:00 قاوە لێ بنێم"),
    ("بیرم بخەرەوە ساعت سێ جلەکان بشۆم", "17. 15:00 جلەکان بشۆم"),
    ("Bîne bîra min set neh kulîlkan av bidim", "17. 21:00 kulîlkan av bidim"),
    ("Bîne bîra min seat du sifreyê deynim", "17. 14:00 sifreyê deynim"),
    // Half and quarter hours
    ("بیرم بخەرەوە سەعات حەوتوونیو چا لێ بنێم", "17. 19:30 چا لێ بنێم"),
    ("بیرم بخەرەوە سەعات پێنجو چارەک پیاسە بکەم", "17. 17:15 پیاسە بکەم"),
    ("بیرم بخەرەوە سەعات شەش و نی و گوڵەکان ئاو بدەم", "17. 18:30 گوڵەکان ئاو بدەم"),
    ("بیرم بخەرەوە سەعات دوو و چارە ک پەنجەرەکە دابخەم", "17. 14:15 پەنجەرەکە دابخەم"),
    ("بیرم بخەرەوە سەعات سێ و چارک حەبەکەم بخۆم", "17. 15:15 حەبەکەم بخۆم"),
    ("Bîne bîra min saet heft û çarek hebê xwe bixwim", "17. 19:15 hebê xwe bixwim"),
    ("Bîne bîra min saet pênc û nîw biçim bazarê", "17. 17:30 biçim bazarê"),
    ("Bîne bîra min saet şeş ûnîv biçim mizgeftê", "17. 18:30 biçim mizgeftê"),
    ("Bîne bîra min saet du û nîvsêvekê bixwim", "17. 14:30 sêvekê bixwim"),
    ("Bîne bîra min saet neh kêm çarek radyoyê vekim", "17. 20:45 radyoyê vekim"),
    ("Bîne bîra min saet 17 û çarek hebê xwe bixwim", "17. 17:15 hebê xwe bixwim"),
    ("بیرم بخەرەوە سەهات حەوتوونی و پیاسە بکەم", "17. 19:30 پیاسە بکەم"),
    ("Bîne bîra min ser du û nîvkulîlkan av bidim", "17. 14:30 kulîlkan av bidim"),
    // Lengths of time
    ("بیرم بخەرەوە دوای نێو سەعات برنجەکە دابگرم", "17. 13:50 برنجەکە دابگرم"),
    ("بیرم بخەرەوە دوای بیست خو لەک برنجەکە دابگرم", "17. 13:40 برنجەکە دابگرم"),
    ("Bîne bîra min piştî bîst deqe yan nên derxim", "17. 13:40 nên derxim"),
    ("Bîne bîra min piştî panzdeh de qe yan nên derxim", "17. 13:35 nên derxim"),
    ("Bîne bîra min piştî sê sae tan cilan bişom", "17. 16:20 cilan bişom"),
    ("Bîne bîra min piştî nîv sa et cilan bişom", "17. 13:50 cilan bişom"),
    ("Bîne bîra min piştî sê saetan cilan bişom", "17. 16:20 cilan bişom"),
    ("بیرم بخەرەوە سەعات هەشت و نیو و گوڵەکان ئاو بدەم", "17. 20:30 گوڵەکان ئاو بدەم"),
    // Not certain: ask, never set.
    ("بیرم بخەرەوە سەعات هەشت و نیو یان نۆ دەرمان بخۆم", "asks"),
    ("Bîne bîra min piştî deh deqe yan panzdeh deqe derman bixwim", "asks"),
    ("بیرم بخەرەوە سەعات سێ و ناو ماڵ پاک بکەمەوە", "17. 15:00 ناو ماڵ پاک بکەمەوە"),
    ("بیرم بخەرەوە سەعات شەش نیو حەب بخۆم", "asks"),  // 6:30, or half a pill at 6?
    ("بیرم بخەرەوە سەعاتە حەبەکەم بخۆم", "asks"),  // the number is lost
    ("بیرم بەخەرۆ سەعات گڵۆپ تەلەفۆن بۆ خوشکم بکەم", "asks"),
    ("بیرم بخەرەوە سەعات شەش و چالاک حەب بخۆم", "asks"),
    ("Bîne bîra min saet nan bixwim", "asks"),
    ("Bîne bîra min ser du kursiyan rûnim", "asks"),  // on two chairs
    ("Bîne bîra min sed dolarî bidim Azad", "asks"),
    ("Bîne bîra min saet şeş û çarik hebê xwe bixwim", "asks"),
    // The task keeps its words.
    ("بیرم بخەرەوە سەعات نۆ و نان بکڕم", "17. 21:00 نان بکڕم"),
    ("Bîne bîra min saet neh sed û pênc dolaran bidim", "asks"),
    ("Bîne bîra min saet neh û nîvişk bikirim", "17. 21:00 û nîvişk bikirim"),
    ("Bîne bîra min saet neh û çayek çêkim", "17. 21:00 û çayek çêkim"),
] { check(acts(s) == want, "«\(s)» want \(want), got \(acts(s))") }

// Text the person confirmed with «ئەمە ڕاستە» is no call either.
check(acts("بیرم بەخەرۆ سەعات دوو تەلەفۆن بۆ خوشکم بکەم", confirmed: true) == "17. 14:00 تەلەفۆن بۆ خوشکم بکەم", "confirmed: \(acts("بیرم بەخەرۆ سەعات دوو تەلەفۆن بۆ خوشکم بکەم", confirmed: true))")

// I thought, I remembered, it reminded me, don't remind me; my brother is "birayê min". With a time, and no request.
for s in ["بیرم کردەوە سەعات پێنج بچم بۆ بازاڕ", "بیرم لێ کردەوە سەعات شەش", "بیرم هاتەوە سەعات شەش میوانمان هەیە", "بیرم کەوتەوە سەعات حەوت دەرمان بخۆم",
          "بیرم دەکەوێتەوە سەعات هەشت هاتن", "بیری خستمەوە سەعات نۆ بچم", "بیرم خستەوە سەعات نۆ بێت", "لەبیرم چوو سەعات حەوت دەرمان بخۆم", "بیرم دەخاتەوە هەموو ڕۆژێک سەعات پێنج",
          "بیرم مەخەرەوە سەعات پێنج دەرمان بخۆم", "بیرم مە خەرەوە سەعات پێنج", "بیرم مەخەرەوە دە خولەکی تر", "سەعات سێ بیرم نەخەرەوە نان بکڕم", "دوای دە خولەک بیرم مەخەرەوە", "بیرم چووەوە سەعات دوو", "سەعات نۆ کوڕم بخەوە", "سەعات دە سەرم بخەوە",
          "Hate bîra min saet heşt mêvan tên", "Anî bîra min ku saet pênc e", "Neyne bîra min saet pênc", "Mebîne bîra min saet pênc", "Piştî deh deqeyan mebîne bîra min", "Ji kerema xwe neyne bîra min saet du", "Tê bîra min saet şeş bû", "Ew tîne bîra min saet şeş",
          "Dîne bîra min her roj saet neh", "Bîne ber min saet şeş", "Bîne mala min saet şeş", "Birayê min saet heft hat", "Bide birayê min saet pênc", "Ez û birayê min saet çar çûn"] {
    let got = acts(s)
    check(!got.first!.isNumber && got != "asks", "not a reminder: «\(s)» → \(got)")
}
// Without the repair («هەڵمستێنە», changes to a reminder), a near quarter past gives no time either.
check(ReminderParser.parse("bîne bîra min saet heft û çarek nan bixwim", now: now, calendar: calendar)?.date == nil, "a near quarter asks")
// A cry for help with "remind me" in it should ask for Help, but today only sets a reminder.
// The owner left Help as it is (2026-12-22): printed as a known gap, not counted as a failure.
var knownGap = 0
for s in ["فریام کەون بیرم بخەرەوە سەعات پێنج دەرمان بخۆم", "یارمەتیم بدەن بیرم بخەرەوە سەعات شەش", "کەوتووم بیرم بخەرەوە سەعات حەوت دەرمان بخۆم", "بیرم بخەرەوە سەعات پێنج دەرمان بخۆم فریام کەون",
          "فریام کەون بیرم بۆ خەرۆ سەعات پێنج دەرمان بخۆم", "یارمەتیم بدەن بیرم بە خەرەوە سەعات شەش", "کەوتووم بی رم بخەرەوە سەعات حەوت دەرمان بخۆم",
          "Hawar bîne bîra min saet pênc derman bixwim", "Ez ketim bîne bîra min saet heft", "Alîkarî bîne bîra min saet şeş", "Hawar bêne bîra min saet pênc derman bixwim", "Ez ketim bêyî ne bîra min saet heft"] {
    if acts(s) != "help" { knownGap += 1; print("KNOWN GAP Help beside a reminder: «\(s)» → \(acts(s))") }
}
// To help someone is a task.
for s in ["بیرم بخەرەوە سەعات پێنج یارمەتی دایکم بدەم", "Bîne bîra min saet pênc alîkariya diya xwe bikim"] { check(acts(s).hasPrefix("17. 17:00"), "a task: «\(s)» → \(acts(s))") }
// Real calls stay calls, also with a time.
for s in ["پەیوەندی بە براکەم بکە", "تەلەفۆن بۆ دایکم بکە", "زەنگ بۆ بێریڤان لێ بدە", "ئێستا سەعات پێنجە تەلەفۆن بۆ کوڕەکەم بکە", "Telefonî birayê min bike", "Gazî birayê min bike"] {
    check(acts(s) == "call" || acts(s).hasPrefix("command run پەیوەندی"), "a call: «\(s)» → \(acts(s))")
}

// Ordinary speech with known text, from the scored clips in the repo, and what the models wrote for it.
let challenge = URL(filePath: CommandLine.arguments[1]).appending(path: "engine/evals/asr/results/challenge-2026-12-14/outputs.json")
let varieties = (try! JSONSerialization.jsonObject(with: Data(contentsOf: challenge)) as! [String: Any])["varieties"] as! [String: [String: Any]]
let clips = varieties.values.flatMap { $0["clips"] as! [[String: Any]] }
let ordinary = Set(clips.flatMap { [$0["reference"] as! String, $0["prediction"] as! String] }).filter { !$0.isEmpty }.sorted()
check(ordinary.count >= 200, "enough ordinary sentences: \(ordinary.count)")
let clock = ContinuousClock.now
for s in ordinary { _ = SpokenTime.repair("بیرم بخەرەوە سەعات نۆ " + s) }
print("repair takes \((ContinuousClock.now - clock) / ordinary.count) a sentence")
for s in ordinary {
    check(SpokenTime.repair(s) == s, "ordinary speech changed: «\(s)» → «\(SpokenTime.repair(s))»")
    check(ReminderParser.parse(SpokenTime.repair(s)) == nil, "ordinary speech became a reminder: «\(s)»")
    let timed = (s.unicodeScalars.first!.value < 0x0600 ? "saet pênc " : "سەعات پێنج ") + s
    check(ReminderParser.parse(SpokenTime.repair(timed)) == nil, "ordinary speech with a time became a reminder: «\(timed)»")
    if case .run(let m) = matcher.match(SpokenTime.repair(s)) { check(m.spec.id != .setTimer, "ordinary speech set a timer: «\(s)»") }
    // As the title of a reminder with a clear time, nothing in it is a number to repair.
    let latin = s.unicodeScalars.first!.value < 0x0600
    let full = (latin ? "bîne bîra min saet neh " : "بیرم بخەرەوە سەعات نۆ ") + s
    func plain(_ s: String) -> [String] { ReminderParser.words(s).raw }
    check(plain(SpokenTime.repair(full)) == plain(full), "title changed: «\(s)» → «\(SpokenTime.repair(full))»")
}
// The number is missing: an ordinary word after «سەعات» must not become one.
let vocabulary = Set(ordinary.flatMap { ReminderParser.words($0).raw }).sorted()
let taken = vocabulary.filter { word in
    let latin = word.unicodeScalars.first!.value < 0x0600
    let said = latin ? "bîne bîra min saet \(word)" : "بیرم بخەرەوە سەعات \(word)"
    return ReminderParser.number(ReminderParser.words(word).keys[0]) == nil && ReminderParser.words(SpokenTime.repair(said)).raw != ReminderParser.words(said).raw
}
print("ordinary: \(ordinary.count) sentences; \(taken.count) of \(vocabulary.count) words sound like an hour: \(taken.joined(separator: " "))")
print("real speech: passed \(passed), failed \(failed)"); exit(failed == 0 ? 0 : 1)
