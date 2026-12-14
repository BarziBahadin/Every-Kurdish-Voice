# Latency bench, iPhone 17 Pro Max (14 Dec 2026)

Integration build cd3c54a, Debug, `--latency-bench`. The same 20 FLEURS ckb test clips as the [Mac run](2026-12-14-latency-mac.md), fed in real time through the live Sorani model (sherpa-onnx, INT8, 320 ms chunks). **Run once per variant, not twice: the phone was free for only 10 minutes.**

| Variant | Within all targets | First word (≤ 300 ms) median / worst | Final (≤ 800 ms) median / worst | RTF (≤ 0.3) median / worst | Peak memory |
|---|---:|---|---|---|---|
| 2 threads | 2/20 | 569 / 2103 ms ❌ | 38 / 50 ms ✅ | 0.112 / 0.117 ✅ | 177 MB |
| 1 thread ("mid-range") | 2/20 | 569 / 2107 ms ❌ | 48 / 63 ms ✅ | 0.127 / 0.132 ✅ | 176 MB |

The first word misses the target on both variants, and the median is the same on both. So the 320 ms model is the limit, not the CPU, and a 160 ms model is needed. Final text, RTF and memory meet their targets, even on 1 thread. Logs: the `-run1.txt` files next to this one.

## 160 ms fine-tuned model (amin-khattab-sorani-ft-fleurs-160), main a5e991f, 1 run, 2 threads

| | 320 ms (base, above) | 160 ms ft |
|---|---|---|
| First word, median / p95 / worst | 569 / – / 2103 ms | 439 / 1940 / 2099 ms ❌ |
| First partial, median | – | 94 ms |
| Final, median | 38 ms | 54 ms ✅ |
| RTF, median | 0.112 | 0.186 ✅ |
| Peak memory | 177 MB | 181 MB |

The model's first chunk now comes 94 ms after speech starts, but its first non-empty word still comes late on some clips. Log: `2026-12-14-latency-iphone-160ms-run1.txt`. The 320 ms backup is in Documents/streaming-320 on the phone.
