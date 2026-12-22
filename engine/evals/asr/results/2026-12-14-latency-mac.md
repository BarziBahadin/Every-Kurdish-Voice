# Latency bench, Mac (14 Dec 2026)

**What:** 20 FLEURS ckb **test** clips (CC BY 4.0; list and SHA-256 in `engine/evals/asr/latency/clips.tsv`), fed in real time in 10 ms blocks through the live Sorani model (Amin-khattab Zipformer, INT8, 320 ms chunks, greedy). Run once per variant.
**Where:** M1 Mac, 8 GB, ONNX Runtime CPU via `latency/mac_bench.py`, the same decoding loop as `.scratch/live-sorani/mac_check.py`. Metrics come from `LatencyBench.swift`, the same code the app's `--latency-bench` uses. The Mac was busy (load average 12–18 from other agents), so these timings are pessimistic. **This is not the phone:** run the iPhone build before quoting numbers.

| Variant | Within all targets | First word (≤ 300 ms) median / worst | Final after input ends (≤ 800 ms) median / worst | RTF (≤ 0.3) median / worst | Peak memory |
|---|---:|---|---|---|---|
| 2 threads (app setting) | 0/20 | 672 / 2161 ms | 73 / 192 ms ✅ | 0.175 / 0.317 | 281 MB* |
| 1 thread ("mid-range") | 0/20 | 682 / 2161 ms | 148 / 304 ms ✅ | 0.309 / 0.525 ❌ | 220 MB* |

\* Python process peak (`ru_maxrss`), not the app's footprint.

## Reading it

- **Final text: well within target** on both variants. The 3 s pause is excluded, as the challenge asks.
- **First word: misses 300 ms on every clip.** The cause is the model, not the thread count (1 and 2 threads give the same median). A 320 ms chunk plus the encoder's look-ahead means no word can appear sooner than about 0.5 s. Four clips take 1.5–2.2 s, but none of them skipped words (their opening words match the reference), so the model is slow to commit its first token. A 160 ms model is the fix ([challenge gaps](../../../../docs/archive/challenge-gaps.md)).
- **Caveat:** "speech starts" is the first 10 ms frame above the app's loudness gate (RMS 220). Breath or noise before the first word makes that start earlier and the first-word time longer.
- **RTF:** 2 threads meets 0.3 on the median and misses it on 1 clip. 1 thread misses it on the median.

## Reproduce

```bash
zsh engine/evals/asr/latency/run-tests.sh                       # timing maths, ALL PASS
<venv>/bin/python -I engine/evals/asr/latency/prepare_clips.py <fleurs-ckb> <out>
<venv>/bin/python -I engine/evals/asr/latency/mac_bench.py <onnx dir> <out> 2 raw.json   # 1 = mid-range
swiftc ios/EveryKurdishVoice/LatencyBench.swift engine/evals/asr/latency/report/main.swift -o report && ./report raw.json <out>
```

**iPhone:** copy the 20 WAVs to `Documents/latency-bench/`, then launch with `--latency-bench` (add `--one-thread` for the mid-range variant). It logs `EKV_LATENCY` lines. Not run yet: waiting until the phone is free.
