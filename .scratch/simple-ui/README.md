# Simple UI for older users · 2026-12-14

> **Since 22 December 2026** (this page is a dated log; these replace what it says below):
> - Help is a button in the bottom bar, always there, also with no emergency contact. The red tile in the family grid is gone.
> - **Home** (on a result) or **What can I say?** (on the home screen) sits opposite Help. Home replaces Clear.
> - Live Sorani is the default model. The app stops after 3 seconds of quiet.
> - The reminder screens are in Kurdish.
> - None of this has run on a physical iPhone yet.

Branch `claude/simple-ui-daeb16`. View layer only: `EveryKurdishVoiceApp.swift` views, a new `Localizable.xcstrings`, and two lines in `App.xcconfig` (string extraction on). Recognition, `Microphone.swift`, `Reminders.swift` and calling/answer code are untouched.

## What changed

- **Main screen:** one large full-width Speak button at the bottom (≥110 pt high, grows with Dynamic Type). Big text: "Tap the button and speak" and "It stops by itself when you finish." Live draft text is shown at `.largeTitle`.
- **One tap per request:** "Stop by itself when quiet" is now **on by default**. Tap Speak, talk, it ends after a pause.
- **Clutter moved out:** model picker, voice level setup, keep-listening-when-locked, New conversation → **Settings** (gear). Hawrami sample buttons → Settings, **Debug builds only**. The toolbar keeps only Reminders, Settings and Clear.
- **Result screen:** the dialect name (not "Meta CTC"/"Whisper") as the heading, text at `.largeTitle`, Edit / Copy / Share as large labelled buttons. Debug builds also show the technical model name.
- **First launch:** a full-screen setup for the family member: pick the interface language (Sorani preselected), "Switch to the speaker's dialect" (on), then Start. Same choices later in Settings. Skipped automatically when the app is launched with `--` test arguments.
- **Interface language:** `ckb` (default), `kmr` (Latin), `sdh`, `hac`; **English is listed in Debug builds only**. Arabic-script choices switch the layout to right-to-left. If "Switch to the speaker's dialect" is on and the model is set to Automatic, the interface follows the dialect detected in the last result.
- **String Catalog:** 85 strings. English + Sorani (`translated`). Kurmanji is written but all marked `needs_review`. Southern and Hawrami are **copies of the Sorani text** marked `needs_review` (a placeholder so those users see Kurdish, not English). Error messages and spelling-suggestion labels are in the catalog as manual entries.
- Debug test: `--check-interface-strings` prints `EKV_UI_STRING` with the Speak label in each language.

## iOS-native pass (2026-12-14, owner: "it's like Android, do it iOS native")

- Removed the purple gradients, the forced dark recording screen, the wavy drawing and the full-width purple button.
- System colours and accent, `systemGroupedBackground`, a `.bar` material panel at the bottom with a **round red record button like Voice Memos** (88 pt, grows with Dynamic Type; the circle becomes a square while recording) and a large label under it.
- Large navigation title; Reminders and Settings as SF Symbol toolbar buttons; Cancel/Clear as standard cancellation toolbar buttons.
- Idle and error states use `ContentUnavailableView`. The result is an inset-grouped `List`: text section with the dialect as header, suggestion rows, then Copy / Share / Edit rows.
- Settings and first launch stay a standard `Form` with checkmark rows and a standard prominent Start button.
- Phone: installed and ran. `EKV_UI_STRING` and the Hawrami clip passed again. No app screenshot yet: the phone locked before the capture (`devicectl device capture screenshot --destination <file>` works).

## Not done / limits

- **Auto-stop waits 1.2 s, not 3 s.** The pause length is the constant `quiet >= 19_200` (16 kHz samples) in `SpeechWindow.append` in `Microphone.swift`, which this task may not touch. For 3 s change it to `48_000`. The interface text avoids naming a number.
- **Reminder screens and reminder messages** (`Reminders.swift`) are not translated: another session is rewriting that file. Its messages are shown through `LocalizedStringKey`, so adding catalog entries later is enough; better still, that file should use `String(localized:)`.
- Xcode stores Kurmanji as `ku.lproj`; the app maps its `kmr` code to the `ku` locale.
- Not checked on screen by me: I can't see or tap the phone. The owner should look at the first-launch screen, the main screen in Sorani, and one result.

## Strings for fluent review

Kurmanji (all), Southern Kurdish (all — currently Sorani copies), Hawrami (all — currently Sorani copies). Open `EveryKurdishVoice/Localizable.xcstrings` in Xcode and filter by "Needs Review". Sorani wording I'd most like checked:

| English | Sorani used |
| --- | --- |
| Every Kurdish Voice (app title) | هەموو دەنگێکی کوردی |
| Speak / Speak again / Stop | قسە بکە / دووبارە قسە بکە / وەستان |
| Tap the button and speak | دەست لە دوگمەکە بدە و قسە بکە |
| Writing it down… | دەینووسم… |
| Listening… | گوێ دەگرم… |
| Original / Corrected | ڕەسەن / ڕاستکراوە |
| Southern Kurdish (endonym in the language list) | کوردیی خوارین |
| Southern Kurdish (as a dialect name in Sorani UI) | کوردیی باشووری |

## Phone test

2026-12-14, Debug build of commit 576d3b8, owner's iPhone 17 Pro Max, iOS 27.2.1. Launch: `--check-interface-strings --transcribe-comparison-sample` (bundled public Hawrami clip `hawrami-comparison.wav`). Log: [iphone-ui-strings-1.txt](iphone-ui-strings-1.txt).

- Run 1 passed: the Speak label loads as قسە بکە (ckb, sdh, hac), Biaxive (ku), Speak (en). The clip transcribed: `سەئات دووانزە خەریکە تەمامیوو`.
- Run 2 did not start: the phone was locked. Needs a rerun with the phone unlocked.
- Not checked: how the screens look. Needs the owner's eyes (first-launch screen, main screen, one result).

## Integration branch (2026-12-14)

Local branch `integration` = `main` (live Sorani, 3 s pause) + `claude/simple-ui-daeb16` + `claude/reminders-458894` + `claude/calling-420690`. Not pushed. Spoken replies and answers are left out.

- UI conflicts resolved for the iOS-native UI; live Sorani kept (`--live-replay`, "Sorani · live text" in Settings). Default model is still Automatic.
- Calling wired the way the calling README asks: every transcript goes to `Calling.receive` first, then to reminders. A call question shows big tappable «نەخێر» / «بەڵێ» buttons (or one button per name when several contacts match); a spoken reply works too. Never dials on a doubt. `NSContactsUsageDescription` added to Info.plist.
- Checks: signed Debug build for the iPhone succeeds; calling self-test 86/86; reminder parser 27/27. Not yet run on the iPhone.

- 2026-12-14 · Merged `claude/answers-12dde7` (fixed answers only; `Assistant.swift` compiles to its no-model stub, no llama.cpp). Routing: calling → reminders → `QuickAnswer` (time, date, battery). `History.swift` wired: every final recording is saved with its action; History list (clock icon) with swipe to delete and Delete All. Checks: device build OK; calling 86/86, reminders 67/67, history 10/10, answers+routing Mac check pass. The `--week-two-recovery` Debug test also writes its fixtures into History.
- 2026-12-14 · Merged reminders 8fee31f and calling cbf971b (wake word). Added the `ListeningWidget` extension target (Lock Screen Live Activity with a stop button, Dynamic Island, iOS 18 Control Center button), `NSSupportsLiveActivities`, and `WakeListener.swift` (continuous 16 kHz capture, restarts after interruptions). The Action Button runs `StartListeningIntent` → `DictationSession.startWakeListening`: `WakeGate` → live Sorani pass per speech segment → `WakeWord.command(final: true)` → calling/reminders/answers + History. Hooks are set in `App.init`, so it works without opening the app. Tapping the record button stops wake listening (one microphone user at a time). `--week-two-recovery` no longer writes to History. Checks: signed build with the extension OK; calling 86/86, reminders 93/93, history 13/13, wake check pass, answers+routing pass. Not run on the iPhone. Known limit: replies from the locked screen are not spoken yet (spoken replies not merged), and `tel:` can't open while the app is in the background.
- 2026-12-14 · Merged `claude/spoken-replies-b2cdef`. `Speaker.swift` in the target; replies from calling, reminders and answers are spoken automatically (Kurmanji voice for Latin text, Sorani voice otherwise); "Read reply" uses it too. This worktree links the TTS sherpa-onnx build from the spoken-replies worktree; main's `LocalAssets` still has the no-tts build and needs the same swap before building there. New Debug checks: `--route-test` (typed Kurdish through routing), `--speak-test`, `--show-history`.
- **iPhone, 2026-12-14, integration build, iOS 27.2.1, 1 run each** ([log](iphone-integration-1.txt)): interface strings OK in all 5 languages; Hawrami clip transcribed; both voices load (406 / 566 ms) and play; reminder parser 8/8 and proposal → «بەڵێ» → notification scheduled; live Sorani replay pass (final 43–48 ms after audio ends); routing: time → answer, reminder → proposal → «بەڵێ» → scheduled, call by number → question → «نەخێر» → not dialled; 5 History entries. Screenshots: [main](iphone-main.jpg), [History](iphone-history.jpg). Not checked: real speech, the Action Button and locked listening (need a person), and how the voice sounds. Side effect: the tests scheduled two real reminders (11:21, 11:23) and left 5 test entries in History.

## 2026-12-14 — integration: ui-polish, family roles, torch, clearer times

- Merged into `integration`: ui-polish (1ce2211), latest calling (family roles, help/112; no dialect-detection commit found), latest answers (torch, brightness, repeat, stop), latest spoken-replies (clearer times).
- Family photo grid now reads the calling `FamilyBook`: linked roles first, labelled with the role word; tap → `calling.confirm(person)` → «بەڵێ».
- New `FamilySetupView` (Settings → Family and emergency contact): emergency contact + one row per role, contact picker, swipe to remove.
- Mac tests: calling 130/130, reminders 93/93, history 13/13, wake ALL PASS, answers 73/73, routing ALL PASS. Signed build OK.
- iPhone: strings OK (5 locales), sample transcribed, TTS load 426/609 ms, reminders 8/8, live replay pass, route test pass (answer, reminder, call + «نەخێر»).
- History cleared on the phone (before and after tests; verified `[]`).
- Screenshots: `iphone-main.jpg`, `iphone-family-setup.jpg`, `iphone-settings.jpg`. Grid shows "show family photos" until Contacts is allowed and a role is linked.

## 2026-12-14 — review fixes on `integration` (review: .scratch/reviews/2026-12-14-integration.md)

- Item 3: new `Routing.callingFirst`: reminders and fixed answers (prayer time) skip calling unless a call is waiting or the sentence names a role, a number or help. Check: `.scratch/simple-ui/routing/main.swift` (12/12, red first).
- Item 6: `Calling.dial` now only records `outgoing`; `DictationSession.speakThenDial()` speaks the reply, then `placeCall()` dials. Tapped «بەڵێ» uses it too.
- Item 9: an audio interruption keeps a pending yes/no question; it's cleared only if it cut off a recording.
- Item 10: `StartListeningIntent` ends the Live Activity with a "microphone not working" state if start fails.
- Item 12: the Live Activity shows only states (listening, understood, failed), never words or names.
- Mac: routing 12/12, calling 130/130, reminders 93/93, answers 73/73, wake ALL PASS, history 13/13. iPhone build installed, route test passes, History emptied, app open.
- Not tested on the phone: interruption and Lock Screen states (need Siri / a locked phone).

## 2026-12-14 — second merge of review fixes + re-review

- Merged calling db74804, spoken-replies 15b213e (+1e4da15), answers 1f082b6, reminders c6a7548, ui-polish 8c20d9b. Kept `placeCall()` (speak, then dial) on top of calling's `opener`.
- Re-review: .scratch/reviews/2026-12-14-integration-2.md. New bugs fixed test-first (routing check 15/15).
- Mac: calling 144, reminders 127, answers 98, routing 15, wake, history 13, TTS text, family picker: all pass. Generic iOS build OK. Not installed: phone away.

## 2026-12-14 — owner answers and code items (Mac only, phone away)

- WhatsApp is off by default: Settings → «پەیوەندی بە واتساپ» (`Calling.whatsAppKey`). When it's off, the WhatsApp words make a normal call offer.
- A red «یارمەتی» tile in the family grid, shown once an emergency contact is set. It runs `Calling.askForHelp()`, which asks «بەڵێ» first.
- Item 15: a reply that isn't yes or no drops the question (calling and reminders) and is routed as a new request. If nothing understands it, the app says the question was dropped. Also fixed: a new call request ("call 0750…") while a question waits was taken as «بەڵێ» for the old person.
- Wake commands heard while recording or transcribing wait in `PendingWake` and run when the app is free; after 30 s they are dropped.
- One letter normaliser, `KurdishText.letters`, used by calling, the wake word, answers and spoken text. The dictation spelling normaliser in the app file is different (it fixes whole words from a list), so it stays. The new one also fixes a bug where random dictionary order could leave ه plus a zero-width non-joiner unconverted.
- `dictation.cancelQuestions()` replaces the repeated `reminders.clear(); calling.clear()`.
- Lock Screen strings come from `ListeningWidget/Localizable.xcstrings`, in the app's chosen language (passed in `ListeningActivity.language`). The Control Center label stays Sorani: controls follow the iPhone's language, and iOS has no Kurdish.
- Mac: routing (all), calling 144, reminders 127, answers 98, wake, history 13, TTS text, family picker: all pass. Generic iOS build OK. Not on the phone yet.

## 2026-12-14 — language picker, dialect switch, third review

- Merged reminders 12ef416 (`LanguageSettings.swift`) and answers efb7674 (Kurdish spelling). The answers branch's old `Speaker.swift` was dropped. Its call wording fix («پەیوەندی بە … دەکەم») is now in `SpokenText.swift`.
- Settings and first launch list the five varieties, Sorani first and the default (Badini uses the Kurmanji interface). Choosing one saves both `LanguageSettings` and `interfaceLanguage`. Phones set up earlier keep their language (`App.init`).
- The «switch language?» question replaces the old silent switch. It is asked once, after two sentences in another dialect, only when detection picked the model (Automatic), never after a wake command, and never while a call or reminder question waits. An answer that is neither yes nor no drops it without remembering a "no".
- Not used on purpose: `KurdishVariety.recognizer`, `.voice` and `.replyDialect`. brain/decisions.md says detection must be automatic, so the choice doesn't fix the model. The voice already follows the script, and reminders take the dialect from the sentence.
- Re-review fixes, test-first:
  - "Call Ahmed" while the app asks about Mum is no longer a yes to Mum. A yes is short (≤ 3 words).
  - A held wake command keeps its first time (30 s is a real limit), is dropped if a newer question is waiting, and also runs after a permission prompt.
  - `cancelQuestions()` also drops the switch question.
  - Reminders and the editor's "Use Kurdish letters" button now use `KurdishText.letters`, which also maps ھ to ه.
  - `askForHelp()` replaces the old `offerHelp()` wrapper.
- Mac: routing (all), calling 144, reminders 127, language 42, answers 101, wake, history 13, TTS text, family picker: all pass. Generic iOS build OK. Phone not used.

## 2026-12-14 — installed for the owner

- Build 190279c (`main` plus the test-path commit), signed Debug, installed on the iPhone 17 Pro Max with `phone-test`. No automated runs: the owner tests by voice.
- On the phone: Sorani and Kurmanji voices (`Documents/tts`), the live Sorani model (`Documents/streaming`), OmniASR, Kurmanji and Southern Whisper. History is empty (`[]`). App open on the main screen.

## 2026-12-14 — Action Button not found (owner step 6), `diagnosing-bugs`

- Loop: `zsh .scratch/simple-ui/check-app-intents.sh <app>` reads the App Intents metadata that Shortcuts and the Action Button use. It was red: the widget extension declared the same 2 App Shortcuts again (`ListeningShortcuts` lived in `ListenIntent.swift`, which the widget compiles too), and there was no Kurdish phrase.
- Ranked hypotheses:
  1. The duplicate provider in the extension blocks registration.
  2. Shortcuts wasn't re-indexed after the install.
  3. The Shortcut route is hard to find. The Controls route skips it.
- Fix:
  - `ListeningShortcuts.swift` is in the app target only, with Kurdish phrases.
  - `updateAppShortcutParameters()` runs at launch.
  - Family setup has a big «ڕێکخستنی دوگمەی کردار» row. It opens a 4-step guide that uses Settings → Action Button → Controls → «گوێ بگرە» (the iOS 18 ControlWidget), with no Shortcuts step.
  - iOS has no public link to the Action Button settings page, so no button can open it directly.
- Check green. Build installed on the iPhone. Not yet confirmed by the owner: the phone locked before the app could be opened, and the app must be opened once to register.
