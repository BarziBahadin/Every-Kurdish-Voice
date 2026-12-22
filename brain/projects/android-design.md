# Android: the round-2 design

**Goal:** the look the owner chose (`.scratch/ui-v3/round-2.png`) on Android. Branch `android-design`, 2026-12-22. ~~New files only; the app doesn't use them yet.~~ (2026-12-22: connected, see below.)

## What there is

- `android/app/.../ui/calm/`: `CalmTheme.kt` (colours), `CalmParts.kt` (frame, buttons, tiles), `CalmScreens.kt` (the pages). Previews for Android Studio: `app/src/debug/.../calm/CalmPreviews.kt`.
- `res/values*/strings_calm.xml`: texts that `strings.xml` doesn't have. Kurmanji, Southern and Hawrami need a native speaker.
- `core/.../screen/ScreenRules.kt`: the half-second tap rule, initials, the last live word. `CalmDesignTest` checks contrast and that every language has every text.

## How it is connected (2026-12-22; replaces the plan that stood here)

`Page.of` in `ScreenRules.kt` picks one page; `MainActivity.CalmPages` shows it in the one `CalmFrame`. A question or the edit page also covers the other pages. `MainScreen`, `FamilyPhotosScreen` and the old sheet are deleted.

| Old function | Now |
| --- | --- |
| Family list, family photos by voice | Home (first two), «خێزان» → `FamilyScreen` (all) |
| Reminders, History | Two buttons on Home; the next reminder is a card above |
| Settings / Home button | Top corner: Settings on Home, Home elsewhere |
| «چی بڵێم؟» | Smaller button at the bottom |
| "Fix the text", «ئەمە ڕاستە» | `EditScreen` from the heard text on every result; `CheckScreen` when nothing was done |
| Yes/no | `QuestionScreen`; «کامیان؟» stays in `ConfirmSheet` |
| Notification settings | Second button of the result, before Undo |
| Recording-limit note | Small line above the large button |
| "Only on this phone" | Settings, under "Your data" |
| New: Copy, Share, Undo, hear again | "More" on `CheckScreen`; result pages |

## The seven fixes from the iPhone review (2026-12-22)

1 tapped reminder, 2 first reminder still there, 3 cancel a starting recording, 4 draft survives, 7 next reminder: all applied. 5 only for the phone's contact list and photos (the family book is read at once). 6 only a small gap in `WakeService`: Android holds no wake command, but one could finish just after Help.

## The owner's two wishes (2026-12-22)

- **Family:** only people someone chose; Android never guessed from Contacts. "Remove all family members" is at the bottom of family setup.
- **Google:** first choice when the app didn't understand, only after a tap (`googleSearch` in core, `MainActivity.searchGoogle`). The browser opens it, so there is still no internet permission. "What time is it?" left that page, as on the iPhone.
- `Deafness` in core now holds the rule from fix 6: Help during the writing down of a «برادەر» sentence drops it.

## Open

- **2026-12-22** · Three reviews done; the real problems are fixed. Left on purpose: Reminders, History, Settings, setup, command list, dial pad and camera have no Help button, as on the iPhone. TalkBack isn't told about a new page, because the app says every reply itself: check on a phone.
- **2026-12-22** · Older people: `Theme.kt` has no text under 20 sp now; dialogs use `DialogButton` (60 dp).

- ~~**2026-12-22** · The look is unchecked: nothing in the project draws screens on the Mac, and there is no Android phone.~~ (2026-12-22: first run on a borrowed Android 10 phone; the page sizes still need the visit in `docs/testing.md`.)
- ~~**2026-12-22** · A sentence that is only written down (no reply) and `limitNote` have no page in the design; decide where they show.~~ (2026-12-22: `CheckScreen`; a line above the large button.)
- **2026-12-22** · `IosParityTest` ("the iOS code has not changed since the export") fails on this branch: `main` has newer Swift files (1afbb28) than the export. Not from the design.
- **2026-12-22** · Not in the picture, added because the brief asks: "fix the text", and the History and reminders buttons on Home.

## Two size sliders and a faster first tap (2026-12-22, branch `android-buttons`)

- **Buttons:** `ButtonSize` in core (steps −2 to 3, 0 = as designed, key `buttonSizeStep`), handed down as `LocalButtonScale`. A new button takes `side()`, `part()` and `label()` from `ui/ButtonScale.kt`, never a fixed dp. Least 60 dp, 48 at the two smaller steps; Help and the family names never shrink. A low page limits the size so that Help and Speak fit (`fitting`).
- **Text:** the slider moves `Display.textStep`, as the voice commands do (`TextSize` in core: slider −2 to 6, voice to 8). Never over 2.5 times in all, with smaller steps on a phone whose own text is large. The two smaller steps go under 20 sp: the owner asked for them.
- **Speech model:** loading takes about 12 s on an Android 10 phone (debug build), so it starts when Home appears. Speak records at once and the model catches up. Two threads: four were not faster. `LoadOnce` holds it, and gives it back only when memory is short and nobody uses it.
- **Ignored tap:** not proven. In a measuring build the half second began 22 to 104 ms after Back, once per page, and refused nothing later; the taps that got lost never reached the app, while a finger was on the glass. Fixed on the way: with a reminder waiting, Home set the half second twice.
- **Idea, not done:** 12 s is mostly the speech library preparing the model. A model file prepared beforehand may load faster; it needs a new file, so ask the owner.
