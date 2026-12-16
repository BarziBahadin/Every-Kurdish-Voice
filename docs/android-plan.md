# Android plan

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](roadmap.md). All pages: [documentation index](README.md).

**14 December 2026 · Required, starts after Phase 3 of the [roadmap](roadmap.md). ~~Plan only for now: no Android code and no Android testing until the owner says so (owner, 2026-12-14).~~ Development started later on 2026-12-14 at the owner's request: native Kotlin + Jetpack Compose, no emulator, no large downloads.** Same product, same models, same rules: offline only, Kurdish only, large text, at most two taps, confirm before acting.

## What carries over unchanged

| Piece | iPhone today | Android |
| --- | --- | --- |
| Whisper models (Hawrami, Kurmanji, Southern) | whisper.cpp | whisper.cpp builds for Android (NDK); same `.bin` files |
| Sorani CTC model | ONNX Runtime 1.27 | ONNX Runtime Android package (MIT); same `.onnx` files |
| Streaming Kurdish model (when trained) | sherpa-onnx | sherpa-onnx has an official Android/Kotlin API; same `encoder/decoder/joiner.onnx` + `tokens.txt` |
| Kurdish wording, spelling lists, command phrases | `Spelling.json`, Swift code | Move phrases into shared JSON files both apps read |
| Accuracy eval | `engine/evals/asr/score.py` | Same script, same clips |

## What has to be rebuilt

- **App screens** in Kotlin with Jetpack Compose, following the same design rules.
- **Command understanding** (reminders, calling, questions): port the Swift logic to Kotlin. Keep one shared file of test sentences with expected results, so both apps must give the same answers.
- **Reminders:** Android alarms and notifications instead of iOS notifications.
- **Calling:** Android can dial a contact directly once the user grants permission. Keep the spoken "yes" confirmation anyway.

## Where Android is easier

- **Wake word "Bradar" with the phone locked:** Android allows a foreground service that keeps the microphone open with a visible notification. That makes the locked-screen requirement achievable, which iOS mostly doesn't allow. Battery use must be measured.

## Order of work

1. **Shared files first** (any time): move Kurdish phrases and test sentences out of Swift into JSON both apps read.
2. **A1 · Transcribe after Stop:** Hawrami sample on a physical Android phone. Proves the models run.
3. **A2 · Live text:** plug in the same Kurdish streaming model as the iPhone.
4. **A3 · Assistant features** in the priority order: answering questions, reminders, calling, spoken replies.
5. **A4 · Wake word with the phone locked**, then battery and heat tests.

## Needs from the owner

- A physical Android phone for testing. No spending, so it has to be one the owner already has or can borrow. The project's no-simulator rule applies to Android too.
- Google Play publishing costs a one-time fee. Leave it out until the owner decides; testers can install the app directly from a file.
