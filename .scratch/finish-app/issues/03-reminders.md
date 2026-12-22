# 03 · Reminders people can trust
Status: done (merged 22 Dec 2026)

Goal: the time that is set is the time the person said; if unsure, ask.

Files: `Reminders.swift`, `SpokenTime.swift`, `reminderReply` in `EveryKurdishVoiceApp.swift`, `Localizable.xcstrings`. Number helper: `KurdishNumbers`. Tests: `.scratch/reminders/`, `.scratch/voice-commands/real/`.

## Do
1. **Compound numbers.** «بیرم بخەرەوە دوای بیست و پێنج خولەک چاکەکە بکوژێنمەوە» sets 25 minutes with a clean title; today it sets 5. Cover hours, minutes and days, digits (٢٥, 25), Kurmanji ("bîst û pênc"), and «سەعاتێک و نیو» as before.
2. **Dates.** «بیرم بخەرەوە ٢٥ی کانوونی یەکەم سەعات نۆ بچم بۆ دکتۆر» sets 25 December, next year if it has passed. Support the month names the app already uses (reuse its lists) plus common Kurdish-calendar names if the app has the conversion. If a day or month can't be resolved, ask or open the editor with what is known. Never silently use today.
3. **Two times.** "Daily at 8 am and 8 pm" makes two reminders, read back together under one yes. If that needs a large change, open the editor and say only one time was understood.
4. **Yes/no buttons** «بەڵێ» / «نەخێر» on every reminder question. Spoken replies use `CallMatcher.answer` (another agent is making it strict; keep its signature).
5. **Changing by voice.** «بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦» changes that reminder after a yes.
6. **Safe editing.** Add the new reminder first, then remove the old one; a failed add leaves the old one.
7. **64 limit.** iOS keeps 64 pending notifications. Count before saving; if it wouldn't fit, say so and don't save. Say how long a long repeating reminder really runs.
8. **Kurdish screens.** Translate every English text in the list and editor, including Once/Daily/Weekly. Delete the old «ئۆڤانیا» help text.
9. **Locked phone.** Don't read the reminder list aloud when locked: say "unlock the phone first". Setting a reminder while locked still works.

## Done when
Each sentence is a test, the 127 old checks pass (change one only if it asserted a bug, and say so), and the app builds.
