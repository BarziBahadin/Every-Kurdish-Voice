# Kurmanji fine-tune on Common Voice 15 · 16 December 2026

**Result: worse on new speakers. The app keeps whisper-small-kurmanji-v10.**

| Test | App's model | Fine-tune |
| --- | ---: | ---: |
| **WOWA Ankara, 30 speakers, spontaneous: CER** | **23.90%** | 26.07% |
| Same, WER | 61.50% | 62.88% |
| Same, hesitations kept: CER | 27.11% | 28.60% |
| Common Voice dev, 60 held-out speakers: mean CER of single and joined clips | 7.98% | 7.00% |

- The Ankara gap is +2.18 points (95% range over speakers 1.24 to 3.07): worse for 22 speakers, better for 6, equal for 2.
- **Training:** `engine/training/ekv_kurmanji.py` on free Kaggle T4 x2: 22,676 clips, 24.3 h, 208 speakers, 13,609 steps in 5.2 h. Best checkpoint at step 3,352; later ones were no better (`history.json`).
- **Likely reason, not tested:** Common Voice is short read sentences, and the base model had probably seen it already. More of it moves the model towards read speech, while Ankara is spontaneous.
- **Same settings for both:** q5_1, whisper.cpp 1.7.5 greedy, `-l tr`, 2 threads, 18–28 s pieces, M1 Mac. Fine-tune SHA256 `1443abba…`; weights are in the output of Kaggle kernel `ekv-kurmanji`.
- FLEURS-Kobani and the iPhone were not run, because it had already failed the deciding test.

Next useful step: transcribed spontaneous Kurmanji from many speakers, not more read sentences.

Outputs: `kurmanji-ankara-2026-12-16-finetune/`. Check: `score.py … --check 26.07% 62.88%`.
