# Training recipe · Sorani streaming transducer, 160 ms steps

**14 December 2026 · Proposal. Nothing has been trained or rented.** This produces the files the app's `StreamingTranscriber` reads, in the phone's `Documents/streaming/` folder: `encoder.onnx`, `decoder.onnx`, `joiner.onnx` and `tokens.txt`. Sources were checked at icefall `master@8f442c6` (11 Dec 2026), lhotse `master@1de9b8e` and sherpa-onnx `v1.13.4`. Lines marked **unverified** need checking during the first run.

## Choices, and why

| Choice | Value | Why |
| --- | --- | --- |
| Recipe | `egs/commonvoice/ASR/pruned_transducer_stateless7_streaming/` (Zipformer1) | It already has `finetune.py`, a Common Voice data module and `export-onnx.py`. Unlike Zipformer2, it trains with 160 ms chunks by default (random chunks of 8–48 frames at 50 Hz). |
| Base checkpoint | [desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small](https://huggingface.co/desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small), 20.7M parameters | It's the only small streaming checkpoint with a clear licence (Apache-2.0 on the card). It's the same family as the English test that ran at 0.07× real time on the phone. |
| What to reuse | The encoder only (`--init-modules encoder`) | The vocabulary changes, so the decoder and joiner start fresh. `finetune.py` copies only the `encoder.*` keys and asserts they match, so the architecture flags must equal desh2608's. |
| Step size | `--decode-chunk-len 16` | 16 feature frames (100 Hz) = 160 ms. The export window is 16 + 7 = 23 frames. sherpa-onnx reads this from the ONNX metadata, so the app needs no change. |
| Vocabulary | sentencepiece unigram, **500** pieces, `character_coverage=1.0` | That suits roughly 100 h. A character vocabulary is a fallback to compare; it's more robust, but slower to emit. |
| Scripts in the vocabulary | Sorani (Arabic-based) **plus** Kurmanji Latin and some English text | Changing the vocabulary later means retraining the decoder and joiner. Add Latin text to the BPE corpus now, even though the first audio is Sorani only. |

## Steps

1. **Data.** The owner approves the files, then runs `download.sh --approved`. It verifies the hashes, builds the speaker-separated Common Voice splits and runs `check_splits.py`, which must report 0 shared speakers.
2. **Normalise the text** by adding a `ckb` branch to `local/preprocess_commonvoice.py`, which raises `NotImplementedError` for unknown languages:
   - Change Arabic ي U+064A and ى U+0649 to ی U+06CC, and ك U+0643 to ک U+06A9.
   - Remove tatweel U+0640 and harakat U+064B–U+0652. Apply NFC.
   - Unify digits (Arabic-Indic, Persian and ASCII) into one form.
   - Strip ، ؟ ؛ and Latin punctuation.
   - Decide ZWNJ U+200C once (drop it or keep it) and apply it everywhere. Keep ە U+06D5 and ھ U+06BE distinct.
   - Use the same rules as the app's `Spelling.normalize`, so training text and app output match.
3. **Manifests and features** (lhotse; `--language ckb` works for `prepare` even though `ckb` isn't in its auto list):
   ```bash
   lhotse prepare commonvoice --language ckb -j 8 download/cv-corpus-28.0-2026-12-04 data/ckb/manifests
   ./prepare.sh --lang ckb --release cv-corpus-28.0-2026-12-04 --stage 4 --stop-stage 9   # 80-dim fbank, speed perturb, BPE
   ```
   Point lhotse at our `local/splits/*.tsv` instead of the official tiny `train.tsv`. FLEURS train has no speaker IDs and joins only the train set (**unverified**: whether FLEURS train shares speakers with its dev split).
4. **Train** on one GPU, fp16, 30 epochs:
   ```bash
   cd egs/commonvoice/ASR
   ./pruned_transducer_stateless7_streaming/finetune.py --world-size 1 --num-epochs 30 --start-epoch 1 \
     --use-fp16 1 --language ckb --bpe-model data/ckb/lang_bpe_500/bpe.model \
     --exp-dir pruned_transducer_stateless7_streaming/exp_ckb \
     --do-finetune 1 --init-modules encoder --finetune-ckpt $BASE/exp/pretrained.pt \
     --base-lr 0.02 --lr-epochs 6 --lr-batches 5000 \
     --max-duration 1500 --short-chunk-size 50 --num-left-chunks 4 --decode-chunk-len 16 \
     --num-encoder-layers 2,2,2,2,2 --feedforward-dims 768,768,768,768,768 --nhead 8,8,8,8,8 \
     --encoder-dims 256,256,256,256,256 --attention-dims 192,192,192,192,192 \
     --encoder-unmasked-dims 192,192,192,192,192 --zipformer-downsampling-factors 1,2,4,8,2 \
     --cnn-module-kernels 31,31,31,31,31 --decoder-dim 512 --joiner-dim 512
   ```
   - **Unverified:** the learning rate, which is raised from the fine-tune default 0.005 because the decoder and joiner start fresh.
   - **Unverified:** `--max-duration`, which is about 1500 on an A100 80GB and 400–500 on a 24 GB card.
   - Copy the architecture flags from desh2608's `exp/export.sh`, not from here.
   - **Run 1 epoch first,** measure its time, and only then commit to 30.
5. **Pick the checkpoint** by dev-set CER, computed by icefall's decode with `--decode-chunk-len 16` and greedy search. The Phase 2c kill rule applies: if dev CER stays above 15%, stop and revisit the data before spending more.
6. **Export:**
   ```bash
   ./pruned_transducer_stateless7_streaming/export-onnx.py --exp-dir pruned_transducer_stateless7_streaming/exp_ckb \
     --tokens data/ckb/lang_bpe_500/tokens.txt --epoch 30 --avg 9 --use-averaged-model 1 \
     --decode-chunk-len 16 <same architecture flags>
   ```
   This writes the FP32 and `.int8.onnx` versions of `encoder-…`, `decoder-…` and `joiner-…`. Rename them to `encoder.onnx`, `decoder.onnx` and `joiner.onnx`, and copy `tokens.txt` alongside. Compare FP32 and INT8 on the same clips; the phone uses whichever passes the eval.
7. **Phone test** (`phone-test` skill), with Kurdish clips only:
   - Score the FLEURS Sorani dev set with `evals/asr`, against the current CTC baseline (8.51% CER).
   - Time first word and final text through the app's live path. The wiring is in commit `5094eec`.

## Known risks

- **Short left context.** At 160 ms steps, `--num-left-chunks 4` gives the encoder only 640 ms of history. Raising it at export doesn't match training. Training with 8 is an A/B test for a second run.
- **The opening-word skip** seen with the English export. Check the first word of every clip in step 7.
- **Common Voice's speaker mix:** 62% male and 5% female, with the rest unstated. Women's voices need the held-back set and the consent-form recordings to measure.
- **Competition rules:** FAQ Q10 on pretrained-model data is still unresolved. The base checkpoint was trained on LibriSpeech (CC BY 4.0).
