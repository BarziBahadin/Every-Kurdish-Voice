# Live Sorani: FLEURS fine-tune vs today's model · 14 December 2026 · Mac only

FLEURS ckb_iq **test**, all 922 clips (never used to choose models; FLEURS gives no speaker IDs). Both models are INT8 ONNX, decoded on the Mac the way the app decodes: 320 ms streaming, greedy, 0.5 s tail. Scored with `score.py`.

| Model | CER | WER |
| --- | ---: | ---: |
| Amin-khattab Sorani, today's app model | 12.50% (14,146 / 113,163) | 41.87% (7,324 / 17,493) |
| **Same model fine-tuned on FLEURS ckb train** (Kaggle T4, 6 epochs, best = epoch 3 by dev CER) | **12.31%** (13,934) | **39.80%** (6,962) |

- A small gain: 212 fewer character errors and 362 fewer word errors. Kaggle's own PyTorch numbers agree (12.48% → 12.36%).
- The fine-tune trained on FLEURS train, whose speakers may also be in FLEURS test (FLEURS has no speaker IDs), so the gain may be a little kind.
- On the project's 20 dev clips it got worse (12.0% → 12.8%, PyTorch); that set is small.
- Drop-in for the app: `.scratch/live-sorani/local/dropin-sorani-ft/` (`model.json` + `encoder-ft.int8.onnx`, `decoder-ft.int8.onnx`, `joiner-ft.int8.onnx`, `tokens.txt`, same tokens as today). Not tried on the iPhone yet.
- Results: `.scratch/public-test/fleurs-test-live.json`, `fleurs-test-live-ft.json`. Licence: the base has no licence (owner kept it, 14 Dec 2026).
