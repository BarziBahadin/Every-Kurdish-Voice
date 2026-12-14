# Score 20 new Sorani recordings locally with Meta OmniASR

Status: ready-for-human
Type: task

## Starting evidence · 12 December 2026

The [three public FLEURS test clips](../../omniasr-evaluation/sorani-test.json) are a smoke test. The local checkpoint, tokenizer and three WAV hashes match. Rechecking the saved predictions with the [project scorer](../../kurdish-dictation-day-two/score.py) gives 35/378 character edits (9.26%) and 25/58 word edits (43.10%) after normalization. Inference took 154.363 s for 34.080 s of audio. These are Mac measurements with a fresh load per clip.

## Development run

- [x] Select 20 new Sorani development clips with permitted use and source-verified transcripts. Keep the three inspected test clips separate. Record source, revision, licence or consent, speaker where known, split, ID and SHA-256. Check duplicates before decoding.
- [x] Use mono PCM16 WAV at 16 kHz, at most 29 seconds. Run Meta only, one file at a time. Keep the same model revision, BF16, one beam and no language prompt.
- [x] Save each raw prediction or failure with duration, wall time and inference time. Keep personal recordings local and out of shared reports.
- [x] Report attempted, successful and failed counts, speaker coverage, raw and normalized CER and WER and real-time factor. Sum edits and reference units across clips before dividing. Report incomplete coverage explicitly.
- [ ] Ask a fluent reviewer to classify the five largest character errors. Preserve the original outputs.

## Comments

12 December 2026. All 20 fresh-process runs succeeded on the M1 Mac. Independent recalculation confirmed 187/2,619 normalized character edits and 137/411 word edits. The data provides no speaker IDs. [Five clips for fluent review](../../../docs/sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer) · [Raw results](../../omniasr-evaluation/sorani-dev.json) · [Reproduction steps](../../omniasr-evaluation/README.md#sorani-development-benchmark)
