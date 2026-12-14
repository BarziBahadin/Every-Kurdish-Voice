// Russian-output bug (2026-12-14): OmniASR CTC is multilingual and wrote «срачепа» in Automatic mode.
// Run: zsh .scratch/kurdish-only/run-tests.sh
import Foundation

var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }

// Pieces Kurdish can be written with: Arabic-script Sorani/Southern/Hawrami, Latin Kurmanji, digits, punctuation.
for piece in ["سڵاو", "ڕێ", "ۆ", "ە", "ڤ", "٤٥", "؟", "،", "ê", "Ş", "çû", "R", "12", " ", ".", "", "\u{200C}"] {
    check(KurdishText.canWrite(piece), "should allow «\(piece)»")
}
for piece in ["п", "срачепа", "窝", "搓", " ⁇ ", "ы", "α", "ש", "ก", "é", "ñ"] {
    check(!KurdishText.canWrite(piece), "should block «\(piece)»")
}

// The real OmniASR vocabulary: the mask keeps blank (0) and blocks every Cyrillic piece.
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let pieces = try! JSONDecoder().decode([String].self, from: Data(contentsOf: url))
let mask = KurdishText.allowedTokens(pieces)
check(mask.count == pieces.count, "mask size")
check(mask[0], "blank stays allowed")
for (index, letter) in [(606, "п"), (3896, "с"), (4780, "р"), (4808, "а"), (6961, "ч"), (9574, "е")] {
    check(pieces[index] == letter && !mask[index], "Cyrillic \(letter) at \(index) blocked")
}
let allowed = zip(pieces, mask).filter(\.1).map(\.0)
check(allowed.contains("ڵ") && allowed.contains("ێ") && allowed.contains("ê"), "Kurdish letters allowed")
check(!allowed.joined().unicodeScalars.contains { (0x0400...0x04FF).contains($0.value) }, "no Cyrillic left")

// Locale: the interface language first, then English, never an iOS guess such as Russian.
check(InterfaceLanguage.preferredLanguages("ckb") == ["ckb", "en"], "ckb fallback \(InterfaceLanguage.preferredLanguages("ckb"))")
check(InterfaceLanguage.preferredLanguages("kmr") == ["ku", "en"], "kmr fallback")
check(InterfaceLanguage.preferredLanguages("en") == ["en"], "en alone")

print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
