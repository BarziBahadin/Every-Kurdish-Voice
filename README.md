<div align="center">

<img src="docs/images/icon.png" width="112" alt="Every Kurdish Voice app icon">

# Every Kurdish Voice

**Offline Kurdish speech-to-text for iPhone, built for older speakers.**

![Platform: iOS](https://img.shields.io/badge/platform-iOS-0F5E59) ![Swift and SwiftUI](https://img.shields.io/badge/Swift-SwiftUI-0F5E59) ![Dialects: 4](https://img.shields.io/badge/Kurdish_dialects-4-E3B661) ![Speech works offline](https://img.shields.io/badge/speech-offline-0F5E59)

[How to run](#how-to-run) · [Architecture](#architecture) · [Results](#results) · [Limitations](#limitations) · [Documentation](docs/README.md)

<table>
<tr>
<td align="center"><img src="docs/images/live-demo.gif" width="216" alt="iPhone screen recording: Sorani words appear as a test recording plays"><br><sub>Live Sorani, recorded on an iPhone (earlier design)</sub></td>
<td align="center"><img src="docs/images/home.png" width="216" alt="Main screen in Sorani: Help at the top, two family tiles and one large Speak button"><br><sub>Main screen*</sub></td>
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

An iPhone app that recognises Kurdish on the phone itself. We have no server, your voice is never uploaded, and speech works in airplane mode. The internet is used only when you ask, for example with a tap on **Search Google**.

| Feature | Sorani | Kurmanji | Southern | Hawrami |
|---|:---:|:---:|:---:|:---:|
| Speech to text, offline | ✅ | ✅ | ✅ | ✅ |
| Words appear while speaking | ✅ | After Stop | After Stop | After Stop |
| Output script | Arabic-based | Latin | Arabic-based | Arabic-based |

Live text is the default for Sorani when its model is installed (new on 22 December 2026).

- **Kurdish letters only.** Other languages' letters are blocked, and Arabic ي / ك become Kurdish ی / ک.
- **Made for older people.** One large button that is always in the same place, big family photos, and 3 seconds of quiet before it stops. Two sliders in Settings set the size of the text and the buttons.
- **Help comes first.** A Help button is on every main screen, and a spoken cry for help is checked before anything else. The app asks before it calls; saying Help again calls at once.
- **Simple requests.** Reminders and family calls wait for a «بەڵێ» (yes). It also answers the time, date, prayer times, battery and simple sums.
- **214 voice commands.** The app knows its own sentences well (94–99%), but only 15–39% of everyday wordings, depending on the dialect ([benchmark](.scratch/voice-commands/benchmark/results.md)). When it doesn't understand, it can search Google, but only after a tap.
- **Mistakes can be fixed.** Correct the text and the app does what it now says. A misheard hour, such as «توانجە» for «دوازدە» (12), goes to the nearest number, or the app asks.
- **Dialect detection (experimental).** The app asks before it switches.

## How to run

**You need** a Mac with Xcode 27, an iPhone with iOS 17 or later, and an Apple signing team.

1. Clone the repository.

   ```bash
   git clone https://github.com/BarziBahadin/Every-Kurdish-Voice.git
   ```

2. Download the models, about 1.6 GB, from [Google Drive](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). Check them from inside the downloaded folder.

   ```bash
   shasum -a 256 -c CHECKSUMS.txt
   ```

3. Copy the downloaded `LocalAssets` folder to `ios/EveryKurdishVoice/LocalAssets`.
4. Open `ios/EveryKurdishVoice.xcodeproj`. Choose your signing team and iPhone, [change the bundle ID](ios/README.md#sign-it-with-your-own-team), set the build configuration to **Entry**, and press **Run**.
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

It has the new design, both size sliders, live Sorani and 213 of the 214 commands. It builds, and all 589 logic tests pass, including the check that it follows the iPhone's rules for calls, Help, answers and reminders. Those newest rules have not run on a phone. It has had one short trial on a real phone (Android 10): every main screen opened and live Sorani wrote a spoken question correctly. Build steps: [android/](android/README.md).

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

- **Order of requests:** Help, then the [214 voice commands](.scratch/voice-commands/spec.md), calls, reminders and quick answers. Anything else stays plain text.
- **Help:** asks once, then calls the emergency contact, or 112 if none is set. «بەڵێ» or a second clear cry for help places the call. A locked iPhone must be unlocked first.
- **Hands-free:** after one press of the Action Button (iOS 18 or later), the app listens for «برادەر» until it is stopped, also when locked. While a yes/no question is open, a clear «بەڵێ» or «نەخێر» works without it.
- **Private files:** history, family and notes are three files on the phone, left out of iCloud backup. One button in Settings [deletes all personal data](docs/privacy.md#delete-all-my-data).

Everything runs on the phone. The live model is described by a `model.json`, so a better one can replace it without changing code. Design choices, storage and code map: [docs/architecture.md](docs/architecture.md).

### Planned store release

> **Not built yet.** Today the models are copied to the phone by hand ([How to run](#how-to-run)), and the app has no download code or model server.

The App Store and Google Play download should be **200 MB at most**. The speech models come separately, during setup:

```mermaid
flowchart LR
  A["App Store or Google Play<br/>200 MB at most"] --> B["Setup<br/>choose your Kurdish"]
  B -->|"asks for one model"| C[("Our model server")]
  C -->|"model file"| D["Check the file<br/>and save it"]
  D --> E["Speak, offline"]
```

1. **Install.** A small app, without all the models inside.
2. **Choose.** Setup asks which Kurdish the person speaks.
3. **Download once.** The app fetches only that model from our own server and checks it: Sorani live 69 MB, Kurmanji 181 MB, Southern 181 MB or Hawrami 141 MB. Another dialect can be added later.
4. **Speak offline.** After that, speech needs no internet. The server only sends model files and never receives speech.

All the models together would make the app about 1.3 GB. More: [docs/architecture.md](docs/architecture.md#planned-store-release).

| Path | Contents |
|---|---|
| [`ios/`](ios/README.md) | iPhone app |
| [`android/`](android/README.md) | Early Android app |
| [`engine/`](engine/README.md) | Evaluation, scoring and training |
| [`web/`](web/README.md) | Mac tool for comparing models on recordings |
| [`samples/`](samples/README.md) | One recording per dialect |
| [`docs/`](docs/README.md) | Guides, architecture, privacy, research and entry documents |

## Results

Accuracy and speed were measured on 14–15 December 2026. Lower is better. **Nobody has measured real spoken commands yet:** these numbers come from recorded sentences or stories.

### Accuracy

| Dialect | Test set | Character error |
|---|---|---:|
| Sorani, live | FLEURS, read sentences, 922 clips | **12.69%** |
| Kurmanji, natural speech | WOWA Ankara, 30 new speakers | **23.9%** |
| Kurmanji, read sentences | FLEURS-Kobani, 100 clips | **13.2%** |
| Southern Kurdish | DOLMA Laki, 60 clips, effectively 2 speakers | **13.7%** |
| Hawrami | hawrami_speech, 100 clips | **19.1%** |
| Hawrami, speakers aged about 75–85 | Hewramî corpus, 20 short clips, 4 speakers | **37%** |

Run on an M1 Mac with the app's models. The test sets differ, so compare dialects with care. Hawrami has its own scoring rule, because its vowels are spelled in several ways; without it the score is 23.1%. Younger Hawrami speakers in the older-voices test got about 18%.

### Speed

Live Sorani on an iPhone 17 Pro Max, 20 recorded clips.

| Measure | Result | Target | |
|---|---:|---:|:---:|
| First word on screen (median) | 394 ms | ≤ 300 ms | ❌ |
| Final text after speech ends (median) | 53 ms | ≤ 800 ms | ✅ |
| Real-time factor | 0.19 | ≤ 0.3 | ✅ |
| Peak memory, live model only | 180 MB | none set | |

Southern Kurdish is slower: its final text takes 1,125 ms after Stop (median), which misses the 800 ms target.

### Voice commands

Measured on 22 December 2026 with 1,164 written sentences, not recordings. No native speaker has checked them.

| Test | Right command at once |
|---|---:|
| The app's own command sentences | 94–99% |
| Everyday wordings, spelled correctly | **15–39%**, depending on the dialect (32% overall, up from 14% that morning) |
| Everyday wordings with the speech models' kinds of mistakes | 3–24% |

Most other sentences found nothing or showed buttons to choose from; 2–8% of the correctly spelled ones did something wrong. Hawrami is the weakest and got slightly worse.

In 34 test recordings of spoken reminders, 30 were set correctly, up from 17. The limits were adjusted on the same recordings, so expect less with new voices. [Full results](.scratch/voice-commands/benchmark/results.md).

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
- The only iPhone tested is the 17 Pro Max, and nobody over 60 has tried the app for us. On recordings, older Hawrami speakers get about twice the errors.
- The app misses most everyday wordings of a command: it gets 15–39% right. Real spoken commands have never been measured.
- A cry for help in the same sentence as "remind me" only sets a reminder. A cry without it opens the Help question.
- On the iPhone, a person has checked a timer, both size sliders and refusing a call. Reminder warnings, correcting text and misheard numbers pass the Mac tests, but haven't been checked there.
- The Help, call, reminder and privacy faults found in the [22 December audit](docs/audit-2026-12-22.md#fix-status) are fixed in the iPhone code and pass the Mac tests. A phone run of an earlier build on 22 December passed: live words, the first 100 commands and Stop. The rest of the [phone list](docs/testing.md#check-on-the-iphone) is open. Android follows the same rules in its tests; they have not run on an Android phone.
- Don't rely on the app as the only way to call for help or remember medicine.
- The live Sorani model has no published licence. See [Licences](#licences).

## Work steps

1. **Compared open models** for each dialect on public recordings, and chose ones small enough for a phone.
2. **Built the iPhone app,** first with text after Stop, then with live Sorani text.
3. **Fine-tuned the live Sorani model** on FLEURS using free Kaggle GPUs: 12.22% → 12.03% character error on 922 test clips (today's scorer).
4. **Made it faster:** shorter audio steps (320 → 160 ms) and a decoder change cut the first word from 569 to 394 ms. The cost: 12.69% character error, slightly worse than the original 320 ms model (12.22%).
5. **Made the output Kurdish only,** after one multilingual model wrote Cyrillic on unclear speech.
6. **Tested on harder speech:** speakers outside the known training data, natural storytelling, older voices and noise. This showed Kurmanji at 23.9% on 30 new speakers, not the 13.2% of the standard test.
7. **Tried to improve Kurmanji** with 24 hours of Common Voice. It got worse on those speakers (26.1%), so we kept the earlier model. [Details](engine/evals/asr/results/2026-12-16-kurmanji-finetune.md)
8. **Added simple voice actions,** with calls and reminders confirmed by «بەڵێ», and redesigned the app for older eyes.
9. **Audited the whole app** on 22 December and fixed the faults that code can fix on iPhone, then gave it a calmer design and measured how it handles people's own words.
10. **Listened to that measurement:** 114 more commands, more everyday wordings and stricter rules for calls doubled the right answers and halved the wrong ones. A safety review then found cries for help the stricter rules missed, so Help now asks whenever it is in doubt.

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
