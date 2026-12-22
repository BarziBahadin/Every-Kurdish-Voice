# First-launch language and dialect switching

Owner (2026-12-14): Sorani by default; a choice at first launch (Sorani, Kurmanji, Badini, Southern, Hawrami), changeable later; switch automatically when another dialect is heard, asking once first.

[LanguageSettings.swift](../../ios/EveryKurdishVoice/LanguageSettings.swift) is pure logic, built with `tdd` in 4 red → green slices. 73/73 Mac tests: `.scratch/language/run-tests.sh`.

## What each variety uses

| Variety | Name shown | Recogniser (`SpeechModel` case) | Voice (`Documents/tts/…`) | Replies |
|---|---|---|---|---|
| Sorani | سۆرانی | `soraniLive`, else `omniASR` | sorani | Sorani |
| Kurmanji | Kurmancî | `kurmanji` | kurmanji | Kurmanji |
| Badini | بادینی | `kurmanji` (won on Badini clips) | kurmanji | Badini |
| Southern | کوردیی باشووری | `southern` | sorani (no Southern voice) | Sorani |
| Hawrami | هەورامی | `hawrami` | sorani (no Hawrami voice) | Sorani |

## Switch rule

- The same other dialect in **2 final transcripts in a row** → ask once, in that dialect: «وا دیارە بە هەورامی قسە دەکەیت. زمانەکە بگۆڕم بۆ هەورامی؟ بڵێ بەڵێ.»
- Yes → switch and save. No → remembered; never asked again for that dialect, until the person changes language by hand.
- Unsure detections («automatic») are ignored and don't break the count. No second question while one is waiting.
- Kurmanji and Badini count as one family (same recogniser), so a Badini user is never moved to Kurmanji, or the other way round.

## Which model listens (22 Dec 2026)

`KurdishVariety.model(picked:installed:)` decides: the model picked by hand in Settings while its files are there, else the dialect's own model. Sorani falls back to `omniASR`; if that is missing too, the app says the model is missing and never listens with the Hawrami model. The pick survives a restart; choosing a dialect, or «بەڵێ» to a switch, clears it.

## Hook-up (for the builder)

1. Add `LanguageSettings.swift` to `project.pbxproj` (Sources).
2. First launch: if `settings.needsFirstChoice`, show the five `KurdishVariety.allCases` with `.name`, then `settings.choose(_:)`. Put the same list in Settings for changing later. Setup is done by a family member, so this screen can be detailed.
3. Use `settings.current.recognizer` (or `fallbackRecognizer`) for the model, `.voice` for `Speaker`, `.replyDialect` for reminder replies.
4. After each final transcript: `let step = settings.heard(KurdishVariety.heard(recognizer: <SpeechModel case name>, text: text))`. On `.ask(v)`, show or speak `LanguageSettings.switchQuestion(to: v)`, and pass the spoken answer (بەڵێ / erê / ئەرێ → yes) to `settings.answerSwitch(yes:)`.

## Limits

- The Kurmanji model writes Latin, so Badini (Arabic script) is rarely told apart from Kurmanji. That's harmless because of the family rule.
- Stored in `UserDefaults` on the phone only.
- Kurmanji and Badini question wording not checked by a native speaker.
