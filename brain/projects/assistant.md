# Assistant: reminders, answers and spoken replies

**Goal:** reminders by voice (create, view, edit, cancel; one-time, daily, weekly; spoken "yes" to confirm), Kurdish answers to questions, spoken replies in the speaker's variety, follow-up questions, and New conversation. Works offline.

## Status

- **2026-12-14** · Owner: wake word "Bradar" (برادەر); must work with the phone locked; always confirm before acting; save history; priority answering questions > reminders > calling > spoken replies.

- **2026-12-14** · Owner: after calling, the top need is reminders of every kind, set however the person says it (any time, any repeat, any wording). Today's draft only handles one-time, daily and weekly with fixed phrasing.

- **2026-12-14** · Owner: replies must sound warm and use the same dialect as the speaker.

- **2026-12-14** · New need from the owner: older people should be able to say "call my son / brother / neighbour / grandson" and have the phone call that person. Not yet in the requirements list in docs/design.md; needs contacts access and family-word matching (son, grandson…) in all four varieties. iOS shows its own confirmation before an app places a call.

- **2026-12-14** · Reminders are drafted in `ios/EveryKurdishVoice/Reminders.swift` but untested. They work only after Stop, triggered by "Every Kurdish Voice", "Ovanya" or "ئۆڤانیا" at the start of a transcript.
- ~~**2026-12-14** · No answer model or Kurdish voice has been chosen.~~ (struck 2026-12-14: answer model chosen, below)
- **2026-12-14** · Meta MMS voices are non-commercial, so they're excluded. (Restored 2026-12-14: lost when the line above was struck.)
- **2026-12-14** · Answer model chosen: SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani Q4_K_M (1.29 GB, Apache-2.0) on llama.cpp. Code in `ios/EveryKurdishVoice/Assistant.swift`, comparison in `.scratch/assistant/README.md`. Sorani only; no small model exists for the other three varieties. Not yet run: download needs owner approval.
- **2026-12-14** · Owner: 1.3 GB and even 0.4 GB are too big. Tested the 0.8B Sorani model at 7 sizes (812→322 MB) on the Mac: 1–4 of 10 everyday questions right at every size, even unshrunk. Recommended fixed answers (time, date, battery; `QuickAnswer`, 0 MB) and no model for now. Details: `.scratch/assistant/README.md`.
- **2026-12-14** · Manager agreed: fixed answers only, no model. `QuickAnswer` now covers time, weekday, Gregorian/Hijri/Kurdish date, maths, offline prayer times (Muslim World League, Erbil default, matches a public timetable within 1 min), battery and "what can you do?", in Sorani and Kurmanji (Latin). 42/42 Mac tests pass; no Kurdish speaker has checked the wording.
- **2026-12-14** · Phone commands added to `QuickAnswer` (torch, brightness, repeat, battery, stop) in Sorani, Badini (Arabic script) and Kurmanji; reply plus action, `Action.perform()` does torch and brightness. 73/73 Mac tests; torch and brightness not yet tried on the iPhone.
- **2026-12-14** · Locked-screen listening and the wake phrase need a scope decision (D5): iOS doesn't let a third-party app wake on its own name while it isn't running.
- **2026-12-14** · Calling by voice drafted in `ios/EveryKurdishVoice/Calling.swift` (branch `claude/calling-420690`): Sorani, Kurmanji and Badini family words (mum, dad, son, daughter, sister, brother, grandchild, neighbour) and contact names; Kurdish confirm, then `tel:`. 24 Kurdish text cases pass on the Mac; not yet wired into the app or run on the phone. Hawrami/Southern forms unverified. Examples and hook-up: `.scratch/calling/README.md`.
- **2026-12-14** · Calling round 2: yes/no in all dialects (unclear or silence never dials), "ring", WhatsApp (opens the chat: WhatsApp has no public call link), Kurdish digits and spoken digits, nicknames (کاکە، دادە), grandparents, uncles, aunt, wife, husband. 86 Mac checks pass.
- **2026-12-14** · Calling round 3: family roles linked at setup (`FamilyBook`, stored on the phone; "call my son" never guesses) and help («یارمەتی», «فریام کەون», hawar, alîkarî): one «بەڵێ» calls the emergency contact, «١١٢» calls 112. 130 Mac checks pass. Open question for the owner: also offer the local numbers 104 and 122?
- **2026-12-14** · Code review plus TDD on QuickAnswer: fixed 7 misroutes (e.g. «بانگی دایکم بکە» gave prayer times, «بەسەر» triggered stop, «کەمێک زیاتر» made the screen darker). Removed the unused llama class (history: 805a276). 98/98 Mac tests pass. Open for the owner: torch and brightness act without confirmation.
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
- **2026-12-14** · Review fixes on calling (branch `claude/calling-420690`): «نەخێر» always beats 112; failed WhatsApp never falls back to a call; «بانگ» and reminder sentences are not calls; FamilyBook moved from UserDefaults to a backup-excluded file; wake mic removes its tap when start fails.
- **2026-12-14** · Reminders self-grill (`grilling` + `tdd`): midnight and after-midnight days, twelve = noon, part-of-day default hours, «بۆ ماوەی N ڕۆژ» as bounded one-off notifications, duplicate guard. 127/127 Mac tests. Open: three times a day, every N days, iOS 64-notification limit (`.scratch/reminders/grill.md`).
- **2026-12-14** · `LanguageSettings.swift` (tdd): Sorani default, first-launch choice of 5, model/voice/reply per variety, auto-switch after 2 sentences in a row with one question, a no is remembered, Kurmanji/Badini one family. 42/42 Mac tests; builder wires it in (`.scratch/language/README.md`).
- **2026-12-14** · **First owner voice test on the iPhone (build 190279c): 5/5 passed.** Family setup, tap-to-call confirm, spoken call confirm, a spoken reminder with «بەڵێ» (it fired), spoken time, and torch by voice. Not yet tested: the Action Button and «برادەر» with the phone locked.
- **2026-12-14** · Owner's wording choices applied (`tdd`): «سەعات», «مۆبایل», «قوفڵ», command-style buttons, «نا» on yes/no dialogs. One part-of-day table in `KurdishText.partOfDay` serves answers, reminders and the voice. `QuickAnswer.knows` lets `Routing` check a question without touching "repeat" memory. 104/104 answer tests.
- 2026-12-14 · Mac tests broke after Design A: run-tests.sh compiled a MacTheme stub instead of Theme.swift/DesignA.swift (now Mac-capable). Fixed by compiling the real files; stub keeps only calmList (lives in App.swift, .insetGrouped is iOS-only).
- **2026-12-14** · User profile (`tdd`, branch `claude/zealous-davinci-ccf4c0`): gender (man/woman) and an optional name, asked in the first-launch screen and in Settings («دەربارەی خۆت»), stored in the family book file (on the phone, not backed up). Dialect was already stored (`LanguageSettings`). A man's family list shows «ژن», a woman's «مێرد»; «خێزان», «هاوسەر» and hevser mean the spouse the user's gender implies (no gender: wife, as before). Replies name the contact, and Sorani/Kurmanji "you" has no gender, so no reply wording needed changing. The name is stored but not used yet. 156/156 calling checks; not yet seen on the iPhone.
- **2026-12-17** · 100 fixed voice commands (`grilling`, `tdd`, `code-review`): words in `VoiceCommandCatalog.swift`, misheard-letter matching in `CommandMatcher.swift`, actions in `VoiceCommands.swift`, asked first by `Routing.commandsFirst`. On the Mac with **simulated** mistakes: at 13% wrong letters the right command runs 88% of the time and a wrong one 0.1%; no command ran on 507 ordinary sentences. Not yet tried with real speech. Wording in all dialects is unchecked (`.scratch/voice-commands/words-to-check.md`). Spec and tests: `.scratch/voice-commands/`.
- **2026-12-17** · Review lessons: negated verbs («نەمخوارد») matched the command they deny, so "I didn't take my medicine" logged a dose; now blocked, but a lost «نە» can still slip through. Location can't ask permission while locked, so commands that need the screen say "unlock the phone first".
