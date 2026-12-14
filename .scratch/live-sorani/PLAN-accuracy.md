# Closing the live-Sorani accuracy gap on free compute · plan only

**14 December 2026 · Nothing downloaded, no accounts, nothing trained.** The owner decided earlier the same day not to train ("we don't have time for that"). This plan runs only if the owner reverses that.

**Gap:** the live model is at 10.65% CER (20 FLEURS dev clips, Mac, INT8). The final-only CTC model is at 8.51%. Beam search and spelling fixes don't close it (see [README](README.md)).

## Why Common Voice alone won't help much

The model was already trained on about 120 h of Common Voice Sorani. Our errors are on FLEURS, which is read news and Wikipedia text: long formal words, numbers and names. That's a **domain** gap, so more Common Voice data adds little.

## Plan

1. **Starting point:** the rebuilt eager PyTorch model from [`export_onnx.py`](export_onnx.py). It matches the release to 1e-6, so we can fine-tune it without the author's training checkpoints.
2. **Data (CC BY 4.0), 1.84 GB:** FLEURS `ckb_iq` train, 10.5 h. Add about 5 h of Common Voice v28 so the model doesn't forget its old data. That needs the owner's Mozilla Data Collective account.
3. **Where:** Kaggle notebook first, Colab free tier second.
   - Kaggle gives about 30 GPU-hours a week on a T4 or P100, in sessions of up to 12 h (third-party sources, **unverified**).
   - Install `k2` there for the pruned RNN-T loss. The model code is icefall `3f848bb`.
4. **Training:**
   - Fine-tune 3–5 epochs at a low learning rate (about 1/10 of the original 0.045), with chunk size 16 and left context 128, the same as the release.
   - Save a checkpoint every 30 minutes to `/kaggle/working`, so a session timeout loses less than 30 minutes.
   - Estimate (**unverified**): 15 h of audio × 5 epochs is about 2–4 T4-hours, so 1 Kaggle session.
5. **Check:**
   - Export with `export_onnx.py` and score with `mac_check.py` on the same 20 dev clips.
   - Keep the new model only if CER drops and WER doesn't rise.
   - Then run it on the phone twice.

## Risks

- **The benchmark stops being independent.** FLEURS train and dev may share speakers (unknown, since FLEURS has no speaker IDs), so a gain on these 20 clips can overstate real gains. Judge with FLEURS **test** clips, or the owner's online Kurdish voices, not dev.
- The weights have no licence. A fine-tuned copy inherits that.
- The Kaggle limits and the k2 install on Kaggle are unverified.

## What the owner would need to do

1. Decide: train, or stay at 10.65%.
2. If train: create a Kaggle account and verify its phone number. That unlocks GPUs.
3. If train: approve the FLEURS download (1.84 GB). Optionally add Common Voice through an MDC account.
