# Robustness: street noise and phone line · 14 December 2026

How much worse the **live Sorani model** gets in noise and over a phone line.

- **Model:** Amin-khattab/sorani-zipformer2-streaming@020d828, ONNX INT8, greedy search, 320 ms chunks, 0.5 s tail. This is the app's live path.
- **Hardware:** M1 Mac, CPU, one thread, one run.
- **Clips:** 50 FLEURS `ckb_iq` **test** clips (CC BY 4.0): the first clip of each of the first 50 sentences, so no sentence is counted twice. FLEURS was used to choose models, so this set is not independent.
- **Scoring:** `engine/evals/asr/score.py` rules.

| Version | CER | WER | Worse than clean (CER) |
| --- | ---: | ---: | ---: |
| Clean | 13.71% | 44.00% | n/a |
| Street noise, 10 dB SNR | 17.01% | 49.38% | +3.3 points |
| Street noise, 5 dB SNR | 24.18% | 57.04% | +10.5 points |
| Phone line (8 kHz) | 20.84% | 52.90% | +7.1 points |
| Phone line + noise 10 dB | 31.33% | 64.29% | +17.6 points |
| Phone line + noise 5 dB | 44.18% | 73.08% | +30.5 points |

## What it means

- A noisy street (5 dB) nearly doubles character errors. A phone call alone costs about half as much again as clean.
- **Phone line plus noise is the weak spot:** a call from the street triples the errors (44% CER). The model was trained on clean 16 kHz speech.
- The fix is in the training plan (`docs/archive/challenge-gaps.md`): add noise and phone-band copies to the training audio. Rerun this test after any new model to see the gain.

## How the copies are made

`engine/evals/asr/robustness/degrade.py`: numpy only, synthesised, nothing downloaded. Tests: `test_degrade.py` (9 pass).
- **Street noise:** mostly low rumble with some hiss, swelling as cars pass (one every ~3 s). It is seeded per clip, so reruns are identical. Mixed at an exact SNR over the whole clip.
- **Phone line:** 300–3400 Hz, 8 kHz, 8-bit μ-law (as on a G.711 call), then back to 16 kHz for the model. For "+ noise", the noise is added first, then the phone line.
- Synthetic noise is not real street audio. Real recordings may be harder (voices, horns).

Run (from the main checkout's root, one job):

```bash
.scratch/live-sorani/local/venv/bin/python -I engine/evals/asr/robustness/run.py engine/evals/asr/robustness/results-<date>
```

Per-clip output: `engine/evals/asr/robustness/results-2026-12-14/`.
