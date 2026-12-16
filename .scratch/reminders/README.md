# Reminders from Kurdish sentences

Agent 3 of the [parallel plan](../../briefs/2026-12-14-parallel-plan.md). Branch `claude/reminders-458894`.

A spoken sentence such as «بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم» becomes a reminder proposal; after a spoken «بەڵێ» it is scheduled as a local notification. Rules only, no model, no network.

## Code

- `ReminderParser.parse(_:now:calendar:)` in [Reminders.swift](../../ios/EveryKurdishVoice/Reminders.swift) returns a `ReminderRequest` (title, date, repeat), or nil when the sentence asks for no reminder.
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

### Added 14 Dec 2026 (second round)

26 more sentences in [ReminderParserTests.swift](ReminderParserTests.swift): quarter-to («پێنج کەم چارەک», «هەشت کەم دە خولەک», «çaryek kêm heft»), «هەموو بەیانییەک», «ئەمشەو», «یەکشەممەی داهاتوو», «دوای چارەکێک», «لەبیرم مەچێت», «بیرخستنەوەیەک دابنێ», medicine, prayer, school and doctor reminders, Kurmanji «her sibeh», «îşev», and Badini «سوبەهی», «ئەینی». Plus 12 checks of the Kurdish reply wording. Total 67/67 pass on the Mac.

Not reminders (parser returns nil): «سەعات چەندە», «ئەمڕۆ کەشەکە خۆشە», «کاتژمێر پێنج دەچم بۆ ماڵەوە».

## Replies

Every reply is Kurdish, in the dialect of the last sentence: Latin letters → Kurmanji, Arabic script with Badini words (ڤ, بیرا، سەعەت…) → Badini, else Sorani. A one-word answer such as «بەڵێ» keeps the dialect. Times are said the way people say them: «سبەی سەعات ٥ی ئێوارە», «هەموو ڕۆژێک سەعات ٨ی بەیانی», with Kurdish digits. Confirmation: «بیرت دەخەمەوە: «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ٥ی ئێوارە. ڕاستە؟ بڵێ بەڵێ.» Yes words: بەڵێ، ئا، باشە، erê، ئەرێ.

## Voice commands about saved reminders

`ReminderCommand` (rules) runs before the new-reminder parser in `receive`.

- List: «بیرخستنەوەکانم چین», «بیرخستنەوەکانم بخوێنەوە», «چ بیرخستنەوەیەکم هەیە», «Bîranînên min çi ne», «بیرئینانێن من چنە». Reply: «ئەمانە بیرخستنەوەکانتن:» and a numbered list with Kurdish times, ready to be read aloud.
- Cancel one: «بیرخستنەوەی دەرمانەکە هەڵبوەشێنەوە», «… بسڕەوە», «… لابە», «Bîranîna dermên betal bike», «بیرئینانا دەرمانی ژێ ببە». Matches by word stem («دەرمانەکە» finds «دەرمانەکەم بخۆم»). One match → «بەڵێ» confirmation; several → "which number?"; none → «بیرخستنەوەیەکی وام نەدۆزییەوە.»
- Cancel all: «هەموو بیرخستنەوەکان بسڕەوە», «بیرخستنەوەکانم بسڕەوە», «Hemû bîranînan jê bibe», «هەمی بیرئینانان ژێ ببە». Asks «هەموو بیرخستنەوەکانت بسڕمەوە؟ ٣ دانەن. بڵێ بەڵێ.» first.
- Every cancel needs a reminder word (بیرخستنەوە / bîranîn / بیرئینان), so «ئەم نووسینە بسڕەوە» is ignored.

Tests: 20 command sentences and 6 title lookups in the same test file; 93/93 pass on the Mac. The cancel and list flow that touches the notification center isn't covered by Mac tests (it needs the phone).

## Self-grill round (14 Dec 2026)

Skills used: `grilling` (on myself; decisions in [grill.md](grill.md)), then `tdd` in 4 red → green slices: phrasing, wrong day and AM/PM, "for N days", duplicates. 22 new checks; 127/127 pass on the Mac.

- Repeated trigger, «تکایە»/«گیان»/«ji kerema xwe» kept out of titles, «١٠.٣٠», «سەعاتێک و نیو».
- Only a part of the day → 8 morning, 12 noon, 18 evening, 21 night.
- «ئەمشەو سەعات ١٢» is after midnight; «سبەی» said before 04:00 means the same morning; «سەعات ١٢» alone is noon.
- «بۆ ماوەی حەوت ڕۆژ», «بۆ ماوەی هەفتەیەک», «heta 5 rojan» → daily for N days, scheduled as one-off notifications (`<id>#<n>`, at most 30), so the repeat stops by itself. The confirmation adds «، ٧ جار».
- «هەموو دوو ڕۆژ جارێک» → no guess; the editor opens.
- The same title, repeat and time already scheduled → «ئەم بیرخستنەوەیەت پێشتر هەیە، دووبارەم نەکردەوە.», nothing added.
- Cancel and update remove every notification of a reminder (ID prefix). Not testable on the Mac; needs a phone run.

## Rules worth knowing

- A request needs a trigger phrase: بیرم بخەرەوە / بێنەوە / بهێنەرەوە, یادم بخەرەوە, ئاگادارم بکەرەوە, بیرخستنەوە; Kurmanji bîne bîra min, bîra min bîne; Badini بینە بیرا من.
- No part of the day said: the sooner of the two clock times (at 10:00, «سەعات ٥» means 17:00). On a named day (سبەی, a weekday): 7–12 is morning, 1–6 afternoon.
- «بەیانی» from context: right after the hour («٥ی بەیانی») it is "morning". Elsewhere, if another part of the day is named («بەیانی سەعات ٥ی ئێوارە»), it is "tomorrow"; if not, it is the next morning at that time. The spoken confirmation catches a wrong guess.
- «نانی بەیانی», «نوێژی نیوەڕۆ» and similar stay in the title; they are not read as times. Prayer names give no time on their own (prayer times change daily), so the editor opens.
- A time already past on a named day («ئەمڕۆ سەعات ٨» at 10:00) gives no date, so the editor opens.

## Not done

- Monthly or yearly repeats, several times in one sentence («٨ی بەیانی و ٨ی ئێوارە»), «چارەکێکی ماوە بۆ پێنج», Southern Kurdish and Hawrami words (they get Sorani replies).
- Reminder list and editor screens still have English labels (allowed for debugging); every spoken or written reply is Kurdish.
- Badini and Kurmanji words are from general knowledge, not checked by a native speaker.
