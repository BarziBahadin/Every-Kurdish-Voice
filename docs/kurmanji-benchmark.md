# Kurmanji dictation on iPhone

**13 December 2026 · iPhone 17 Pro Max · iOS 27.2.1 · Every Kurdish Voice 0.1.0 (1) Debug**

Select **Kurmanji (Badini, Bakur)** for experimental Latin-script dictation. The app uses the 190 MB Whisper Small Q5_1 model with Metal. It returned text for every clip and gave identical predictions across two launches. The combined median was **0.92 s**. The first GPU call took **13.35 s** and the same clip took **0.93 s** at the next launch. The initial delay is included in the results. Its cause was not isolated.

| Device run, 20 clips each | Median | p95 | Peak process footprint | Normalized CER | Normalized WER |
| --- | ---: | ---: | ---: | ---: | ---: |
| Meta CTC v2 CPU | 2.58 s | 4.69 s | 1.86 GiB | 18.57% | 61.19% |
| Whisper CPU, configured English token | 3.39 s | 4.24 s | 0.75 GiB | 28.40% | 65.92% |
| Whisper CPU, automatic token | 6.52 s | 7.88 s | 0.53 GiB | 18.70% | 54.23% |
| Whisper Metal, fixed token | 0.79 s | 1.37 s | 0.34 GiB | 18.89% | 54.48% |
| Whisper Metal, repeat | 1.02 s | 1.40 s | 0.37 GiB | 18.89% | 54.48% |

The automatic run selected Whisper's `tr` token on all 20 recordings. The installed build uses that token with the Kurmanji checkpoint and translation disabled. It skips automatic token selection. This is a model setting, not evidence of dialect detection. The English token produced English passages on rows 53 and 125. Meta mixed scripts on row 91. Metal gave Latin output and made one more word edit than automatic CPU decoding across the whole set.

**Accuracy is the main limitation.** The installed configuration made 411 character edits across 2,176 normalized reference characters and 219 word edits across 402 reference words. With case ignored, word error was still 51.99%. Review numbers, names and word boundaries with a fluent speaker before relying on it. A short Hawrami comparison and the Sorani fixture also reproduced their saved outputs in the final build.

[Inputs, transcripts, timings and error counts](../.scratch/offline-whisper/kurmanji-iphone.json) · [Daily plan](archive/daily-prompt-plan.md#week-3)

## Recordings and scope

The comparison uses 20 [FLEURS-Kobani validation recordings](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs/tree/72303a2912c7baf988d09f4c9c32945c8c4b1e94/data) with 20 distinct speaker IDs and Latin-script Kurmanji references. Together they last 248.20 seconds. These are public recordings from the Kobani dataset. The microphone stayed off. [Badini and Bakur were measured separately](regional-benchmark.md). Spontaneous dictation remains untested.

[Daban Q. Jaff and Mohammad Mohammadamini](https://arxiv.org/html/2603.29892v1) describe the dataset as CC BY 4.0. The release has no separate licence tag. Confirm terms before redistribution. The local preparation used the first eligible validation rows in source order, one per speaker ID and transcript, up to 29 seconds. It excluded speaker IDs and prompts from the three previously inspected test rows. The audio was resampled to 16 kHz mono PCM16. Speaker IDs do not establish independence from training. The published model cards do not establish training overlap for these clips.

## Reproduction on the physical phone

- Install a signed device build. For [Meta CTC](../.scratch/omniasr-evaluation/README.md#iphone-setup-for-meta-omniasr), use the same model files as Sorani.
- The [Kurmanji Whisper Small checkpoint](https://huggingface.co/samil24/whisper-small-kurmanji-v10/tree/01ca81023ffb9b2d9133a00129c76fa4f5c4e409) was converted from safetensors to GGML FP16 and then Q5_1 with whisper.cpp 1.7.5. Place the 190,085,504-byte file in the app's Documents folder as `kurmanji-q5_1.bin`. SHA-256 is `0f3aee2a449700fce10d64d33f556b342f679fd989c1768b67000ba1ff450d98`.
- For development only, copy the 20 numbered WAV files into `Documents/kurmanji-dev`. Launch Debug with `--transcribe-kurmanji` for Whisper and add `--meta` to compare CTC. The app processes files in descending filename order. Each row pairs a console prediction with its elapsed time and process peak footprint so far.
- Timings cover requesting transcription through task completion. They exclude app launch, capture and screen rendering. CTC loads once per batch. Whisper opens the model per recording. The primary scores use NFC, strip punctuation, collapse whitespace and retain case. Each error rate divides total edits by total reference units. The same prompts were used for configuration selection, so the scores are development measurements.
