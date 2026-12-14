# Facts

True things agents may rely on and repeat. Add new facts with the date. If a fact changes, strike it through with the date and add the new one, never delete it.

## The project

- **2026-12-14** · Every Kurdish Voice is an offline Kurdish speech-to-text app for iPhone, built for the AI Olympiad 2026 (Kurdistan Region). The owner has entered the competition. Submission is no longer the planning driver; meeting all product requirements is.
- **2026-12-14** · The product goal: four varieties (Sorani, Kurmanji incl. Badini, Southern Kurdish, Hawrami), live text while speaking, automatic variety detection, voice reminders, Kurdish answers with spoken replies, all on the phone. Full list: [docs/design.md](../docs/design.md#confirmed-requirements).
- **2026-12-14** · Audience: every Kurdish speaker, of all ages (older and younger people) and all dialects. Owner's words.
- **2026-12-14** · Design rules from the owner: large text, a Kurdish interface (no English), and every action in two taps at most, ideally immediate.
- **2026-12-14** · Interface language: Sorani by default. Switch to the speaker's detected dialect, and let the user pick or change it at first launch or later.
- **2026-12-14** · Hard rule from the owner: the app never goes online. No network calls, no uploads, no analytics.
- **2026-12-14** · Setup is done by a family member (son, daughter, grandchild), not the older user: installing, choosing the language, adding contacts. Setup screens can be more detailed; daily use must stay simple.
- **2026-12-14** · Owner answers (interview Q10–21):
  - Always repeat back and confirm before acting on a request.
  - Wake word: "Bradar" (برادەر, "friend").
  - Must work with the phone locked. This is a requirement, not a wish.
  - All app output in Kurdish. Keep English interface text for now, for debugging only.
  - Wait about 3 seconds of silence before deciding the person has finished (older speakers pause).
  - Save a history of what people said.
  - All four dialects, mostly Sorani.
  - Priority: 1 live text, 2 answering questions, 3 reminders, 4 calling, 5 spoken replies, 6 everything else.
  - Android is needed later; plan it in docs/android-plan.md.
  - No spending at all: no paid GPUs, no subscriptions. Use free compute only.
  - No volunteer recordings. Test with Kurdish voices found online (prefer Creative Commons or public sources).
  - The owner works alone; no team.
- **2026-12-14** · Today the app shows text only after Stop. No public Kurdish model streams in 160 ms steps under a usable licence (88 model revisions checked). Live text needs a model we train ourselves.
- **2026-12-14** · Targets: first word on screen ≤ 300 ms, final text ≤ 800 ms after speech ends, processing ≤ 0.3× real time. These are competition targets, not pass/fail rules.

- **2026-12-14** · Sorani spelling for app text: ی (not ي/ى), ک (not ك), ە for the vowel, ه (not ھ) for /h/, no ZWNJ, digits ٠–٩. iOS's `ckb` locale (CLDR) misspells some names («کانونی یەکەم», «ھەینی»), so the app uses its own month and weekday lists. Sources: `.scratch/kurdish-qa/spelling-sources.md`.

## Code and tools

- **2026-12-14** · Public GitHub repo: https://github.com/BarziBahadin/Every-Kurdish-Voice (branch `main`). Anyone can read it.
- **2026-12-14** · Model weights are never in Git. They ship separately with a `SHA256SUMS` file. `ios/EveryKurdishVoice/LocalAssets/` is git-ignored.
- **2026-12-14** · Runtimes: whisper.cpp 1.7.5 (Hawrami, Kurmanji, Southern), ONNX Runtime 1.27.0 from Microsoft's NuGet package (Sorani; upgraded from 1.24.4 so sherpa-onnx can run), sherpa-onnx 1.13.4 (streaming test).
- **2026-12-14** · Test phone: the owner's iPhone 17 Pro Max, iOS 27.2.1. Mac: Apple M1, 8 GB RAM, Xcode 27.2. The Mac cannot train models.
- **2026-12-14** · Codex worked on this project before Claude Code. Its skills live in `.agents/skills/` and are linked into `.claude/skills/`. `CLAUDE.md` loads `AGENTS.md`, so both agents follow the same rules.

- **2026-12-14** · Interface (branch `claude/simple-ui-daeb16`): one big Speak button, auto-stop on by default, model picker and samples moved to Settings (samples Debug-only), first-launch family setup for the interface language. Strings live in `ios/EveryKurdishVoice/Localizable.xcstrings`: Sorani done; Kurmanji, Southern and Hawrami need a fluent reviewer (Southern and Hawrami are Sorani placeholders). English shows only in Debug builds. Xcode stores Kurmanji as `ku.lproj`.
- **2026-12-14** · The auto-stop pause is 1.2 s, set by `quiet >= 19_200` in `Microphone.swift` (`SpeechWindow.append`). The owner wants about 3 s (`48_000`); not yet changed.
- **2026-12-14** · Local branch `integration` (not pushed) joins main + iOS-native UI + reminders + calling. Calling is asked first on every transcript, then reminders; a call needs a spoken or tapped «بەڵێ». Spoken replies and answers are not merged yet. ~~Spoken replies and answers are not merged yet.~~ (2026-12-14: both merged now.)
- **2026-12-14** · `integration` has a second target, `ListeningWidget` (Live Activity + Control Center button). Action Button → «گوێ بگرە» → listens locked for «برادەر». Not yet tested on the iPhone.
- **2026-12-14** · UI polish (branch `claude/ui-polish-d5da23`): Siri-style wave and a green ring while listening, start/stop system sounds (1113/1114) and haptics, a family photo grid on the main screen (one tap → «بەڵێ» → call), Settings → Display (light/dark/system, in-app high contrast), Kurdish flag accent colour (`AccentColor` asset, with dark and Increase Contrast variants), and a code-drawn app icon (`tools/make-app-icon.swift`). ~~The family grid uses contacts named with family words, else contacts with photos; iOS gives apps no access to Phone favourites. Switch it to the setup roles once `claude/calling-420690`'s roles are merged.~~ (struck 2026-12-14)
- **2026-12-14** · Family grid: setup roles (`FamilyBook`) first; with none, only contacts saved with a family word (`FamilyPicker`, Mac check in `.scratch/ui-polish/`). Never strangers. iOS gives apps no access to Phone favourites.
- **2026-12-14** · On `integration` the family photo grid reads the calling roles (`FamilyBook`): linked roles first, labelled with the role word (دایک, باوک…). Settings → «خێزان و کەسی فریاکەوتن» sets each role and the emergency contact. All 6 phone checks passed on the iPhone; History cleared.
- **2026-12-14** · `integration` review fixes: reminders and prayer-time questions are routed before calling (`Routing.swift`); a confirmed call is spoken first, then dialled (`speakThenDial`); an interruption keeps a pending «بەڵێ» question; the Lock Screen shows only states, never words or contact names.
- **2026-12-14** · A confirmed call is dropped if its spoken reply is cancelled (Stop, Cancel, a newer request). If the wake mic dies, the Lock Screen shows «مایکرۆفۆن کار ناکات» for a minute. Open owner questions are in `.scratch/reviews/2026-12-14-integration-2.md` (main checkout).
- **2026-12-14** · WhatsApp calls are behind a Settings switch, off by default, until the owner decides. The family grid has a red «یارمەتی» tile for the emergency contact. A reply that is not yes or no now drops the waiting question and is routed as a new request. One shared letter normaliser: `KurdishText.letters`. Lock Screen text follows the app language.
- **2026-12-14** · Language: Settings and first launch offer five varieties (Sorani default). The app asks «switch language?» once, after two sentences in another detected dialect (Automatic model only). The choice sets the interface language, not the recogniser (detection stays automatic, per decisions).

## Measured results (development clips, not independent)

- **2026-12-13** · Sorani CTC on iPhone: 8.51% CER, 47.20% WER, 20 FLEURS clips, about 2.1 s per clip.
- **2026-12-13** · Kurmanji Whisper on iPhone: 18.89% CER, 54.48% WER, 20 Kobani clips.
- **2026-12-13** · Southern Kurdish on iPhone: 14.07% CER, 43.70% WER, 73 DOLMA clips. All 8 speakers are also in that model's training data.
- **2026-12-13** · Hawrami Whisper on Mac: 6.30% CER, 37.68% WER, 10 clips. No phone benchmark yet.
- Score with [engine/evals/asr](../evals/asr/README.md), using the rules in [release-status.md](../docs/release-status.md#reporting-rules-for-the-pilot).

## Android

- **2026-12-14** · Android app code lives in `android/` (branch `claude/android-dev-57b338`): Kotlin, Compose + Material 3, one activity, MVVM, manual DI. Pure-Kotlin `core/` module holds the ported iOS logic with JUnit tests copied from the iOS checks. Not compiled yet: this Mac has no JDK or Android SDK, and the owner has no Android phone yet.
- **2026-12-14** · Android model files go in app storage, never bundled: `files/streaming/` (encoder/decoder/joiner.onnx, tokens.txt) and `files/tts/<sorani|kurmanji>/`. The sherpa-onnx AAR goes in `android/app/libs/sherpa-onnx.aar`; without it the app builds with speech marked missing.
- **2026-12-14** · Android `core/` re-synced with iOS `integration` ced2e5d (tests first). iOS keeps moving: diff `ios/EveryKurdishVoice/{Calling,Reminders,Assistant,SpokenText,Routing}.swift` and the `.scratch/*/tests` against the last synced commit before porting again. Kotlin tests still never run (no JDK).
- **2026-12-14** · Android `core/` re-synced again with iOS on `main` 190279c (`ios/EveryKurdishVoice/`). WhatsApp calling is off by default in Android too; no Settings switch for it yet.
- **2026-12-14** · Android builds on the Mac without Android Studio (owner approved): JDK 17 `~/.local/jdk`, SDK `~/.local/android-sdk`, Gradle 8.11.1 wrapper. `./gradlew :core:test` 359/359 pass; `assembleDebug` gives a 48 MB arm64 APK with no INTERNET permission. Gradle caches take ~1.4 GB in `~/.gradle`; Java's `\d` is ASCII-only, so use `(?U)` in regexes that must match Kurdish digits.
- **2026-12-14** · Android UI follows the owner's Design A (calm): main page with last-said card, Family/Reminders/History rows, red speak button; family call list with a «بەڵێ» bottom sheet; Settings holds language (RTL except Kurmanji), wake word and family setup. ~~Southern and Hawrami show Sorani strings for now.~~ (2026-12-14: own files, wording from the iOS catalog.) Not yet seen on a real phone.
- **2026-12-14** · Android matches iOS: the family list sits on the main page, so calling is 2 taps (person, «بەڵێ»). Replies say «سەعات», buttons «بوەستە» and «نا»; `AppStringsTest` (core) guards the owner's words and that every language folder is in `resourceConfigurations` (a missing entry silently drops the language from the APK).
- **2026-12-14** · Android Kurdish-only guard (port of iOS 40e38ad): `KurdishText.transcript` filters every sherpa transcript in `SherpaStream.text()` (live, final, wake word) — keeps Arabic script, Latin Kurmanji, digits, punctuation, ZWNJ; ك→ک, ي→ی. `canWrite`/`allowedTokens` are ready for a token mask if Android ever decodes a multilingual CTC model.
