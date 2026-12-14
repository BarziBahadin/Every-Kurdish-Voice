# First word: where the 439 ms went, and two fixes (14 Dec 2026)

Model: amin-khattab-sorani-ft-fleurs-160 (Zipformer2, chunk 8, T 29, decode_chunk_len 16, INT8). Skills: `diagnosing-bugs`, then `tdd`.

## Diagnosis

**How "first word" is measured.** `LatencyBench.firstWordMs` = time from speech start in the fed audio to the first non-empty partial. Speech start = the first 10 ms frame with RMS > 220 (the app's gate). The app itself does not gate the live stream; only the bench uses this rule.

**The p95 of 1940 ms is mostly a measurement artifact.** All 5 slow clips (1129–2099 ms on the phone) have the gate firing at 0–10 ms: they open with a click or room noise (RMS 1000–2000 in the first 100 ms), and the speaker starts 0.7–1.6 s later. Counted from the real speech, they are 400–620 ms like the rest. A clip that is loud from its first frame has no measurable onset.

**The rest is the model's chunk timing** (deterministic Mac trace of every chunk, `latency/first-word/chunk_trace.py`, matches the phone: 470 vs 439 ms median):

| Part | Cost |
|---|---|
| Mic buffer, resampling | ≤ 10 ms (683ddbb) |
| Encoder right context (T 29 − 16 frames + 25 ms window) | ~155 ms, fixed by the export |
| Waiting for the next chunk end (onset lands anywhere in a 160 ms chunk) | 0–160 ms, ~80 average |
| Model emits blanks for 1–2 more chunks before the first token | 0–320 ms, typically 160 |
| Decode (one chunk) | 10–30 ms |
| UI | ~0 (replay, earlier analysis) |

**Ruled out:** an 80 ms re-export (the encoder's 8× downsampling stack needs chunk ≥ 8, the export fails at chunk 4); priming with silence alone (no effect, the mic already runs before speech); 4 staggered streams (385 vs 395 ms for 2, at 4× compute).

## Fixes (committed)

1. **Blank penalty 1.0** (`StreamingTranscriber.blankPenalty`, sherpa-onnx `blank_penalty`): fewer early blanks.
2. **First-word race** (`FirstWordRace` in `LiveModel.swift`, used by `StreamingTranscriber.run`): a second stream gets half a chunk (80 ms) of silence first, so its chunks end between the first stream's. Whichever shows words first is kept, the other dropped. Both decode the same audio, so accuracy is one stream's. Two streams run only until the first word, or 5 s with no words (wake listening), to save battery.
3. **Bench reports quiet-start clips** (`LatencyBench.Result.onsetKnown`, speech start ≥ 50 ms): the summary adds `quiet start n/N: first word median, p95`. The old all-clips numbers stay in the line, unchanged.

## Results

### Mac, all 922 FLEURS ckb test clips (579 with a quiet start), audio-time, greedy INT8

| Variant | First word median / p95 (quiet start) | ≤ 300 ms | CER | WER |
|---|---|---|---|---|
| Before | 464 / 868 ms | 3.5% | 12.86% | 40.38% |
| Blank penalty 1 | 421 / 777 ms | 9.3% | 12.65% | 40.83% |
| Race only | 415 / 772 ms | 6.7% | 12.87% | 40.47% |
| **Race + blank penalty 1 (shipped)** | **381 / 694 ms** | 16.1% | **12.69%** | 40.91% |

CER is within the +0.3 point limit (it improves by 0.17); WER rises 0.5 points. The Mac numbers are audio time plus measured chunk compute; Mac RTF is not comparable (the Mac was shared with other agents).

### iPhone 17 Pro Max, iOS 27.2.1, Debug, `--latency-bench`, 20 clips, 2 threads

| | First word, all 20: median / p95 | Quiet start (15): median / p95 | Final median | RTF median | Peak |
|---|---|---|---|---|---|
| Before (main, run 1) | 439 / 1940 ms | 409 / 569 ms | 54 ms | 0.186 | 181 MB |
| After, run 1 (0f1317f) | 393 / 1853 ms | **333 / 482 ms** | 53 ms | 0.190 | 180 MB |
| After, run 2 | 395 / 1851 ms | **334 / 478 ms** | 53 ms | 0.197 | 180 MB |

The two runs differ by ≤ 4 ms. On the phone, quiet-start clips gain 76 ms at the median and 90 ms at p95. The all-20 p95 still counts the 5 noisy-start clips. CER on these 20 clips goes from 11.87% to 12.38%. That is about 60 characters on a small sample; the 922-clip Mac score above (12.86 → 12.69%) is the better measure. RTF rises by 0.004–0.011, because two streams run until the first word. Logs: `2026-12-14-latency-iphone-160ms-race-run{1,2}.txt`. The phone now runs this branch's build (0f1317f, based on main cec4f28); the model files are unchanged.

## Conclusion

The 300 ms median is not reachable with this model without retraining: the encoder's ~155 ms right context plus one 160 ms chunk already make ~300 ms before the model's own blanks. Today's fixes cut ~80 ms (Mac, 922 clips) and ~75 ms (iPhone), with no CER cost on the 922 clips. The remaining gap needs a model that emits its first token earlier (for example training with a delay penalty, which the queued Kaggle fine-tune could add) or a smaller right context.

## Reproduce

```
V=.scratch/live-sorani/local/venv/bin/python   # main checkout
$V -I engine/evals/asr/latency/first-word/chunk_trace.py <onnx dir> <latency-20 clips> engine/evals/asr/latency/clips.tsv out.json [--blank-penalty 1] [--prime-ms 80]
BP=1 PRIME=80 $V -I engine/evals/asr/latency/first-word/fleurs_variants.py fleurs-live <onnx dir> B.json
$V -I engine/evals/asr/latency/first-word/race.py A.json B.json race.json && python3 engine/evals/asr/score.py race.json
```
