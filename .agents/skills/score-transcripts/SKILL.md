---
name: score-transcripts
description: Score speech recognition output (CER and WER) for Every Kurdish Voice. Use when the user asks "how accurate is it", "score this run", "compare models" or after any phone benchmark.
---

# Score transcripts

1. **Get a results file** with a `clips` list, each holding `reference` and `prediction` (the format of `.scratch/omniasr-evaluation/iphone-ctc.json`). Results must come from the owner's iPhone; say so if they came from the Mac.
2. **Score it:**
   ```bash
   python3 engine/evals/asr/score.py <results.json>
   ```
   It applies the project's rules: NFC, fold Arabic ك/ي/ى to Kurdish ک/ی, drop invisible marks (LRM, RLM, ZWNJ, ZWJ, BOM), remove punctuation, collapse spaces, keep case and script. CER counts Unicode code points including spaces; WER counts space-separated words. Total edits ÷ total reference units, never an average of per-clip rates. Missing output counts as all deletions.
3. **Report each variety separately.** Badini, Bakur and Kobani are shown under Kurmanji. Report the four-variety mean and the weakest variety only when all four have comparable, independent data.
4. **Say what the clips are.** Development or independent? How many speakers? Were the speakers in the model's training data? A number without this is misleading.
5. **Save** the scores in `engine/evals/asr/results/<date>-<model>.md` and add a dated line to `brain/facts/results.md` if it's a new headline number.

## Before you finish

- The script ran on the file; no number was typed by hand.
- Speaker counts and the development/independent label are next to every number.

## Mistakes to avoid

- 2026-12-14 · Hawrami references used Arabic ك and LRM marks while the model wrote ک and no marks: 1.7 CER points of pure encoding. score.py now folds them for every variety; numbers scored before this are not directly comparable.

- 2026-12-14 · Badini (1 speaker) and Bakur (2 speakers) were presented next to large sets as if comparable. Flag tiny sets.
- 2026-12-14 · Southern Kurdish was scored on speakers that are in the model's training data. Always check overlap.
