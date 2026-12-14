# Facts

True things agents may rely on and repeat. Add new facts with the date. If a fact changes, strike it through with the date and add the new one, never delete it.

## The project

- **2026-12-14** · Every Kurdish Voice is an offline Kurdish speech-to-text app for iPhone, built for the AI Olympiad 2026 (Kurdistan Region). The owner has entered the competition. Submission is no longer the planning driver; meeting all product requirements is.
- **2026-12-14** · The product goal: four varieties (Sorani, Kurmanji incl. Badini, Southern Kurdish, Hawrami), live text while speaking, automatic variety detection, voice reminders, Kurdish answers with spoken replies, all on the phone. Full list: [desine.md](../desine.md#confirmed-requirements).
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

## Code and tools

- **2026-12-14** · Public GitHub repo: https://github.com/BarziBahadin/Every-Kurdish-Voice (branch `main`). Anyone can read it.
- **2026-12-14** · Model weights are never in Git. They ship separately with a `SHA256SUMS` file. `EveryKurdishVoice/LocalAssets/` is git-ignored.
- **2026-12-14** · Runtimes: whisper.cpp 1.7.5 (Hawrami, Kurmanji, Southern), ONNX Runtime 1.27.0 from Microsoft's NuGet package (Sorani; upgraded from 1.24.4 so sherpa-onnx can run), sherpa-onnx 1.13.4 (streaming test).
- **2026-12-14** · Test phone: the owner's iPhone 17 Pro Max, iOS 27.2.1. Mac: Apple M1, 8 GB RAM, Xcode 27.2. The Mac cannot train models.
- **2026-12-14** · Codex worked on this project before Claude Code. Its skills live in `.agents/skills/` and are linked into `.claude/skills/`. `CLAUDE.md` loads `AGENTS.md`, so both agents follow the same rules.

## Measured results (development clips, not independent)

- **2026-12-13** · Sorani CTC on iPhone: 8.51% CER, 47.20% WER, 20 FLEURS clips, about 2.1 s per clip.
- **2026-12-13** · Kurmanji Whisper on iPhone: 18.89% CER, 54.48% WER, 20 Kobani clips.
- **2026-12-13** · Southern Kurdish on iPhone: 14.07% CER, 43.70% WER, 73 DOLMA clips. All 8 speakers are also in that model's training data.
- **2026-12-13** · Hawrami Whisper on Mac: 6.30% CER, 37.68% WER, 10 clips. No phone benchmark yet.
- Score with [evals/asr](../evals/asr/README.md), using the rules in [release-status.md](../docs/release-status.md#reporting-rules-for-the-pilot).

## Android

- **2026-12-14** · Android app code lives in `android/` (branch `claude/android-dev-57b338`): Kotlin, Compose + Material 3, one activity, MVVM, manual DI. Pure-Kotlin `core/` module holds the ported iOS logic with JUnit tests copied from the iOS checks. Not compiled yet: this Mac has no JDK or Android SDK, and the owner has no Android phone yet.
- **2026-12-14** · Android model files go in app storage, never bundled: `files/streaming/` (encoder/decoder/joiner.onnx, tokens.txt) and `files/tts/<sorani|kurmanji>/`. The sherpa-onnx AAR goes in `android/app/libs/sherpa-onnx.aar`; without it the app builds with speech marked missing.
- **2026-12-14** · Android `core/` re-synced with iOS `integration` ced2e5d (tests first). iOS keeps moving: diff `EveryKurdishVoice/{Calling,Reminders,Assistant,SpokenText,Routing}.swift` and the `.scratch/*/tests` against the last synced commit before porting again. Kotlin tests still never run (no JDK).
