# Licences and credits

Every licence below was read from its source page on 14 December 2026 (Hugging Face API and cards at the pinned revision, GitHub LICENSE at the release tag, NuGet, Zenodo and Bamberg APIs), using the `research` skill. Full evidence, with quotes: [.scratch/entry/licence-check.md](../../.scratch/entry/licence-check.md).

## Disclaimer

> No licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, MIT, CC BY or CC0.

> Corrected 2026-12-14 (owner decision in `brain/decisions.md`): the runtimes are MIT, so "MIT" is now named. The entry build uses the sherpa-onnx `no-tts` library and has no voices, so no GPL code is in the app. An earlier note here said espeak-ng (GPL) was linked; that was wrong: the main build was already `no-tts`. Only the spoken-replies branch ever used the TTS library.

## Models in the app

| Model | Use | Licence | Credit |
|---|---|---|---|
| [Amin-khattab/sorani-zipformer2-streaming](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming) @ 020d828 | Live Sorani text | **None listed.** The card: "a reuse license for these weights has not yet been specified". | Amin Khattab. Paper: "Improving Streaming Central Kurdish ASR with Pseudo-Labeled and Synthetic Speech" (2026) |
| [EmreAkgul/omniASR-CTC-300M-v2-ONNX](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/tree/6c1096d65763f1d268a7ed61fe8874596f0a4eb8) @ 6c1096d | Sorani after Stop | Apache-2.0 | Meta, Omnilingual ASR team ([arXiv:2511.09690](https://arxiv.org/abs/2511.09690)); ONNX by EmreAkgul. Changed: FP16, token table |
| [samil24/whisper-small-kurmanji-v10](https://huggingface.co/samil24/whisper-small-kurmanji-v10/tree/01ca81023ffb9b2d9133a00129c76fa4f5c4e409) @ 01ca810 | Kurmanji and Badini | Apache-2.0 | samil24; base OpenAI Whisper Small. Changed: GGML Q5_1 |
| [razhan/whisper-small-me](https://huggingface.co/razhan/whisper-small-me/tree/29f66d85243f5ca2a52ba17b1045dcf5a24112c8) @ 29f66d8 | Southern Kurdish | Apache-2.0 | razhan; base OpenAI Whisper Small. Changed: GGML Q5_1 |
| [razhan/whisper-base-hawrami-transcription](https://huggingface.co/razhan/whisper-base-hawrami-transcription/tree/39c8550d6e1ec29b48c0b9f7c8cdaad346f44874) @ 39c8550 | Hawrami | Apache-2.0 | razhan; trained on DOLMA-speech. Changed: GGML FP16 |
| [OpenAI Whisper](https://github.com/openai/whisper/tree/v20250625) v20250625 | Model family and conversion assets | MIT | Radford et al. 2022, "Robust Speech Recognition via Large-Scale Weak Supervision" |

## Left out of the entry: non-commercial voices

These spoken-reply voices are **CC BY-NC 4.0 (non-commercial)**, so they're left out of the entry. They aren't bundled with the app.

| Voice | Licence | Credit |
|---|---|---|
| [RevgeAI/vekol-tts-ckb-edge](https://huggingface.co/RevgeAI/vekol-tts-ckb-edge) (Sorani) | CC BY-NC 4.0 (distilled from a non-commercial Coqui XTTS-v2 teacher) | Darvan Shvan · © Revge |
| [Piper ku_TR berfin_renas medium](https://huggingface.co/rhasspy/piper-voices/blob/main/ku/ku_TR/berfin_renas/medium/MODEL_CARD) (Kurmanji) | CC BY-NC 4.0 (Blizzard 2013 base). The repo's `mit` tag doesn't apply to this voice | rojanu; speakers Berfin and Renas |

## Software in the app

| Software | Licence | Notice |
|---|---|---|
| [whisper.cpp v1.7.5](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.7.5) | MIT | © 2023-2024 The ggml authors (`whisper-LICENSE.txt`) |
| [ONNX Runtime 1.27.0](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.27.0) | MIT | © Microsoft Corporation, plus third-party notices (`onnxruntime-LICENSE.txt`) |
| [sherpa-onnx v1.13.4](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.4) | Apache-2.0 | k2-fsa |
| piper-phonemize (inside the sherpa-onnx TTS build) | MIT | © 2023 Michael Hansen |
| **espeak-ng** (only in the sherpa-onnx TTS build) | **GPL-3.0-or-later** | Not in the entry: it uses the `no-tts` build (checked with `.scratch/entry-build/check.sh`) |
| [icefall](https://github.com/k2-fsa/icefall) | Apache-2.0 | Used only to export the live model; not in the app |

## Data

| Dataset | Use | Licence | Credit |
|---|---|---|---|
| [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) | **In the app:** 2 Hawrami sample clips and spelling words. Also tests | CC BY 4.0 | "DOLMA-speech — https://huggingface.co/datasets/razhan/DOLMA-speech — licensed under CC BY 4.0". Changed: converted to 16 kHz WAV |
| [Google FLEURS](https://huggingface.co/datasets/google/fleurs) | **In the app:** Sorani spelling words. Fine-tuning of the live Sorani model. Also tests | CC BY 4.0 | Conneau et al. 2022, "FLEURS" ([arXiv:2205.12446](https://arxiv.org/abs/2205.12446)) |
| [FLEURS-Kobani](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs) | Tests only | CC BY 4.0 per the paper; the card lists none | Jaff and Mohammadamini, DialRes-LREC 2026 ([arXiv:2603.29892](https://arxiv.org/abs/2603.29892)) |
| [Mozilla Common Voice](https://commonvoice.mozilla.org) Kurmanji, via [computeram/commonvoice-kmr](https://huggingface.co/datasets/computeram/commonvoice-kmr) and [SECT19N/Preprocessed-CVS-24-KMR](https://huggingface.co/datasets/SECT19N/Preprocessed-CVS-24-KMR) | Tests (Badini, Bakur) | CC0 upstream. The audio repack lists none; the text repack is MIT | Common Voice contributors |
| Common Voice 15 Kurmanji, via [fsicoli/common_voice_15_0](https://huggingface.co/datasets/fsicoli/common_voice_15_0) | One Kurmanji training run, 16 December. **That model is not in the app** | CC0 | Common Voice contributors |
| [hawrami_speech](https://huggingface.co/datasets/razhan/hawrami_speech) | Tests only | CC BY 4.0 | "Hawrami Speech — https://huggingface.co/datasets/razhan/hawrami_speech — licensed under CC BY 4.0" |
| [Hewramî recordings](https://zenodo.org/records/15419952) | Tests only | CC BY 4.0 | Masoud Mohammadirad, doi:10.5281/zenodo.15419952 |
| [MacKenzie 1950s Kurdish texts](https://fd-repo.uni-bamberg.de/records/byste-7j596) | Tests only | CC BY 4.0 | D. N. MacKenzie (recordings); Geoffrey Haig (deposit), doi:10.48564/unibafd-byste-7j596 |
| [WOWA corpus](https://fd-repo.uni-bamberg.de/records/gyws0-g4218) | Tests only | CC BY 4.0 | Haig, Stilo, Doğan, Schiborr, doi:10.48564/unibafd-gyws0-g4218 |
| [Multi-CAST Northern Kurdish](https://fd-repo.uni-bamberg.de/records/6sbd4-r0868) | Tests only | CC BY 4.0 | Haig, Vollmer, Thiele, doi:10.48564/unibafd-6sbd4-r0868 |
| [Laki of Harsin](https://fd-repo.uni-bamberg.de/records/53x0k-zxv69) | Tests only | CC BY 4.0 | Sara Belelli, doi:10.48564/unibafd-53x0k-zxv69 |

## Fixed before submitting

1. ~~Decide the GPL question~~ Done 2026-12-14: the `Entry` build configuration uses sherpa-onnx `no-tts` and leaves out Speaker.
2. ~~Correct the disclaimer to include MIT~~ Done 2026-12-14.
3. ~~Fix `SampleAttribution.txt`~~ Done 2026-12-14: ONNX Runtime 1.27.0, the card's DOLMA credit, and the Amin-khattab and sherpa-onnx credits added. Was: it said ONNX Runtime 1.24.4 (now 1.27.0). It credits DOLMA to "Razhan Hameed and coauthors", but the card names no authors; use the card's suggested credit.
