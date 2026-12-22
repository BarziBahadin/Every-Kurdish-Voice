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

// Sorani, Southern and Hawrami: Latin letters are blocked too («کادژmies ceندa», audit 2026-12-22).
let arabicMask = KurdishText.allowedTokens(pieces, latin: false)
let arabicOnly = zip(pieces, arabicMask).filter(\.1).map(\.0)
check(arabicMask.count == pieces.count && arabicMask[0], "blank stays allowed without Latin")
check(!arabicOnly.dropFirst().joined().contains { ("a"..."z").contains($0) || ("A"..."Z").contains($0) || "çÇêÊîÎûÛşŞ".contains($0) }, "no Latin left")
for piece in allowed where !piece.unicodeScalars.contains(where: { $0.properties.isAlphabetic && $0.value < 0x0600 }) {
    check(arabicOnly.contains(piece), "«\(piece)» stays without Latin")  // Kurdish letters, digits, spaces, punctuation
}
for letter in "ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنهوۆەیێ" where allowed.contains(String(letter)) {
    check(arabicOnly.contains(String(letter)), "\(letter) allowed")
}

// Locale: the interface language first, then English, never an iOS guess such as Russian.
check(InterfaceLanguage.preferredLanguages("ckb") == ["ckb", "en"], "ckb fallback \(InterfaceLanguage.preferredLanguages("ckb"))")
check(InterfaceLanguage.preferredLanguages("kmr") == ["ku", "en"], "kmr fallback")
check(InterfaceLanguage.preferredLanguages("en") == ["en"], "en alone")

// Every transcript (Live Sorani, Whisper, OmniASR) goes through KurdishText.transcript before it is shown or saved.
func expectTranscript(_ heard: String, _ want: String, line: Int = #line) {
    let got = KurdishText.transcript(heard)
    check(got == want, "line \(line): «\(heard)» → «\(got)», want «\(want)»")
}
expectTranscript("سڵاو، چۆنی؟", "سڵاو، چۆنی؟")                       // Sorani unchanged
expectTranscript("Rojbaş, tu çawa yî?", "Rojbaş, tu çawa yî?")       // Kurmanji unchanged
expectTranscript("سەعات ٩:٣٠ و 10 خولەک.", "سەعات ٩:٣٠ و 10 خولەک.") // digits and punctuation
expectTranscript("پێنج پیاو", "پێنج پیاو")                           // پ is a Kurdish letter
expectTranscript("كوردي", "کوردی")                                   // Arabic ك and ي become ک and ی
expectTranscript("ھەولێر", "هەولێر")                                 // ھ becomes ه
expectTranscript("۱۲۳", "١٢٣")                                       // Persian digits become Kurdish digits
expectTranscript("سڵاو срачепа", "سڵاو")                             // Cyrillic dropped
expectTranscript("срачепа", "")                                      // nothing left: caller treats as no speech
expectTranscript("دایکم 😀 هات", "دایکم هات")                          // emoji dropped, no double space
expectTranscript("ئەمە 窝 ⁇ باشە", "ئەمە باشە")                       // Han and OmniASR's unknown mark dropped
expectTranscript("café niño", "caf nio")                             // é, ñ are not Kurmanji letters
// English uses only letters Kurmanji also has, so the letters alone can't tell them apart: kept.
expectTranscript("hello world", "hello world")

print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
