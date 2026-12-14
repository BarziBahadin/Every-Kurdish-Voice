// What the voice says for written numbers, times, dates and phone numbers.
// Expected words are written by hand from how Kurdish is spoken, not computed.
import Foundation
var failures = 0
func expect(_ written: String, _ variety: VoiceVariety, says want: String, line: Int = #line) {
    let got = SpokenText.spoken(written, variety)
    if got != want {
        failures += 1
        print("FAIL line \(line): \(written) [\(variety.rawValue)]\n  want: \(want)\n  got:  \(got)")
    }
}

// Plain numbers
expect("3", .sorani, says: "سێ")
expect("٣", .sorani, says: "سێ")
expect("3", .kurmanji, says: "sê")
expect("0", .sorani, says: "سفر")
expect("12", .kurmanji, says: "diwanzdeh")
expect("25", .sorani, says: "بیست و پێنج")
expect("25", .kurmanji, says: "bîst û pênc")
expect("90", .sorani, says: "نەوەد")
expect("100", .sorani, says: "سەد")
expect("250", .sorani, says: "دوو سەد و پەنجا")
expect("250", .kurmanji, says: "du sed û pêncî")
expect("1000", .kurmanji, says: "hezar")
expect("2026", .sorani, says: "دوو هەزار و بیست و شەش")
expect("2026", .kurmanji, says: "du hezar û bîst û şeş")
expect("1500000", .sorani, says: "یەک ملیۆن و پێنج سەد هەزار")
expect("ئەمە 2 دەرمانە", .sorani, says: "ئەمە دوو دەرمانە")

// Clock times: 12-hour words; a 24-hour time also says the part of the day.
expect("٩:٣٠", .sorani, says: "نیو سەعات دوای نۆ")  // "نۆ و" blends; see phrase_check
expect("9:30", .kurmanji, says: "neh û nîv")
expect("9:00", .sorani, says: "نۆ")
expect("9:15", .sorani, says: "پازدە خولەک دوای نۆ")
expect("3:30", .sorani, says: "سێ و نیو")
expect("9:30", .kurmanji, says: "neh û nîv")
expect("17:45", .sorani, says: "پێنج و چل و پێنج خولەک، ئێوارە")
expect("17:45", .kurmanji, says: "pênc û çil û pênc deqîqe, êvarê")
expect("21:00", .sorani, says: "نۆ، شەو")
expect("21:30", .sorani, says: "نیو سەعات دوای نۆ، شەو")
expect("کاتژمێر 3:30 وەرە", .sorani, says: "کاتژمێر سێ و نیو وەرە")

// Phone numbers: digit by digit, with a pause between groups (Iraqi mobiles: 0750 123 4567).
let mobile = "سفر حەوت پێنج سفر، یەک دوو سێ، چوار پێنج شەش حەوت"
expect("07501234567", .sorani, says: mobile)
expect("٠٧٥٠١٢٣٤٥٦٧", .sorani, says: mobile)
expect("0750 123 4567", .sorani, says: mobile)
expect("0750-123-4567", .sorani, says: mobile)
expect("07501234567", .kurmanji, says: "sifir heft pênc sifir, yek du sê, çar pênc şeş heft")
expect("+964 750 123 4567", .sorani, says: "نۆ شەش چوار، حەوت پێنج سفر، یەک دوو سێ، چوار پێنج شەش حەوت")
expect("ژمارەکەم 07501234567 ە", .sorani, says: "ژمارەکەم " + mobile + " ە")

// Dates: day, then "month N", then the year, with pauses.
let date = "چواردە، مانگی دوازدە، دوو هەزار و بیست و شەش"
expect("14/12/2026", .sorani, says: date)
expect("١٤/١٢/٢٠٢٦", .sorani, says: date)
expect("2026-12-14", .sorani, says: date)
expect("14/12/2026", .kurmanji, says: "çardeh, meha diwanzdeh, du hezar û bîst û şeş")
expect("14/12", .sorani, says: "چواردە، مانگی دوازدە")
expect("45/2/2026", .sorani, says: "چل و پێنج/دوو/دوو هەزار و بیست و شەش")  // not a date

// The voice gets the words too, not the digits.
if SpokenText.normalised("کاتژمێر 9:30", .sorani).contains(where: \.isNumber) { failures += 1; print("FAIL: digits reach the Sorani voice") }

// Sentences: split after each end mark and keep it, so long replies start playing quickly.
func expectSentences(_ text: String, _ want: [String], line: Int = #line) {
    let got = SpokenText.sentences(text)
    if got != want { failures += 1; print("FAIL line \(line): \(text)\n  want: \(want)\n  got:  \(got)") }
}
expectSentences("باشە، گوتت: دەرمان. ڕاستە؟", ["باشە، گوتت: دەرمان.", "ڕاستە؟"])
expectSentences("Erê!\nBaş e", ["Erê!", "Baş e"])
expectSentences("... ؟", [])

// Reply phrases, word for word.
func expectReply(_ reply: Reply, _ variety: VoiceVariety, _ want: String, line: Int = #line) {
    let got = reply.text(variety)
    if got != want { failures += 1; print("FAIL line \(line):\n  want: \(want)\n  got:  \(got)") }
}
expectReply(.reminderSet(hour: 9, minute: 30), .sorani, "باشە، نیو سەعات دوای نۆ، بەیانی، بیرت دەخەمەوە.") // round trip: «نۆ و نیو» lost the hour
expectReply(.done, .sorani, "باشە، تەواو بوو.")
expectReply(.cancelled, .sorani, "باشە، هیچ ناکەم.")
expectReply(.reminderSet(hour: 13, minute: 0), .kurmanji, "Baş e, saet yek, nîvro, ez ê bînim bîra te.")
expectReply(.reminderSet(hour: 0, minute: 5), .sorani, "باشە، سەعات دوازدە و پێنج خولەک، شەو، بیرت دەخەمەوە.")
expectReply(.reminderSet(hour: 16, minute: 0), .sorani, "باشە، سەعات چوار، ئێوارە، بیرت دەخەمەوە.") // same table as shown reminders (KurdishTime)
expectReply(.reminderSet(hour: 20, minute: 0), .sorani, "باشە، سەعات هەشت، شەو، بیرت دەخەمەوە.")
expectReply(.calling("کوڕەکەت"), .sorani, "ئێستا پەیوەندی بە کوڕەکەت دەکەم.")

print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
if failures > 0 { exit(1) }
