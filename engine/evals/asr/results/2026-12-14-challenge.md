# Challenge card, baseline · 14 December 2026

Today's app models on the frozen challenge sets ([`sets/`](../sets/), 100 test-split clips per variety, one per distinct sentence, 1–25 s, no digits). Made with [`challenge.py`](../challenge.py):

```bash
cd engine/evals/asr && python3 challenge.py results/challenge-2026-12-14/outputs.json results/challenge-2026-12-14/bench.json
```

Speed device: iPhone 17 Pro Max (owner's), iOS 27.2.1, Debug builds
| Variety | Model | Clips | CER | WER | First word ≤300 ms | Final ≤800 ms | RTF ≤0.3 |
| --- | --- | ---: | ---: | ---: | --- | --- | --- |
| Sorani | Amin-khattab sorani-zipformer2-streaming@020d828, ONNX int8, greedy, 320 ms chunks | 100 | 10.35% | 37.72% | 934 ms FAIL | 46 ms pass | 0.12 pass |
| Kurmanji | whisper-small-kurmanji-v10 q5_1, whisper.cpp greedy | 100 | 13.23% | 45.75% | — not measured | 786 ms pass | 0.12 pass |
| Southern | whisper-small-me q5_1, whisper.cpp greedy | 100 | 13.03% | 49.64% | — not measured | 1125 ms FAIL | 0.30 pass |
| Hawrami | hawrami-base (app), whisper.cpp greedy | 100 | 23.11% | 72.14% | — not measured | — not measured | — not measured |

Weakest variety: Hawrami (23.11% CER)

**Rescored 14 Dec** with the new `score.py` rules (Arabic ك/ي/ى folded to ک/ی, invisible LRM/RLM/ZWNJ/ZWJ/BOM marks dropped, for every variety), same saved outputs, no model run. Before → after CER: Sorani 10.65% → **10.35%**, Kurmanji 13.23% and Southern 13.03% unchanged, Hawrami 24.77% → **23.11%** (still weakest). Southern-unseen 13.69% → 13.65%.

## What the numbers are

- **Accuracy ran on the M1 Mac** (CPU, same models and decoding as the app), not the iPhone. Runner: [`baseline/run.py`](../baseline/run.py). Outputs: [`challenge-2026-12-14/outputs.json`](challenge-2026-12-14/outputs.json).
- **Clips and speakers** (all development data, none independent):
  - Sorani: FLEURS ckb test; speaker IDs not published (FLEURS test speakers are separate from train).
  - Kurmanji: FLEURS-Kobani test, 20 speakers. The model's training data is not published.
  - Southern: DOLMA test, **4 speakers, all in the model's training data** ([overlap](../../../../docs/regional-benchmark.md)). Expect real-world CER to be worse.
  - Hawrami: hawrami_speech test, 17 speakers; same group as the model's makers, so overlap is likely.
- **Speed is from the iPhone 17 Pro Max**, from saved results, not these 100 clips ([`baseline/bench.py`](../baseline/bench.py), [`bench.json`](challenge-2026-12-14/bench.json)):
  - Sorani: live replay, 3 FLEURS dev clips × 2 runs. First word = first live text − speech onset (energy, 10% of peak); the first words matched the references (one was a partial word). Final = final text − clip end.
  - Kurmanji: 20 FLEURS-Kobani dev clips; Southern: 73 DOLMA test clips. Final = median decode time after the clip ends. Whisper's first word has not been measured on the phone.
  - Hawrami: no iPhone timing yet.

## Headline

- Weakest variety: **Hawrami, 23.11% CER**, about twice the others.
- Speed fails: live Sorani shows its **first word ~930 ms** after speech starts (target 300 ms); Southern's final text takes **1.1 s** (target 800 ms).
- Still to measure on the phone: first-word latency for the three Whisper varieties and all Hawrami speed.

## Southern on unseen speakers (added 14 Dec)

All 8 DOLMA Southern test speakers are among the 14 in DOLMA's Southern train split, so no unseen-speaker subset exists there. The nearest honest set is [`sets/southern-unseen.tsv`](../sets/southern-unseen.tsv): 60 DOLMA **Laki** test clips, 4 speaker IDs, none in the Southern train split, at most 30 per speaker. DOLMA numbers speakers across the whole dataset.

```bash
python3 challenge.py results/challenge-2026-12-14/outputs-southern-unseen.json
```

| Set | Clips | Speakers | CER | WER |
| --- | ---: | ---: | ---: | ---: |
| Southern, training speakers (above) | 100 | 4 | 13.03% | 49.64% |
| Southern-unseen (Laki) | 60 | 4 (30 + 28 + 1 + 1) | **13.65%** | 52.70% |

- The error rate barely moves on new voices: training-speaker overlap did not inflate the Southern number much.
- Limits: Laki is a Southern sub-variety, not Bijar/Kermanshahi Southern. whisper-small-me declares no training data, so it may have seen DOLMA's Laki train split. The set is effectively 2 speakers.
- Truly independent Southern speech exists in WOWA Bijar (`.scratch/test-audio/wowa`, Bamberg field recordings). Its transcripts are paragraph-level linguistic Latin with no timestamps, so using it needs hand cutting and transliteration, as was done for older Hewramî voices.
