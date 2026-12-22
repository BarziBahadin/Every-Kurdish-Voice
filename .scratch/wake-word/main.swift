// Self-check for WakeWord and WakeGate. From the repo root:
// swiftc ios/EveryKurdishVoice/{WakeWord,KurdishText,Calling}.swift .scratch/wake-word/main.swift -o /tmp/wake-check && /tmp/wake-check
import Foundation
var failed = 0, checks = 0
func check(_ ok: Bool, _ what: String) { checks += 1; if !ok { failed += 1; print("FAIL", what) } }

// (text, final, expected command or nil)
let cases: [(String, Bool, String?)] = [
    // What the live Sorani model actually wrote for synthetic Sorani speech (mac-result.json)
    ("برادەر پەیوەندی بە دایکم بکە", true, "پەیوەندی بە دایکم بکە"),
    ("برادەر کاتژمێر چەندە", true, "کاتژمێر چەندە"),
    ("برادەر بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم", true, "بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم"),
    ("ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ", true, nil),
    ("برادەرەکەم دوێنێ هاتە ماڵمان", true, nil),
    // Live partials: a lone last word waits for the next word
    ("برادەر", false, nil),
    ("برادەر", true, ""),
    ("برادەر پەیوەندی", false, "پەیوەندی"),
    // Spelling and spacing the model may produce
    ("برادەربیرم بخەرەوە", false, "بیرم بخەرەوە"),
    ("برا دەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("برادر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("بەرادەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
    ("برادەرە، کاتژمێر چەندە؟", false, "کاتژمێر چەندە"),
    ("برادەری من هات", true, nil),
    ("براكەم هات", true, nil),
    ("برادەرانم هاتن", true, nil),
    ("برادەریم لەگەڵ کرد", true, nil),
    ("ئێمە برادەرین", true, nil),
]
for (text, final, want) in cases {
    let got = WakeWord.command(in: text, final: final)
    check(got == want, "«\(text)» final=\(final) want \(want ?? "nil") got \(got ?? "nil")")
}

// FLEURS Sorani predictions from the live model: no wake word in any of them.
let url = URL(fileURLWithPath: ".scratch/live-sorani/mac-int8.json")
if let data = try? Data(contentsOf: url),
   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
   let clips = json["clips"] as? [[String: Any]] {
    for clip in clips { check(WakeWord.command(in: clip["prediction"] as! String, final: true) == nil, "false wake \(clip["id"]!)") }
} else { check(false, "read FLEURS predictions") }

// Gate: quiet stays shut, sound opens it with 0.6 s pre-roll, 3 s of quiet closes it.
var gate = WakeGate()
let quiet = [Int16](repeating: 0, count: 1600), loud = [Int16](repeating: 3000, count: 1600)
for _ in 0..<20 { check(gate.push(quiet).feed.isEmpty, "quiet passes") }
let opened = gate.push(loud)
check(gate.open && opened.feed.reduce(0) { $0 + $1.count } >= WakeGate.preRollLimit, "pre-roll on open")
for _ in 0..<29 { check(gate.push(quiet).end == nil, "closes before 3 s of quiet") }
check(gate.push(quiet).end != nil && !gate.open, "closes after 3 s of quiet")

/// A pretend room and speech model. Every word is 0.4 s of sound that carries the word's number, so the model writes a
/// word only when all of it reached the same pass, 0.5 s late, as the real one does. Requests go where the app sends them.
@MainActor final class Room {
    var gate = WakeGate()
    var noise: Int16 = 0  // steady noise between and under the words
    var asked = false
    var voice = false  // the app is speaking
    var requests: [WakeGate.Request] = []
    var act: @MainActor (WakeGate.Request) async -> Void = { _ in }
    var passes = 0, longest = 0, time = 0.0, answeredAt = 0.0
    private var words: [String] = []
    private var pass: [Int]?

    func say(_ text: String) async {
        for word in text.split(separator: " ") {
            words.append(String(word))
            for _ in 0..<4 { await hear(Int16(3000 + words.count)) }
        }
    }
    func wait(_ seconds: Double) async { for _ in 0..<Int((seconds * 10).rounded()) { await hear(noise) } }

    private func written(_ blocks: ArraySlice<Int>) -> String {
        var count: [Int: Int] = [:]
        for block in blocks where block > 3000 { count[block, default: 0] += 1 }
        return count.filter { $0.value == 4 }.keys.sorted().map { words[$0 - 3001] }.joined(separator: " ")
    }
    private func feed(_ blocks: [[Int16]]) {
        guard !blocks.isEmpty else { return }
        if pass == nil { pass = []; passes += 1 }
        for block in blocks {
            pass!.append(Int(block[0]))
            let text = written(pass!.dropLast(5))
            gate.heard(text, samples: block.count)
            if text.isEmpty { gate.heard(text, samples: block.count) }  // both racing streams report until the first word
        }
        longest = max(longest, pass!.count)
    }
    private func hear(_ level: Int16) async {
        time += 0.1
        if voice { gate.deafen(); pass = nil; return }
        let step = gate.push([Int16](repeating: level, count: 1600), asked: asked)
        feed(step.feed)
        guard let end = step.end else { return }
        let request = end.request(final: written(pass![...]), asked: asked)
        pass = nil
        if let request {
            requests.append(request)
            answeredAt = time
            gate.deafen()
            await act(request)
        } else { feed(step.next) }
    }
}
let mum = "پەیوەندی بە دایکم بکە"
func talk(_ words: Int) -> String { (0..<words).map { ["ئەمڕۆ", "هەوا", "زۆر", "خۆشە", "و", "دەچین", "بۆ", "بازاڕ"][$0 % 8] }.joined(separator: " ") }

await Task { @MainActor in
    do {  // a quiet room
        let room = Room()
        await room.wait(2); await room.say("برادەر " + mum); await room.wait(2.9)
        check(room.requests.isEmpty, "answers only after 3 s of quiet")
        await room.wait(10); check(room.requests == [.command(mum)], "quiet room: \(room.requests)")
    }
    do {  // steady noise: it is never quiet, so the words standing still end the command
        let room = Room(); room.noise = 800
        await room.wait(30); await room.say("برادەر " + mum); let said = room.time; await room.wait(30)
        check(room.requests == [.command(mum)], "steady noise: \(room.requests)")
        check((3...5).contains(room.answeredAt - said), "steady noise: answered after \(room.answeredAt - said) s")
        check(room.longest <= 210, "a pass in steady noise lasted \(room.longest) blocks")
    }
    do {  // a TV that never stops
        let room = Room(); room.noise = 800
        await room.say(talk(60)); await room.say("برادەر " + mum); let said = room.time; await room.say(talk(100))
        guard case .command(let command)? = room.requests.first else { return check(false, "a TV drowns the wake word") }
        check(room.requests.count == 1 && command.hasPrefix(mum) && room.answeredAt - said < 13, "TV: \(room.requests), \(room.answeredAt - said) s")
    }
    for noise in [Int16(0), 800] {  // pauses of an older speaker
        let room = Room(); room.noise = noise
        await room.wait(1); await room.say("برادەر"); await room.wait(2.5); await room.say("پەیوەندی بە"); await room.wait(2.5)
        await room.say("دایکم بکە"); await room.wait(8)
        check(room.requests == [.command(mum)], "2.5 s pauses, noise \(noise): \(room.requests)")
    }
    // A wake word anywhere around the 20 s cut, whole and answered once.
    for lead in 40...56 {
        for part in 0..<4 {
            let room = Room(); room.noise = 800
            await room.wait(Double(part) / 10); await room.say(talk(lead)); await room.say("برادەر " + mum); await room.wait(12)
            check(room.requests == [.command(mum)], "wake word \(lead) words and 0.\(part) s in: \(room.requests)")
            check(room.passes > 1, "no cut in \(room.time) s")
        }
    }
    do {  // a long sentence: the 20 s limit doesn't cut a command that has begun
        let room = Room(); let long = "بیرم بخەرەوە " + talk(20)
        await room.say(talk(42)); await room.say("برادەر " + long); await room.wait(8)
        check(room.requests == [.command(long)], "long sentence: \(room.requests)")
    }
    do {  // one answer for each wake word
        let room = Room(); room.noise = 800
        for _ in 0..<2 { await room.say("برادەر یارمەتی"); await room.wait(8) }
        check(room.requests == [.command("یارمەتی"), .command("یارمەتی")], "twice: \(room.requests)")
    }
    do {  // the name alone, or the friend in a story, asks for nothing
        let room = Room()
        for text in ["برادەر", "برادەرەکەم دوێنێ هات", "بەڵێ", "نەخێر"] { await room.say(text); await room.wait(5) }
        check(room.requests.isEmpty, "nothing asked: \(room.requests)")
    }

    // An open yes/no question.
    for (text, want) in [("بەڵێ", WakeGate.Request.answer("بەڵێ")), ("نەخێر", .answer("نەخێر")), ("نا", .answer("نا")), ("ئەرێ", .answer("ئەرێ")),
                         ("erê", .answer("erê")), ("نا سوپاس", .answer("نا سوپاس")), ("بەڵێ پەیوەندی بکە", .answer("بەڵێ پەیوەندی بکە")),
                         ("برادەر بەڵێ", .command("بەڵێ"))] {
        for noise in [Int16(0), 800] {
            let room = Room(); room.noise = noise; room.asked = true
            await room.wait(1.2); await room.say(text); await room.wait(6)
            check(room.requests == [want], "«\(text)» with noise \(noise): \(room.requests)")
        }
    }
    let ordinary = ["ئەمڕۆ هەوا زۆر خۆشە", "یارمەتی", "یارمەتیم بدە", "هاوار", "فریام کەون", "١١٢", "بەڵێ دەزانم", "بەڵێ وایە بەڵام نایەم", "ئەرێ بۆ",
                    "ئەرێ تۆ لە کوێیت", "باشە بۆ", "باشە دواتر دێم", "باشە وەرە", "نا بابە ئەوە چییە", "نا ئەو کەسە نییە", "نەخێر ئێمە دوێنێ چووین",
                    "ها", "هە هە هە", "ئا", "ئێ", "تەواو بوو", "وەرە بەسە", "پەیوەندی بە دایکم بکە", "چا بخۆوە", "کاتژمێر چەندە", "دایکم هات",
                    "بەڵێ بەڵێ من لە ماڵم", "سوپاس", "ez baş im", "erê tu çawa yî",
                    "باشە", "تەواو", "تەمام", "باشە بەڵێ", "baş", "temam", "ok", "okay", "yes"]  // "fine", "done": said to someone in the room all day
    for text in ordinary {
        for noise in [Int16(0), 800] {
            let room = Room(); room.noise = noise; room.asked = true
            await room.wait(1.2); await room.say(text); await room.wait(6)
            check(room.requests.isEmpty, "room speech «\(text)» answered: \(room.requests)")
        }
    }
    for lead in 40...56 {  // a long talk that ends in «بەڵێ», also when the cut leaves only that word in the new pass
        let room = Room(); room.asked = true; room.noise = 800
        await room.say(talk(lead) + " بەڵێ"); await room.wait(8)
        check(room.requests.isEmpty, "talk of \(lead) words and «بەڵێ»: \(room.requests)")
    }
    do {  // «بەڵێ» said before the question isn't its answer
        let room = Room()
        await room.wait(1); await room.say("بەڵێ"); await room.wait(1); room.asked = true; await room.wait(5)
        check(room.requests.isEmpty, "yes before the question")
    }
    do {  // the app's own question says «بەڵێ» and names people; its last sound still echoes in the room
        let room = Room(); room.asked = true
        room.voice = true; await room.say("پەیوەندی بە برادەر بکەم بڵێ بەڵێ"); room.voice = false
        await room.say(""); await room.wait(6); check(room.requests.isEmpty, "own voice: \(room.requests)")
        await room.say("بەڵێ"); await room.wait(4); check(room.requests == [.answer("بەڵێ")], "a yes after the app spoke")
    }
    do {  // a talk already going on when the app stops speaking
        let room = Room(); room.asked = true; room.noise = 800
        room.voice = true; await room.say(talk(5)); room.voice = false; await room.say("ئەوە بەڵێ"); await room.wait(6)
        check(room.requests.isEmpty, "the end of someone's sentence: \(room.requests)")
    }

    // The whole way to the phone. Nothing is dialled: `opener` only writes the link down.
    @MainActor func phone() -> (Room, Calling, () -> [String]) {
        let room = Room(), calling = Calling()
        final class Log { var links: [String] = [] }
        let log = Log()
        calling.book = FamilyBook(emergency: Person(name: "ڕێبین", phone: "0750111"))
        calling.opener = { url, _ in log.links.append(url.absoluteString) }
        room.act = { request in
            let heard = "\(room.time)"
            _ = await calling.receive(request.text, recording: heard)
            calling.placeCall()
            room.asked = calling.awaitingYes
        }
        return (room, calling, { log.links })
    }
    do {  // a drama that shouts for help
        let (room, calling, links) = phone(); room.noise = 800
        for _ in 0..<3 { await room.say("یارمەتی یارمەتی"); await room.wait(6) }
        check(!calling.waiting && links().isEmpty, "a drama asks or calls")
        await room.say("برادەر یارمەتی"); await room.wait(6); check(calling.askingHelp && links().isEmpty, "Help asks first")
        for text in ["یارمەتی", "یارمەتی یارمەتی", "یارمەتیم بدە"] + ordinary { await room.say(text); await room.wait(6) }
        check(calling.askingHelp && links().isEmpty, "a drama answers the Help question: \(links())")
        await room.say("برادەر یارمەتی"); await room.wait(6); check(links() == ["tel:0750111"], "«برادەر یارمەتی» again calls: \(links())")
    }
    do {  // people on a loud TV talk on after «برادەر یارمەتی»: the question opens, and their words answer nothing
        let (room, calling, links) = phone(); room.noise = 800
        await room.say(talk(20) + " برادەر یارمەتی " + talk(120)); check(calling.askingHelp && links().isEmpty, "Help over a TV: \(room.requests)")
    }
    for (text, want) in [("بەڵێ", ["tel:0750111"]), ("نەخێر", [])] {
        let (room, calling, links) = phone()
        await room.say("برادەر یارمەتی"); await room.wait(5); await room.say(text); await room.wait(5)
        check(links() == want && !calling.waiting, "Help, then «\(text)»: \(links())")
    }
    do {  // a question from a minute ago takes no answer from the room
        let (room, calling, links) = phone(); var now = ContinuousClock.now
        calling.now = { now }
        await room.say("برادەر یارمەتی"); await room.wait(5); now += .seconds(61); room.asked = calling.awaitingYes
        await room.say("بەڵێ"); await room.wait(5); check(room.requests.count == 1 && links().isEmpty, "late yes from the room")
    }
}.value

// Cost of the gate on 60 s of audio.
let start = Date()
var g = WakeGate()
for _ in 0..<600 { _ = g.push(quiet) }
print(String(format: "gate: %.2f ms CPU per 60 s of quiet audio", Date().timeIntervalSince(start) * 1000))
print(failed == 0 ? "ALL PASS (\(checks) checks)" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
