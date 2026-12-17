// Writes Kurdish phrases the way the speech models would, from confusions.tsv (learn_confusions.py).
// Simulated errors, letter by letter; real speech also loses and swaps whole words.
import Foundation

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: Int) { state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 &+ 1 }
    mutating func next() -> UInt64 {  // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct ErrorModel {
    private var wrong: [Character: [(String, Double)]] = [:]
    private var added: [(String, Double)] = []
    private var seen: [Character: Double] = [:]
    private var rate = 0.0

    init(_ path: String) {
        for line in try! String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map { $0.replacingOccurrences(of: "_", with: " ") }
            let n = Double(f[2])!
            if f[1] == "=" { seen[Character(f[0])] = n } else if f[0].isEmpty { added.append((f[1], n)) } else { wrong[Character(f[0]), default: []].append((f[1], n)) }
        }
        let total = seen.values.reduce(0, +)
        rate = (wrong.values.joined().reduce(0) { $0 + $1.1 } + added.reduce(0) { $0 + $1.1 }) / total
        added = added.map { ($0.0, $0.1 / total) }
        wrong = wrong.filter { seen[$0.key] != nil }
    }

    func corrupt(_ text: String, _ target: Double, _ random: inout SeededRandom) -> String {
        guard target > 0 else { return text }
        let scale = target / rate
        func draw(_ options: [(String, Double)], _ total: Double) -> String? {
            var x = Double.random(in: 0..<1, using: &random) * total / scale
            for (letter, n) in options { x -= n; if x < 0 { return letter } }
            return nil
        }
        // The table holds both scripts; a Sorani model doesn't write single Latin letters.
        let script = isLatin(text)
        let added = added.filter { isLatin($0.0) == nil || isLatin($0.0) == script }
        var out = ""
        for c in text.lowercased() {
            out += draw(wrong[c] ?? [], seen[c] ?? 1) ?? String(c)
            out += draw(added, 1) ?? ""
        }
        return out
    }
}

/// nil for text with neither script, such as digits.
func isLatin(_ s: String) -> Bool? { s.unicodeScalars.first { $0.properties.isAlphabetic }.map { $0.value < 0x250 } }

func letterErrors(_ a: String, _ b: String) -> Int {
    let b = Array(b)
    var row = Array(0...b.count)
    for (i, x) in a.enumerated() {
        var previous = row[0]
        row[0] = i + 1
        for (j, y) in b.enumerated() {
            (previous, row[j + 1]) = (row[j + 1], min(row[j + 1] + 1, row[j] + 1, previous + (x == y ? 0 : 1)))
        }
    }
    return row[b.count]
}
