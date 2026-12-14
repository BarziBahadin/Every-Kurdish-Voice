# Live model swap (WBS 3.2.6, 2026-12-14)

To use a new streaming transducer, such as our own 160 ms INT8 Zipformer, copy its four files into Documents/streaming with this `model.json`:

```json
{"name": "ekv-zipformer-160", "encoder": "encoder.int8.onnx", "decoder": "decoder.int8.onnx",
 "joiner": "joiner.int8.onnx", "tokens": "tokens.txt", "chunkMs": 160}
```

- Without `model.json`, the folder holds today's Sorani model (320 ms).
- A bad config (empty name, a path, chunkMs of 0 or less) is refused with an error.
- The engine sends a `Partial` after every decoded chunk; the UI shows only the ones whose words changed.
- `--latency-bench` now logs `firstPartialMs`: the first chunk result after speech starts, which is the model's own floor. It also logs the model's name and chunk size.

Check: `zsh .scratch/live-model/run-tests.sh`. The iOS build compiles; nothing has run on the phone yet.
