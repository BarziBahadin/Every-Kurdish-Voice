# Week 2 · Offline dictation on iPhone

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

**13 December 2026.** Use **Sorani · Meta CTC** for faster Sorani dictation on the phone. Keep **Hawrami Whisper** for the competition rehearsal. The owner has already completed three offline Hawrami microphone dictations. The next Sorani priority is improving word boundaries and recognition accuracy while preserving response time.

## Coverage

| Variety | Mac evidence | iPhone 17 Pro Max evidence | Remaining gap |
| --- | --- | --- | --- |
| Hawrami | [Whisper, 10 clips](../../.scratch/kurdish-dictation-day-two/README.md), normalized CER 6.30%, WER 37.68% | Both bundled samples matched the saved Whisper text. The owner reported text and successful Reset on 3/3 offline recordings. | Independent rehearsal and accuracy on new speakers |
| Sorani | [Original Meta LLM, 20 clips](../sorani-benchmark.md), normalized CER 7.14%, WER 33.33% | [Meta CTC v2](../../.scratch/omniasr-evaluation/iphone-ctc.json), 20/20 twice, normalized CER 8.51%, WER 47.20% | Fluent review, spontaneous speech and microphone timing |
| Kurmanji including Badini, Southern Kurdish | Earlier research samples only | Unmeasured | Reviewed recordings and phone evaluation in Week 3 |

Xcode 27.2 signed and installed Every Kurdish Voice 0.1.0 (1) Debug over USB on iOS 27.2.1 (24B156). The owner opened the app after the developer trust step. The owner confirmed airplane mode and Wi-Fi off for the original timed Sorani run. The replacement used the phone's own ONNX Runtime and local audio. Radio settings were not independently recorded for the repeat runs.

## Sorani speed and accuracy

The [old LLM build](../../.scratch/omniasr-evaluation/iphone-result.json) took **39.99 s** on FLEURS development clip 1545 (5.46 s). The replacement took **2.85 s** and **1.64 s** as the first clip of two separate launches. Both include model initialization. The measured interval starts when the app requests transcription and ends when its task finishes. It excludes app launch, microphone capture and screen rendering. The 14× improvement uses the first pair. The old phone build only ran the short benchmark successfully, so there is no full-set phone speed comparison.

| iPhone measurement | Original LLM | CTC run 1 | CTC run 2 |
| --- | ---: | ---: | ---: |
| FP16 model files | 3.37 GB | 678 MB | 678 MB |
| Peak process footprint through first clip | 3.11 GiB | 1.44 GiB | 1.44 GiB |
| Peak through 20 clips | — | 1.77 GiB | 1.89 GiB |
| Median time per clip | — | 2.31 s | 2.12 s |
| Slowest clip | — | 4.70 s | 4.76 s |
| Total time for 224.70 s of audio | — | 48.71 s | 47.56 s |

The two CTC runs returned identical strings for each of the 20 distinct recordings. Median time over 40 calls was 2.14 s. Both runs reused one session after loading. This is final text after recording and still exceeds the 800 ms finalization goal on typical clips. [Per-clip measurements](../../.scratch/omniasr-evaluation/iphone-ctc.json) · [Setup and reproduction](../../.scratch/omniasr-evaluation/README.md#iphone-setup-for-meta-omniasr)

On the same 20 clips, CTC made 223/2,619 normalized character errors and 194/411 word errors. Raw rates were 10.19% and 52.91%. The old Mac baseline made 187 and 137 normalized errors respectively. On clip 1545 the phone LLM wrote `بڕی شلەمەنی` and CTC joined the words as `بڕیشلەمەنی`. Spacing is one contributor. Both the model and runtime changed. These male-labeled read recordings lack speaker IDs. The five [fluent review clips](../sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer) are from the original benchmark.

## Reliability

- The original phone export had empty decoder weights and an incomplete encoder. After recopying, all four SHA-256 values matched. Free space measured after staging was 4.12 GiB. The old LLM took 33.63 s to release a canceled file. Its 29-second padded run ended with signal 9. The cause is unknown.
- The new phone graph and weights matched the [CTC hashes](../../.scratch/omniasr-evaluation/ctc-fp16-sha256.txt). About 3.36 GiB was available at the last check. The old 3.14 GiB folder remains for rollback and is ignored by CTC.
- Both phone models passed digital silence, a simulated audio interruption, a delayed recorder callback, Reset during recognition, immediate retry with a different clip, exact retry text, temporary file cleanup and a 29-second zero-padded public clip. Reset to canceled job completion took 0.43 s for CTC and 0.84 s for Whisper. Retry text was ready after 1.53 s and 1.78 s respectively. Reset suppresses stale text. A running native inference call can finish before the next job starts. [Phone log](../../.scratch/omniasr-evaluation/iphone-recovery.txt)
- Earlier Mac studio checks passed on both Mac models. [Recovery test](../../web/recovery.test.mjs) covered silence, oversized input, aborted requests, cleanup and a subsequent padded 29-second clip. Whisper took 1.02 s and the original Meta LLM took 80.34 s for those padded requests. The replacement CTC ran only on iPhone.
- No microphone was activated by these automated checks. Live 29-second auto-stop, a real interruption, microphone denial and quiet-room noise remain unverified.

## Independent rehearsal

Start with the app closed and Wi-Fi off in airplane mode. Open Every Kurdish Voice, select Hawrami Whisper and tap **Transcribe comparison sample**. Expect `سەعات دوانزە خەریکە تەمامیۊ`. Tap Reset. With the tester's consent, use Start recording, speak a short Hawrami sentence, tap Stop and check that the last sentence appears. Reset and repeat twice. Record the number completed, time after Stop and any failed step without sharing personal recordings. The second tester and fluent review were deferred. Judge access and eligibility remain open for the 14 December noon review.
