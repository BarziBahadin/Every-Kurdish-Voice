// Checks for CommandMatcher: ./run-tests.sh
import Foundation

var failed = 0, passed = 0
func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL", what) } }

let open = ["بکەرەوە", "ڤەکە", "veke"]
let specs = [
    CommandSpec(id: .openWhatsApp, title: "واتساپ", slots: [["واتساپ", "whatsapp"], open]),
    CommandSpec(id: .openCamera, title: "کامێرا", slots: [["کامێرا", "kamera"], open]),
    CommandSpec(id: .openViber, title: "ڤایبەر", slots: [["ڤایبەر", "viber"], open]),
    CommandSpec(id: .openFacebook, title: "فەیسبووک", slots: [["فەیسبووک", "facebook"], open]),
    CommandSpec(id: .sunrise, title: "خۆرهەڵاتن", slots: [["کەی", "kengî"], ["خۆر هەڵدێت", "roj hiltê"]]),
    CommandSpec(id: .sunset, title: "خۆرئاوابوون", slots: [["کەی", "kengî"], ["خۆر ئاوا دەبێت", "roj diçe ava"]]),
    CommandSpec(id: .writeNote, title: "تێبینی", slots: [["تێبینی", "nîşe"], ["بنووسە", "binivîse"]], takesRest: true),
    CommandSpec(id: .clearList, title: "لیست بسڕەوە", slots: [["لیست", "lîste"], ["بسڕەوە", "jê bibe"]], careful: true),
    CommandSpec(id: .showList, title: "لیست", slots: [["لیست", "lîste"], ["پیشان بدە", "nîşan bide"]]),
    CommandSpec(id: .month, title: "مانگ", slots: [["چ مانگێکە", "kîjan meh e"]]),
]
let matcher = CommandMatcher(specs: specs)

func ran(_ text: String, _ m: CommandMatcher = matcher) -> CommandMatch? {
    if case .run(let match) = m.match(text) { return match }
    return nil
}
func offered(_ text: String, _ m: CommandMatcher = matcher) -> [CommandMatch] {
    if case .choose(let list) = m.match(text) { return list }
    return []
}
func runs(_ text: String, _ id: VoiceCommandID) { check(ran(text)?.spec.id == id, "\(text) → \(id), got \(matcher.match(text).short)") }
func nothing(_ text: String) { check(matcher.match(text).short == "none", "\(text) → none, got \(matcher.match(text).short)") }
extension CommandResult {
    var short: String {
        switch self {
        case .run(let m): "run \(m.spec.title) \(m.score) rest «\(m.rest)»"
        case .choose(let l): "choose " + l.map { "\($0.spec.title) \($0.score)" }.joined(separator: ", ")
        case .none: "none"
        }
    }
}

// Said exactly, in both scripts
runs("واتساپ بکەرەوە", .openWhatsApp)
runs("Kamera veke", .openCamera)

// Keyboard look-alikes, punctuation, capitals
runs("واتساپ بكەرەوە!", .openWhatsApp)
runs("KAMERA, VEKE.", .openCamera)
// Wrong letters the models write
runs("واتساب بکەرەوە", .openWhatsApp)
runs("کامیرا بکەروە", .openCamera)
runs("ڤایبەر بکەڕەوە", .openViber)
runs("camera veke", .openCamera)
runs("nişe binîvise şîr bikire", .writeNote)
// Any order
runs("veke kamera", .openCamera)
runs("بکەرەوە کامێرا", .openCamera)
// One word split, two joined
runs("وات ساپ بکەرەوە", .openWhatsApp)
runs("فەیس بووک بکە رەوە", .openFacebook)
runs("کامێرابکەرەوە", .openCamera)
runs("چ مانگێ کە", .month)
// Endings
runs("کامێراکە بکەرەوە", .openCamera)
runs("لیستەکەم پیشان بدە", .showList)
runs("lîsteya min nîşan bide", .showList)
// A slot of several words; one word decides between two commands
runs("کەی خۆر هەڵدێت؟", .sunrise)
runs("کەی خۆر ئاوا دەبێت؟", .sunset)
runs("roj diçe ava kengî", .sunset)
// Rest: the free words, in order, as said
check(ran("تێبینییەک بنووسە سبەی دکتۆرم هەیە")?.rest == "سبەی دکتۆرم هەیە", "rest after")
check(ran("سبەی سەعات 7:30 دکتۆر تێبینی بنووسە")?.rest == "سبەی سەعات 7:30 دکتۆر", "rest before, with a clock time")
check(ran("Nîşe binivîse Şîr û Nan bikire")?.rest == "Şîr û Nan bikire", "rest keeps capitals")
check(ran("کامێراکەم بکەرەوە")?.rest == "", "an ending is not rest")
// Every slot must be heard
nothing("بکەرەوە")
nothing("کامێرا")
nothing("لیست")
// Ordinary sentences, even with a command's words inside
nothing("ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ")
nothing("دوێنێ لەگەڵ براکەم کامێرایەکی نوێم کڕی و ماڵەوە دەرگاکەم بکەرەوە گوت")
nothing("ez îro çûm bazarê û min nan û penîr kirî")
nothing("مانگی داهاتوو دەچین بۆ هەولێر")
nothing("")
nothing("؟!")
// Free words: the command's own words must be close, and at one end of the sentence
check(ran("تابلۆی بنوێنە سبەی دکتۆرم هەیە") == nil, "free words need a close match")
nothing("مامۆستا گوتی تێبینی لەسەر دەفتەرەکە بنووسە و بیهێنەوە بۆ قوتابخانە")
// Long dictation
let long = Array(repeating: "ئەمڕۆ چووم بۆ بازاڕ و نانم کڕی", count: 12).joined(separator: " ")
nothing(long + " کامێرا بکەرەوە")
check(ran("تێبینی بنووسە " + long)?.rest == long, "a long note is still a note")
// Not sure: up to three, best first
let unsure = offered("ایبەر بکەرەوە")
check(unsure.isEmpty || unsure.first?.spec.id == .openViber, "best first")
let twins = CommandMatcher(specs: ["شیرین", "شیرێن", "شیلین", "شیڕین"].enumerated().map { i, word in
    CommandSpec(id: nil, title: "\(i)", slots: [[word], open], canonical: word)
})
check(offered("شیرین بکەرەوە", twins).count == 3, "alike commands are offered, three at most")
check(offered("شیرین بکەرەوە", twins).first?.spec.canonical == "شیرین", "the exact one comes first")
// Two specs of one command are not rivals
let double = CommandMatcher(specs: [CommandSpec(id: .month, title: "", slots: [["چ مانگێکە"]]),
                                    CommandSpec(id: .month, title: "", slots: [["مانگێکە"], ["چ"]])])
check(ran("چ مانگێکە", double)?.spec.id == .month, "two specs, one command")
// The longer command wins when the shorter one is part of it
let nested = CommandMatcher(specs: [CommandSpec(id: .dialPad, title: "", slots: [["ژمارە"], ["پیشان بدە"]]),
                                    CommandSpec(id: .emergencyNumbers, title: "", slots: [["ژمارە"], ["فریاکەوتن"], ["پیشان بدە"]])])
check(ran("ژمارەکانی فریاکەوتن پیشان بدە", nested)?.spec.id == .emergencyNumbers, "longer wins")
check(ran("ژمارەکان پیشان بدە", nested)?.spec.id == .dialPad, "shorter alone")
// Free words don't swallow a command that explains them, even when that one was misheard a little
let places = CommandMatcher(specs: [CommandSpec(id: .goTo, title: "", slots: [["من ببە", "بمگەیەنە"]], takesRest: true),
                                    CommandSpec(id: .goHome, title: "", slots: [["ماڵەوە"], ["من ببە", "بمگەیەنە"]])])
check(ran("ماڵەشوە بمگەیەنە", places)?.spec.id == .goHome, "home, with a wrong letter, is not a place name")
check(ran("هەولێر بمگەیەنە", places)?.rest == "هەولێر", "a real place name still goes to the place")
// "I'm not well" heard halfway to "I'm fine" must not be sent without asking which
let health = CommandMatcher(specs: [CommandSpec(id: .sendFine, title: "", slots: [["بڵێ"], ["چاکم"]], takesRest: true, careful: true),
                                    CommandSpec(id: .sendUnwell, title: "", slots: [["بڵێ"], ["چاک نیم"]], takesRest: true, careful: true)])
check(offered("بڵێ چاک یم", health).count == 2, "fine or not well: ask, got \(health.match("بڵێ چاک یم").short)")
check(ran("بڵێ چاک نیم", health)?.spec.id == .sendUnwell, "not well, said clearly")
// The free words of a message are a name, perhaps "on WhatsApp": a long sentence is never a message
let location = CommandMatcher(specs: [CommandSpec(id: .sendLocation, title: "", slots: [["شوێنەکەم", "جێگاکەم"], ["بنێرە", "کیانە"]], takesRest: true, careful: true)])
check(ran("شوێنەکەم بۆ کوڕە گەورەکەم لە واتساپ بنێرە", location)?.rest == "بۆ کوڕە گەورەکەم لە واتساپ", "a name and WhatsApp, five words, are fine")
check(location.match("شوێنەکەم بۆ هەموو هاوڕێ و خزمەکانی ئێمە لە هەولێر بنێرە").short == "none", "a long rest is not a name")
// Weak slot words around a long sentence are chance, also when the rest may be long
nothing("تابینی " + "ئەمڕۆ چووم بۆ بازاڕ و نانم کڕی" + " بنوێنە")
// One slot heard well doesn't make up for another that is mostly wrong: "what date is it" is not "what do I have today"
let day = CommandMatcher(specs: [CommandSpec(id: .today, title: "", slots: [["ئەمڕۆ"], ["چیم هەیە", "چی هەیە"]])])
check(ran("ئەمڕۆ چەندە؟", day) == nil, "a slot that is mostly wrong never runs")
check(ran("ئەمڕۆ چیم هەیە؟", day) != nil, "the real question runs")
// A negated verb is the opposite, never the command, however close the letters are
let verbs = CommandMatcher(specs: [
    CommandSpec(id: .tookMedicine, title: "", slots: [["دەرمان", "min dermanê xwe"], ["خوارد", "خواردم", "xwar"]], careful: true),
    CommandSpec(id: .drankWater, title: "", slots: [["ئاو", "av"], ["خواردەوە", "خواردمەوە", "vexwar"]]),
    CommandSpec(id: .openCamera, title: "", slots: [["کامێرا", "kamera"], open]),
    CommandSpec(id: .sendArrived, title: "", slots: [["بڵێ", "bêje"], ["گەیشتم", "gihîştim", "ez gihîştim"]], takesRest: true, careful: true),
    CommandSpec(id: .wakeMe, title: "", slots: [["هەڵمبستێنە", "min şiyar bike"]], takesRest: true),
    CommandSpec(id: .showNotes, title: "", slots: [["ناوەکان", "navnîşan"], ["پیشان بدە", "nîşan bide"]]),
    CommandSpec(id: .nearMosque, title: "", slots: [["نزیکترین", "nêzîktirîn"], ["مزگەوت", "mizgeft"]]),
    CommandSpec(id: .nearHospital, title: "", slots: [["نزیکترین", "nêzîktirîn"], ["نەخۆشخانە", "nexweşxane"]]),
])
for text in ["min dermanê xwe nexwar", "دەرمانم نەخوارد", "دەرمانەکەم نەمخوارد", "ئاوم نەخواردەوە", "ئاوم نەمخواردەوە", "min av venexwar", "min av nevexwar",
             "کامێرا مەکەرەوە", "کامێرا مەیکەرەوە", "کامێرا نەکەرەوە", "kamera veneke", "کامێرا ڤەنەکە", "بڵێ نەگەیشتم", "bêje ez negihîştim",
             "سەعات ٧ هەڵمەستێنە", "هەڵممەستێنە", "min şiyar neke", "saet 7 min şiyar meke",
             "دەرمانم نەرخوارد", "دەرمانمنەخوارد", "ئاوم نەخوادەوە", "ناوەکان پیشان مەدە", "navnîşan nîşan nede"] {
    nothingIn(verbs, text)
}
func nothingIn(_ m: CommandMatcher, _ text: String) { check(m.match(text).short == "none", "negated: \(text) → none, got \(m.match(text).short)") }
for (text, id) in [("min dermanê xwe xwar", VoiceCommandID.tookMedicine), ("ئاوم خواردەوە", .drankWater), ("min av vexwar", .drankWater), ("kamera veke", .openCamera),
                   ("bêje ez gihîştim", .sendArrived), ("هەڵمبستێنە", .wakeMe), ("ناوەکان پیشان بدە", .showNotes), ("navnîşan nîşan bide", .showNotes),
                   ("نزیکترین مزگەوت", .nearMosque), ("نزیکترین مەزگەوت", .nearMosque), ("نزیکترین نەخۆشخانە", .nearHospital), ("نزیکترین نەخشخانە", .nearHospital),
                   ("nêzîktirîn nexweşxane", .nearHospital), ("nêzîktirîn nexweşxana", .nearHospital)] {
    check(ran(text, verbs)?.spec.id == id, "not negated: \(text) → \(id), got \(verbs.match(text).short)")
}
// The same with the negation written as its own word, right before the verb
for text in ["دەرمانم نە خوارد", "ئاوم نە خواردەوە", "bêje ez ne gihîştim", "min av ne vexwar", "کامێرا مە کەرەوە", "بڵێ نە گەیشتم", "min şiyar ne bike", "ناوەکان پیشان مە دە"] {
    nothingIn(verbs, text)
}
// «نە» first means "no" when something else of the command follows it, and a verb ending in «نە» may be split
check(ran("نە کامێرا بکەرەوە", verbs)?.spec.id == .openCamera, "no, open the camera")
check(ran("هەڵمبستێ نە", verbs)?.spec.id == .wakeMe, "a split ending is not a negation")
// A negation word of its own is ordinary leftover
check(ran("نەخێر کامێراکە بکەرەوە، نا", verbs)?.rest == "نەخێر نا" || offered("نەخێر کامێراکە بکەرەوە، نا", verbs).first?.spec.id == .openCamera, "نەخێر and نا are leftover")
check(ran("na kamera veke", verbs)?.rest == "na", "na is leftover")
// Deleting needs a closer match than opening, for the same kind of mistake
let pair = { (careful: Bool) in CommandMatcher(specs: [CommandSpec(id: .clearList, title: "", slots: [["لیست"], ["بسڕەوە"]], careful: careful)]) }
check(ran("لیست بسڕەوە", pair(true)) != nil, "careful, said well")
check(ran("لست بصحەوە", pair(false)) != nil && ran("لست بصحەوە", pair(true)) == nil, "careful needs a closer match")
check(CommandMatcher(specs: []).match("کامێرا").short == "none", "no commands")

// MARK: Size: build and match time, and whether the candidate cut loses what comparing every command finds
func syntheticSpecs(_ count: Int) -> [CommandSpec] {
    var random = SeededRandom(count)
    let sounds = Array("بپتجچخدرزژسشفڤقکگلمنهڕڵ"), vowels = Array("اەێۆی")
    func word() -> String {
        (0..<Int.random(in: 2...3, using: &random)).map { _ in
            "\(sounds.randomElement(using: &random)!)\(vowels.randomElement(using: &random)!)" }.joined() + String(sounds.randomElement(using: &random)!)
    }
    let verbs = (0..<max(8, count / 25)).map { _ in [word(), word()] }  // one verb serves about 25 commands
    return (0..<count).map { i in CommandSpec(id: nil, title: "\(i)", slots: [[word(), word()], verbs.randomElement(using: &random)!]) }
}
let errors = ErrorModel(CommandLine.arguments[1] + "/confusions.tsv")
let clock = ContinuousClock()
func ms(_ d: Duration) -> Double { Double(d.components.attoseconds) / 1e15 + Double(d.components.seconds) * 1e3 }
print("commands  letters   build ms  match ms (median, slowest of 400 at 24% letter errors)")
for count in [100, 1_000, 10_000] {
    let specs = syntheticSpecs(count)
    var m: CommandMatcher!
    let build = ms(clock.measure { m = CommandMatcher(specs: specs) })
    var random = SeededRandom(7), times: [Double] = []
    var everything = m!
    everything.limits.candidates = count
    var found = 0, kept = 0, acted = 0, actedSame = 0
    for k in 0..<400 {
        let spec = specs.randomElement(using: &random)!
        let text = errors.corrupt(spec.slots.map { $0.randomElement(using: &random)! }.joined(separator: " "), 0.24, &random)
        times.append(ms(clock.measure { _ = m.match(text) }))
        // Brute force on 10,000 commands is slow: 100 phrases are enough there.
        guard count < 10_000 || k < 100 else { continue }
        let all = everything.match(text), cut = m.match(text)
        guard let best = all.first else { continue }
        found += 1
        kept += cut.first == best ? 1 : 0
        if case .run(let a) = all {
            acted += 1
            if case .run(let b) = cut, a.spec.title == b.spec.title { actedSame += 1 }
        }
    }
    times.sort()
    let letters = specs.reduce(0) { $0 + $1.slots.joined().reduce(0) { $0 + $1.count } }
    print(String(format: "%8d %8d %10.1f %9.3f %7.3f   same best as brute force: %d/%d, same one run: %d/%d", count, letters, build, times[200], times[399], kept, found, actedSame, acted))
    // The real list is about 130 commands; 10,000 is only there for the timing.
    if count <= 1_000 { check(Double(kept) >= 0.99 * Double(found), "the cut keeps the best command, \(count) commands") }
}
extension CommandResult {
    var first: String? {
        switch self {
        case .run(let m): m.spec.title
        case .choose(let l): l.first?.spec.title
        case .none: nil
        }
    }
}

print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
