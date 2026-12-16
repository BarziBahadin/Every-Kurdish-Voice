# Answers in Kurdish, on the phone

Agent 2 of the [parallel plan](../../briefs/2026-12-14-parallel-plan.md). Written 2026-12-14.

## Choice

**[SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani](https://huggingface.co/SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani), `gguf/qwen3.5-2b-sorani-q4_k_m.gguf`, run with llama.cpp.**

- Apache-2.0, not gated. Built for Sorani: 503M-token Sorani pre-training, 26k Sorani instructions, preference tuning (v3, 11 Dec 2026).
- 1,285,207,968 bytes. SHA-256 `200ef60d0ebf9f76fb1fd94b555dcf3153784b0ce34573cc04df2ea03cce6b56`.
- Fits easily: about 1.3 GB weights plus about 0.1–0.3 GB cache at 4k context, on a 12 GB phone.
- Runtime: llama.cpp knows the `qwen35` architecture and ships an official iOS/macOS `llama.xcframework` (release `b13171`, 77 MB zip).

## Candidates

All scores are the publisher's own, on its own 200-question Sorani set ([sorani_bench_200](https://huggingface.co/datasets/SoftMaxRD/kurdish-sorani-tier-c/blob/v3/benchmark/sorani_bench_200.jsonl)). Not independent; we have not reproduced them.

| Model | Q4_K_M size | Licence | MCQ (60) | Reading/RAG (20) | Math (10) | Cut-off answers | Verdict |
| --- | ---: | --- | ---: | ---: | ---: | ---: | --- |
| **Qwen3.5-2B-Kurdish-Sorani v3** | 1.29 GB | Apache-2.0 | **80%** | 85% | 70% | 6% | **Chosen**: best general Sorani knowledge, smallest of the good ones. |
| Gemma-4-E2B-Kurdish-Sorani v3 | 3.42 GB | Apache-2.0 (Gemma 4 base) | 73% | 95% | 90% | 10% | Runner-up. 2.6× larger, only 9.8M Sorani pre-training tokens. Try if the 2B answers poorly. |
| Qwen3.5-0.8B-Kurdish-Sorani | 0.53 GB | Apache-2.0 | n/a | n/a | n/a | n/a | "Preview", 5k instructions. Fallback for speed only. |
| Base Gemma 4 / Qwen3.5 (no Kurdish tuning) | 1–3 GB | Apache-2.0 | – | – | – | – | Publisher measured base Gemma-4-E2B at Sorani perplexity 61.9 vs 10.05 after tuning: weak Sorani. |
| Apple Foundation Models (built into iOS) | 0 | Apple | – | – | – | – | No Kurdish in Apple Intelligence languages. Not tried. |
| Sorjin 1/2.1 (7B/12B), Mistral-Nemo-Kurdish (12B) | 4.5–7 GB | varies | – | – | – | – | Kurmanji only, too big for a first step. |

**Gap:** no small model for Kurmanji/Badini, Southern Kurdish or Hawrami. For now the assistant answers in Sorani whatever the speaker's dialect. Owner decision needed later.

## Code

> **2026-12-14 update:** the llama.cpp `Assistant` class below was removed after the owner chose "no model for now". It is in git history (commit `805a276`). `Assistant.swift` now holds only `QuickAnswer`.

[`EveryKurdishVoice/Assistant.swift`](../../ios/EveryKurdishVoice/Assistant.swift)

```swift
let assistant = try Assistant()               // loads Documents/qwen3.5-2b-sorani-q4_k_m.gguf
let reply = try assistant.answer("پایتەختی کوردستان کوێیە؟")   // blocking; call off the main thread
assistant.newConversation()                   // forget follow-up context
```

- Keeps the conversation in llama.cpp's cache for follow-ups. When 4,096 tokens fill up it starts over (marked `shortcut:` in the code).
- Prompt format copied from the model's `chat_template.jinja` (ChatML, thinking off). Sampling from the model card: temperature 0.2, top-p 0.9, repetition 1.05.
- Uses llama.cpp's new batch API (`llama_batch_ext`, `llama_process`), not the deprecated `llama_decode`.
- Without `llama.xcframework` the file still compiles (`#if canImport(llama)`) and `Assistant()` throws "engine missing".
- Not done: streaming words to the screen while it writes, stop button, saved history.

### Build check

`swiftc -typecheck` for iOS (arm64, iOS 26 SDK from Xcode 27.2) against the `b13171` `llama.h`: no errors, no warnings. Also clean without the framework. The full app was not rebuilt because this file is not in the project yet.

## Hook-up the manager needs to do

1. Add `Assistant.swift` to the EveryKurdishVoice target.
2. Add `LocalAssets/llama.xcframework` (from `llama-b13171-xcframework.zip`, ggml-org/llama.cpp GitHub release) to Frameworks **and** Embed Frameworks, like `whisper.xcframework`. Copy its licence (MIT) as `LocalAssets/llama-LICENSE.txt`. Both frameworks contain their own ggml; they are separate dynamic frameworks, so symbols should not clash, but check the first build.
3. Put the GGUF in the app's Documents folder (Files app or `devicectl` copy), same as the Kurmanji/Southern models. Don't bundle it.
4. In `EveryKurdishVoiceApp.swift`: create one `Assistant` lazily on a background queue, pass it the final transcript after the wake word, show (and later speak) the reply. Add a "New conversation" button that calls `newConversation()`.

## Results

| Date | Where | What | Result |
| --- | --- | --- | --- |
| 2026-12-14 | Mac | Type-check of `Assistant.swift` against llama.cpp b13171 headers | Passes |
| 2026-12-14 | Mac | 0.8B model at 7 sizes, 10 Sorani questions | 1–4 out of 10 correct at every size. See below. |
| – | iPhone | Load time, words per second, memory | Waiting for the manager's phone slot |

## Smaller model test · 2026-12-14 (Mac)

The owner said 1.3 GB, and then 0.4 GB, are too big. The manager downloaded the 0.8B Sorani model (Q8_0) and its importance matrix. I shrank it on the Mac with `llama-quantize --imatrix` (llama.cpp b13171), then asked each version the same 10 Sorani questions ([runs/questions.txt](runs/questions.txt)). Settings: temperature 0.2, top-p 0.9, seed 1, 150 tokens. Full answers are in [runs/](runs/).

Score = questions answered correctly and usably (judged by me, strict). One seed each, so a difference of ±1 is noise.

| Version | Size | Score /10 | What goes wrong |
| --- | ---: | ---: | --- |
| Q8_0 (the original, best possible) | 812 MB | 3 | Nowruz "25 February", 3×4 wrong, tea with coconut oil, repeats the question back |
| Q4_K_M | 535 MB | 4 | Nowruz wrong, months wrong, one empty answer |
| Q3_K_M | 472 MB | 1 | "boils at 212 °C", "a year has 4 months", "walking contains vitamin C" |
| IQ3_XS | 448 MB | 2 | "a year has 42 months", salt in the tea |
| IQ3_XS + 4-bit word list | 383 MB | 3 | "a week has 365 days" |
| IQ2_M | 387 MB | 1 | Mostly nonsense (Wikipedia boilerplate, "this book is about…") |
| IQ2_M + 3-bit word list | 322 MB | 2 | 3×4 nonsense, "in this video…" |

Every version, even the unshrunk one, gets basic facts wrong (Nowruz, 3×4, months in a year). **The 0.8B model itself is too weak; shrinking only makes it worse.** About 0.3 GB is the floor anyway: the word list alone (248k words) is about 100–160 MB.

**Fixed answers** (no model, 0 MB, always right): `QuickAnswer` in `Assistant.swift` answers time, date and battery in Sorani. Mac check:
- "کاتژمێر چەندە؟" → ئێستا کاتژمێر ٨:٠٥ی شەوە.
- "ئەمڕۆ بەروار چەندە؟" → ئەمڕۆ دووشەممە، ١٤ کانونی یەکەم ٢٠٢٦.
- Battery works only on the iPhone (UIKit); on the Mac it falls through to the model, as designed.
- "پایتەختی کوردستان کوێیە؟" → not a fixed question, so it goes to the model (or "I don't know").

### Recommendation

Ship **fixed answers only** (0 MB) for now. A small model that is wrong 7 times in 10, also about health, is worse than no answer for older users. If the owner later wants open questions, the only candidate is the 2B Sorani model, shrunk to about 0.9 GB. It hasn't been tested (download needed).

## Fixed answers, expanded · 2026-12-14 (Mac)

Manager's decision: fixed answers only, no model for now. `QuickAnswer.answer(question, now:, place:, timeZone:)` in `Assistant.swift` returns a Kurdish sentence, or `nil` when the question isn't a fixed one. Sorani by default; Kurmanji (Latin script, as the Kurmanji recogniser writes it) when the question has Latin letters.

| Asks | Example | Answer |
| --- | --- | --- |
| Time | کاتژمێر چەندە؟ · Saet çend e? | ئێستا کاتژمێر ٨:٠٥ی شەوە. · Niha saet 8:05 e. |
| Weekday | ئەمڕۆ چ ڕۆژێکە؟ · Îro çi roj e? | ئەمڕۆ دووشەممەیە. · Îro duşem e. |
| Date | ئەمڕۆ بەروار چەندە؟ | ئەمڕۆ دووشەممە، ١٤ کانونی یەکەم ٢٠٢٦. |
| Hijri date | بەرواری کۆچی چەندە؟ | ئەمڕۆ بە کۆچی ٥ی ڕەجەبی ١٤٤٨ە. |
| Kurdish date | بەرواری کوردی چەندە؟ | ئەمڕۆ ٢٣ی سەرماوەزی ٢٧٢٦ی کوردییە. |
| Maths (+ − × ÷, words or digits) | یەک و یەک چەندە؟ · بیست و پێنج جار دوو چەندە؟ | دەکاتە ٢. · دەکاتە ٥٠. |
| Prayer times | کاتی بانگ کەیە؟ · بانگی نیوەڕۆ کەیە؟ | کاتی بانگی ئەمڕۆ: بەیانی ٥:٣٥، نیوەڕۆ ١١:٥٩، عەسر ٢:٣٢، ئێوارە ٤:٥٠، خەوتنان ٦:١٧. |
| Battery | پاتریم چەندی ماوە؟ | پاترییەکەت لە سەدا ٨٧ی ماوە. (iPhone only) |
| What can you do? | چی دەتوانیت بکەیت؟ · Tu dikarî çi bikî? | دەتوانم کاتژمێر، بەروار، ڕۆژ، کاتی بانگ، پاتری و حیسابی ئاسانت پێ بڵێم. |

- **Prayer times:** computed offline (Muslim World League: dawn 18°, night 17°, Shafi'i afternoon, as most Kurds follow). Erbil on 18 Dec 2025 matches an independent timetable (pray.zone) within 1 minute on all five prayers. This is checked in the tests.
- **Hijri date:** Umm al-Qura calendar. The local moon-sighting date can differ by a day.
- **Kurdish date:** Persian solar months with Sorani names, year + 1321.
- **Tests:** [tests/main.swift](tests/main.swift) has 37 Kurdish questions (3 must *not* get a fixed answer) plus 5 prayer-time checks. **42/42 pass** on the Mac. Run:
  `swiftc -o /tmp/qa EveryKurdishVoice/Assistant.swift .scratch/assistant/tests/main.swift && TZ=Asia/Baghdad /tmp/qa`
- **Not done:** Badini in Arabic script gets a Sorani answer (no speaker to check the wording). Southern Kurdish and Hawrami: Sorani answer. Nobody has listened to the wording with a Kurdish speaker yet.

### Hook-up for the manager (fixed answers)

1. Add `Assistant.swift` to the target. No new framework is needed: without llama the model part compiles to a stub.
2. After the wake word, call `QuickAnswer.answer(text, place: lastLocation)` first. If it returns nil, say something like «ببورە، ئێستا ناتوانم وەڵامی ئەمە بدەمەوە.» ("Sorry, I can't answer that yet.").
3. Location for prayer times (optional): `CLLocationManager` with "when in use" permission and an `NSLocationWhenInUseUsageDescription` in Info.plist (Kurdish text). Pass the `(latitude, longitude)` tuple. Without it, prayer times are given for Erbil and say so.

## Phone commands · 2026-12-14 (Mac)

Same path: `QuickAnswer.answer(text)` now returns a `Reply` (text to say, plus an optional `action`). Commands are understood in Sorani, Badini (Arabic script) and Kurmanji (Latin). The reply is in Sorani, or in Kurmanji for Latin input.

| Command | Examples | Reply · action |
| --- | --- | --- |
| Torch on/off | چراکە هەڵکە · لایتێ ڤەمرینە · Çirayê veke | چراکە داگیرسا. · `.torch(on:)` |
| Brighter/darker | شاشەکە ڕووناکتر بکە · روناهیێ کێم بکە · Ronahiyê zêde bike | شاشەکە ڕووناکتر کرا. · `.brightness(up:)`, ±25% |
| Repeat that | دووبارەی بکەرەوە · چیت گوت؟ · جارەکا دی بێژە · Dubare bike | the last reply again (`QuickAnswer.lastReply`) |
| Battery | پاتری چەندی ماوە؟ | پاترییەکەت لە سەدا ٨٧ی ماوە. (iPhone only) |
| Stop | بوەستە · بەسە · Raweste | باشە. · `.stop` (only in short sentences, ≤ 3 words) |

- `Action.perform()` (UIKit only, main thread) switches the torch and changes screen brightness. It returns a Kurdish error sentence if that fails. `.stop` is for the app: stop speaking and listening.
- "Repeat" only triggers in short sentences (≤ 4 words), so «دووبارە بیرم بخەرەوە…» goes to reminders.
- **Tests:** 31 command tests added to [tests/main.swift](tests/main.swift), including order-dependent "repeat" and two must-not-match sentences. **73/73 pass** on the Mac. Torch and brightness can only really be tried on the iPhone.
- **Hook-up:** `if let reply = QuickAnswer.answer(text, place: loc) { speak(reply.text); if reply.action == .stop { stopSpeakingAndListening() } else if let error = reply.action?.perform(kurmanji: isKurmanji) { speak(error) } }`. Set `QuickAnswer.lastReply` when other features speak, so "repeat" covers them too.

## Code review and tricky cases · 2026-12-14

I ran two skills: `code-review` (Standards and Spec reviewers in parallel, on `main...claude/answers-12dde7`), then `tdd` (failing tests first, then fixes).

Fixed, each with a test that failed first:
- «چی بەسەر هات؟» ("what happened?") was treated as **stop**: «بەسە» matched inside «بەسەر». Stop words now match whole words only.
- «ڕووناکی شاشەکە کەمێک زیاتر بکە» ("a bit brighter") made the screen **darker**. Now "brighter" is checked first, and «کەم» must be a whole word.
- «بانگی دایکم بکە» / "Bangî diya min bike" ("call my mum") gave **prayer times**. Now «بانگ» only means prayer when the question asks when, or names a prayer.
- «ئێستا مانگی چەندە؟» gave the Hijri date; «کاتژمێر بە کوردی چەندە؟» gave the Kurdish calendar. Both now give the right answer.
- Polite "repeat" («تکایە دووبارەی بکەرەوە», "Ji kerema xwe dubare bike") didn't work. Now matched by phrase, not by sentence length.
- Maths with the Kurdish decimal mark («٢٫٥ جار ٤») failed. Now works.
- Kurmanji time said "8:05" at 20:05. Now 24-hour ("20:05").
- "What can you do?" now lists the phone commands too.
- Torch and brightness errors are now in Kurmanji for Kurmanji speakers. `setTorch(on:camera:)` and `nextBrightness(from:up:)` can be tested on the Mac: no camera gives the error sentence; brightness stays between 5% and 100%.
- Cleanup: the unused llama class was removed, division by zero is a non-finite number instead of `""`, there is one digit converter, and the hard-to-read lines were split.

Still open (needs the owner or the iPhone):
- **Confirm before acting:** a project rule says "always confirm before acting". Torch and brightness act at once, without asking. They're easy to undo, so asking first may annoy users; the owner should decide.
- Badini *questions* (not commands) still get Sorani answers.
- Torch, brightness and battery are untried on the real iPhone. `Assistant.swift` is not in the Xcode project yet, so only `swiftc -typecheck` for iOS has been run.

Tests: **98/98 pass** (37 questions, 31 commands, 19 tricky cases, 2 torch, 4 brightness, 5 prayer-time checks).

## Approvals needed (one list)

1. Model: `qwen3.5-2b-sorani-q4_k_m.gguf`, from huggingface.co/SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani, 1.29 GB.
2. Runtime for the app: `llama-b13171-xcframework.zip`, from github.com/ggml-org/llama.cpp releases, 77 MB. New dependency.
3. Runtime to test on the Mac first: `llama-b13171-bin-macos-arm64.tar.gz`, same release, 17 MB.
