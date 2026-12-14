# 06 · Reach CPU INT8 and 0.30 RTF offline

Status: needs-info

[Ovanya plan](../spec.md) · P0 · Runtime · Requires 02–03 and physical-device evidence

1. Preserve the floating-point export as a reference. Compare the same checkpoint and decoder with CPU INT8. Inventory quantized operators, remaining floating-point operations, fallbacks and graph sizes. Prioritize encoder matrix operations. Keep one active recognizer and compare one CPU thread against two. Never report Metal or Whisper Q5_1 as CPU INT8.
2. Replay the identical public clip manifest, first cold and then warm, in airplane mode with Wi-Fi off. Record actual device, OS, power state, thermal state, runtime version and connectivity. Record zero network activity attributable to recognition. Check behavior with missing model files. No cloud fallback.
3. At 160 ms per step the average processing allowance is 48 ms. Measure complete-utterance RTF and per-step p50/p95, backlog and memory. Include tail processing. Run a 10-minute paced public sequence with simulated interruptions. Record dropped audio, errors and hot-versus-cold degradation. The 40 MB model and 256 MB engine budgets are exploratory.
4. If slower, profile conversion, features, cache transfers and decoder separately. Reduce extra copies and repeated initialization before changing model size. If INT8 damages one variety, isolate sensitive operators and re-evaluate on development data.

**Done when** each variety has RTF ≤0.30, zero cloud use, no growing queue, crashes or dropped audio and passes the accuracy guard in 07. Report the owner's iPhone 17 Pro Max separately. A mid-range phone is **unverified** until a permitted physical device is available. No simulator, desktop run or artificial throttling can close that requirement.

Static inventory of the [English reference encoder](03-stream.md), SHA-256 `3810755ce7c3ab26b42a8bcf39d191308fa27fb0f53358823ba46141d03b7eb3`. The encoder alone is 42,845,182 bytes. Its ONNX graph contains 122 MatMulInteger nodes, 117 DynamicQuantizeLinear nodes, 40 ordinary MatMul nodes and 63 Conv nodes. The initializers include 382 FLOAT and 244 INT8 tensors. These counts describe the serialized graph. Runtime operator placement, working memory, speed and Kurdish accuracy still require separate evidence.
