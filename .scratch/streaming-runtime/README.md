# Streaming runtime check (roadmap Phase 2b)

**Update, 14 December 2026:** the English test was removed at the owner's request, and the model was moved to the Trash. The results below remain as the runtime evidence. To rerun it, check out commit `5094eec`.

**14 December 2026 · owner's iPhone 17 Pro Max, iOS 27.2.1 · Debug build.** Can a streaming model show words on the phone while audio is still arriving? This uses an English model, because no usable Kurdish streaming model exists yet.

## Setup

- sherpa-onnx v1.13.4, static `no-tts` xcframework, linked against ONNX Runtime 1.27.0 (Microsoft NuGet). The app was upgraded from 1.24.4 because sherpa-onnx calls ORT API 27.
- Model: `sherpa-onnx-streaming-zipformer-en-20M-2023-02-17`, INT8 encoder (SHA-256 `3810755c…7eb3`, matches the earlier licensing check), greedy search, CPU, 2 threads. This published export advances in **320 ms** steps, not the 160 ms we need for Kurdish.
- Input: LibriSpeech clips `0.wav` (6.6 s) and `1.wav` (16.7 s) from the model repo, fed at real-time pace in 10 ms blocks through the app's existing replay feeder → `SpeechWindow.live` → `StreamingTranscriber`. No microphone.
- Files on the phone: `Documents/streaming-en/` (model + `test_wavs/`). Local copies in `local/` (git-ignored).
- Run: `xcrun devicectl device process launch --console --terminate-existing com.barzy.everykurdishvoice -- --live-replay` with the phone unlocked.

## Results, run 1

[Full device log](iphone-live-replay-1.txt). Times are from the start of paced playback.

| Clip | First text | Updates | Clip ends | Final text ready | Busy time / audio (RTF) | Peak memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.wav | 2,349 ms ("THE YE") | every ~320 ms | 6,629 ms | +31 ms | 0.071 | 175 MB |
| 1.wav | 1,390 ms ("AS A") | every ~320 ms | 16,716 ms | +28 ms | 0.076 | 175 MB |

All 106,000 and 267,440 samples were consumed, with no gaps, repeats or drops.

**What this shows**
- **The pipeline works on the phone.** Words appear while the clip plays, updated about every 320 ms (one encoder step), and the final text is ready about 30 ms after audio ends. That's well inside the 800 ms target.
- **Compute isn't the bottleneck.** About 0.07× real time on 2 CPU threads, roughly 4× under the 0.3 target. That leaves room for a larger Kurdish model.
- **The opening words were lost in both clips:** "AFTER EARLY NIGHTFALL" in clip 0, and "GOD" in clip 1. Because of that, first-text time can't be read as first-word latency yet.
- **Run 2 ([log](iphone-live-replay-2.txt)) repeated run 1 within 5 ms:** first text at 2,345 and 1,390 ms, final text 29 and 27 ms after the clip ends, RTF 0.072 and 0.076. Decoding each whole file in one call (`EKV_LIVE_WHOLE_FILE`) gives the **same** text with the same missing words. So the live feed loses nothing. The model, in this configuration, skips the opening speech. Whether a Kurdish model trained with the right chunk settings does the same is for Phase 2c to measure.
- **Final text otherwise matches the reference closely.** Clip 1 matches word for word, apart from "GOD" and the spelling "DISHONORED". Clip 0 ends with "BRAFFLELS" for "BROTHELS".

## Still open

- Why this English export skips the opening words. It isn't the feed (see run 2). Worth one quick try: prepend 0.3 s of silence before the first block.
- Microphone path: built, but not run, because a live microphone test needs the owner's go-ahead.
- 160 ms steps need a new export or our own training (roadmap 2c).
