# First word: 934 ms (scorecard) vs 569 ms (bench), and the non-model delay (14 Dec 2026)

Mac only; the phone was not used.

## Why the numbers differ: different clips, not a different path

- **Scorecard (934 ms):** the median of 3 FLEURS dev clips × 2 runs from the old `--live-replay` iPhone logs. Per clip: 335, 935 and 2413 ms. **Bench (569 ms):** the median of 20 FLEURS test clips.
- **Not the "speech starts" rule:** re-scoring the scorecard's logs with the bench's rule (RMS > 220) instead of 10% of the peak gives the same 934 ms. On the 20 test clips the two rules differ by 0 ms at the median.
- **Not the app path:** the same 3 clips, fed in real time through the model alone on the Mac (`latency/mac_bench.py`), give first text 1151, 1466 and 2447 ms after feeding starts. The iPhone app path gave 1145, 1465 and 2423 ms. The app adds about nothing in that replay.
- **The model's blanks:** the first chunk result after speech starts comes at 281, 300 and 578 ms (`firstPartialMs`), but the first non-empty word at 281, 936 and 2447 ms. The 320 ms model returns empty text for up to 2 s into speech.

## Non-model delays the replay does not show, cut in 683ddbb

| Delay | Before | Now |
|---|---|---|
| Live model load | Loaded at the first recording or wake (iPhone log: 667 ms; busy Mac: 2.8 s), held up the first words | Preloaded at launch and when the model changes, with a two-chunk silent warm-up |
| First ONNX run | +15–30 ms on the first chunk (Mac) | Paid during the warm-up |
| Wake mic tap | 4096 frames (about 85 ms at 48 kHz) | 10 ms, like recordings; wake buffer raised to 2000 blocks (about 20 s) |
| Audio session I/O buffer | iOS default | 10 ms requested (`setPreferredIOBufferDuration`) |
| Resampling (48 → 16 kHz) | A few ms of filter delay | Unchanged; too small to matter |
| VAD | Does not gate the live stream: every block goes to the model at once | Unchanged |

Not measured yet: real tap buffer sizes on the phone. Debug builds now log `EKV_MIC_TAP recording|wake tap buffers N, median X ms, max Y ms` after 50 buffers. Check it on the next phone session, because iOS may ignore the 10 ms request.

**Result:** with these cuts, the 160 ms model gets the 300 ms budget, apart from the tap buffer (≤ 10 ms if iOS honours the request) and resampling.
