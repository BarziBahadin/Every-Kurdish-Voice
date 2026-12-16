<div align="center">

<img src="docs/images/icon.png" width="112" alt="Every Kurdish Voice app icon">

# Every Kurdish Voice

**Offline Kurdish speech-to-text for iPhone, built for older speakers.**

![Platform: iOS](https://img.shields.io/badge/platform-iOS-0F5E59) ![Swift and SwiftUI](https://img.shields.io/badge/Swift-SwiftUI-0F5E59) ![Dialects: 4](https://img.shields.io/badge/Kurdish_dialects-4-E3B661) ![Runs fully offline](https://img.shields.io/badge/network-none-0F5E59)

[How to run](#how-to-run) · [Architecture](#architecture) · [Results](#results) · [Limitations](#limitations) · [Documentation](docs/README.md)

<table>
<tr>
<td align="center"><img src="docs/images/live-demo.gif" width="216" alt="iPhone screen recording: Sorani words appear as a test recording plays"><br><sub>Live Sorani, recorded on an iPhone</sub></td>
<td align="center"><img src="docs/images/home.png" width="216" alt="Main screen in Sorani with family shortcuts and a large speak button"><br><sub>Main screen*</sub></td>
<td align="center"><img src="docs/images/call.png" width="216" alt="The app asks in Sorani whether to call mother, with large yes and no buttons"><br><sub>Asks before it calls*</sub></td>
</tr>
</table>

<sub>* Drawn from the app's own code, with made-up family names.</sub>

</div>

**Competition:** AI Olympiad 2026, Problem 03: Every Kurdish Voice (challenge partner: Ovanya)\
**Team:** Visions\
**Members:** Barzy Bahadin, Barham Khalid

## Problem

Phones understand Kurdish speech poorly, and Kurdish isn't one uniform language: Sorani, Kurmanji, Southern Kurdish and Hawrami differ in words, sounds and script. Older people, who often find typing hard, lose out most.

The challenge asks for Kurdish speech to become text almost instantly, across dialects, on an ordinary phone.

## Solution

An iPhone app that recognises Kurdish on the phone itself. There is no server and no upload, and it works in airplane mode.

| Feature | Sorani | Kurmanji | Southern | Hawrami |
|---|:---:|:---:|:---:|:---:|
| Speech to text, offline | ✅ | ✅ | ✅ | ✅ |
| Words appear while speaking | ✅ | After Stop | After Stop | After Stop |
| Output script | Arabic-based | Latin | Arabic-based | Arabic-based |

- **Kurdish letters only.** Other languages' letters are blocked, and Arabic ي / ك become Kurdish ی / ک.
- **Made for older people.** One large button, large text, and 3 seconds of quiet before it stops.
- **Simple requests.** Reminders and family calls wait for a «بەڵێ» (yes). It also answers the time, date, prayer times, battery and simple sums.
- **Dialect detection (experimental).** The app asks before it switches.

## How to run

**You need** a Mac with Xcode 27, an iPhone, and an Apple signing team.

1. Clone the repository.

   ```bash
   git clone https://github.com/BarziBahadin/Every-Kurdish-Voice.git
   ```

2. Download the models, about 1.6 GB, from [Google Drive](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). Check them from inside the downloaded folder.

   ```bash
   shasum -a 256 -c CHECKSUMS.txt
   ```

3. Copy the downloaded `LocalAssets` folder to `ios/EveryKurdishVoice/LocalAssets`.
4. Open `ios/EveryKurdishVoice.xcodeproj`. Choose your signing team and iPhone, set the build configuration to **Entry**, and press **Run**.
5. In Finder, select the iPhone, open **Files**, and copy everything *inside* the downloaded `Documents` folder into **Every Kurdish Voice**.
6. Reopen the app, tap the large button and speak.

Next: [what to say](docs/entry/README.md#try-saying) · [sample recordings](samples/README.md) · [troubleshooting](docs/testing.md#fix-a-problem)

<details>
<summary><b>Compile without a phone</b></summary>

Needs `LocalAssets` from step 3.

```bash
xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

</details>

<details>
<summary><b>Files on Google Drive</b></summary>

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

</details>

<details>
<summary><b>Android (early version)</b></summary>

It builds and its 366 logic tests pass, but it hasn't been run on a phone. Build steps: [android/](android/README.md).

</details>

## Architecture

```mermaid
flowchart LR
  A["Microphone<br/>16 kHz"] --> B{"Dialect"}
  B -->|Sorani| C["Zipformer2, live<br/>sherpa-onnx"]
  B -->|"Kurmanji, Southern, Hawrami"| D["Whisper, after Stop<br/>whisper.cpp"]
  C --> E["Kurdish letters only"]
  D --> E
  E --> F["Text on screen"]
  F --> G["Calls, reminders,<br/>quick answers"]
```

Everything runs on the phone. The live model is described by a `model.json`, so a better one can replace it without changing code. Design choices, storage and code map: [docs/architecture.md](docs/architecture.md).

| Path | Contents |
|---|---|
| [`ios/`](ios/README.md) | iPhone app |
| [`android/`](android/README.md) | Early Android app |
| [`engine/`](engine/README.md) | Evaluation, scoring and training |
| [`web/`](web/README.md) | Mac tool for comparing models on recordings |
| [`samples/`](samples/README.md) | One recording per dialect |
| [`docs/`](docs/README.md) | Guides, architecture, privacy, research and entry documents |

## Results

Measured 14–15 December 2026. Lower is better.

### Accuracy

| Dialect | Test set | Character error |
|---|---|---:|
| Sorani, live | FLEURS, 922 clips | **12.69%** |
| Southern Kurdish | DOLMA Laki, 60 clips, unseen speakers | **13.7%** |
| Hawrami | hawrami_speech, 100 clips | **18.4%** |
| Kurmanji, read sentences | FLEURS-Kobani, 100 clips | **13.2%** |
| Kurmanji, natural speech | WOWA Ankara, 30 new speakers | **23.9%** |

Run on an M1 Mac with the app's models. The test sets differ, so compare dialects with care. Hawrami was scored with a wider search than the app uses; with the app's own setting it is 19.1%.

### Speed

Live Sorani on an iPhone 17 Pro Max, 20 recorded clips.

| Measure | Result | Target | |
|---|---:|---:|:---:|
| First word on screen (median) | 394 ms | ≤ 300 ms | ❌ |
| Final text after speech ends (median) | 53 ms | ≤ 800 ms | ✅ |
| Real-time factor | 0.19 | ≤ 0.3 | ✅ |
| Peak memory | 181 MB | none set | |

**Hardware and cost:** one iPhone, no server and no paid AI service. Training ran on free Kaggle GPUs (2× T4).

Reproduce the natural-Kurmanji score:

```bash
cd engine && python3 evals/asr/score.py evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json --check 23.90% 61.50%
```

Every number, with its source: [docs/entry/RESULTS.md](docs/entry/RESULTS.md).

## Limitations

- Live text is Sorani only.
- The first word is slower than our 300 ms target.
- Natural, fast Kurmanji is the weakest case.
- Only the iPhone 17 Pro Max has been tested, and we have no test with people over 60 yet.
- The live Sorani model has no published licence. See [Licences](#licences).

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

## Tools and technologies

| Area | Used |
|---|---|
| iPhone app | Swift, SwiftUI, App Intents, Live Activities |
| Android app | Kotlin, Jetpack Compose |
| Speech on the phone | sherpa-onnx (Zipformer2), whisper.cpp (Whisper), ONNX Runtime (Meta OmniASR) |
| Training and evaluation | Python, PyTorch, icefall, Hugging Face Transformers, Kaggle |
| Data | FLEURS, FLEURS-Kobani, DOLMA-speech, hawrami_speech, Common Voice, WOWA and others |
| AI assistants | Claude Code, Codex |

## Licences

- **Live Sorani model:** no licence was listed by the developer; used for research and demo, full credit to [Amin-khattab](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming).
- **Everything else we build on:** Apache-2.0, MIT, CC BY or CC0.
- **This repository's code:** no open-source licence has been chosen yet.

Versions and credits: [docs/entry/LICENSES.md](docs/entry/LICENSES.md). Model files are not stored in this repository.
