# Every Kurdish Voice

**Offline Kurdish speech-to-text on iPhone.** Speak Kurdish and the phone writes it down. Everything runs on the device, with no internet and no server.

Built for the AI Olympiad 2026 (Kurdistan Region). Status: **private preview 0.1.0**, December 2026.

## What it does today

- Records up to 29 seconds of speech and shows the transcript **after you press Stop**.
- Covers four Kurdish varieties, chosen from a menu:

| Variety | Script | Model | Status |
| --- | --- | --- | --- |
| Hawrami | Arabic-based | Whisper Base, fine-tuned | Most reliable · bundled in the app |
| Sorani | Arabic-based | Meta OmniASR CTC 300M | Experimental |
| Kurmanji (incl. Badini, Bakur) | Latin | Whisper Small, fine-tuned | Experimental |
| Southern Kurdish | Arabic-based | Whisper Small, fine-tuned | Experimental |

- Review screen with spelling suggestions, editing, Copy and Share.
- Optional voice-level setup. No audio or voiceprint is stored.
- Reminder commands by voice (draft, untested).

**Not working yet:** live text while you speak, automatic variety detection you can rely on, and spoken replies. See the [roadmap](docs/roadmap.md).

## Measured results

Measured on an iPhone 17 Pro Max (iOS 27.2.1), using public recordings:

| Speech set | Clips | Character error | Word error | Median time per clip |
| --- | ---: | ---: | ---: | ---: |
| Sorani · FLEURS | 20 | 8.51% | 47.20% | 2.14 s |
| Kurmanji · Kobani | 20 | 18.89% | 54.48% | 0.92 s |
| Southern Kurdish · DOLMA | 73 | 14.07% | 43.70% | 1.13 s |

These are development sets that were also used to choose the models, so they are **not** independent accuracy scores. The Southern Kurdish speakers also appear in the model's training data. Badini (1 speaker) and Bakur (2 speakers) are too small to report as general accuracy. Hawrami was measured on a Mac: 6.30% character error and 37.68% word error over 10 clips. Full details are in [docs/handoff/Results.md](docs/handoff/Results.md).

## Repository layout

| Path | What it holds |
| --- | --- |
| `EveryKurdishVoice/` | SwiftUI iPhone app: recording, recognition, review screen, reminders |
| `EveryKurdishVoice.xcodeproj` | Xcode project |
| `web/` | Mac-only browser studio for comparing models on sample clips (Node.js) |
| `docs/` | Roadmap, benchmarks, research and handoff notes |
| `.scratch/` | Working notes, evaluation scripts and phone logs |
| `.agents/skills/` | Agent skills used during development |

## Build and run

You need a Mac with Xcode 27.2 or later, an Apple developer account and a physical iPhone. The deployment target is iOS 16.4; only iOS 27.2.1 has been tested.

1. **Get the local assets.** Model weights and native runtimes are **not in Git**: they're too large, and they are delivered separately with a `SHA256SUMS` file. Put the contents of the supplied `LocalAssets` folder into `EveryKurdishVoice/LocalAssets/`. It contains `whisper.xcframework`, `onnxruntime.xcframework`, the ONNX Runtime headers, `hawrami-base.bin` and `hawrami-sample.wav`.
2. **Open `EveryKurdishVoice.xcodeproj`.** Under Signing, choose your own development team and bundle identifier.
3. **Build and run** on the connected iPhone.
4. **Optional models:** copy these into **Files → On My iPhone → Every Kurdish Voice**, then reopen the app.

| Model | File in the app's Documents folder | Bytes |
| --- | --- | ---: |
| Sorani | `OmniASR-CTC/model.onnx` | 627,717 |
| Sorani | `OmniASR-CTC/model.onnx.data` | 677,832,896 |
| Kurmanji | `kurmanji-q5_1.bin` | 190,085,504 |
| Southern Kurdish | `southern-q5_1.bin` | 190,085,504 |

**Quick demo without speaking:** select **Hawrami**, open **…**, choose **Transcribe comparison sample**. Expected output: `سەعات دوانزە خەریکە تەمامیۊ`.

Step-by-step install and demo notes are in [docs/handoff/README.md](docs/handoff/README.md).

### Mac studio (optional)

```bash
node web/server.mjs
```

Then open http://127.0.0.1:4173. It needs the local evaluation setup under `.scratch/`, so it is a development tool rather than part of the app.

## Documentation

- [Roadmap](docs/roadmap.md): the current plan and the decisions still open
- [Results](docs/handoff/Results.md) and [Week 2 phone review](docs/week-two-review.md)
- [Streaming research](docs/streaming-research.md): how live text could work
- [Model sources and notices](docs/handoff/Notices.md)

## Credits and licences

Model and data credits are listed in full in [docs/handoff/Notices.md](docs/handoff/Notices.md). In short:

- **Models:** [razhan/whisper-base-hawrami-transcription](https://huggingface.co/razhan/whisper-base-hawrami-transcription), [EmreAkgul/omniASR-CTC-300M-v2-ONNX](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX), [samil24/whisper-small-kurmanji-v10](https://huggingface.co/samil24/whisper-small-kurmanji-v10) and [razhan/whisper-small-me](https://huggingface.co/razhan/whisper-small-me). Each is listed as Apache 2.0.
- **Runtimes:** [whisper.cpp](https://github.com/ggml-org/whisper.cpp) and [ONNX Runtime](https://github.com/microsoft/onnxruntime), both MIT licensed.
- **Audio:** the bundled Hawrami samples come from [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) (CC BY 4.0). Evaluation also used [Google FLEURS](https://huggingface.co/datasets/google/fleurs) (CC BY 4.0) and FLEURS-Kobani.

No licence has been chosen yet for this project's own code. Under the competition rules, ownership is shared with the challenge partner.
