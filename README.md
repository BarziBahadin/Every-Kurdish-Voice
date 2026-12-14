<p align="center">
  <img src="docs/design/icon-violet.png" width="112" alt="Every Kurdish Voice app icon">
</p>

<h1 align="center">Every Kurdish Voice</h1>

<p align="center">
  <b>Offline Kurdish speech-to-text for iPhone.</b><br>
  Sorani · Kurmanji (Badini, Bakur) · Southern Kurdish · Hawrami<br>
  Speech is recognized on the phone itself: no server, no upload, works in airplane mode.
</p>

<p align="center">
  <img alt="Platform: iOS" src="https://img.shields.io/badge/platform-iOS-5233B5">
  <img alt="Runs offline" src="https://img.shields.io/badge/inference-on--device-FFD46B">
  <img alt="Status: preview" src="https://img.shields.io/badge/status-preview%200.1.0-lightgrey">
</p>

<p align="center">
  <img src="docs/design/iphone-preview.png" width="720" alt="Design preview: recording screen and Hawrami transcript">
  <br><sub>Design preview</sub>
</p>

---

## Why

Kurdish is spoken by tens of millions of people across several major varieties and two scripts, yet everyday voice tools rarely understand it. Every Kurdish Voice aims to let **any Kurdish speaker** talk to their phone in their own variety and get accurate text back, privately and without an internet connection.

This project is our entry to the **AI Olympiad 2026** speech challenge in Kurdistan.

## What works today

- 🎙️ **Record up to 29 seconds** and get a transcript after you tap **Stop**.
- 📴 **Fully offline.** All models run on the iPhone (CPU and Metal GPU). Nothing leaves the device.
- 🗣️ **Four varieties**, each with its own model and its standard script:

  | Variety | Script | Model on the phone |
  | --- | --- | --- |
  | Hawrami | Arabic-based | Whisper Base, fine-tuned (bundled with the app) |
  | Sorani | Arabic-based | Meta OmniASR CTC 300M, ONNX |
  | Kurmanji, including Badini and Bakur | Latin | Whisper Small, fine-tuned, Q5_1 |
  | Southern Kurdish | Arabic-based | Whisper Small, fine-tuned, Q5_1 |

- ✍️ **Review the transcript.** The app suggests spelling, spacing and verb-agreement fixes, and fixes Arabic ي / ك to Kurdish ی / ک. You can edit, copy and share the text.
- ⏹️ **Optional auto-stop** after 1.2 seconds of quiet, plus an optional 5-second voice-level setup. No audio or voiceprint is stored.

### What doesn't work yet

We'd rather be clear about this than oversell it:

- **Live text while you speak.** The transcript appears after Stop. A draft preview exists but misses our speed targets. Making it real needs a streaming Kurdish model, which no one has published under a licence we can use. We plan to train one: see the [roadmap](docs/roadmap.md).
- **Automatic variety detection** is experimental. For now, choose the variety before recording.
- **Voice reminders and spoken replies** are early drafts and have not been tested.

## Measured results

Measured on an **iPhone 17 Pro Max** (iOS 27.2.1) using public recordings. Lower is better.

| Variety | Test clips | Character error | Word error | Median time per clip |
| --- | ---: | ---: | ---: | ---: |
| Sorani (FLEURS) | 20 | 8.5% | 47.2% | 2.14 s |
| Kurmanji (Kobani) | 20 | 18.9% | 54.5% | 0.92 s |
| Southern Kurdish (DOLMA) | 73 | 14.1% | 43.7% | 1.13 s |
| Hawrami (DOLMA, measured on a Mac) | 10 | 6.3% | 37.7% | — |

> [!IMPORTANT]
> These are **development** figures from the clips we used to choose models. They are not independent test scores. Sorani clips are read speech with no speaker labels. The Southern Kurdish speakers also appear in that model's training data. Badini (1 speaker) and Bakur (2 speakers) were too small to report as general accuracy, so they are left out here. Independent tests with new speakers are the next step. Full details: [docs/handoff/Results.md](docs/handoff/Results.md).

**Targets** we are working towards: first words on screen within **300 ms**, final text within **800 ms** of the end of speech, and processing at no more than **0.3×** real time.

## Try it

### Requirements

- A Mac with **Xcode 27** or later
- An **iPhone** and an Apple developer account for signing. The deployment target is iOS 16.4, but only iOS 27.2.1 on an iPhone 17 Pro Max has been tested.
- About **1.1 GB** of free space on the phone for the Sorani, Kurmanji and Southern models

### Build and run

1. Clone the repository and open `ios/EveryKurdishVoice.xcodeproj`.
2. Get the model files. **They are not in Git** because they are too large. They are delivered separately, with a `SHA256SUMS` file for checking them. Put the contents of the supplied `LocalAssets` folder into `ios/EveryKurdishVoice/LocalAssets/`: `whisper.xcframework`, `onnxruntime.xcframework`, the ONNX Runtime headers, `hawrami-base.bin` and `hawrami-sample.wav`.
3. In the **EveryKurdishVoice** target, set your own development team and bundle identifier.
4. Choose your iPhone as the destination and press **Run**.
5. On the phone, copy the extra model files into **Files → On My iPhone → Every Kurdish Voice**:

   | Variety | File | Bytes |
   | --- | --- | ---: |
   | Hawrami | built into the app | 147,951,482 |
   | Sorani | `OmniASR-CTC/model.onnx` | 627,717 |
   | Sorani | `OmniASR-CTC/model.onnx.data` | 677,832,896 |
   | Kurmanji | `kurmanji-q5_1.bin` | 190,085,504 |
   | Southern Kurdish | `southern-q5_1.bin` | 190,085,504 |

   The app checks these exact sizes. If it says a model is missing, the file is usually incomplete, misnamed or one folder too deep. Close and reopen the app after copying.

### A 30-second demo, no microphone needed

1. Turn on **airplane mode** and open the app.
2. Pick **Hawrami**, tap **…** and choose **Transcribe comparison sample**.
3. You should see: **سەعات دوانزە خەریکە تەمامیۊ**

Then tap **Start recording**, speak, and tap **Stop**. Step-by-step guide: [docs/handoff/README.md](docs/handoff/README.md).

## How it works

```
Microphone ─► 10 ms audio blocks ─► 16 kHz mono WAV (max 29 s)
                                              │
                         ┌────────────────────┴────────────────────┐
                         ▼                                         ▼
          whisper.cpp (Hawrami, Kurmanji,           ONNX Runtime (Sorani)
           Southern Kurdish)                         greedy CTC decoding
                         └────────────────────┬────────────────────┘
                                              ▼
                     Spelling review ─► transcript ─► Copy / Share
```

- **SwiftUI** app, iOS. One recognizer runs at a time, so memory stays bounded.
- **whisper.cpp 1.7.5** for the Whisper models, and **ONNX Runtime 1.24.4** for the Sorani model.
- The Debug build has a **replay test suite**. It feeds public clips to the phone at real-time pace and checks that no audio is lost, duplicated or arrives early. It also tests cancellation, interruptions and recovery when a model is missing. All of it runs on a real iPhone, never a simulator.

## Repository map

| Path | What's inside |
| --- | --- |
| [`ios/EveryKurdishVoice/`](EveryKurdishVoice) | The iPhone app: recording, recognizers, transcript review, reminders |
| [`web/`](web) | A local browser studio on the Mac for comparing models on recordings (a developer tool) |
| [`docs/roadmap.md`](docs/roadmap.md) | **The current plan**: phases, decisions and targets |
| [`docs/`](docs) | Benchmarks, research notes, design and handoff guides |
| [`.scratch/`](.scratch) | Working notes, evaluation scripts and device logs |
| [`.agents/skills/`](.agents/skills) | Instructions that guide the AI coding assistants used on this project |

Run the audio unit test with:

```bash
node --test web/audio.test.mjs
```

To start the Mac studio, run the command below and open http://127.0.0.1:4173. It needs the local evaluation setup under `.scratch/`, which isn't in Git.

```bash
node web/server.mjs
```

## Roadmap

1. **Now:** submit the offline after-Stop demo for the competition.
2. **Next:** train a small **streaming** Kurdish model so words appear while you speak, starting with Sorani.
3. **Then:** one shared model for all four varieties, with automatic variety detection, tested on new speakers.
4. **Later:** voice reminders, Kurdish answers and spoken replies, all offline.

Details, decisions and risks: [docs/roadmap.md](docs/roadmap.md).

## Credits and licences

This project stands on openly published Kurdish speech work. Thank you to everyone who made it possible.

| Component | Source | Licence (as published) |
| --- | --- | --- |
| Hawrami model | [razhan/whisper-base-hawrami-transcription](https://huggingface.co/razhan/whisper-base-hawrami-transcription) | Apache-2.0 |
| Sorani model | [EmreAkgul/omniASR-CTC-300M-v2-ONNX](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX), from Meta Omnilingual ASR | Apache-2.0 |
| Kurmanji model | [samil24/whisper-small-kurmanji-v10](https://huggingface.co/samil24/whisper-small-kurmanji-v10) | Apache-2.0 |
| Southern Kurdish model | [razhan/whisper-small-me](https://huggingface.co/razhan/whisper-small-me) | Apache-2.0 |
| Whisper | [OpenAI Whisper](https://github.com/openai/whisper) | MIT |
| Whisper runtime | [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | MIT |
| Sorani runtime | [ONNX Runtime](https://github.com/microsoft/onnxruntime) | MIT |
| Hawrami and Southern Kurdish speech | [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech), Razhan Hameed et al. | CC BY 4.0 |
| Sorani speech | [Google FLEURS](https://huggingface.co/datasets/google/fleurs), Conneau et al. | CC BY 4.0 |
| Kurmanji speech | [FLEURS-Kobani](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs), Daban Q. Jaff and Mohammad Mohammadamini; Mozilla Common Voice contributors | see sources |

The exact revisions used and the full licence texts are in [docs/handoff/Notices.md](docs/handoff/Notices.md). The model files themselves are not redistributed in this repository. The Kurmanji evaluation repack has no licence of its own, so it is not redistributed either.

No licence has been chosen yet for this project's own code. Under the competition rules, ownership is shared with the challenge partner.

## Privacy

Speech is processed only on the device. The temporary recording is deleted when transcription ends. The app has no accounts, no analytics and no network calls.

<p align="center"><sub>Made with care for every Kurdish voice.</sub></p>
