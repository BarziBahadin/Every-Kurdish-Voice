# Sorani training data and GPU estimate (roadmap Phase 2a, decision D2)
> **Shelved 2026-12-14:** the owner decided not to train. Kept for reference only.

**14 December 2026 · Nothing downloaded, rented or signed up for.** This is the data plan for training the first Kurdish streaming model (Sorani), so live text can move forward once the owner approves the downloads and a GPU budget. Brief: [briefs/backlog/2026-12-14-sorani-training-data.md](../../briefs/backlog/2026-12-14-sorani-training-data.md). Training steps: [RECIPE.md](RECIPE.md).

## Summary

- **Data:** about **110–130 hours** of permissively licensed Sorani speech from **~2,000 speakers**. Most of it is Common Voice v28.0; FLEURS train adds 10.5 h.
- **Cost:** about **5–15 A100-hours** to train, which is roughly **$15–35** of cloud GPU time. A cap of **$60** covers a second full run.
- **What the owner needs to do:**
  1. Approve the file list below.
  2. Create a Mozilla Data Collective account, accept its terms and download one archive.
  3. Approve a GPU provider and budget (D2).

## The data

### Common Voice Central Kurdish (`ckb`), release v28.0

Stats are from the [v28.0 stats file](https://raw.githubusercontent.com/common-voice/cv-dataset/815421ee66e21d5f7a7e304329316c116721b4e2/datasets/scripted-speech/cv-corpus-28.0-2026-12-04.json), committed 2026-12-12.

| | v28.0 |
| --- | ---: |
| Validated hours / total hours | **136.88** / 196.69 |
| Clips: validated / other / invalidated | 120,127 / 43,311 / 9,170 |
| Official splits (clips): train / dev / test | 8,119 / 5,455 / 5,455 |
| Speakers (all clips) | 2,077 |
| Validated sentences | 20,504 |
| Gender (whole dataset) | 62% male, 5% female, 33% not stated |
| Archive | `cv-corpus-28.0-2026-12-04-ckb.tar.gz` (file name **unverified**), 3,929,196,448 bytes |
| SHA-256 | `4a195c421b9b014aa57b34c24dd10ac011f6e1d813f8962c62fd96609a23e5d0` |

- **Splits.** The official train split is tiny because Mozilla keeps one clip per sentence. [`make_cv_splits.py`](make_cv_splits.py) keeps the official dev and test sets and moves every other validated clip into train, unless its **speaker or sentence** appears in dev or test. Expected train size: roughly 100–120 h. The exact figure comes once the data is here.
- **Speaker separation.** Mozilla assigns each speaker to exactly one official split ([CorporaCreator `corpus.py`](https://github.com/common-voice/CorporaCreator/blob/67169fc54713380c8b1d5d4298defaca43811cf2/src/corporacreator/corpus.py)), and our split keeps that. [`check_splits.py`](check_splits.py) proves it after download: it fails if any speaker ID appears in two splits.
- **Licence:** CC0-1.0, from the ckb listing on Mozilla Data Collective ([v25 listing](https://datacollective.mozillafoundation.org/datasets/cmn2g9npx01g2o107hentahj9)). The download also requires accepting MDC terms, including a promise not to identify speakers and not to re-host or re-share the dataset. Training a model on it is allowed. Publishing the audio isn't, which is why it stays in git-ignored `local/`.
- **Unverified:** the v28 listing page itself, its exact file name and terms text, and per-split speaker counts. All need an MDC sign-in.

### Google FLEURS `ckb_iq`, revision `70bb2e84`

Licence: CC BY 4.0 (card at [that revision](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ckb_iq)). Credit: Conneau et al. Hours were counted from `num_samples` in the TSVs.

| Split | Utterances | Hours | Use |
| --- | ---: | ---: | --- |
| train | 3,040 | 10.46 | **Training** |
| dev | 386 | 1.23 | **Not trained on.** 20 of these clips are the project's Sorani benchmark. |
| test | 922 | 2.99 | Not downloaded; kept unseen |

FLEURS has **no speaker IDs**, only gender. The paper says the train speakers differ from the test speakers. Whether train and dev share speakers is **unverified**, and it can't be checked without IDs. That's one more reason the FLEURS dev benchmark isn't independent. The real test stays the sealed set of recorded speakers.

### Considered and left out

| Corpus | Why it's out |
| --- | --- |
| Zainab Sorani Speech Corpus (28.9 h, CC BY 4.0 on Mendeley) | It's cut from podcasts and TV, so the uploader's right to license it is doubtful. |
| SoraniTTS v6 (19 h, CC BY 4.0) and the Melbourne Central Kurdish TTS set (2.3 h, CC BY 4.0) | Single-speaker studio speech; little value for recognition. Possible later as extra data. |
| BD-4SK-ASR, Southern Kurdish ASR, FLEURS-Badini, KUTED | Non-commercial or no-derivatives terms (KUTED **unverified**). |
| AsoSoft/Jira (43.7 h) | No licence found. |

## Files to approve before anything is downloaded

| File | Source | Size | Who downloads it |
| --- | --- | ---: | --- |
| `data/ckb_iq/audio/train.tar.gz` | huggingface.co/datasets/google/fleurs @ `70bb2e84` | 1.84 GB | `download.sh --approved` |
| `data/ckb_iq/train.tsv` | same | 2.5 MB | `download.sh --approved` |
| `cv-corpus-28.0-…-ckb.tar.gz` | mozilladatacollective.com (account and terms needed) | 3.93 GB | **The owner**, into `local/cv/` |

That's about 5.8 GB in total, and it all stays in `local/`, which Git ignores. Where the training runs (the Mac or a cloud GPU) is part of decision D2; the Mac's 8 GB of RAM is enough for preparing the data, not for training.

## GPU cost and time (decision D2)

**Time estimate** (my calculation; check it with a 1-epoch timing run before committing):
1. The Zipformer paper reports Zipformer-S (23M) at 87 min per epoch on 2× V100, over 2,880 h of perturbed LibriSpeech ([Table 7](https://arxiv.org/html/2310.11230v3)). That's about 1 V100-hour per 1,000 h of audio.
2. Our ~120 h × 3 for speed perturbation is ~360 h per epoch, so ~0.36 V100-h, or ~0.15 A100-h, per epoch.
3. 30 epochs therefore take about **5 A100-hours**. With data prep, the timing run and one retry, budget **15 A100-hours** (or about 25 hours on an RTX 4090).

Prices are on-demand, for 1 GPU, as read on 14 Dec 2026:

| Provider | GPU | $/hour | Estimated hours | Estimated cost | Notes |
| --- | --- | ---: | ---: | ---: | --- |
| [RunPod](https://www.runpod.io/pricing) Secure Cloud | A100 80GB PCIe | 2.09 | 15 | **~$31** | Billed per second. Volume storage $0.10/GB-month (~$6 for 60 GB). Prepaid credit, $10 minimum, non-refundable. No spot instances. |
| RunPod Community Cloud | A100 80GB PCIe | 1.19 | 15 | ~$18 | Cheaper machines run by third-party hosts. |
| RunPod Community Cloud | RTX 4090 24GB | 0.34 | 25 | ~$9 | Smaller batches, so slower. |
| [Lambda](https://lambda.com/pricing) | A100 40GB | 1.99 | 15 | ~$30 | No single A100 80GB is offered. No ingress or egress fees ([billing](https://docs.lambda.com/public-cloud/billing/)). Mostly US regions (**unverified**). |
| [Vast.ai](https://vast.ai) | A100 80GB SXM (median offer) | 1.09 | 15 | ~$16 | Marketplace of individual hosts, with variable reliability. Many EU hosts. Storage and bandwidth priced per host (~$1–5 to move 200 GB). |
| Vast.ai | RTX 4090 (median offer) | 0.43 | 25 | ~$11 | Same caveats. |

**Recommendation:** RunPod Secure Cloud, A100 80GB, with a **$60 cap**. It's predictable, billed per second, has no egress surprises and is enough for two full runs. Vast is the cheapest if you're comfortable with variable hosts. None of the three has a Middle East region; Europe is the nearest. Renting needs your account and payment card, so it's your step. I won't sign up for anything.

## Scripts

- [`download.sh`](download.sh) refuses to run without `--approved`. It downloads FLEURS at the pinned revision, verifies every SHA-256, extracts the data, builds the splits and runs the speaker check.
- [`make_cv_splits.py`](make_cv_splits.py) builds the speaker-separated splits from all validated clips. `--self-test` passes.
- [`check_splits.py`](check_splits.py) exits 1 if any speaker is in two splits, and reports sentence overlap. `--self-test` passes.
