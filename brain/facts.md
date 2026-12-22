# Facts

True things agents may rely on and repeat. Read this page, then the topic page your task touches. Add new facts to the right page with the date. If a fact changes, strike it through with the date and add the new one, never delete it.

| Topic | What is there |
|---|---|
| [app](facts/app.md) | interface, calls, listening |
| [language](facts/language.md) | spelling, right to left, dialect choice, changing the live model |
| [design](facts/design.md) | the look, rejected ideas, the README |
| [results](facts/results.md) | every measured number |
| [training-data](facts/training-data.md) | training runs, voice data, licences of recordings |
| [android](facts/android.md) | the Android app |
| [mac-and-phone](facts/mac-and-phone.md) | builds, worktrees, the iPhone, disk |
| [competition](facts/competition.md) | Olympiad, team, slides, web studio |
| [history](facts/history.md) | old pause points and icon rounds |

Work in progress has its own pages: [live text](projects/live-text.md), [accuracy](projects/accuracy.md), [assistant](projects/assistant.md). Choices are in [decisions.md](decisions.md).

## Now

- **2026-12-22** · Finish-app issues 01 to 07 are done in the iPhone code, plus fixes from three reviews. All Mac tests pass and the app builds. Not yet: the full phone list (`docs/testing.md`), CI on GitHub, a push. Android (08) is in progress. What is fixed and what is open: `docs/audit-2026-12-22.md`. What to check on the phone: `docs/testing.md`.
- **2026-12-22** · Whole-project audit: `docs/audit-2026-12-22.md` (findings, fix order, owner decisions). Main points: ~~Help and call confirmation have safety bugs (reproduced);~~ (struck 2026-12-22: fixed by issue 01) ~~live Sorani is off by default (`.automatic` = OmniASR), which is why short commands come out garbled;~~ (struck 2026-12-22: issue 02 made it the default) ~~«بیست و پێنج خولەک» is read as 5. Nothing fixed yet.~~ (struck 2026-12-22: issues 01 to 07 are fixed in the iPhone code) Don't delete worktree `spoken-replies-b2cdef`: it holds the TTS library and voices.
- **2026-12-22** · The app understands its own example sentences well (96–100%), but only 9–23% of people's everyday wordings, spelled correctly. New wordings are being added. Written sentences, unchecked, not recordings: `.scratch/voice-commands/benchmark/results.md`.

## The project

- **2026-12-14** · Every Kurdish Voice is an offline Kurdish speech-to-text app for iPhone, built for the AI Olympiad 2026 (Kurdistan Region). The owner has entered the competition. Submission is no longer the planning driver; meeting all product requirements is.
- **2026-12-14** · The product goal: four varieties (Sorani, Kurmanji incl. Badini, Southern Kurdish, Hawrami), live text while speaking, automatic variety detection, voice reminders, Kurdish answers with spoken replies, all on the phone. Full list: [docs/design.md](../docs/design.md#confirmed-requirements).
- **2026-12-14** · Audience: every Kurdish speaker, of all ages (older and younger people) and all dialects. Owner's words.
- **2026-12-14** · Design rules from the owner: large text, a Kurdish interface (no English), and every action in two taps at most, ideally immediate.
- **2026-12-14** · Interface language: Sorani by default. Switch to the speaker's detected dialect, and let the user pick or change it at first launch or later.
- **2026-12-14** · Hard rule from the owner: the app never goes online. No network calls, no uploads, no analytics. (2026-12-22: speech still never leaves the phone. Since today a tap on "Search Google" sends the words on the screen to Google. The planned store version will download one speech model. See [decisions](decisions.md).)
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
  - The owner works alone; no team. (2026-12-16: the Olympiad team has two members, see [competition](facts/competition.md).)
- **2026-12-14** · ~~Today the app shows text only after Stop.~~ (struck 2026-12-22: live Sorani is the default) No public Kurdish model streams in 160 ms steps under a usable licence (88 model revisions checked). Live text needs a model we train ourselves.
- **2026-12-14** · Targets: first word on screen ≤ 300 ms, final text ≤ 800 ms after speech ends, processing ≤ 0.3× real time. These are competition targets, not pass/fail rules.

## Code and tools

- **2026-12-14** · Public GitHub repo: https://github.com/BarziBahadin/Every-Kurdish-Voice (branch `main`). Anyone can read it.
- **2026-12-14** · Model weights are never in Git. They ship separately with a `SHA256SUMS` file. `ios/EveryKurdishVoice/LocalAssets/` is git-ignored.
- **2026-12-14** · Runtimes: whisper.cpp 1.7.5 (Hawrami, Kurmanji, Southern), ONNX Runtime 1.27.0 from Microsoft's NuGet package (Sorani; upgraded from 1.24.4 so sherpa-onnx can run), sherpa-onnx 1.13.4 (streaming test).
- **2026-12-14** · Test phone: the owner's iPhone 17 Pro Max, iOS 27.2.1. Mac: Apple M1, 8 GB RAM, ~~Xcode 27.2~~ (struck 2026-12-22: it is 27.3). The Mac cannot train models.
- **2026-12-14** · Codex worked on this project before Claude Code. Its skills live in `.agents/skills/` and are linked into `.claude/skills/`. `CLAUDE.md` loads `AGENTS.md`, so both agents follow the same rules.
