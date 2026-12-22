# Every Kurdish Voice — Android

Native Android app: Kotlin, Jetpack Compose, Material 3. Same rules as the iPhone app: never online, Kurdish
interface with large text, at most two taps, «بەڵێ» before calls, messages and deleting, 3 s pause, history stays on the phone.

**Status (22 Dec 2026): builds on the Mac (`assembleDebug`, arm64 APK with sherpa-onnx 1.13.4). All 589 `core` tests pass, none is skipped.** `IosParityTest` compares calls, Help, answers and reminders with the iPhone's code (`d2ea066`). It has the new design, both size sliders, 213 commands and loads the speech model in the background. One short trial on an Android 10 phone passed, before the newest rules for calls, Help and reminders; the [full check](../docs/testing.md#check-on-an-android-phone) is open.
How it fits with the iPhone app: [architecture](../docs/architecture.md).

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
| `core/.../commands` | 213 of the iPhone's 214 fixed voice commands ([spec](../.scratch/voice-commands/spec.md)): words (`voice-commands.json`), `CommandMatcher`, `VoiceCommands` (the conversation), `CommandAnswers`, `CommandStore` (notes, lists, health log). From `VoiceCommand*.swift` and `CommandMatcher.swift`. |
| `core/.../history` | `HistoryLog`, one local JSON file. From `History.swift`. |
| `core/Router.kt` | Routing order as on iOS: repair of a misheard "remind me" and time (never of a cry for help) → Help → the fixed commands → calling → reminders → fixed answers. While the Help question is open, a cry or a word of danger never goes to a command. |
| `app/` | Android: one activity, Compose screens, ViewModel + StateFlow, manual DI (`AppContainer`). |
| `app/.../wake/WakeService.kt` | Foreground service with a visible notification: hears «برادەر» with the screen locked. |
| `app/.../commands` | What the commands need from Android: `PhoneDevice` (intents, location, battery), `Alarms`, `CameraSession`, `FindPhoneSound`, `PermissionAsker`. |
| `tools/command-export` | Writes the command words, and what the iOS matcher and routing do with them, from the Swift code; see below. |
| `tools/ios-export` | Writes the iOS results for reminders, numbers, calling and Help. |
| `app/.../reminders` | AlarmManager alarms, notification, re-set after reboot. |
| `app/src/sherpa`, `app/src/nosherpa` | Speech engine bridge. The build picks `sherpa` only when the AAR is present. |

## Voice commands stay the same as on iOS

The Swift code is the source. After a change to `VoiceCommandCatalog` or `CommandMatcher`, port the matcher change by hand, then run (Mac only, a few minutes; without a git ref it uses this folder's iOS code):

```bash
android/tools/command-export/export.sh [git ref]
```

It writes `core/src/main/resources/voice-commands.json` (words, groups and "try this first" list) and
`core/src/test/resources/voice-commands-ios.json` (over 4,400 sentences: every title, example and a random wording of every
command, politely, reordered, misheard; `IosCommandParityTest` compares each one).

For `SpokenTime`, `Routing`, `Reminders`, `WakeWord`, `VoiceCommands.swift` (numbers), `Calling.swift` or `Assistant.swift` (fixed answers):

```bash
android/tools/ios-export/export.sh
```

It writes `core/src/test/resources/ios-results.json` for `IosParityTest`: reminders, the repair, numbers, calls, Help, whether an answer exists, the strict yes, 112. It also
writes `commands.json`, the old list of 100, which the app no longer reads.

`VoiceCommandsTest` is the iOS check
`.scratch/voice-commands/actions`, adjusted for Android; `CallSafetyTest` is round 5 of `.scratch/calling/main.swift`
(its sentence lists are copied into `SafetySentences.kt`, `HelpSentences.kt` and `extra.swift`).

**Left out:** "how is the weather?", which opens the weather app on the iPhone (`leftOut` in `tools/command-export/main.swift`). No Android intent opens a weather app on every phone, and this app can't look the weather up. The matcher knows the words, so the question isn't taken for another command.

What differs from iOS, on purpose:

- **Calendar, photos, music, messages, email:** open the phone's own app of that kind. Without one it says «… نەکرایەوە».
- **Volume:** says how loud it is and to press the side button. It doesn't change it: Android would allow that, the iPhone doesn't, and the apps should match.
- **Smallest text:** the two smaller steps are 90 % and 80 % of the phone's size, on the iPhone 88 % and 76 %.
- **Decimals:** "2.05" is read as 2.05; iOS reads 2.5 (`SpokenAmounts`).
- **Vowel marks:** Swift counts a letter with a mark above it («دلیْ») as another letter, Kotlin doesn't. So with such spelling a few more words of danger keep an open Help question open here (9 of 9,224 compared sentences, no other difference).

- **Alarms:** AlarmManager plus a notification that rings until stopped (5 minutes at most). The first use opens the phone's "Alarms & reminders" page.
- **"Is the internet on?":** the app has no network permission, so it only says «نەخێر» when airplane mode is on and Wi-Fi off; otherwise it opens the phone's internet page.
- **Maps:** "nearest …" opens any map app (`geo:`), the rest Google Maps links. Nothing goes to Apple Maps.
- **Camera:** photos open the phone's camera app. Selfie and magnifier are our own screen, with Kurdish words.
- **Video calls:** Google Meet instead of FaceTime; with WhatsApp, the chat opens.
- **Find my phone:** also turns the alarm volume up, and back after. iOS doesn't allow that.
- **Calls from a locked phone:** with the phone permission Android calls straight away; «سەرەتا مۆبایلەکە بکەرەوە» is said only when the call can't open (no phone permission and the app not on screen).
- **Same recording twice:** iOS passes a recording id so one recording heard twice isn't a second Help. Android has one microphone user at a time, so it needs none.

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

- **Regular expressions:** Android uses ICU, not Java's engine. `(?U)` crashes there while every Mac test passes; write `\p{Nd}` for digits (`AppManifestTest` guards it).
- **No network:** the manifest removes `INTERNET` and `ACCESS_NETWORK_STATE`, and the build fails
  (`check<Variant>NoNetwork`) if the merged manifest ever contains a network permission.
- **Google, only after a tap:** when the app doesn't understand, it offers «لە گووگڵ بگەڕێ». A tap gives the words on the screen, never the voice, to the phone's browser, which asks Google; Google's own privacy rules apply. The app itself still has no internet permission.
- **Nothing else leaves the phone by itself:** `allowBackup=false` and `data_extraction_rules.xml` exclude everything from cloud backup and device transfer.
- **Kurdish interface:** release builds always use Sorani (`Locales.kt`); debug builds follow the phone, so English is for debugging only.
- **Help first:** a cry for help («یارمەتیم بکە», «کەوتووم», "ez ketim", «ئیسعاف»…) goes to the Help question before commands, reminders and answers, whatever question is open. When in doubt it asks; only clear proof of another meaning (a chore, a helper, help given to others) keeps it quiet, and never beside a word of danger, pain or illness. Another cry, or a word of danger, keeps an open Help question open. Known gap, as on iOS: a cry beside a clear "remind me" only sets a reminder. Said again while that question is open, a clear Help calls at once (owner, 2026-12-22). The red Help button on the main page and on every question asks «بەڵێ» first; 112 when there is no emergency contact.
- **One strict yes:** `CallMatcher.answer` — short, starts with a yes word, nothing else in it. Used for calls, commands and reminders.
- **The room is not the user:** while a question is open the wake service hears without «برادەر», but only a strict yes or no counts; anything else, Help from the television included, needs «برادەر» or a tap. An unanswered call question ends after 60 s.
- **Honest calling:** if the phone app or WhatsApp doesn't open, it says «پەیوەندی نەکرا.»; without the phone permission only the dial pad opens, and the reply says the number is ready to press call.
- **Lock screen:** the main page shows over the lock screen without family names; History, reminders, settings, family setup and photos ask to unlock first.
- **Reminders (issue 03):** compound numbers, month names (also Kurdish months), several times under one «بەڵێ» (all saved or none), change by voice («بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦»: the new one is saved before the old one goes), numbered buttons for «کامیان؟». An unclear time is never guessed as today: the app asks again. A locked phone doesn't read saved reminders aloud. `IosParityTest` compares date, repeat, title and other times with iOS.
- **Confirm first:** calls, messages, reminders and deletions all wait for «بەڵێ» (spoken or the big button). The app never sends a message: it fills one in and the person taps Send (no `SEND_SMS`; `AppManifestTest`).
- **Permissions at first use:** camera, location and alarms are asked when a command first needs them.

## Strings

- `res/values/` English — debug only.
- `res/values-b+ckb/` Sorani — the real interface. (`b+ckb` is Android's folder name for the 3-letter code `ckb`.)
- `res/values-b+kmr/` Kurmanji — **REVIEW: draft, needs a native speaker.** `res/values-b+sdh/` Southern Kurdish and `res/values-b+hac/` Hawrami — wording from the iOS String Catalog (which reuses Sorani text for both today). Badini uses Kurmanji. `AppStringsTest` checks every language has every string and uses the owner's words.
- Spoken replies for reminders: Kurmanji and Badini wording in `Phrase` is also marked REVIEW (same as iOS).

## Not done yet

- **More ways to call a person by name:** «پەیوەندی بگرە بە ئازادەوە» and "li Azad bigere" are no call, the same as in the iPhone code here. Port the iPhone's fix when it lands.
- **A full phone check.** One short trial was done; the sliders, start times and one ignored tap still need a real phone.
- Kurdish dialect detection and the Whisper/CTC models for Kurmanji, Southern Kurdish and Hawrami (iOS has them; Android needs whisper.cpp / ONNX Runtime builds).
- The LLM answer model (Qwen Sorani on llama.cpp). Only fixed answers are ported.
- Reminder editor screen (a reminder heard without a time is kept as a `draft` and the user is asked again; iOS opens its editor).
- The iOS-only 64-notification limit: Android rings a course until its end, so it says the real count, never «تەنها ٣٠ جار».
- «ئۆڤانیا بیرخستنەوەی داهاتوو» (next reminder): planned for the last round (05–07).
- The old «ئۆڤانیا …» reminder commands and the "morning or evening?" follow-up.
- Prayer times use Erbil until a command has found the phone's place (qibla, sending the place); kept in memory only, as on iOS.
- Battery and heat test of the wake-word service. From the locked screen Android may block opening WhatsApp or the dial pad (no call is made then); normal calls with the phone permission work.
- **Re-sync with iOS:** reminders and answers synced with `main` at 190279c (2026-12-14); commands, time repair and routing at dd4800b (2026-12-17); calling and Help (issue 01) at 754c4d4 (2026-12-22); reminders (issue 03) at 758336b (2026-12-22); issues 05, 06, 07, corrected text, reminder delivery and misheard numbers at 9ba3d16 (2026-12-22). The 114 new commands at f21619f (2026-12-22). Calls, fixed answers, Help and the misheard "remind me" at d2ea066 (2026-12-22).
- The first-word fix (blank penalty, `FirstWordRace`) needs the iOS models; not on Android (owner to decide).
- `Phrase.late`: iOS says it only when Scheduled Summary is on; Android has no such setting.
- Android can't list the alarms it set: delete-all cancels the ones it knows; a lost reminder alarm shows nothing.
- Reminders keep their clock time in a new time zone («at 8» stays 8:00; `Reminder.kept`). Reminders saved before 22 Dec can't be corrected.
- **PendingWake:** ported to `core/` but not wired in; the wake service pauses while the screen listens, so nothing is heard while busy yet.
- A wake-up alarm is set again after a restart only once the phone has been unlocked (Android keeps app files closed until then).
- Notes on the selfie and magnifier screens are Sorani only, as on iOS.
- Video calls use the Google Meet call intent: check on a real phone that Meet still accepts it.
- **REVIEW:** Kurdish sentences that exist only on Android (internet page, camera app) and the Kurmanji strings for the new screens are not checked by a native speaker.
- Exact alarms need "Alarms & reminders" allowed in Settings on Android 12+; without it reminders may ring a few minutes late.
