# Our own live model: 160 ms, four varieties (Kaggle notebook)

**14 December 2026 · Smoke-tested on the Mac (data, training, streaming check, ONNX export, INT8 check). Run 1 launched on free Kaggle T4 as `barzybahadin/ekv-live160` v1. The best checkpoint is picked by Sorani dev CER (`--select sorani`), the owner's focus.**

One streaming Zipformer for Sorani, Kurmanji, Southern and Hawrami. It steps every **160 ms** (the current
Amin-khattab model steps 320 ms; the iPhone's first word is 569 ms with it, against the 300 ms target), and
exports INT8 ONNX that the app's sherpa-onnx reads with no code change.

| Part | Choice | Licence |
| --- | --- | --- |
| Base | desh2608 icefall stateless7-streaming-small @be162ec, 20.7M (encoder reused; new 500-piece vocabulary) | Apache-2.0 |
| Sorani | FLEURS ckb_iq train | CC BY 4.0 |
| Kurmanji | FLEURS-Kobani train @72303a2 (card has no tag; the paper says CC BY 4.0) | CC BY 4.0 |
| Southern | DOLMA-speech southern_kurdish train @43d6ebc | CC BY 4.0 |
| Hawrami | DOLMA-speech hawrami train + hawrami_speech train @33d2829 | CC BY 4.0 |
| Later | Common Voice ckb and kmr, attached as a private Kaggle dataset; picked up automatically | CC0 |
| If approved | KOSAR Sorani (aranemini/kosar @c868db6, 261 parquet shards, 80 GB, gated): `--kosar-hours N`, needs the owner to accept its terms and an `HF_TOKEN` Kaggle secret | CC BY 4.0 |
| If approved | Zainab Sorani corpus (Mendeley 75vzr9vpg4 v1, 28.9 h, 7.7 GB, zip/rar + xlsx): Mendeley blocks scripted downloads, so the owner uploads it as a private Kaggle dataset; picked up automatically. The loader is untested against the real files; a failure is logged and the run continues | CC BY 4.0 |

- **Test clips kept out.** `holdout.json` (from `make_holdout.py`, run on the Mac over `.scratch/test-audio`) holds every test sentence (hashed) and test speaker. Sentences are always dropped. Speakers are dropped when at least half the variety's hours remain. FLEURS-Kobani's test has 34 speakers, about all of them, so for Kurmanji only sentences can be held out; the run reports this per source.
- **Dev for choosing the model:** FLEURS ckb dev, Kobani validation, and whole held-out train speakers for Southern and Hawrami. Mean dev CER across varieties picks the best epoch.
- **Augmentation:** 40% noise at 0–20 dB (white, pink or brown, or babble of 3 other clips); 25% phone line (300–3400 Hz, mu-law); SpecAugment.
- **Resumable:** each session trains to `--hours` (5 from run 2; run 1 used 10), saves `ckpt160.pt`, exports the best model so far as `ekv-live160.zip`, and stops cleanly so Kaggle keeps the output. Attach the previous output as input and run again. About 30 GPU hours a week means 2–3 sessions a week.
- **Verified on the Mac:** the base's 455 encoder tensors load into this icefall commit's Zipformer (20.3M parameters); the decoder and joiner start fresh. **Not verified yet:** the learning rate (1.5e-3) and batch size (40,000 frames) on a T4.

## Run

```bash
python3 kaggle-live160/make_notebook.py
kaggle kernels push -p kaggle-live160 --accelerator NvidiaTeslaT4
```

Files: `ekv_finetune.py` (shared helpers, and the earlier Amin-khattab fine-tune; its notebook is `kaggle-sorani-finetune/`), `ekv_train160.py` (this model), `make_holdout.py` → `holdout.json`. Mac smoke test: `ekv_train160.py --smoke --work DIR --icefall-dir DIR --fleurs-dir DIR --test-audio .scratch/test-audio --epochs 1 --max-frames 6000`.
