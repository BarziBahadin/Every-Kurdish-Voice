import Foundation

/// Repairs what the speech model gets wrong in reminder and timer requests, before anything reads them:
/// «بیرم پخەرەوە دەدەقەیتر نان بخۆم» → «بیرم بخەرەوە دە دەقەی تر نان بخۆم».
/// It changes nothing unless it hears "remind me", or a timer together with a length of time, so dictation stays as said.
/// The sentences it was made from: .scratch/voice-commands/real/.
enum SpokenTime {
    private static let reminders: [(String, String)] = [
        ("بیرم", "بخەرەوە"), ("بیرم", "بخەرۆ"), ("بیرم", "بخەوە"), ("بیرم", "بهێنەرەوە"),
        ("یادم", "بخەرەوە"), ("یادم", "بخەرۆ"), ("ئاگادارم", "بکەرەوە"), ("ئاگادارم", "بکەرۆ"),
    ]
    private static let units = ["خولەک", "دەقە", "دەقیقە", "سەعات"]
    private static let numbers = ["یەک", "دوو", "سێ", "چوار", "پێنج", "شەش", "حەوت", "هەشت", "نۆ", "دە", "یازدە", "یانزە", "دوازدە", "دوانزە",
                                  "پازدە", "بیست", "سی", "چل", "پەنجا", "نیو"].sorted { $0.count > $1.count }

    /// Stop, cancel, how much is left, don't: not a new timer.
    private static let otherwise = ["وەست", "ڕاگر", "راگر", "کوژ", "لابە", "لادە", "بسڕ", "بسر", "ماوە", "چەند", "مەنێ", "مەنی"]

    static func repair(_ text: String) -> String {
        // The Help rules skip a reminder, so writing «بیرم بخەرەوە» right would hide a cry for help beside it.
        if CallMatcher.asksForHelp(text) { return text }
        let words = ReminderParser.written(KurdishText.letters(text)).split { $0.isWhitespace || ($0.isPunctuation && $0 != ":") }.map(String.init)
        if let asked = remindMe(words) { return finished(asked) }
        guard let i = words.firstIndex(where: isTimer) else {
            guard ReminderParser.parse(text) != nil || ReminderCommand.parse(text) != nil else { return text }
            let fixed = numbers(in: clocks(in: words))
            return fixed == words ? text : fixed.joined(separator: " ")
        }
        var (fixed, found) = times(numbers(in: words, timer: true))
        guard found, let at = fixed.firstIndex(of: words[i]) else { return text }
        fixed[at] = "تایمەر"
        // A timer with a length of time is clear without "set", and that verb is often misheard.
        if !words.contains(where: { word in otherwise.contains { word.contains($0) } }) { fixed.append("دابنێ") }
        return fixed.joined(separator: " ")
    }

    /// A reminder request with its times written right.
    private static func finished(_ asked: [String]) -> String { times(numbers(in: clocks(in: asked))).words.joined(separator: " ") }

    // MARK: Misheard "remind me"

    /// Compared without spaces, because the models also split and join words.
    private static let requests = [["بیرم", "بخەرەوە"], ["یادم", "بخەرەوە"], ["ئاگادارم", "بکەرەوە"], ["بینە", "بیرا", "من"], ["bîne", "bîra", "min"], ["bîra", "min", "bîne"]]
    /// Sounds like a request and is none: I thought, remembered, forgot; it reminded me; don't remind me; bring it to me.
    private static let noRequest = [
        "بیرم کردەوە", "بیرم کردوە", "بیرم کردووەتەوە", "بیرم لێ کردەوە", "بیرم هاتەوە", "بیرم دێتەوە", "بیرم کەوتەوە", "بیرم دەکەوێتەوە", "بیرم چووەوە", "بیرم چوو",
        "بیرم خستەوە", "بیرم خستمەوە", "بیرم دەخاتەوە", "بیرم مەخەرەوە", "بیرم نەخەرەوە", "یادم کردەوە", "یادم هاتەوە", "یادم مەخەرەوە", "ئاگادارم مەکەرەوە", "ئاگادارم کردەوە", "سەرم بخەرەوە",
        "mebîne bîra min", "nebîne bîra min", "neyne bîra min", "tîne bîra min", "dîne bîra min", "bînim bîra min", "hate bîra min", "tê bîra min", "anî bîra min", "bîne ber min", "bîne bi min", "bîne birayê min",
    ].map { $0.filter { $0 != " " } }

    /// The words with «بیرم بخەرەوە» written right, or nil when nobody asked for a reminder.
    private static func remindMe(_ words: [String]) -> [String]? {
        guard words.count <= 60 else { return nil }  // shortcut: a longer text is dictation; the parser still finds an exact request
        let words = unglued(words)
        func fixed(_ range: Range<Int>, _ request: [String]) -> [String] { Array(words[..<range.lowerBound] + request + words[range.upperBound...]) }
        var near: [(range: Range<Int>, request: [String], cost: Double)] = [], denied: Set<Int> = []
        for start in words.indices {
            for end in start + 1..<min(start + 6, words.count + 1) {
                let said = words[start..<end].joined().lowercased()
                guard (7...18).contains(said.count) else { continue }
                let latin = isLatin(said)
                let request = requests.filter { isLatin($0[0]) == latin }.map { (start..<end, $0, misheard(said, as: $0.joined())) }.min { $0.2 < $1.2 }!
                if request.2 == 0 { return fixed(request.0, request.1) }
                if request.2 < 0.3 { near.append(request) }
                if let other = noRequest.filter({ isLatin($0) == latin && abs($0.count - said.count) <= 2 }).map({ misheard(said, as: $0) }).min(), other <= 0.1, other < request.2 { denied.formUnion(start..<end) }
            }
        }
        // A few words more or less around «بیرم مەخەرەوە» are still "don't remind me".
        near.removeAll { !denied.isDisjoint(with: $0.range) }
        var best = near.min { $0.cost < $1.cost }
        // "Bêyî ne bîra min": the whole of it, not only "ne bîra min".
        if let least = best?.cost, least > 0.1 { best = near.filter { $0.cost <= least + 0.05 }.max { ($0.range.count, $1.cost) < ($1.range.count, $0.cost) } }
        if let best, best.cost <= 0.1 { return fixed(best.range, best.request) }
        for i in words.indices.dropLast() where !["مە", "نە"].contains(where: words[i + 1].hasPrefix) {  // "don't remind me"
            for (first, second) in reminders where distance(words[i], first) <= 1 && distance(words[i], first) + distance(words[i + 1], second) <= 2 {
                return fixed(i..<i + 2, [first, first == "ئاگادارم" ? "بکەرەوە" : "بخەرەوە"])
            }
        }
        // Less alike: only with a time. "birayê min" (my brother) is nearer to "bîra min" than any Sorani word is to «بیرم بخەرەوە».
        guard let best, best.cost <= (isLatin(best.request[0]) ? 0.17 : 0.3), ReminderCommand.parse(words.joined(separator: " ")) == nil else { return nil }
        let asked = fixed(best.range, best.request)
        let timed = clocks(in: asked).contains { word in
            let key = ReminderParser.words(word).keys.first ?? ""
            return ReminderParser.clockMarkers.contains(key) || ReminderParser.unitSeconds(key) != nil
        }
        return timed || ReminderParser.parse(finished(asked))?.date != nil ? asked : nil
    }

    /// «ئێوارەبیرم بخەرەوە», «بیرم بخەرەوەکراسەکەم»: the request joined to the word beside it.
    private static func unglued(_ words: [String]) -> [String] {
        var out: [String] = []
        for (i, word) in words.enumerated() {
            if let first = ["بیرم", "یادم"].first(where: { word.hasSuffix($0) && word.count >= $0.count + 2 }), word != "لەبیرم", i + 1 < words.count, misheard(words[i + 1], as: "بخەرەوە") <= 0.3 {
                out += [String(word.dropLast(first.count)), first]
            } else if let last = ["بخەرەوە", "بکەرەوە"].first(where: { word.hasPrefix($0) && word.count >= $0.count + 3 }), let before = out.last, ["بیرم", "یادم", "ئاگادارم"].contains(before) {
                out += [last, String(word.dropFirst(last.count))]
            } else { out.append(word) }
        }
        return out
    }

    // MARK: Misheard clock words

    private static let quarters = ["چارەک", "çaryek"]
    private static let lengths = ["خولەک", "خولەکی", "دەقە", "دەقەی", "دەقیقە", "دەقیقەی", "سەعات", "سەعاتی", "deqe", "deqeyan", "deqeyên", "deqîqe", "deqîqeyan", "saet", "saetê", "saetan", "saetên"]
    /// Real words that begin with a half or sound like a quarter: noon, midnight, between, butter, a tea.
    private static let notHalf = ["نیوەڕۆ", "نیوەشەو", "نیوان", "نیوە", "nîvro", "nîvişk", "nîvek", "nîvê şevê", "nîveşev", "nîvco"]
    private static let notQuarter: Set = ["çayek", "çayekê"]

    /// Half or quarter past, when a word is near enough to one.
    private static func part(_ said: String) -> String? {
        let said = said.lowercased()
        guard !notQuarter.contains(said) else { return nil }
        return ["نیو", "nîv"].first { misheard(said, as: $0) <= 0.21 } ?? quarters.first { misheard(said, as: $0) <= 0.21 }
    }

    /// Sounds like a half or a quarter, but the parser doesn't know the word: then it gives no time and the app asks.
    static func maybePart(_ said: String) -> Bool {
        !notQuarter.contains(said) && !notHalf.contains(where: said.hasPrefix) && (["نیو", "nîv"] + quarters).contains { misheard(said, as: $0) < 0.33 }
    }

    /// Corrects the words around the number: «سەعات», «نیو», «چارەک», «خولەک», also split or joined. Only for a reminder.
    private static func clocks(in said: [String]) -> [String] {
        var w = said
        func key(_ i: Int) -> String { w.indices.contains(i) ? ReminderParser.words(w[i]).keys.first ?? "" : "" }
        func isNumber(_ i: Int) -> Bool { key(i).contains(where: \.isNumber) || KurdishNumbers.value(key(i)) != nil }
        func isHour(_ i: Int) -> Bool { ReminderParser.number(key(i)).map { $0 < 24 } == true }
        func isAnd(_ i: Int) -> Bool { and.contains(key(i)) }
        func isLater(_ i: Int) -> Bool { ["تر", "دیکە", "din"].contains(key(i)) }
        /// «دوای», with only numbers between.
        func isAfter(_ i: Int) -> Bool {
            var i = i - 1
            while isNumber(i) || isAnd(i) { i -= 1 }
            return ReminderParser.relativePrepositions.contains(key(i))
        }

        /// «حەوتوونیو», «چواروونی و», "şeş ûnîv": the hour, «و» and the half or quarter from `i` on, as other words.
        func past(_ i: Int) -> (count: Int, words: [String], cost: Double)? {
            var best: (count: Int, words: [String], cost: Double)?
            for n in 1...4 where i + n <= w.count {
                let joined = w[i..<i + n].joined().lowercased(), latin = isLatin(joined)
                for hour in 1...12 {
                    for name in ways[hour]! where isLatin(name) == latin {
                        for part in latin ? ["nîv", "çaryek"] : ["نیو", "چارەک"] {
                            let whole = name + (latin ? "û" : "و") + part, cost = misheard(joined, as: whole)
                            // A lost «و» stays unclear: «سەعات نۆ نیو حەب» may be half a pill.
                            guard cost <= 0.15, cost * Double(max(joined.count, whole.count)) <= 0.9, cost < best?.cost ?? 1, misheard(joined, as: name + part) > cost else { continue }
                            best = (n, [name, latin ? "û" : "و", part], cost)
                        }
                    }
                }
            }
            return best
        }

        // Lengths: «دوای نێو سەعات», "deh de qeyan", "nîv sa tê".
        var i = 1
        while i < w.count {
            defer { i += 1 }
            let halves = part(w[i - 1]).map { !quarters.contains($0) } == true
            guard isNumber(i - 1) || halves else { continue }
            let after = isAfter(isNumber(i - 1) ? i : i - 1)
            var best: (count: Int, word: String, cost: Double)?
            for n in [3, 2, 1] where i + n <= w.count && !(n > 1 && isNumber(i + n)) {  // "deh deqe yan panzdeh": "yan" is "or"
                let joined = w[i..<i + n].joined().lowercased()
                let near = lengths.map { (word: $0, cost: misheard(joined, as: $0)) }.min { $0.cost < $1.cost }!
                guard near.cost < best?.cost ?? 1, near.cost == 0 || (near.cost <= 0.21 && (after || isLater(i + n)) && ReminderParser.unitSeconds(key(i)) == nil) else { continue }
                best = (n, near.word, near.cost)
            }
            guard let best else { continue }
            if best.cost > 0 || best.count > 1 { w.replaceSubrange(i..<i + best.count, with: [best.word]) }
            if halves, !isNumber(i - 1), after || isLater(i + 1) { w[i - 1] = isLatin(w[i - 1]) ? "nîv" : "نیو" }
        }

        // «سەهات شەش», "set neh": a word like «سەعات» right before an hour, when nothing else says «سەعات».
        if !w.indices.contains(where: { ReminderParser.clockMarkers.contains(key($0)) }) {
            for i in w.indices where !isNumber(i) || key(i) == "sed" {
                let said = w[i].lowercased(), latin = isLatin(said)
                let cost = (latin ? ["saet"] : ["سەعات", "سەعاتی", "ساعت", "کاتژمێر"]).map { misheard(said, as: $0) }.min()!
                guard cost <= 0.5, !isNumber(i - 1), i + 1 < w.count else { continue }
                let hour = isHour(i + 1) ? w[i + 1] : nearest(w[i + 1], Array(1...12), within: 0.17)?.word
                let past = hour == nil ? past(i + 1) : nil
                guard hour != nil || past != nil, ReminderParser.unitSeconds(key(i + 2)) == nil, ReminderParser.dayUnit(key(i + 2)) == nil, !["جار", "car", "caran"].contains(key(i + 2)) else { continue }
                // «ser» (on) and other real words only when half or quarter past follows: nothing else is said like that.
                guard cost <= (latin ? 0.41 : 0.26) || past != nil || (isAnd(i + 2) && i + 3 < w.count && (part(w[i + 3]) ?? glued(w[i + 3])?.part) != nil) else { continue }
                w[i] = latin ? "saet" : "سەعات"
                if let hour { w[i + 1] = hour }
                break
            }
        }

        i = 0
        while i < w.count {
            defer { i += 1 }
            guard ReminderParser.clockMarkers.contains(key(i)), i + 1 < w.count, !isNumber(i - 1) else { continue }
            if isHour(i + 1) {
                if isAnd(i + 2), i + 3 < w.count {
                    let cut = i + 4 < w.count && w[i + 4].count <= 2 && !isAnd(i + 4) && !isNumber(i + 4) ? part(w[i + 3] + w[i + 4]) : nil
                    if let cut, part(w[i + 3]) != w[i + 3] { w.replaceSubrange(i + 3...i + 4, with: [cut]) }
                    else if let part = part(w[i + 3]) { w[i + 3] = part }
                    else if let (part, rest) = glued(w[i + 3]) { w.replaceSubrange(i + 3...i + 3, with: [part, rest]) }
                    continue
                }
                if ["کەم", "kem"].contains(key(i + 2)), i + 3 < w.count, let part = part(w[i + 3]), quarters.contains(part) { w[i + 3] = part; continue }
            }
            if let past = past(i + 1) { w.replaceSubrange(i + 1...i + past.count, with: past.words) }
        }
        return w
    }

    /// "nîvavê" → "nîv avê": half past, joined to the first word of the task.
    private static func glued(_ word: String) -> (part: String, rest: String)? {
        let low = word.lowercased()
        guard !notHalf.contains(where: low.hasPrefix), let part = (["نیو", "nîv"] + quarters).first(where: { low.hasPrefix($0) && low.count >= $0.count + 3 }) else { return nil }
        return (part, String(word.dropFirst(part.count)))
    }

    // MARK: Misheard numbers

    /// Every way to say a number, Sorani and Kurmanji. The first of each script is what the parser gets.
    private static let ways: [Int: [String]] = [
        1: ["یەک", "yek"], 2: ["دوو", "دو", "du"], 3: ["سێ", "sê"], 4: ["چوار", "چار", "çar"], 5: ["پێنج", "pênc"],
        6: ["شەش", "şeş"], 7: ["حەوت", "حەفت", "heft"], 8: ["هەشت", "heşt"], 9: ["نۆ", "نەه", "neh"], 10: ["دە", "دەه", "deh"],
        11: ["یازدە", "یانزە", "یانزدە", "yazdeh", "yanzdeh"], 12: ["دوازدە", "دوانزە", "دوانزدە", "diwanzdeh", "dwanzdeh", "donzdeh"],
        13: ["سیازدە", "سێزدە", "سیانزە", "sêzdeh"], 14: ["چواردە", "çardeh"], 15: ["پازدە", "پانزە", "پانزدە", "panzdeh", "panze"],
        16: ["شازدە", "شانزە", "şanzdeh"], 17: ["حەڤدە", "hivdeh"], 18: ["هەژدە", "hejdeh"], 19: ["نۆزدە", "nozdeh"],
        20: ["بیست", "bîst"], 30: ["سی", "sî"], 40: ["چل", "çil"], 50: ["پەنجا", "pêncî"], 60: ["شەست", "şest"],
    ]
    private static let half = ["نیو", "نیم", "nîv", "niv"]
    private static let and: Set = ["و", "û", "u"]

    /// The number a word was meant to be, or nil when none is near enough or two are about equally near.
    /// Measured on real mistakes and 4,700 ordinary words: .scratch/voice-commands/real/.
    private static func nearest(_ said: String, _ numbers: [Int], within limit: Double) -> (value: Int, word: String)? {
        let said = said.lowercased()
        guard !half.contains(said) else { return nil }  // «سەعات نیو» is not nine
        let ranked = numbers.map { n in (value: n, cost: ways[n]!.map { misheard(said, as: $0) }.min()!) }.sorted { $0.cost < $1.cost }
        guard ranked[0].cost <= limit, ranked[1].cost - ranked[0].cost >= 0.1 else { return nil }
        return (ranked[0].value, ways[ranked[0].value]!.first { isLatin($0) == isLatin(said) }!)
    }

    /// How badly a whole word was misheard, with the models' own letter mistakes: 0 the same, 1 nothing alike.
    private static func misheard(_ said: String, as word: String) -> Double {
        let a = said.map(number), b = word.map(number), n = known.count + 1
        var row = b.reduce(into: [0.0]) { $0.append($0.last! + costs.drop[$1]) }
        for x in a {
            var previous = row[0]
            row[0] += costs.drop[x]
            for j in b.indices {
                (previous, row[j + 1]) = (row[j + 1], min(row[j + 1] + costs.drop[x], row[j] + costs.drop[b[j]], previous + costs.swap[x * n + b[j]]))
            }
        }
        return row[b.count] / Double(max(a.count, b.count, 1))
    }
    /// `CommandMatcher`'s letter costs, looked up once: a sentence needs tens of thousands of them.
    private static let known = Array("ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنهەوۆیێۊءأإآؤثذصضطظabcçdeêfghiîjklmnopqrsştuûvwxyz0123456789٠١٢٣٤٥٦٧٨٩")
    private static let numbered = Dictionary(uniqueKeysWithValues: known.enumerated().map { ($1, $0) })
    private static func number(_ letter: Character) -> Int { numbered[letter] ?? letter.lowercased().first.flatMap { numbered[$0] } ?? known.count }
    private static let costs: (swap: [Double], drop: [Double]) = {
        let all = known + ["\u{1}"]  // the last one stands for every letter Kurdish doesn't use
        return (all.flatMap { a in all.map { CommandMatcher.swapCost(a, $0) } }, all.map(CommandMatcher.dropCost))
    }()

    private static func isLatin(_ word: String) -> Bool { word.unicodeScalars.first!.value < 0x0600 }

    /// Corrects misheard numbers, only where nothing but a number fits: before «خولەک», «کاتژمێر», «ڕۆژ», and after «سەعات».
    /// A timer starts at once, so there the word must be nearer. What stays unclear is left as heard: then the app asks.
    private static func numbers(in said: [String], timer: Bool = false) -> [String] {
        let limit = timer ? 0.15 : 0.25
        var w = said
        func key(_ i: Int) -> String { w.indices.contains(i) ? ReminderParser.words(w[i]).keys.first ?? "" : "" }
        func isNumber(_ i: Int) -> Bool { key(i).contains(where: \.isNumber) || KurdishNumbers.value(key(i)) != nil }
        func isHour(_ i: Int) -> Bool { key(i).contains(where: \.isNumber) || ReminderParser.number(key(i)).map { $0 < 24 } == true }

        for i in w.indices.dropFirst() where ReminderParser.unitSeconds(key(i)) ?? 900 != 900 || ReminderParser.dayUnit(key(i)) != nil {
            guard !isNumber(i - 1), !["ێک", "ek"].contains(where: key(i).hasSuffix) else { continue }
            var start = i - 1
            while start > 1, and.contains(w[start - 1]), isNumber(start - 2) || ReminderParser.unitSeconds(key(start - 2)) != nil { start -= 2 }
            // Anywhere else it may be the title: «سەعات ٥ چەند خولەک پیاسە بکەم».
            guard timer || start < i - 1 || ReminderParser.relativePrepositions.contains(key(start - 1)) || ["تر", "دیکە", "din"].contains(key(i + 1)) else { continue }
            if let number = nearest(w[i - 1], Array(ways.keys), within: limit) { w[i - 1] = number.word }
        }

        let hours = Array(1...12)
        var i = 0
        while i < w.count {
            defer { i += 1 }
            if !ReminderParser.clockMarkers.contains(key(i)) {
                // «کاتژمێریازە», «کاتژمێریان زەو»: written as one word.
                if let marker = ["سەعات", "کاتژمێر", "saet"].first(where: { key(i).hasPrefix($0) && w[i].count >= $0.count + 3 }) {
                    let rest = String(w[i].dropFirst(marker.count))
                    if let hour = nearest(rest, hours, within: limit) { w.replaceSubrange(i...i, with: [marker, hour.word]) }
                    else if i + 1 < w.count, let hour = nearest(rest + w[i + 1], hours, within: 0.15) { w.replaceSubrange(i...i + 1, with: [marker, hour.word]) }
                    else { continue }
                } else if distance(w[i], "سەعات") <= 1, isHour(i + 1) { w[i] = "سەعات" } else { continue }  // «ساعات»
            }
            guard i + 1 < w.count, !isNumber(i - 1), !half.contains(key(i - 1)) else { continue }  // «دوای دوو سەعات» is a length
            if !isHour(i + 1) {
                let hour = nearest(w[i + 1], hours, within: limit)
                if let next = (i + 2..<i + 5).first(where: isHour) {
                    // Said again, clearer: «دووعەمزە دووعامزەخ دوازدە». The last one counts, if the others sound like it.
                    let meant = ReminderParser.number(key(next))
                    if (i + 1..<next).allSatisfy({ nearest(w[$0], hours, within: 0.6)?.value == meant }) { w.removeSubrange(i + 1..<next) }
                    else if next == i + 2, hour != nil { continue }  // two different hours: ask
                }
                if !isHour(i + 1) {
                    if let hour { w[i + 1] = hour.word }
                    else if i + 2 < w.count, let hour = nearest(w[i + 1] + w[i + 2], hours, within: 0.15) { w.replaceSubrange(i + 1...i + 2, with: [hour.word]) }
                    else { continue }
                }
            }
            if i + 3 < w.count, and.contains(w[i + 2]), half.contains(where: { misheard(w[i + 3].lowercased(), as: $0) <= 0.1 }) {
                w[i + 3] = isLatin(w[i + 3]) ? "nîv" : "نیو"
            }
        }
        return w
    }

    /// «تایمەر», «پایمەر», «تایمەرێکم»: one wrong letter, and an ending.
    private static func isTimer(_ word: String) -> Bool {
        (5...7).contains { word.count >= $0 && word.count - $0 <= 4 && distance(String(word.prefix($0)), "تایمەر") <= 1 }
    }

    /// Splits and corrects lengths of time: «دەخولەک» → «دە خولەک», «دە دەقیتر» → «دە دەقەی تر».
    private static func times(_ words: [String]) -> (words: [String], found: Bool) {
        var out: [String] = [], found = false, i = 0
        while i < words.count {
            let numberBefore = out.last.map { numbers.contains($0) || $0.allSatisfy(\.isNumber) } ?? false
            // The model can also cut a word in two: «خووڵە ک».
            let cut = i + 1 < words.count && words[i + 1].count <= 2 && !numbers.contains(words[i + 1]) && !["و", "تر"].contains(words[i + 1])
            var read = length(words[i], numberBefore), used = 1
            if read == nil, cut { read = length(words[i] + words[i + 1], numberBefore); used = 2 }
            if let read {
                out += read
                found = true
            } else {
                out.append(words[i])
                used = 1
            }
            i += used
        }
        return (out, found)
    }

    private static func length(_ word: String, _ numberBefore: Bool) -> [String]? {
        let later = word.hasSuffix("تر") && word.count > 5
        let body = later ? String(word.dropLast(2)) : word
        func unit(_ said: some StringProtocol) -> String? {
            units.first { said.first == $0.first && [$0, $0 + "ی"].contains { distance(String(said), $0) <= 1 } }
        }
        let tail = later ? ["تر"] : []
        if let unit = unit(body) { return numberBefore || later ? [later ? unit + "ی" : unit] + tail : nil }
        for number in numbers where body.hasPrefix(number) {
            // «دەسەڵات» is power, not ten hours.
            if let unit = unit(body.dropFirst(number.count)), unit != "سەعات" || body.contains(unit) { return [number, later ? unit + "ی" : unit] + tail }
        }
        return nil
    }

    private static func distance(_ a: String, _ b: String) -> Int { WakeWord.distance(Array(plain(a)), Array(plain(b))) }

    /// Letters the models swap freely count as the same: ڵ/ل, ڕ/ر, ۆ/و, ێ/ی.
    private static func plain(_ word: String) -> String {
        String(word.map { ["ڵ": "ل", "ڕ": "ر", "ۆ": "و", "ێ": "ی"][$0] ?? $0 })
    }
}
