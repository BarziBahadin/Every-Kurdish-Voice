# Every Kurdish Voice

**Offline Kurdish speech-to-text and voice assistant for iPhone, built for older speakers.**
Sorani · Kurmanji (including Badini) · Southern Kurdish · Hawrami

Speech is recognised on the phone itself: no server, no upload, no analytics. It works in airplane mode. Built for the AI Olympiad 2026 speech challenge (Kurdistan Region).

## What the app does

- **Live text for Sorani:** words appear while you speak. The other varieties show their text after you stop.
- **Stops by itself** after 3 seconds of quiet, because older speakers pause.
- **Kurdish only:** the app never shows another language's letters, even on unclear speech. It turns Arabic ي / ك into Kurdish ی / ک and suggests spelling fixes. Edit, copy and share the text.
- **Voice requests,** always repeated back and confirmed with «بەڵێ» first: reminders, calling family members, the time and date, prayer times, battery, simple sums, torch and screen brightness.
- **Built for older eyes:** large type, a Kurdish interface (Sorani by default), contrast checked to WCAG AA. A family member does the setup.

## Scorecard

Measured 14 December 2026. Accuracy on the M1 Mac with the app's models and decoding; speed on an iPhone 17 Pro Max (iOS 27.2.1). Lower is better.

| Variety | Model | Test set | Character error |
|---|---|---|---:|
| Sorani, live, 160 ms (on the phone) | Amin-khattab Zipformer2, fine-tuned, INT8 | FLEURS ckb test, 922 clips | 12.86% |
| Sorani, live, 320 ms (backup) | same, 320 ms chunks | same, same scorer | 12.03% |
| Kurmanji | Whisper Small Kurmanji, Q5_1 | FLEURS-Kobani test, 100 clips | 13.2% |
| Kurmanji (unseen speaker) | same | WOWA Muş, 207 utterances | 22.8% |
| Southern Kurdish | Whisper Small ME, Q5_1 | DOLMA Laki test, 60 clips, unseen speakers | 13.7% |
| Hawrami | Whisper Base Hawrami | hawrami_speech test, 100 clips | 18.4% |

| Live Sorani on the iPhone (160 ms model, 20 clips) | Result | Target |
|---|---:|---|
| First word on screen (median) | 394 ms ❌ | ≤ 300 ms |
| Final text after speech ends (median) | 54 ms ✅ | ≤ 800 ms |
| Real-time factor | 0.19 ✅ | ≤ 0.3 |
| Peak memory | 181 MB | — |

The first word is still too slow on some clips. A 160 ms fine-tune on Kaggle's free GPU is queued to improve accuracy. Full numbers, sources and what doesn't work yet: [docs/entry/RESULTS.md](docs/entry/RESULTS.md).

## Build

Needs a Mac with Xcode 27, an iPhone and your own signing team. Model files are not in Git; they ship separately with checksums (`docs/entry/CHECKSUMS.txt` once frozen).

1. Put the supplied `LocalAssets` folder into `ios/EveryKurdishVoice/LocalAssets/` (runtimes and the bundled Hawrami model).
2. Build the **Entry** configuration (no text-to-speech, no GPL code):
   ```bash
   xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Entry -destination 'generic/platform=iOS' build
   ```
3. Copy the other models into the app's Documents folder (Files → On My iPhone → Every Kurdish Voice): `kurmanji-q5_1.bin`, `southern-q5_1.bin`, `OmniASR-CTC/`, and the live Sorani model in `streaming/` (`model.json` names its files).

What to tap and what to say: [docs/entry/README.md](docs/entry/README.md).

## Licences

No licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, MIT, CC BY or CC0.

Models, runtimes and data, with versions and credits: [docs/entry/LICENSES.md](docs/entry/LICENSES.md). Model files are not redistributed in this repository.

## Repository

| Path | What's inside |
|---|---|
| `ios/` | The iPhone app |
| `web/` | A Mac tool for comparing models on recordings |
| `engine/` | Evaluations, scoring and tools |
| `docs/` | Plan ([roadmap](docs/roadmap.md)), design, research and the entry documents |
