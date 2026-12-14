# Kurdish text check · 14 December 2026

I checked every Kurdish string the app shows or speaks on `integration` (7697f52, merged into `claude/answers-12dde7`): the String Catalog (105 Sorani entries), the reply phrases in `Speaker.swift`, `Reminders.swift`, `Calling.swift` and `Assistant.swift`, the Siri phrases in `ListenIntent.swift`, and the spelling word list `Spelling.json`. Skills used: `research` (spelling sources, see [spelling-sources.md](spelling-sources.md)) and `tdd` (tests for the changes to `Assistant.swift`).

Rules applied ([spelling-sources.md](spelling-sources.md)): ی not ي/ى; ک not ك; ە not ه/ه+ZWNJ for the vowel; ه (not ھ) for /h/; no ZWNJ in display text; ٠–٩ digits; وو for long u.

## Letters: result

- **Shown and spoken text: clean.** No ي ك ى ة, no ZWNJ, no Persian digits in any String Catalog value or reply phrase. The only ي/ك are in normaliser code and in the deliberate hint button «پیتی کوردی بەکاربهێنە (ي → ی، ك → ک)».
- **`Spelling.json` (spelling suggestions): fixed.** 71 entries had ى U+0649 or ھ U+06BE. For example, Sorani `جیھان`, `ڕێگەى`, `گشتى`, `لە ڕێگەى`; most of the rest are Hawrami. Each now uses ی/ه. Where the fixed word was already in the list, I removed the duplicate.

## Fixed on this branch

| # | File | Was | Now | Why |
| --- | --- | --- | --- | --- |
| 1 | `Assistant.swift` | Date said «کانونی یەکەم» and Friday «ھەینی» (iOS's CLDR ckb names) | Own lists: «کانوونی یەکەم», «هەینی» | CLDR has these spelling errors; `Reminders.swift` already writes «کانوونی». The same date now reads the same in answers and reminders. |
| 2 | `Assistant.swift` | 19:00–19:59 was «شەو» | «ئێوارە», same hours as `KurdishTime.clock` | The same time was called evening in reminders and night in answers. |
| 3 | `Assistant.swift` | «یارمەتیم بدە» answered "what can you do?" | Removed | «یارمەتی» is the emergency call in `Calling.swift`; a help request must never get a feature list. |
| 4 | `Speaker.swift` | «ئێستا تەلەفۆن بۆ \(name) دەکەم.» | «ئێستا پەیوەندی بە \(name) دەکەم.» | `Calling.swift` and the String Catalog say «پەیوەندی … دەکەم» everywhere. |
| 5 | `Spelling.json` | ى / ھ in 71 entries | ی / ه | Non-standard letters (rules 1 and 4). |

Tests: `.scratch/assistant/tests/main.swift` passes 101/101, including new checks for the Friday spelling, December, 19:30, and «یارمەتیم بدە» → not a fixed answer. The app builds for iPhone (`xcodebuild`, generic iOS, no signing).

## For the owner or the file's agent (not changed: wording choices)

| # | File(s) | Issue | Suggestion |
| --- | --- | --- | --- |
| 6 | `Reminders.swift` vs `Assistant.swift`, `Speaker.swift` | "o'clock" is «سەعات» in reminders but «کاتژمێر» in answers and spoken reminder confirmations | Pick one. «کاتژمێر» is the standard written word. «سەعات» is what older people say. Both are understood as input. |
| 7 | Speaker, Reminders, Assistant | Part of day: `Speaker.time` says «دوای نیوەڕۆ» for 12–17 and «ئێوارە» for 17–21; the other two use «نیوەڕۆ» 12–15 and «ئێوارە» 15–20 | One shared table, e.g. `KurdishTime`. 16:00 is currently «دوای نیوەڕۆ» when spoken but «ئێوارە» when shown. |
| 8 | String Catalog, `ListenIntent.swift` | "locked" is «قفڵە» in one place and «قوفڵە» in another | Use one spelling (no source found to settle it; ask a speaker). |
| 9 | String Catalog, `Reminders.swift`, `ListenIntent.swift` | The phone is called «ئایفۆن» (6×) and «مۆبایل» (4×) | Older users say «مۆبایل»; use it in spoken text at least. |
| 10 | String Catalog | "Stop listening" = «گوێ مەگرە» ("don't listen") | «گوێگرتن بوەستێنە» says what the button does. |
| 11 | String Catalog | Buttons mix verbal nouns («هەڵوەشاندنەوە», «پاشەکەوتکردن», «وەستان») and commands («دەست پێبکە», «قسە بکە») | For older users, prefer short commands: «پاشەکەوتی بکە», «بوەستە», «نا». |
| 12 | String Catalog | "Cancel" «هەڵوەشاندنەوە» is long and formal | «پاشگەزبوونەوە» or simply «نا» on confirm screens. |
| 13 | `Reminders.swift` (Badini) | «نەهـ» uses a tatweel ـ to show the final h | AsoSoft accepts هـ; spoken voices may read the tatweel badly. Check with a Badini speaker. |
| 14 | `Spelling.json` (Hawrami) | 17 Hawrami words end in ه where Sorani would write ە (e.g. «هەمیشه», «نیشانه») | Looks like the source corpus; needs a Hawrami speaker. |
| 15 | `Routing.swift` | `callingFirst` calls `QuickAnswer.answer(text)` just to test it, which also overwrites "repeat that" memory (`lastReply`) | Not a spelling issue, but a bug: "repeat" may repeat an answer that was never spoken. Add a side-effect-free check. |

Words the research could only weakly confirm (need a native speaker): پاتری vs باتری (ckb.wikipedia: 67 vs 26 hits), بیرخستنەوە, ئایار.

## Round 2 · owner's choices applied (14 December 2026, owner: "OK to all")

| Item | File(s) | Now |
| --- | --- | --- |
| 6 o'clock | `Assistant.swift` (time, prayer, help), `SpokenText.swift` (spoken reminder), `Reminders.swift` (example) | «سەعات» everywhere spoken or shown. «کاتژمێر» is still understood as input. |
| 7 part of day | `KurdishText.partOfDay`, used by `Assistant.swift`, `Reminders.swift` (`KurdishTime.clock`), `SpokenText.swift` | One table: 5–12 بەیانی, 12–15 نیوەڕۆ, 15–20 ئێوارە, else شەو. Spoken «دوای نیوەڕۆ» and Kurmanji «piştî nîvro» are gone. |
| 8 locked | String Catalog | «قوفڵە», as in `ListenIntent.swift` |
| 9 phone | String Catalog (6 strings) | «مۆبایل» instead of «ئایفۆن» |
| 10–11 buttons | both String Catalogs | Command style: «بوەستە», «پاشەکەوتی بکە», «لەبەری بگرەوە», «بیسڕەوە», «هەمووی بسڕەوە», «لایبە», «دواتر», «بینێرە», «دەستکاری بکە», «ڕێکخستنەکان بکەرەوە», «وەڵامەکە بخوێنەوە», «ئاستی دەنگ بسڕەوە», «دەقەکە بسڕەوە», «گوێگرتن بوەستێنە». Sorani, Southern and Hawrami share these values, as before. |
| 12 cancel | `EveryKurdishVoiceApp.swift` + String Catalog | The yes/no dialogs (clear text, delete all history) now have «نا» (new key "No"). The toolbar «هەڵوەشاندنەوە» is unchanged: it isn't a yes/no screen. |
| 15 repeat bug | `Routing.swift`, `Assistant.swift` | `Routing.callingFirst` now uses `QuickAnswer.knows`, which leaves "repeat that" memory alone. |

Still open: 13 (Badini «نەهـ») and 14 (Hawrami final ه) wait for a native speaker. The general "Cancel" button text is still a verbal noun.
Tests: answers 104/104, spoken text all pass, reminders 127/127. The app builds for iPhone.

Round 3 (14 Dec 2026): after merging main with Design A, two new strings still used old words. «قفڵ» became «قوفڵ» (Action Button help, Lock Screen hint; String Catalog), and the Siri shortcut title «گوێ مەگرە» became «گوێگرتن بوەستێنە» (`ListeningShortcuts.swift`).
