# Every Kurdish Voice — Android

Native Android app: Kotlin, Jetpack Compose, Material 3. Same rules as the iPhone app: never online, Kurdish
interface with large text, at most two taps, «بەڵێ» before any action, 3 s pause, history stays on the phone.

**Status (14 Dec 2026): builds on the Mac (`assembleDebug`, arm64 APK with sherpa-onnx 1.13.4) and all 366 `core` tests pass. Not yet run on a phone.**
The first build in Android Studio will likely show a few small compile errors to fix.

## Build on the Mac (no Android Studio)

The owner approved a small command-line install (2026-12-14), all user-local:
JDK 17 in `~/.local/jdk`, the Android SDK (platform-tools, android-35, build-tools 35.0.0) in `~/.local/android-sdk`.

```bash
export JAVA_HOME=~/.local/jdk/jdk-17.0.21.1+2/Contents/Home ANDROID_HOME=~/.local/android-sdk
./gradlew :core:test        # pure-logic tests
./gradlew assembleDebug     # app/build/outputs/apk/debug/app-debug.apk
```

`local.properties` (git-ignored) holds `sdk.dir`. Put `sherpa-onnx-1.13.4.aar` at `app/libs/sherpa-onnx.aar` first, or the app builds with speech marked missing.
Install only on a real Android phone with USB debugging on. **No emulator** (project rule). Android Studio also works: File → Open → `android/`.

## Layout

| Folder | What |
| --- | --- |
| `core/` | Pure Kotlin, no Android. All Kurdish logic, ported from the iOS Swift files, with JUnit 5 tests copied from the iOS checks. |
| `core/.../calling` | `CallMatcher`, `FamilyBook`, `CallConversation` (ask → «بەڵێ» → dial). From `Calling.swift`. |
| `core/.../reminders` | `ReminderParser`, `ReminderCommand`, `KurdishTime`, `Phrase`, `ReminderConversation`. From `Reminders.swift`. |
| `core/.../answers` | `QuickAnswer` (time, dates, Kurdish and Hijri calendars, prayer times, sums, torch, brightness, repeat, stop). From `Assistant.swift`. |
| `core/.../wake` | `WakeWord` («برادەر») and `WakeGate`. From `WakeWord.swift`. |
| `core/.../history` | `HistoryLog`, one local JSON file. From `History.swift`. |
| `core/Router.kt` | Routing order as on iOS: calling → reminders → fixed answers. |
| `app/` | Android: one activity, Compose screens, ViewModel + StateFlow, manual DI (`AppContainer`). |
| `app/.../wake/WakeService.kt` | Foreground service with a visible notification: hears «برادەر» with the screen locked. |
| `app/.../reminders` | AlarmManager alarms, notification, re-set after reboot. |
| `app/src/sherpa`, `app/src/nosherpa` | Speech engine bridge. The build picks `sherpa` only when the AAR is present. |

## Big files (not in Git)

Nothing big is downloaded by the app, ever. A family member copies these onto the phone once
(Android Studio → Device Explorer → `/data/data/org.everykurdishvoice.app/files/`, or `adb push` + `run-as`):

| What | Where on the phone | Source |
| --- | --- | --- |
| Live Sorani model | `files/streaming/encoder.onnx`, `decoder.onnx`, `joiner.onnx`, `tokens.txt` | The same four files the iPhone uses (`Documents/streaming`) |
| Sorani voice | `files/tts/sorani/model.onnx`, `tokens.txt` (+ `espeak-ng-data/` if the voice has it) | Same as iPhone `Documents/tts/sorani` |
| Kurmanji voice | `files/tts/kurmanji/…` same names | Same as iPhone `Documents/tts/kurmanji` |

And one file in the project, before building:

| What | Where | Source |
| --- | --- | --- |
| sherpa-onnx Android library (~30–40 MB) | `app/libs/sherpa-onnx.aar` | sherpa-onnx GitHub release, version 1.13.4 (same as iOS). **Ask the owner before downloading** (project rule). |

Without the AAR the app still builds and runs: answers, reminders, calling and history work with the
«بەڵێ» buttons, and the screen says the speech model is missing.

## Rules the code enforces

- **No network:** the manifest removes `INTERNET` and `ACCESS_NETWORK_STATE`, and the build fails
  (`check<Variant>NoNetwork`) if the merged manifest ever contains a network permission.
- **Nothing leaves the phone:** `allowBackup=false` and `data_extraction_rules.xml` exclude everything from cloud backup and device transfer.
- **Kurdish interface:** release builds always use Sorani (`Locales.kt`); debug builds follow the phone, so English is for debugging only.
- **Confirm first:** calls, reminders and deletions all wait for «بەڵێ» (spoken or the big button).

## Strings

- `res/values/` English — debug only.
- `res/values-b+ckb/` Sorani — the real interface. (`b+ckb` is Android's folder name for the 3-letter code `ckb`.)
- `res/values-b+kmr/` Kurmanji — **REVIEW: draft, needs a native speaker.** `res/values-b+sdh/` Southern Kurdish and `res/values-b+hac/` Hawrami — wording from the iOS String Catalog (which reuses Sorani text for both today). Badini uses Kurmanji. `AppStringsTest` checks every language has every string and uses the owner's words.
- Spoken replies for reminders: Kurmanji and Badini wording in `Phrase` is also marked REVIEW (same as iOS).

## Not done yet

- **Never run on a phone.** Needs a physical Android phone (owner has none yet).
- Kurdish dialect detection and the Whisper/CTC models for Kurmanji, Southern Kurdish and Hawrami (iOS has them; Android needs whisper.cpp / ONNX Runtime builds).
- The LLM answer model (Qwen Sorani on llama.cpp). Only fixed answers are ported.
- Reminder editor screen (a reminder heard without a time is kept as a draft and the user is asked again).
- The old «ئۆڤانیا …» reminder commands and the "morning or evening?" follow-up.
- Family photos grid on the home screen; first-launch dialect choice.
- Prayer times use Erbil (no location: the app asks for as few permissions as possible).
- Battery and heat test of the wake-word service. From the locked screen Android may block opening WhatsApp or the dial pad (no call is made then); normal calls with the phone permission work.
- **Re-sync with iOS:** synced with `main` at 190279c (`ios/EveryKurdishVoice`, 2026-12-14): dropped yes/no questions routed anew, shared `KurdishText`, own Sorani day/month names, `PendingWake`. Later iOS changes need porting again.
- **WhatsApp switch:** `CallConversation(allowWhatsApp)` is off by default, as on iOS; the app has no Settings switch for it yet.
- **PendingWake:** ported to `core/` but not wired in; the wake service pauses while the screen listens, so nothing is heard while busy yet.
- Exact alarms need "Alarms & reminders" allowed in Settings on Android 12+; without it reminders may ring a few minutes late.
