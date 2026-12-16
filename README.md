# Every Kurdish Voice

**Offline Kurdish speech-to-text for iPhone, with a simple voice assistant, built for older speakers.**
AI Olympiad 2026 · Problem 03: Every Kurdish Voice · Challenge partner: Ovanya

**Team:** Visions  
**Members:** Barzy Bahadin, Barham Khalid

## Problem

Phones understand Kurdish speech poorly, and Kurdish isn't one uniform language: Sorani, Kurmanji, Southern Kurdish and Hawrami differ in words, sounds and script. Older people, who often find typing hard, lose out most. The challenge asks for Kurdish speech to become text almost instantly, across dialects, on an ordinary phone.

## Solution

An iPhone app that turns Kurdish speech into text on the phone itself. Nothing is uploaded, there is no server to pay for, and it works in airplane mode.

| Live text while speaking | Interface language and dialect settings |
| --- | --- |
| <img src="docs/images/live-text.jpg" width="240" alt="Live Sorani text on the iPhone"> | <img src="docs/images/dialects.jpg" width="240" alt="Settings with the Kurdish languages"> |

### What the app does

- **Live text for Sorani:** words appear while you speak. The other varieties show their text after you stop.
- **Stops by itself** after 3 seconds of quiet, because older speakers pause.
- **Kurdish only:** the app never shows another language's letters, even on unclear speech. It turns Arabic ي / ك into Kurdish ی / ک and suggests spelling fixes. Edit, copy and share the text.
- **Voice requests:** reminders and calls to family are repeated back and wait for «بەڵێ» (yes). It also answers the time and date, prayer times, battery and simple sums, and controls the torch and screen brightness.
- **Built for older eyes:** large type, a Kurdish interface (Sorani by default), contrast checked to WCAG AA. A family member does the setup.
- **Four dialects,** each in its usual script: Arabic-based for Sorani, Southern Kurdish and Hawrami, Latin for Kurmanji. Pick the dialect by hand, or try automatic detection (experimental).

More: [user guide](docs/user-guide.md) · [how it works inside](docs/architecture.md) · [privacy](docs/privacy.md) · [all documentation](docs/README.md)

## How to run

### On an iPhone

You need a Mac with Xcode 27, an iPhone and your own Apple signing team.

1. **Get the models** (about 1.6 GB, too large for GitHub): [Google Drive folder](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). To check them, run `shasum -a 256 -c CHECKSUMS.txt` inside the downloaded folder.
2. Copy the downloaded `LocalAssets` folder to `ios/EveryKurdishVoice/LocalAssets`.
3. Open `ios/EveryKurdishVoice.xcodeproj`, choose your signing team and your iPhone, set the build configuration to **Entry**, and press Run.
4. Copy everything inside the downloaded `Documents` folder into the app's folder on the phone (on the Mac: Finder › your iPhone › Files › Every Kurdish Voice).
5. Reopen the app, tap the round button and speak. It stops after 3 seconds of quiet.

To check that it compiles without a phone:

```bash
xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

What to tap and what to say: [docs/entry/README.md](docs/entry/README.md). Something not working: [troubleshooting](docs/testing.md#fix-a-problem). Sample recordings in all four dialects: [samples/](samples/README.md).

### Check our scores

```bash
cd engine && python3 evals/asr/score.py evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json --check 23.90% 61.50%
```

### Android

An early version is in [android/](android/README.md). It builds and its 366 logic tests pass, but it hasn't been run on a phone yet.

### Files on Google Drive

[Open the folder](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). These files are too large for GitHub or are needed to build the app.

| File or folder | Size | What it is |
| --- | ---: | --- |
| `CHECKSUMS.txt` | under 1 KB | SHA-256 of each model file |
| `LocalAssets/hawrami-base.bin` | 141 MB | Hawrami model |
| `LocalAssets/hawrami-sample.wav` | 0.1 MB | Hawrami sample recording |
| `LocalAssets/whisper.xcframework` | 139 MB | whisper.cpp runtime |
| `LocalAssets/onnxruntime.xcframework`, `ONNXRuntimeHeaders` | 218 MB | ONNX Runtime |
| `LocalAssets/sherpa-onnx.xcframework` | 48 MB | sherpa-onnx runtime |
| `Documents/streaming/` | 69 MB | Live Sorani model, 160 ms (5 files) |
| `Documents/kurmanji-q5_1.bin` | 181 MB | Kurmanji model |
| `Documents/southern-q5_1.bin` | 181 MB | Southern Kurdish model |
| `Documents/OmniASR-CTC/` | 647 MB | Meta OmniASR: Sorani after Stop, and automatic mode |

## Work steps

1. **Compared open models** for each dialect on public recordings, and chose ones small enough for a phone.
2. **Built the iPhone app,** first with text after Stop, then with live Sorani text.
3. **Fine-tuned the live Sorani model** on FLEURS using free Kaggle GPUs: 12.50% → 12.31% character error on 922 test clips.
4. **Made it faster:** shorter audio steps (320 → 160 ms) and a decoder change cut the first word from 569 to 394 ms.
5. **Made the output Kurdish only,** after one multilingual model wrote Cyrillic on unclear speech.
6. **Tested on harder speech:** speakers outside the known training data, natural storytelling, older voices and noise. This showed Kurmanji at 23.9% on 30 new speakers, not the 13.2% of the standard test.
7. **Tried to improve Kurmanji** with 24 hours of Common Voice. It got worse on those speakers (26.1%), so we kept the earlier model. [Details](engine/evals/asr/results/2026-12-16-kurmanji-finetune.md)
8. **Added simple voice actions,** with calls and reminders confirmed by «بەڵێ», and redesigned the app for older eyes.

AI coding assistants (Claude Code and Codex) were used heavily to write the code, run the tests and write the documents. Barzy Bahadin set the goals, made the product, design and licence decisions, and tested on the iPhone.

## Results

Measured 14–15 December 2026. Accuracy on the M1 Mac with the app's models and decoding; speed on an iPhone 17 Pro Max (iOS 27.2.1). Lower is better.

| Variety | Model | Test set | Character error |
|---|---|---|---:|
| Sorani, live, 160 ms (on the phone) | Amin-khattab Zipformer2, fine-tuned, INT8 | FLEURS ckb test, 922 clips | 12.69% |
| Sorani, live, 320 ms (backup) | same, 320 ms chunks | same, same scorer | 12.03% |
| Kurmanji | Whisper Small Kurmanji, Q5_1 | FLEURS-Kobani test, 100 clips | 13.2% |
| Kurmanji (unseen speaker) | same | WOWA Muş, 207 utterances | 22.8% |
| Kurmanji (30 new speakers) | same | WOWA Ankara, natural speech, 33.9 min | 23.9% |
| Southern Kurdish | Whisper Small ME, Q5_1 | DOLMA Laki test, 60 clips, unseen speakers | 13.7% |
| Hawrami | Whisper Base Hawrami | hawrami_speech test, 100 clips | 18.4% |

| Live Sorani on the iPhone (160 ms model, 20 clips) | Result | Target |
|---|---:|---|
| First word on screen (median) | 394 ms ❌ | ≤ 300 ms |
| Final text after speech ends (median) | 53 ms ✅ | ≤ 800 ms |
| Real-time factor | 0.19 ✅ | ≤ 0.3 |
| Peak memory | 181 MB | — |

The first word is still too slow on some clips. A further 160 ms fine-tune brought no gain. Full numbers, sources and what doesn't work yet: [docs/entry/RESULTS.md](docs/entry/RESULTS.md).

**Hardware and cost:** runs on the phone alone, measured on an iPhone 17 Pro Max; no mid-range phone has been tested. No server and no paid AI service. Training used free Kaggle GPUs (2× T4), so computing cost nothing.

## Tools and technologies

- **App:** Swift, SwiftUI, App Intents and Live Activities. Android: Kotlin and Jetpack Compose.
- **Speech:** sherpa-onnx (live Zipformer2), whisper.cpp (Whisper models), ONNX Runtime (Meta OmniASR).
- **Training and testing:** Python, PyTorch, icefall, Hugging Face Transformers, Kaggle.
- **Data:** FLEURS, FLEURS-Kobani, DOLMA-speech, hawrami_speech, Common Voice, WOWA and others, credited in [LICENSES.md](docs/entry/LICENSES.md).
- **AI assistants:** Claude Code and Codex.

## Licences

The live Sorani model (Amin-khattab): no licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, MIT, CC BY or CC0.

Models, runtimes and data, with versions and credits: [docs/entry/LICENSES.md](docs/entry/LICENSES.md). Model files are not redistributed in this repository.

## Repository

| Path | What's inside |
|---|---|
| `ios/` | The iPhone app |
| `web/` | A Mac tool for comparing models on recordings |
| `engine/` | Evaluations, scoring and tools |
| `android/` | The early Android app |
| `samples/` | One recording per dialect |
| `docs/` | [All documentation](docs/README.md): guides, architecture, plan, research and the entry documents |
