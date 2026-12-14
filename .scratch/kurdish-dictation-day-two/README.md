# Day 2 offline Hawrami dictation

12 December 2026. The iOS app bundles the Day 1 Hawrami model as GGML FP16 and uses whisper.cpp on the CPU. The **Transcribe sample** button runs a bundled 3.60-second Hawrami clip. On the iPhone 17 Pro Max simulator, the app produced the same text as the Day 1 Mac run. **Start recording**, **Stop recording** and **Reset** are available. Live transcription returns final text after Stop or the 29-second recording limit. Temporary microphone audio is deleted after processing. [Simulator result](simulator-sample.json) · [Day 1 evidence](../kurdish-dictation-day-one/host-baseline/README.md)

Both iOS build targets compile. The unsigned device build is about 144 MiB. The bundled framework requires iOS 16.4 or later. The user signed in to Xcode and the Personal Team is selected. Device Hub classifies the iPhone 17 Pro Max running iOS 26.3.1 (23D8133) as simulated, correcting the earlier physical-device entry. Xcode has no physical iPhone available to provision. The physical iOS version, signed install, live device run and airplane-mode cold launch remain open.

## Preliminary Hawrami accuracy

The matching FP16 decoder was run on the Mac on 10 DOLMA Hawrami test clips from 4 dataset speaker IDs, including the bundled sample. Raw CER was **7.69%** (31 edits / 403 reference characters), normalised CER was **6.30%** (25 / 397), and normalised WER was **37.68%** (26 / 69). Normalisation uses NFC, drops punctuation, and collapses whitespace while preserving Kurdish letters and remaining word boundaries. The checkpoint was trained on DOLMA Hawrami. Speaker independence is unverified, and the sample is too small to estimate general accuracy. Other varieties, automatic detection and streaming remain unmeasured. [Clip-level results](hawrami-public-smoke.json) · [Scoring code](score.py) · [DOLMA dataset and attribution](https://huggingface.co/datasets/razhan/DOLMA-speech)

## Bundled inputs

| Input | Revision or checksum |
| --- | --- |
| Hawrami Hugging Face checkpoint | `39c8550d6e1ec29b48c0b9f7c8cdaad346f44874` |
| Converted `hawrami-base.bin` | SHA-256 `9892506105948225c215fbde1702379fc32f4fae4d9fedd3e47f51a5823585b1` |
| `hawrami-sample.wav` | SHA-256 `170ff1a608c7c9d1786d1444b447043383b526e5b0274f09c1457a5a76916803` |
| whisper.cpp XCFramework v1.7.5 | SHA-256 `c7faeb328620d6012e130f3d705c51a6ea6c995605f2df50f6e1ad68c59c6c4a` |

The app uses the checkpoint's Persian decoder token with translation disabled. The WAV attribution and runtime licence are bundled. The downloaded and converted assets are local files under `EveryKurdishVoice/LocalAssets` and excluded from Git. Competition eligibility for this weight package still needs confirmation. [Model card](https://huggingface.co/razhan/whisper-base-hawrami-transcription/blob/39c8550d6e1ec29b48c0b9f7c8cdaad346f44874/README.md) · [Whisper runtime release](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.7.5)

## Rebuild and test

Open `EveryKurdishVoice.xcodeproj` on the development Mac. Run the simulator and choose **Transcribe sample**, or launch a Debug build with `--transcribe-sample` and read the `EKV_SAMPLE_RESULT` line. Connect and unlock the physical iPhone, accept Trust if prompted, and select it as the Xcode run destination. Run the signed app, then test cold launch and one spoken Hawrami utterance through **Start recording**, **Stop recording** and **Reset** in airplane mode. Use the fixed sample as a separate repeatable test. [Apple device setup](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

To restore assets if they are missing, use the exact local Day 1 weights and clip above. Extract the pinned [XCFramework archive](https://github.com/ggml-org/whisper.cpp/releases/download/v1.7.5/whisper-v1.7.5-xcframework.zip) and place `whisper.xcframework` in `EveryKurdishVoice/LocalAssets`. Place the [runtime licence](https://raw.githubusercontent.com/ggml-org/whisper.cpp/v1.7.5/LICENSE) there as `whisper-LICENSE.txt`, and copy the Day 1 WAV as `hawrami-sample.wav`. Run the [official v1.7.5 converter](https://github.com/ggml-org/whisper.cpp/blob/v1.7.5/models/convert-h5-to-ggml.py) with the Day 1 checkpoint directory, an OpenAI Whisper `v20250625` tree containing `whisper/assets/mel_filters.npz`, and a writable output directory. Rename `ggml-model.bin` to `hawrami-base.bin` and check the hashes above. [OpenAI mel filters](https://github.com/openai/whisper/blob/v20250625/whisper/assets/mel_filters.npz)
