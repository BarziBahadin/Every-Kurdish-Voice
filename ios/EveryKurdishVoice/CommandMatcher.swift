import Foundation

/// Picks the fixed command a person meant, even when the speech model got letters wrong.
/// Pure Foundation, checked on the Mac (.scratch/voice-commands/matcher/run-tests.sh).
///
/// 1. `init` cuts every phrase into letter trigrams and sorts them: O(N log N) for N letters in all phrases.
/// 2. `match` finds the trigrams of the m letters said by binary search, O(m log N), and votes with the
///    postings it finds: O(p log p) for p postings. p is small for a real list, but in the worst case, when
///    every command shares the same word, it grows with N.
/// 3. Only the `Limits.candidates` best commands, with the `Limits.wordings` best wordings of each slot, get the exact
///    comparison, a weighted edit distance: O(m) for each of their letters, whatever the size of the list. Words with «نە», «نا» or «مە» in them are
///    also compared with the negated forms of those commands: "don't open" must never open.
struct CommandMatcher {
    /// Tuned on half of the simulated errors and ordinary sentences, see the bench in the same folder.
    struct Limits {
        /// Commands that get the exact comparison.
        var candidates = 32
        /// Wordings of one slot that get it: those that share most with what was said.
        var wordings = 4
        /// Lowest score (0…1) to act at once.
        var run = 0.72
        var carefulRun = 0.78
        /// Lowest fit of the slot words when the rest of the sentence is free.
        var freeRun = 0.78
        /// How far ahead of the second command the best must be.
        var margin = 0.04
        var carefulMargin = 0.07
        /// How much worse a command may fit and still win by explaining words the best one calls free.
        var fuller = 0.15
        /// Lowest score to offer a command as a button, and how far behind the best it may be.
        var choose = 0.66
        var freeChoose = 0.72
        /// The same for a message: offering to send something nobody asked for is worse than not understanding.
        var messageChoose = 0.82
        /// Lowest fit of a single slot to offer a command whose rest is free, and the same for a message.
        var freeChooseSlot = 0.66
        var messageChooseSlot = 0.70
        var behind = 0.20
        /// Lowest fit of a single slot: below this it wasn't said.
        var slot = 0.50
        /// The same, to act at once.
        var runSlot = 0.66
        /// The same when the rest is free: nothing else in the sentence speaks against it.
        var freeRunSlot = 0.72
        /// Lowest fit of a negated verb to rule its word out for every command, not only its own.
        var denied = 0.80
        /// Letters heard right, less the wrong ones, that it takes to act or to offer: two short words heard badly are chance.
        var evidence = 5.5
        var chooseEvidence = 5.0
        /// How much less a slot of three or four letters counts for `runSlot` and the other slot limits.
        var short = 0.10
        /// Free words anything but a note may have: more is dictation.
        var freeWords = 14
        /// What words outside the slots cost, as a share of the sentence.
        var leftover = 0.80
        var freeLeftover = 0.05
        /// What every further piece costs when the free words are in several places.
        var scattered = 0.16
        /// Free words a message may have. Other commands need `freeRun`, also to be offered, when there are more.
        var nameWords = 4
        /// How clearly a word that changes nothing, or means something else, must be heard to count.
        var clear = 0.85
        /// How well every slot must fit before its other words may be left over for free.
        var again = 0.75
    }
    var limits = Limits()

    private struct Phrase {
        let letters: [UInt8]
        /// True where a word of the phrase starts.
        let starts: [Bool]
        /// Length without the Kurdish ending of its last word.
        let stem: Int
        let gramWeight: Double
        var uses: [(spec: Int, slot: Int)]
        /// The phrase with one of its words negated, which means the opposite: «مەکەرەوە» for «بکەرەوە».
        var negated: [Phrase] = []
        /// «ئەز نە باشم» is meant negated.
        var hasNegationWord: Bool {
            starts.indices.contains { i in starts[i] && Letters.isNegationWord(letters[i..<(starts[(i + 1)...].firstIndex(of: true) ?? letters.count)]) }
        }
        /// A word of it begins like a negation: «نان», «مەغازە», "nexweş".
        var looksNegated: Bool {
            starts.indices.dropLast().contains { starts[$0] && !starts[$0 + 1] && Letters.isNegation(letters[$0], letters[$0 + 1]) }
        }
    }
    private struct Span {
        let range: Range<Int>
        let cost: Double
        let length: Int
        var fit: Double { 1 - cost / Double(length) }
        func beats(_ other: Span) -> Bool { cost + 0.3 <= other.cost && fit > other.fit }
    }

    private struct Found {
        let match: CommandMatch
        /// Letters of the command's own words, and with the words that change nothing.
        let claimed: Set<Int>, explained: Set<Int>
        let fit: Double, weakest: Double, cost: Double
        let freeWords: Int
        let evidence: Double
    }

    private let specs: [CommandSpec]
    private let phrases: [Phrase]
    /// Phrase numbers for every slot of every command.
    private let slots: [[[Int]]]
    /// Phrase numbers for the words of `CommandSpec.may` and `CommandSpec.unless`.
    private let may: [[Int]]
    private let unless: [[Int]]
    /// Letters of the longest way to say each command.
    private let longest: [Int]
    /// Trigram in the high half, phrase number in the low half, sorted.
    private let postings: [UInt64]

    init(specs: [CommandSpec]) {
        self.specs = specs
        var numbers: [[UInt8]: Int] = [:]
        var found: [(said: Said, uses: [(spec: Int, slot: Int)])] = []
        var slots: [[[Int]]] = []
        func number(_ word: String) -> Int? {
            let said = Said(word)
            guard !said.letters.isEmpty else { return nil }
            if let known = numbers[said.spaced] { return known }
            numbers[said.spaced] = found.count
            found.append((said, []))
            return found.count - 1
        }
        for (s, spec) in specs.enumerated() {
            slots.append(spec.slots.enumerated().map { k, words in
                words.compactMap { word in
                    let number = number(word)
                    if let number { found[number].uses.append((s, k)) }
                    return number
                }
            })
        }
        self.slots = slots
        may = specs.map { $0.may.compactMap(number) }
        unless = specs.map { $0.unless.compactMap(number) }
        longest = slots.map { $0.reduce(0) { $0 + ($1.map { found[$0].said.letters.count }.max() ?? 0) } }

        let grams = found.map { Self.grams($0.said.spaced) }
        postings = grams.enumerated().flatMap { n, list in list.map { $0 << 32 | UInt64(n) } }.sorted()
        // A trigram many phrases share, as in «بکەرەوە», says less than a rare one.
        let sorted = postings, total = found.count
        phrases = found.enumerated().map { n, entry in
            Phrase(letters: entry.said.letters, starts: entry.said.starts, stem: entry.said.stem,
                   gramWeight: grams[n].reduce(0) { $0 + Self.weight(Self.range(of: $1, in: sorted).count, total) },
                   uses: entry.uses,
                   negated: Letters.negated(entry.said.letters, entry.said.starts).map {
                       Phrase(letters: $0.letters, starts: $0.starts, stem: $0.letters.count - entry.said.letters.count + entry.said.stem, gramWeight: 0, uses: [])
                   })
        }
    }

    /// What one letter heard as another costs, and a lost one: also for `SpokenTime`.
    static func swapCost(_ a: Character, _ b: Character) -> Double { Letters.swap[Int(Letters.code(a)) << 7 | Int(Letters.code(b))] }
    static func dropCost(_ letter: Character) -> Double { Letters.drop[Int(Letters.code(letter))] }

    func match(_ text: String) -> CommandResult {
        let said = Said(text)
        guard !said.letters.isEmpty else { return .none }
        var spans: [Int: [Span]] = [:]
        var all: [Found] = []
        let (candidates, share) = candidates(said)
        // With many wordings of one slot, those that share no letters with the sentence can't be what was said.
        let near = Dictionary(uniqueKeysWithValues: candidates.map { spec in (spec, slots[spec].map { closest($0, share) }) })
        var denied: [Int: [Span]] = [:]
        if !said.negations.isEmpty {
            for phrase in Set(near.values.flatMap { $0.joined() }) { denied[phrase] = denials(of: phrases[phrase], in: said) }
        }
        // A word that is clearly the negation of one command's verb isn't a misheard word of another.
        let clear = denied.values.joined().filter { $0.fit >= limits.denied }
        for spec in candidates {
            if let found = compare(spec, near[spec]!, said, share, denied, clear, &spans) { all.append(found) }
        }
        // One wording is thin evidence: "nîşanî min bide" (show me) is not "min bibe" (take me).
        all.removeAll { found in
            found.match.spec.takesRest && found.match.spec.slots.count == 1 && spans.values.contains { list in
                list.contains { $0.length > found.claimed.count + 1 && $0.cost + 0.3 <= found.cost && found.claimed.isSubset(of: $0.range) }
            }
        }
        all.sort { ($0.match.score, $0.claimed.count) > ($1.match.score, $1.claimed.count) }
        // One command may have several specs.
        var seen = Set<String>()
        all = all.filter { seen.insert(Self.key($0.match.spec)).inserted }
        guard var best = all.first else { return .none }
        // Free words must not swallow a command that explains them: "take me home" is not a place called home.
        if best.match.spec.takesRest, let fuller = all.firstIndex(where: {
            $0.match.score >= max(limits.choose, best.match.score - limits.fuller) && $0.explained.count >= best.explained.count + 2 && best.claimed.subtracting($0.explained).count <= 1
        }) {
            best = all.remove(at: fuller)
            all.insert(best, at: 0)
        }

        // "Delete my list" is not "delete … from my list": without its free words that command wasn't meant.
        func sameWords(_ a: Found, _ b: Found) -> Bool { a.claimed.symmetricDifference(b.claimed).count <= 2 }
        if best.match.spec.takesRest, best.freeWords == 0, let whole = all.firstIndex(where: {
            !$0.match.spec.takesRest && $0.match.score >= best.match.score - limits.margin && sameWords($0, best)
        }) {
            best = all.remove(at: whole)
            all.insert(best, at: 0)
        }

        // A command whose words are only part of the best one's is no rival: "show numbers" in "show emergency numbers".
        let second = all.dropFirst().first {
            if $0.match.spec.takesRest, $0.freeWords == 0, !best.match.spec.takesRest, sameWords($0, best) { return false }
            return $0.claimed.subtracting(best.claimed).count > 1 || $0.claimed.count + 2 > best.claimed.count
                || best.match.spec.careful && $0.match.score > best.match.score
        }
        let spec = best.match.spec
        let needed = max(spec.careful ? limits.carefulRun : limits.run, spec.takesRest ? limits.freeRun : 0)
        if best.fit >= needed, best.evidence >= limits.evidence, best.weakest >= (spec.takesRest ? limits.freeRunSlot : limits.runSlot), best.match.score >= (spec.careful ? limits.carefulRun : limits.run),
           best.match.score - (second?.match.score ?? 0) >= (spec.careful ? limits.carefulMargin : limits.margin) {
            return .run(best.match)
        }
        let close = all.filter {
            $0.match.score >= limits.choose && ($0.evidence >= limits.chooseEvidence || $0.weakest >= limits.clear) && $0.match.score >= best.match.score - limits.behind
                && (!$0.match.spec.takesRest || $0.fit >= ($0.freeWords > limits.nameWords ? limits.freeRun : limits.freeChoose) && $0.weakest >= limits.freeChooseSlot)
                && (!$0.match.spec.takesRest || !$0.match.spec.careful || $0.fit >= limits.messageChoose && $0.weakest >= limits.messageChooseSlot)
        }
        return close.isEmpty ? .none : .choose(close.prefix(3).map(\.match))
    }

    private static func key(_ spec: CommandSpec) -> String { spec.id?.rawValue ?? spec.canonical ?? spec.title }

    // MARK: Step 2, the vote

    /// The best commands, and for every phrase the share of its trigrams that was heard.
    private func candidates(_ said: Said) -> (specs: [Int], share: [Double]) {
        var hits = [Double](repeating: 0, count: phrases.count)
        for gram in Self.grams(said.spaced) {
            let range = Self.range(of: gram, in: postings)
            let weight = Self.weight(range.count, phrases.count)
            for i in range { hits[Int(postings[i] & 0xFFFF_FFFF)] += weight }
        }
        var votes: [Int: [Double]] = [:]
        let filler = said.fillerLetters
        for number in hits.indices where hits[number] > 0 {
            let phrase = phrases[number]
            hits[number] /= phrase.gramWeight
            for use in phrase.uses {
                // Long speech is dictation, unless the command takes free words.
                guard specs[use.spec].takesRest || said.letters.count - filler <= 2 * longest[use.spec] + 6 else { continue }
                var vote = votes[use.spec] ?? Array(repeating: 0, count: slots[use.spec].count)
                vote[use.slot] = max(vote[use.slot], hits[number])
                votes[use.spec] = vote
            }
        }
        let best = votes.map { (spec: $0.key, vote: $0.value.reduce(0, +) / Double($0.value.count)) }
            .sorted { ($0.vote, $1.spec) > ($1.vote, $0.spec) }
            .prefix(limits.candidates).map(\.spec)
        return (best, hits)
    }

    private func closest(_ slot: [Int], _ share: [Double]) -> [Int] {
        guard slot.count > limits.wordings else { return slot }
        let best = slot.sorted { (share[$0], $1) > (share[$1], $0) }.prefix(limits.wordings), top = share[best[0]]
        // A short word can lose all its trigrams to one wrong letter.
        return best.filter { share[$0] >= top / 4 || phrases[$0].letters.count <= 4 }
    }

    private static func weight(_ count: Int, _ total: Int) -> Double { log(1 + Double(total) / Double(max(count, 1))) }

    /// The different trigrams of " word word ", with look-alike letters written as one.
    private static func grams(_ spaced: [UInt8]) -> [UInt64] {
        let s = spaced.map { UInt64(Letters.folded[Int($0)]) }
        guard s.count >= 3 else { return [] }
        return Array(Set((0..<s.count - 2).map { s[$0] << 14 | s[$0 + 1] << 7 | s[$0 + 2] }))
    }

    private static func range(of gram: UInt64, in postings: [UInt64]) -> Range<Int> {
        func first(_ value: UInt64) -> Int {
            var low = 0, high = postings.count
            while low < high {
                let middle = (low + high) / 2
                if postings[middle] < value { low = middle + 1 } else { high = middle }
            }
            return low
        }
        return first(gram << 32)..<first((gram + 1) << 32)
    }

    // MARK: Step 3, the exact comparison

    private func compare(_ number: Int, _ slots: [[Int]], _ said: Said, _ share: [Double], _ denied: [Int: [Span]], _ clear: [Span], _ spans: inout [Int: [Span]]) -> Found? {
        let spec = specs[number]
        func clearly(_ phrase: Int) -> [Span] {
            guard share[phrase] >= 0.3 || phrases[phrase].letters.count <= 4 && share[phrase] > 0 else { return [] }
            let found = spans[phrase] ?? find(phrases[phrase], in: said)
            spans[phrase] = found
            return found.filter { $0.fit >= limits.clear }
        }
        guard !unless[number].contains(where: { !clearly($0).isEmpty }) else { return nil }
        var choices: [[Span]] = []
        for slot in slots {
            var here: [Span] = []
            // "Don't open" is not "open": a negated form that fits better rules the slot out.
            let opposite = slot.flatMap { denied[$0] ?? [] }
            for phrase in slot {
                let found = spans[phrase] ?? find(phrases[phrase], in: said)
                spans[phrase] = found
                // «نان» and «مەنیە» only look negated: nothing but their own negation counts.
                let own = phrases[phrase].looksNegated
                here += found.filter { span in
                    if said.negationWord(in: span.range, alone: slots.count == 1), !phrases[phrase].hasNegationWord { return false }
                    if own { return !(denied[phrase] ?? []).contains { $0.beats(span) } }
                    return !said.negated(before: span.range.lowerBound) && !opposite.contains { $0.beats(span) }
                        && !clear.contains { $0.range.overlaps(span.range) && $0.beats(span) }
                }
            }
            guard !here.isEmpty else { return nil }
            // Between equal fits, the one that explains more of the sentence.
            here.sort { $0.fit + 0.01 * Double($0.length) > $1.fit + 0.01 * Double($1.length) }
            choices.append(Array(here.prefix(6)))
        }
        guard !choices.isEmpty else { return nil }
        // Its own words said twice, «نزیکترین بانک لە کوێیە», and words that change nothing. A note or a place name stays as said.
        let filler = spec.takesRest && !spec.careful ? [] : Set(may[number].flatMap(clearly).flatMap(\.range))
        let again = spec.takesRest && !spec.careful ? [] : filler.union(slots.joined().flatMap(clearly).flatMap(\.range))
        // A slot heard badly must not get away with the words of a slot heard well.
        func extra(_ weakest: Double) -> Set<Int> { weakest >= limits.again ? again : filler }

        var best: (score: Double, fit: Double, weakest: Double, cost: Double, length: Double, claims: [Range<Int>])?
        func pick(_ slot: Int, _ claims: [Range<Int>], _ cost: Double, _ length: Int, _ weakest: Double) {
            if slot == choices.count {
                var fit = 1 - cost / Double(length)
                guard fit > best?.score ?? -1 else { return }
                let rest = said.rest(claims, but: extra(weakest)), left = Double(rest.letters) / Double(rest.letters + claims.reduce(0) { $0 + $1.count })
                // Free words are one piece, before, after or between the command's own words.
                // For a message they are a name, perhaps "on WhatsApp".
                if spec.takesRest, spec.careful, rest.words > limits.nameWords { return }
                if spec.takesRest, spec.id != .writeNote, rest.words > limits.freeWords { return }
                if spec.takesRest { fit -= limits.scattered * Double(max(0, rest.pieces - 1)) }
                let score = max(0, fit - left * (spec.takesRest ? limits.freeLeftover : limits.leftover))
                if score > best?.score ?? -1 { best = (score, fit, weakest, cost, Double(length), claims) }
                return
            }
            for span in choices[slot] where !claims.contains(where: { $0.overlaps(span.range) }) {
                pick(slot + 1, claims + [span.range], cost + span.cost, length + span.length, min(weakest, span.fit - (span.length <= 4 ? limits.short : 0)))
            }
        }
        pick(0, [], 0, 0, 1)
        guard let best else { return nil }
        let extra = extra(best.weakest), rest = said.rest(best.claims, but: extra), claimed = Set(best.claims.joined())
        return Found(match: CommandMatch(spec: spec, rest: rest.text, score: best.score), claimed: claimed, explained: claimed.union(extra),
                     fit: best.fit, weakest: best.weakest, cost: best.cost, freeWords: rest.words, evidence: best.length - 2 * best.cost)
    }

    /// Where a negated form of the phrase may have been said. Only looks around words with «نە», «نا», «مە» in them.
    private func denials(of phrase: Phrase, in said: Said) -> [Span] {
        let reach = phrase.starts.filter { $0 }.count - 1
        return said.negations.flatMap { word in
            let (near, offset) = said.around(word, reach)
            return phrase.negated.flatMap { form in
                find(form, in: near, glued: 0.2).map {
                    Span(range: $0.range.lowerBound + offset..<$0.range.upperBound + offset, cost: $0.cost, length: $0.length)
                }
            }
        }
    }

    /// Where the phrase may have been said: the cheapest places that don't overlap, at most three.
    /// `glued` is what it costs to start in the middle of a word.
    private func find(_ phrase: Phrase, in said: Said, glued: Double? = nil) -> [Span] {
        let p = phrase.letters, t = said.letters, n = p.count, m = t.count
        let cutWord = n < 4 ? 1.2 : 0.6  // glued to the next word; a short word inside a long one is chance
        // cost[j]: cheapest way to read the first i letters of the phrase so that they end at letter j.
        var cost = (0...m).map { j in j == m || said.starts[j] ? 0 : glued ?? cutWord }
        var start = Array(0...m)
        var stemCost = cost, stemStart = start
        for i in 1...n {
            let letter = Int(p[i - 1])
            var diagonal = cost[0], diagonalStart = start[0]
            cost[0] += Letters.drop[letter]
            for j in 1...m {
                let heard = Int(t[j - 1])
                // A word split in two, or two words written as one.
                let spacing = i > 1 && phrase.starts[i - 1] != said.starts[j - 1] ? 0.3 : 0
                var value = diagonal + Letters.swap[letter << 7 | heard] + spacing, from = diagonalStart
                if cost[j] + Letters.drop[letter] < value { value = cost[j] + Letters.drop[letter]; from = start[j] }
                if cost[j - 1] + Letters.drop[heard] < value { value = cost[j - 1] + Letters.drop[heard]; from = start[j - 1] }
                (diagonal, diagonalStart) = (cost[j], start[j])
                (cost[j], start[j]) = (value, from)
            }
            if i == phrase.stem { stemCost = cost; stemStart = start }
        }
        var ends: [Span] = []
        for j in 1...m {
            let tail = said.after[j].map { $0 ? 0.2 : cutWord } ?? 0
            for (value, from) in [(cost[j], start[j]), (stemCost[j] + 0.3, stemStart[j])] where from < j {
                let span = Span(range: from..<j, cost: value + tail, length: n)
                if span.fit >= limits.slot { ends.append(span) }
            }
        }
        // A little more cost is fine if it leaves fewer letters of the word over.
        ends.sort { $0.cost - 0.05 * Double($0.range.count) < $1.cost - 0.05 * Double($1.range.count) }
        var kept: [Span] = []
        for span in ends where kept.count < 3 && !kept.contains(where: { $0.range.overlaps(span.range) }) { kept.append(span) }
        return kept
    }
}

/// A sentence as letters without spaces, and where its words start.
private struct Said {
    private(set) var letters: [UInt8] = []
    private(set) var starts: [Bool] = []
    /// The word each letter belongs to.
    private(set) var word: [Int] = []
    /// " word word "
    private(set) var spaced: [UInt8] = [0]
    /// What follows the first j letters in their word: nil nothing, true a Kurdish ending, false something else.
    private(set) var after: [Bool?] = []
    /// Words with a negation in them, at the start or inside: «نەخوارد», «هەڵمەستێنە», "veneke".
    private(set) var negations: [Int] = []
    /// Words that say nothing about the command, «تکایە» or "ji kerema xwe": leaving them over costs nothing.
    private var filler: Set<Int> = []
    var fillerLetters: Int { filler.isEmpty ? 0 : word.count(where: filler.contains) }
    private var shown: [Character] = []

    init(_ text: String) {
        let all = Array(KurdishText.letters(text.precomposedStringWithCanonicalMapping))
        var number = -1, inWord = false
        for (i, c) in all.enumerated() {
            let betweenDigits = i > 0 && i + 1 < all.count && all[i - 1].isNumber && all[i + 1].isNumber  // 7:30
            guard c.isLetter || c.isNumber || betweenDigits && !c.isWhitespace else {
                if inWord { spaced.append(0) }
                inWord = false
                continue
            }
            if !inWord { number += 1 }
            let code = Letters.code(c)
            letters.append(code)
            spaced.append(code)
            starts.append(!inWord)
            word.append(number)
            shown.append(c)
            inWord = true
        }
        if inWord { spaced.append(0) }
        finish()
    }

    private mutating func finish() {
        var end = letters.count
        after = Array(repeating: nil, count: end + 1)
        for j in stride(from: end - 1, through: 0, by: -1) {
            if starts[j] { end = j } else { after[j] = Letters.endings.contains(Array(letters[j..<end])) }
        }
        let words = spaced.split(separator: 0).map { $0.map { Letters.folded[Int($0)] } }
        for i in words.indices {
            for phrase in Letters.fillers[words[i][0], default: []] where words[i...].starts(with: phrase) { filler.formUnion(i..<i + phrase.count) }
        }
        for i in letters.indices.dropLast() where !starts[i + 1] && Letters.isNegation(letters[i], letters[i + 1]) && negations.last != word[i] {
            negations.append(word[i])
        }
    }

    /// True when letter i follows a negation inside its word.
    func negated(before i: Int) -> Bool {
        guard !starts[i], let head = starts[..<i].lastIndex(of: true) else { return false }
        return Letters.isNegation(letters[head..<i])
    }

    /// True when «نە», «مە» or "ne" is a word of its own right before these letters or between their words.
    /// As the first word of the sentence it means "no", unless the command is `alone` with its one slot.
    func negationWord(in range: Range<Int>, alone: Bool) -> Bool {
        let first = word[range.lowerBound], last = word[range.upperBound - 1]
        return (first - 1..<last).contains { number in
            guard number >= 0, number > 0 || alone || first == 0, let from = word.firstIndex(of: number) else { return false }
            return Letters.isNegationWord(letters[from...word.lastIndex(of: number)!])
        }
    }

    /// The word and up to `reach` words on both sides, and how many letters come before them.
    func around(_ number: Int, _ reach: Int) -> (near: Said, offset: Int) {
        let from = word.firstIndex { $0 >= number - reach }!, to = word.lastIndex { $0 <= number + reach }!
        var near = self
        near.letters = Array(letters[from...to])
        near.starts = Array(starts[from...to])
        near.after = Array(after[from...to]) + [nil]
        return (near, from)
    }

    /// Letters up to the Kurdish ending of the last word; at least three stay.
    var stem: Int {
        guard let first = word.firstIndex(of: word[word.count - 1]) else { return letters.count }
        for cut in first + 3..<max(letters.count, first + 3) where Letters.endings.contains(Array(letters[cut...])) { return cut }
        return letters.count
    }

    /// The words nobody claimed, `but` those that change nothing. What is left of a claimed word counts only if it is more than an ending.
    func rest(_ claims: [Range<Int>], but extra: Set<Int>) -> (text: String, letters: Int, words: Int, pieces: Int) {
        var words: [String] = [], count = 0, heavy = 0, pieces = 0, from = 0
        for claim in claims.sorted(by: { $0.lowerBound < $1.lowerBound }) + [letters.count..<letters.count] {
            var i = from
            let before = count
            while i < claim.lowerBound {
                var end = i + 1
                while end < claim.lowerBound, !starts[end] { end += 1 }
                let part = (i > 0 && !starts[i]) || (end < letters.count && !starts[end])
                let tail = i > 0 && !starts[i] && Letters.endings.contains(Array(letters[i..<end]))
                let known = (i..<end).last(where: extra.contains).map { extra.contains(i) && ($0 == end - 1 || Letters.endings.contains(Array(letters[($0 + 1)..<end]))) } ?? false
                if !known, !part || end - i > 2 && !tail {
                    words.append(String(shown[i..<end]))
                    if !filler.contains(word[i]) { count += end - i; heavy += 1 }
                }
                i = end
            }
            if count > before { pieces += 1 }
            from = claim.upperBound
        }
        return (words.joined(separator: " "), count, heavy, pieces)
    }
}

/// Letters as small numbers, and what it costs to hear one as another.
private enum Letters {
    private static let alphabet = Array("ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنهەوۆیێۊءأإآؤثذصضطظ" + "abcçdeêfghiîjklmnopqrsştuûvwxyz" + "٠١٢٣٤٥٦٧٨٩")
    private static let codes = Dictionary(uniqueKeysWithValues: alphabet.enumerated().map { ($1, UInt8($0 + 2)) })
    private static let western = Array("0123456789"), persian = Array("۰۱۲۳۴۵۶۷۸۹"), arabic = Array("٠١٢٣٤٥٦٧٨٩")

    /// 0 is a space, 1 a letter Kurdish doesn't use.
    static func code(_ c: Character) -> UInt8 {
        if let digit = western.firstIndex(of: c) ?? persian.firstIndex(of: c) { return codes[arabic[digit]]! }
        return codes[c] ?? c.lowercased().first.flatMap { codes[$0] } ?? 1
    }

    /// Polite words, "I want", "now", "for me", little words and the Kurmanji "is": people put them around any request.
    /// Drafts, like the catalogue. By their first letter. Nothing that turns a sentence around, such as "ne", may be here.
    static let fillers: [UInt8: [[[UInt8]]]] = Dictionary(grouping: [
        // Sorani
        "تکایە|بێ زەحمەت|بێزەحمەت|لوتفەن|لوتف بکە|دەتوانیت|دەتوانی|ئەتوانی|ئەتوانیت|دەتوانم|ئەتوانم|دەکرێت|دەکرێ|ئەکرێ|ئەگەر|دەمەوێت|دەمەوێ|ئەمەوێ|ئەمەوێت|حەز دەکەم|پێویستم بە|پێویستمە|پێویستم|داوات لێ دەکەم|هاوکارم بە|دەبێت|دەبێ|بۆم|بۆ|من|خۆم|تۆ|ئێستا|هەر ئێستا|زوو|خێرا|یەکسەر|کەمێک|تۆزێک|هەندێک|جارێک|پێم بڵێ|پێ بڵێ|پێم|پێ|بزانم|با بزانم|بزانە|دەزانیت|دەزانی|ئەزانی|سەیرکە|سەیر بکە|با|ئەرێ|ئایا|ئادەی|دەی|باشە|گیان|گیانەکەم|ئازیزم|بەڕێز|برا گیان|لێرە|لێرەدا|لەم مۆبایلە|لە مۆبایلەکەم|لەسەر مۆبایلەکەم|لە مۆبایلەکەمدا|و|کە|لە|بە|ئەم|ئەو|ئەوە|تا|هەتا|یان|ئیتر|ئینجا|لێ",
        // Kurmanji
        "ji kerema xwe|kerem bike|kerema xwe|tu dikarî|dikarî|ez dikarim|ez dixwazim|dixwazim|min divê|divê|ji min re|ji bo min|ji bo|min|xwe|ez|tu|niha|zû|de|ka|gelo|ma|hinek|hinekî|bila|bibe|pêwîst e|lazim e|bibêje min|ji min re bêje|canê min|e|ye|in|im|me|yî|î|bû|li|ji|bi|bo|û|ku|ev|vê|vî|wê|ew|ya|yê|yên|a|ê|an|na|re|li vir|vir|di|da|heta|li ser telefona min|li ser telefonê",
        // Badini
        "هیڤیە|هیڤی دکەم|تو دشێی|دشێی|ئەز دشێم|من دڤێت|تە دڤێت|دڤێت|ئەز دخوازم|بۆ من|بۆ مە|نوکە|زوی|کا|گەلۆ|پێدڤی|ژ کەرەما خۆ|خۆ|ئەز|ل|ژ|ب|د|یێ|یا|یێن|ڤێ|ڤی|ئەڤە|ڕا|یە",
        // Southern and Hawrami
        "خواهش|توانی|تۊەنی|ئەڕام|ئەڕا من|ئەڕا|ئیسە|لطفەن|خوازم|پەیم|پەی|گەرەکمەن",
    ].flatMap { $0.split(separator: "|") }.map { $0.split(separator: " ").map { $0.map { folded[Int(code($0))] } } }, by: { $0[0][0] })

    /// One sound, two spellings: keyboards, dialects and the models mix these all the time.
    private static let same = "رڕ لڵ وۆ یێ هە وۊ eê iî uû sş cç"
    /// Learned from the models' own mistakes on 666 Sorani, Kurmanji, Southern and Hawrami clips
    /// (.scratch/voice-commands/matcher/learn_confusions.py). Everything else costs 1.
    private static let mixedUp: [(Double, String)] = [
        (0.4, "oû فڤ"),
        (0.5, "ae bv jş uû"),
        (0.6, "aê bp bw dt ei iu iê lr mn sz vw wy اە بپ تد جز جچ خق زس کگ"),
        (0.7, "ai ao dl eu eî gk iû ln ئه دل رل سچ شژ ێە"),
    ]
    private static let dropped: [(Double, String)] = [(0.5, "ی"), (0.6, "nîو")]

    private static let negations = [["نە", "نا", "مە"], ["ne", "na", "me"]].map { $0.map { $0.map(code) } }
    /// What stands before the negation in a verb: «هەڵمەگرە», "veneke", «ڤەنەکە».
    private static let preverbs = ["هەڵم", "هەڵ", "دا", "ڕا", "وەر", "لێ", "پێ", "تێ", "لا", "ڤە", "هل", "ژێ",
                                   "ve", "hil", "ra", "da", "lê", "jê", "tê", "pê", "wer"].map { $0.map(code) }
    /// Who did it, inside the verb: «نەمخوارد», «مەیکەرەوە».
    private static let pronouns = ["", "م", "ت", "ی", "مان", "تان", "یان"].map { $0.map(code) }
    static func isNegationWord(_ letters: ArraySlice<UInt8>) -> Bool {
        ["نە", "مە", "ne"].contains { $0.map { folded[Int(code($0))] } == letters.map { folded[Int($0)] } }
    }

    /// True for a negation with or without its pronoun, the start of «نەمخوارد» or «نەمانخوارد».
    static func isNegation(_ letters: ArraySlice<UInt8>) -> Bool {
        guard letters.count >= 2, isNegation(letters.first!, letters[letters.startIndex + 1]) else { return false }
        // One wrong letter may follow, but «نان» is bread.
        return pronouns.contains(Array(letters.dropFirst(2))) || letters.count == 3 && ![code("ن"), code("n")].contains(letters.last!)
    }

    /// What the negation replaces: «بکە» → «مەکە», «دەکەم» → «ناکەم», "bike" → "neke".
    private static let replaced = ["ب", "دە", "b", "bi", "di"].map { $0.map(code) }

    static func isNegation(_ a: UInt8, _ b: UInt8) -> Bool {
        negations.joined().contains { $0[0] == a && folded[Int($0[1])] == folded[Int(b)] }
    }

    /// Every way to negate one word of a phrase. Nouns get forms too; nobody says those, so they do no harm.
    static func negated(_ letters: [UInt8], _ starts: [Bool]) -> [(letters: [UInt8], starts: [Bool])] {
        let latin = letters.contains { $0 >= code("a") && $0 <= code("z") }
        let heads = starts.indices.filter { starts[$0] }
        return heads.enumerated().flatMap { k, head -> [(letters: [UInt8], starts: [Bool])] in
            let end = k + 1 < heads.count ? heads[k + 1] : letters.count
            let word = Array(letters[head..<end])
            // «نان», «مەغازە» and "nexweş" begin like a negation already.
            if word.count > 1, isNegation(word[0], word[1]) { return [] }
            // Where the negation goes, and how many letters it replaces there.
            var cuts = [0] + preverbs.filter { word.count > $0.count && word.starts(with: $0) }.map(\.count)
            cuts += word.indices.filter { $0 >= 2 && word[$0] == code("ب") }  // «هەڵمبستێنە», «ڕایبگرە»
            var forms: Set<[UInt8]> = []
            for cut in cuts {
                for gone in [[]] + replaced where word.count - cut > gone.count && word[cut...].starts(with: gone) {
                    for no in negations[latin ? 1 : 0] where no[1] != code("ا") && no != [code("n"), code("a")] {
                        forms.insert(word[..<cut] + no + word[(cut + gone.count)...])
                        // «هەڵم» + «مە» is said with one م.
                        if cut > 0, word[cut - 1] == no[0] { forms.insert(word[..<(cut - 1)] + no + word[(cut + gone.count)...]) }
                    }
                }
            }
            return forms.map { form in
                var all = letters, marks = starts
                all.replaceSubrange(head..<end, with: form)
                marks.replaceSubrange(head..<end, with: [true] + Array(repeating: false, count: form.count - 1))
                return (all, marks)
            }
        }
    }

    static let swap: [Double] = {
        var table = [Double](repeating: 1, count: 128 * 128)
        for i in 2..<128 { table[i << 7 | i] = 0 }
        for (cost, pairs) in mixedUp + [(0.2, same)] {
            for pair in pairs.split(separator: " ") {
                let a = Int(code(pair.first!)), b = Int(code(pair.last!))
                table[a << 7 | b] = cost
                table[b << 7 | a] = cost
            }
        }
        return table
    }()

    static let drop: [Double] = {
        var table = [Double](repeating: 1, count: 128)
        for (cost, letters) in dropped { for c in letters { table[Int(code(c))] = cost } }
        return table
    }()

    static let folded: [UInt8] = {
        var table = (0..<128).map { UInt8($0) }
        for pair in same.split(separator: " ") { table[Int(code(pair.last!))] = code(pair.first!) }
        return table
    }()

    /// Case, possession, "a/the" and the ezafe: «لیستەکەم», "lîsteya min".
    static let endings: Set<[UInt8]> = Set((CallMatcher.endings
        + ["ێک", "یەک", "ێکم", "ان", "ەکان", "ەکانم", "کان", "کانم", "ین", "ن", "یە", "ەم", "دا", "ەکەدا", "ەکەمدا", "ێن", "ەی",
           "e", "î", "an", "ên", "ek", "eke", "im", "in", "n", "yan", "yên", "yek", "eya", "eyê", "t", "y"])
        .filter { !$0.isEmpty }.map { $0.map(code) })
}
