# Assistant: reminders, answers and spoken replies

**Goal:** reminders by voice (create, view, edit, cancel; one-time, daily, weekly; spoken "yes" to confirm), Kurdish answers to questions, spoken replies in the speaker's variety, follow-up questions, and New conversation. Works offline.

## Status

- **2026-12-14** · Owner: wake word "Bradar" (برادەر); must work with the phone locked; always confirm before acting; save history; priority answering questions > reminders > calling > spoken replies.

- **2026-12-14** · Owner: after calling, the top need is reminders of every kind, set however the person says it (any time, any repeat, any wording). Today's draft only handles one-time, daily and weekly with fixed phrasing.

- **2026-12-14** · Owner: replies must sound warm and use the same dialect as the speaker.

- **2026-12-14** · New need from the owner: older people should be able to say "call my son / brother / neighbour / grandson" and have the phone call that person. Not yet in the requirements list in desine.md; needs contacts access and family-word matching (son, grandson…) in all four varieties. iOS shows its own confirmation before an app places a call.

- **2026-12-14** · Reminders are drafted in `EveryKurdishVoice/Reminders.swift` but untested. They work only after Stop, triggered by "Every Kurdish Voice", "Ovanya" or "ئۆڤانیا" at the start of a transcript.
- **2026-12-14** · No answer model or Kurdish voice has been chosen. Meta MMS voices are non-commercial, so they're excluded.
- **2026-12-14** · Locked-screen listening and the wake phrase need a scope decision (D5): iOS doesn't let a third-party app wake on its own name while it isn't running.
- Waits on reliable live text. See [roadmap Phase 4](../../docs/roadmap.md#phase-4--assistant-february-onward).

## Tried, and what happened

| Date | Tried | Result |
| --- | --- | --- |
| 2026-12-13 | Reminder commands after Stop, with follow-up recordings that expire after 60 s | Built; not tested on the phone. |

- **2026-12-14** · Reminders from free Kurdish sentences: `ReminderParser` in `Reminders.swift` (rules, no model). Trigger «بیرم بخەرەوە» etc., any word order, times, days, weekdays, daily/weekly, "in 10 minutes". 27/27 Mac tests pass; not yet tried on the iPhone. Examples and limits: `.scratch/reminders/README.md`. Branch `claude/reminders-458894`.
- **2026-12-14** · Reminders on the iPhone (Debug, iOS 27.2.1, 2 runs, typed Kurdish): parser 8/8; sentence → proposal → «بەڵێ» → notification scheduled. Spoken input not yet tried. `.scratch/reminders/README.md`.
- **2026-12-14** · Reminder replies now Kurdish in the speaker's dialect (Sorani, Kurmanji, Badini); quarter-to, «بەیانی» read from context, meal and prayer words kept in titles, more older-people phrasings. 67/67 Mac tests. Kurmanji and Badini wording still needs a native speaker's check.
- **2026-12-14** · Saved history: `History.swift` (local JSON, no backup, delete one/all, `record(text:action:)`). 10/10 Mac tests. Needs pbxproj and UI hook-up by the integrator: `.scratch/history/README.md`.
- **2026-12-14** · Voice reminder commands: list («بیرخستنەوەکانم چین»), cancel one by title stem, cancel all; always a «بەڵێ» confirmation. Sorani, Kurmanji, Badini. History capped at 500 entries. 93/93 + 13/13 Mac tests; not on the iPhone yet.
- **2026-12-14** · Reminders self-grill (`grilling` + `tdd`): midnight and after-midnight days, twelve = noon, part-of-day default hours, «بۆ ماوەی N ڕۆژ» as bounded one-off notifications, duplicate guard. 127/127 Mac tests. Open: three times a day, every N days, iOS 64-notification limit (`.scratch/reminders/grill.md`).
- **2026-12-14** · `LanguageSettings.swift` (tdd): Sorani default, first-launch choice of 5, model/voice/reply per variety, auto-switch after 2 sentences in a row with one question, a no is remembered, Kurmanji/Badini one family. 42/42 Mac tests; builder wires it in (`.scratch/language/README.md`).
