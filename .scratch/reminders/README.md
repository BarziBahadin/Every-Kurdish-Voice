# Reminders from Kurdish sentences

Agent 3 of the [parallel plan](../../briefs/2026-12-14-parallel-plan.md). Branch `claude/reminders-458894`.

A spoken sentence such as «بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم» becomes a reminder proposal; after a spoken «بەڵێ» it is scheduled as a local notification. Rules only, no model, no network.

## Code

- `ReminderParser.parse(_:now:calendar:)` in [Reminders.swift](../../EveryKurdishVoice/Reminders.swift) returns a `ReminderRequest` (title, date, repeat), or nil when the sentence asks for no reminder.
- `Reminders.receive(_:)` tries the parser first. With a time it calls `propose` (the existing spoken-yes confirmation); without one it opens the editor with the title filled in.

## Hook-up

None needed. The app already calls `reminders.receive(text)` after every recording (`EveryKurdishVoiceApp.swift`, `transcribe`), and `Reminders.swift` is already in `project.pbxproj`. No new files, dependencies or permissions.

## Tests

```bash
.scratch/reminders/run-tests.sh
```

Compiles `Reminders.swift` with [ReminderParserTests.swift](ReminderParserTests.swift) for the Mac and runs them (pure date logic, no audio). 14 Dec 2026: 27/27 pass. Not yet tried on the iPhone with real speech.

## iPhone test · 14 Dec 2026

Debug build of this branch (Reminders.swift self-test), owner's iPhone 17 Pro Max, iOS 27.2.1, 2 runs. Typed Kurdish text only, no audio.
Launch argument `--test-reminders`: 8 sentences through the parser, then the full path: «بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم» → proposal → «بەڵێ» → notification.

- Parser: 8/8 both runs (Sorani, Kurmanji, Badini, one non-reminder).
- Full path: proposal shown, «بەڵێ» scheduled it, pending notifications 1 then 2 (one per run), both for 10:36.
- Logs: [iphone-reminders-1.txt](iphone-reminders-1.txt), [iphone-reminders-2.txt](iphone-reminders-2.txt).
- Not checked: a spoken sentence through speech recognition, and the banner itself appearing (owner to confirm).

## Examples (test time: Monday 14 Dec 2026, 10:00)

| Sentence | Title | When | Repeat |
| --- | --- | --- | --- |
| بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم | دەرمانەکەم بخۆم | today 17:00 | once |
| بیرم بخەرەوە سەعات ٥ی بەیانی دەرمانەکەم بخۆم | دەرمانەکەم بخۆم | tomorrow 05:00 | once |
| بیرم بخەرەوە کە سبەی سەعات ١٠ی بەیانی بچم بۆ لای دکتۆر | بچم بۆ لای دکتۆر | tomorrow 10:00 | once |
| سبەی سەعات دوو بیرم بخەرەوە تەلەفۆن بۆ کوڕەکەم بکەم | تەلەفۆن بۆ کوڕەکەم بکەم | tomorrow 14:00 | once |
| بیرم بخەرەوە ئێوارە سەعات حەوت و نیو نان بخۆم | نان بخۆم | today 19:30 | once |
| بیرم بخەرەوە کاتژمێر ٩:١٥ ئاو بخۆمەوە | ئاو بخۆمەوە | today 21:15 | once |
| ڕۆژانە سەعات هەشتی بەیانی بیرم بخەرەوە دەرمان بخۆم | دەرمان بخۆم | 08:00 | daily |
| بیرم بخەرەوە هەموو ڕۆژێک سەعات نۆی شەو حەبەکەم بخۆم | حەبەکەم بخۆم | 21:00 | daily |
| بەیانیان سەعات حەوت بیرم بخەرەوە پیاسە بکەم | پیاسە بکەم | 07:00 | daily |
| بیرم بخەرەوە دوای ١٠ خولەک چاکەکە بکوژێنمەوە | چاکەکە بکوژێنمەوە | in 10 min | once |
| بیرم بخەرەوە نیو سەعاتی تر نانەکە دەربهێنم | نانەکە دەربهێنم | in 30 min | once |
| بیرم بخەرەوە دوو سەعاتی تر | بیرخستنەوە (default) | in 2 h | once |
| هەموو هەینییەک سەعات دوازدە بیرم بخەرەوە بچم بۆ مزگەوت | بچم بۆ مزگەوت | Fridays 12:00 | weekly |
| یەک شەممە سەعات ١١ بیرم بخەرەوە بچم بۆ بازاڕ | بچم بۆ بازاڕ | Sunday 11:00 | once |
| بیرم بخەرەوە دووسبەی سەعات سێ و بیست و پێنج خولەک کۆبوونەوەم هەیە | کۆبوونەوەم هەیە | Wed 15:25 | once |
| بیرم بخەرەوە دوای نیوەڕۆ سەعات دوو بچمە دەرەوە | بچمە دەرەوە | today 14:00 | once |
| ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ | دەرمان | 21:00 | daily |
| بیرم بخەرەوە دەرمانەکەم بخۆم | دەرمانەکەم بخۆم | no time: editor opens | once |
| بيرم بخەرەوە سەعات 5 دەرمانەكەم بخۆم (Arabic ي/ك, Latin digit) | دەرمانەکەم بخۆم | today 17:00 | once |
| Bîne bîra min saet 5 dermanê xwe vexwim | dermanê xwe vexwim | today 17:00 | once |
| Sibê saet deh bîne bîra min biçim nexweşxaneyê | biçim nexweşxaneyê | tomorrow 10:00 | once |
| Her roj saet heşt bîne bîra min derman | derman | 20:00 | daily |
| Bîne bîra min piştî 10 deqeyan | (default) | in 10 min | once |
| بینە بیرا من سەعەت پێنج دەرمانێ خۆ بخۆم (Badini) | دەرمانێ خۆ بخۆم | today 17:00 | once |

Not reminders (parser returns nil): «سەعات چەندە», «ئەمڕۆ کەشەکە خۆشە», «کاتژمێر پێنج دەچم بۆ ماڵەوە».

## Rules worth knowing

- A request needs a trigger phrase: بیرم بخەرەوە / بێنەوە / بهێنەرەوە, یادم بخەرەوە, ئاگادارم بکەرەوە, بیرخستنەوە; Kurmanji bîne bîra min, bîra min bîne; Badini بینە بیرا من.
- No part of the day said: the sooner of the two clock times (at 10:00, «سەعات ٥» means 17:00). On a named day (سبەی, a weekday): 7–12 is morning, 1–6 afternoon.
- بەیانی is read as "morning". In some Sorani speech it means "tomorrow"; the spoken confirmation shows the time, so a wrong guess is caught before scheduling.
- A time already past on a named day («ئەمڕۆ سەعات ٨» at 10:00) gives no date, so the editor opens.

## Not done

- Quarter-to («کەم چارەک», «çaryek kêm»), "in the mornings" phrases other than بەیانیان/ئێواران/شەوان, monthly or yearly repeats, Southern Kurdish and Hawrami words.
- The confirmation text (`Reminder.summary`) is still English.
- Badini and Kurmanji words are from general knowledge, not checked by a native speaker.
