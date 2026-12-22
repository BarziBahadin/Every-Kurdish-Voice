# Core model: our own live Kurdish recognizer

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

> **Cancelled by the owner (14 Dec 2026):** this 20M desh2608 160 ms plan and its Kaggle run `ekv-live160` are removed from the plan. A better approach for M2 is being chosen; see docs/wbs.md 3.2. The data list and the approved downloads below still apply.

**14 December 2026 · Plan. Nothing launched.** The owner chose to focus on the core ("Yes, focus on core"). Goal: one streaming model for Sorani, Kurmanji, Southern and Hawrami. It steps every 160 ms, runs INT8 on the phone's CPU, uses only Apache-2.0, MIT, CC BY or CC0 weights and data, trains on free Kaggle only, and shows the first word ≤ 300 ms after speech starts on the iPhone.

The notebook lives in [`engine/training/`](../../engine/training/README.md) (`ekv_train160.py`, `holdout.json`, `make_notebook.py`).

## The plan

| Part | Choice |
| --- | --- |
| Base | [desh2608 stateless7-streaming-small](https://huggingface.co/desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small) @be162ec, icefall Zipformer1, 20.7M, Apache-2.0 (trained on LibriSpeech, CC BY 4.0). Encoder reused; new 500-piece vocabulary for Arabic-script and Latin Kurdish |
| Step | 160 ms (8 encoder frames); 1.28 s of history, as the base had. The app reads the step from the ONNX metadata, so no app change |
| Latency | Delay penalty 0.015 in the loss (icefall's low-latency setting) so words come out sooner |
| Output | INT8 `encoder.onnx`, `decoder.onnx`, `joiner.onnx`, `tokens.txt`, checked through ONNX Runtime the way the app decodes |
| Training | Free Kaggle T4. 10 h a session, resumable. 30 epochs in all. About 30 GPU hours a week means 2–3 sessions a week |

## Data (about 50 h without Common Voice; estimates from row counts × mean clip length)

| Variety | Source | Licence | Train |
| --- | --- | --- | --- |
| Sorani | FLEURS ckb_iq train | CC BY 4.0 | ~10 h |
| Kurmanji | FLEURS-Kobani train (3,870 clips) | CC BY 4.0 per its paper; **the card has no tag** | ~13 h |
| Southern | DOLMA-speech southern_kurdish train (5,912 × 4.3 s) | CC BY 4.0 | ~7 h |
| Hawrami | DOLMA-speech hawrami (10,166 × 5.4 s) + hawrami_speech (4,773 × 2.8 s) | CC BY 4.0 | ~19 h |
| Later | Common Voice ckb (~137 h validated) and kmr (~70 h) | CC0 | owner download |

- **Kept out:** every public test clip in `.scratch/test-audio`. Its sentences are always removed, and its speakers are removed when at least half a variety's hours remain. The run logs what it removed.
- **Augmentation:** noise at 0–20 dB (coloured, or babble) on 40% of clips, a phone line (300–3400 Hz, mu-law) on 25%, plus SpecAugment.
- **Choosing the model:** mean dev CER over the four varieties. Dev sets are FLEURS dev, Kobani validation, and held-out train speakers for Southern and Hawrami.

## Steps

1. **Owner approves the downloads below.** Then one 83 MB Mac check that the base's encoder matches our code.
2. **Session 1 (10 h):** measures speed per epoch and exports a first model. **Stop rule:** if mean dev CER is above 40% after session 1, stop and revisit the data before spending more.
3. **Sessions 2–n:** continue from the previous output until 30 epochs, or until dev CER stops improving for 3 epochs.
4. **Common Voice** (owner's download) is uploaded as a private Kaggle dataset; the next session uses it automatically.
5. **Score** on the Mac with the `score-transcripts` skill: FLEURS ckb test, DOLMA test, hawrami_speech test and Kobani test, against the current models.
6. **Phone test:** first word and final text on the iPhone (`phone-test` skill). The phone is used only when the manager hands it over.

## Grilling (`grilling` skill, my own answers)

1. **Does 160 ms alone get the first word under 300 ms?** Probably not. 160 ms of audio plus 70 ms of look-ahead leaves about 70 ms for compute and the model's own delay. → Train with the delay penalty. Measure on the phone. If it's still over 300 ms, try a smaller penalty, or 1 left chunk less.
2. **Why an English base and not training from scratch?** 50 h is too little for scratch. The base already knows speech. → Reuse the encoder.
3. **Is one model for four varieties and two scripts too hard?** It's a risk: Sorani-like output for Southern or Hawrami. → The app already knows the person's variety. If dev shows mixing, add a variety token in session 2.
4. **Is the Kurmanji test independent?** No. FLEURS-Kobani's test has 34 speakers, about all of them, so only its sentences are held out. → Use Common Voice kmr test (other speakers) as the independent Kurmanji check once it's downloaded.
5. **Is the Southern test independent?** Its 8 test speakers also appear in train. → Removed if half the hours remain; otherwise reported as "speakers seen".
6. **Licences.** FLEURS-Kobani's card has no licence tag (the paper says CC BY 4.0); the calling helper is confirming. Common Voice's terms forbid re-hosting; a **private** Kaggle dataset is our reading of allowed use, and the owner should confirm.
7. **Is the free GPU enough?** Unknown until session 1 measures it. The guess is 1–2 h per epoch on a T4, so 30–60 h in all, which is 1–2 weeks of free sessions.

## Downloads to approve (one list)

All of these go onto Kaggle's machines, except item 1, which goes onto the Mac.

1. `pretrained.pt`, desh2608 base (huggingface.co/desh2608/…streaming-small @be162ec), 83 MB, to the Mac for the encoder check.
2. Same `pretrained.pt`, 83 MB, on Kaggle.
3. FLEURS ckb_iq `train.tar.gz` 1.84 GB + `dev.tar.gz` 234 MB + TSVs (huggingface.co/datasets/google/fleurs @70bb2e8).
4. FLEURS-Kobani `train-0000{0..4}-of-00005.parquet` 2.20 GB + `validation` 270 MB (huggingface.co/datasets/aranemini/northern-kurdish-fleurs @72303a2).
5. DOLMA-speech `southern_kurdish/train` 203 MB + `hawrami/train` 534 MB (huggingface.co/datasets/razhan/DOLMA-speech @43d6ebc).
6. hawrami_speech `data/train` 449 MB (huggingface.co/datasets/razhan/hawrami_speech @33d2829).
7. icefall source files, about 200 KB (github.com/k2-fsa/icefall @3f848bb).
8. **Owner only:** Common Voice ckb 3.59 GB and kmr ~467 MB (Mozilla Data Collective sign-in), then upload to a private Kaggle dataset.

Kaggle total: about 5.8 GB per session (deleted at the end of each session).
