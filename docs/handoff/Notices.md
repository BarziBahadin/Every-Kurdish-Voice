# Model sources and notices

**Private review copy · 13 December 2026.** Keep this file and the licence texts with the package. The licence labels below describe published metadata. Organizer acceptance of the underlying pretrained data and permission to distribute this combination remain unresolved.

## Model inventory

All four export or checkpoint records list [Apache 2.0](Apache-2.0.txt). The Kurmanji entry is based on saved metadata at the pinned revision. Its live card could not be retrieved during handoff preparation. Each link points to the version used.

| Variety | Published checkpoint or export | Preparation and decoder |
| --- | --- | --- |
| Hawrami | [razhan/whisper-base-hawrami-transcription](https://huggingface.co/razhan/whisper-base-hawrami-transcription/tree/39c8550d6e1ec29b48c0b9f7c8cdaad346f44874) | Converted to GGML FP16. CPU, token `fa`. |
| Sorani | [EmreAkgul/omniASR-CTC-300M-v2-ONNX](https://huggingface.co/EmreAkgul/omniASR-CTC-300M-v2-ONNX/tree/6c1096d65763f1d268a7ed61fe8874596f0a4eb8) | Independent FP16 ONNX conversion of Meta CTC. CPU, greedy CTC, blank ID 0. The project's 10,288-piece JSON table was generated from the matching SentencePiece tokenizer. |
| Kurmanji | [samil24/whisper-small-kurmanji-v10](https://huggingface.co/samil24/whisper-small-kurmanji-v10/tree/01ca81023ffb9b2d9133a00129c76fa4f5c4e409) | Converted via GGML FP16 to Q5_1. Metal, token `tr`. Includes Badini and Bakur. |
| Southern Kurdish | [razhan/whisper-small-me](https://huggingface.co/razhan/whisper-small-me/tree/29f66d85243f5ca2a52ba17b1045dcf5a24112c8) | Converted via GGML FP16 to Q5_1. Metal, token `nl`. |

Whisper uses two threads, greedy decoding and no translation. The tokens control the fine-tuned decoders. They do not identify the speaker's language. The full file inventory is in `SHA256SUMS` at the root of the private folder.

## Software

- [OpenAI Whisper](https://github.com/openai/whisper/tree/v20250625) supplies the original model family and conversion assets. [MIT licence](Whisper-MIT.txt).
- [whisper.cpp 1.7.5](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.7.5) provides the Whisper runtime. Its MIT notice is in `Source/EveryKurdishVoice/LocalAssets/whisper-LICENSE.txt`.
- [Microsoft ONNX Runtime 1.24.4](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.4) supplies the Sorani runtime and headers. Its MIT licence and third-party notices are in `Source/EveryKurdishVoice/LocalAssets/onnxruntime-LICENSE.txt`.
- **14 December 2026, development build.** ONNX Runtime is now [1.27.0](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.27.0) from the same official NuGet package. Its MIT licence and third-party notices replace the 1.24.4 text in `onnxruntime-LICENSE.txt`.
- **14 December 2026, development build.** [sherpa-onnx v1.13.4](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.4) (Apache-2.0, static `no-tts` xcframework) runs the streaming test model. Its Apache-2.0 notice must ship with any build that includes it. The test model, [csukuangfj/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17](https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17) (Apache-2.0, LibriSpeech test clips), is English and is for pipeline timing only; it isn't part of the Kurdish product.

## Audio and evaluation sources

The two bundled Hawrami examples come from [DOLMA-speech by Razhan Hameed and coauthors](https://huggingface.co/datasets/razhan/DOLMA-speech/tree/43d6ebcb40d354dc2e152355b61f8882584ae19b/hawrami), under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Test rows 0 and 968 were converted to 16 kHz mono WAV. The app also includes `SampleAttribution.txt`.

The remaining public recordings informed [the reported measurements](Results.md). The private folder excludes the evaluation audio collections and raw transcript logs.

- Southern Kurdish uses [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech/tree/43d6ebcb40d354dc2e152355b61f8882584ae19b/southern_kurdish), credited above.
- Sorani uses the [Google FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) Central Kurdish development split by Conneau et al., CC BY 4.0.
- Kurmanji uses [FLEURS-Kobani](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs/tree/72303a2912c7baf988d09f4c9c32945c8c4b1e94) by Daban Q. Jaff and Mohammad Mohammadamini. The [paper](https://arxiv.org/html/2603.29892v1) reports CC BY 4.0. Confirm release terms before redistribution.
- Badini and Bakur use Common Voice contributors' [KMR audio](https://huggingface.co/datasets/computeram/commonvoice-kmr/tree/09a6718fb7457e540d00a8074144f852d03b6409) matched to [Latin references](https://huggingface.co/datasets/SECT19N/Preprocessed-CVS-24-KMR/tree/3d09061b5b0b1840aba46a5afad1f106b7b7d225). The audio mirror has no independent licence declaration in the saved metadata. Do not assume redistribution rights for the repack.
