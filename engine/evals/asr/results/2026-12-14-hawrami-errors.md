# Hawrami error analysis · 14 December 2026

Skills: `diagnosing-bugs`, `score-transcripts`. Data: the challenge card's frozen Hawrami set, 100 clips from the hawrami_speech **test** split, **17 speakers**. These are development clips, and the speakers probably overlap with the model's makers' data. Model: the app's `hawrami-base`, whisper.cpp, language token `fa`. **Mac only** (M1, CPU), not the iPhone. Scores come from `engine/evals/asr/score.py` rules plus [`hawrami/normalise.py`](../hawrami/normalise.py). Greedy decoding reproduces the card's **24.77%** exactly.

## Where the 24.8% comes from

| Share | Cause | CER after removing it |
|---|---|---|
| 1.7 pts | **Encoding** (normalisation `score.py` doesn't do): the references use Arabic ك (43×) and invisible LRM marks (19×); the model writes Kurdish ک and no marks | 23.1% |
| 4.0 pts | **Spelling convention**: hawrami_speech writes Hawrami's central vowels with a sukun (یْ 106×, وْ 38×). The model writes the same vowels as ۍ/ې and ۊ, and writes ۋ for و. DOLMA, the other Hawrami corpus, uses neither form | **19.1%** (fair level) |
| 2.0 pts | Model writes ێ/ۆ where the reference has the central vowel ۍ/ۊ. These are different vowels, so the errors are **real**, not spelling (upper bound only) | 17.2% |
| about 2.3 pts | Word joining: 107 space edits, e.g. reference «حەیوانو», model «حەیوان و». Partly convention, partly real | 16.9% without spaces (fair level) |
| **about 17–19 pts** | **Real recognition error**: whole words misheard, especially from 3 speakers at 37–42% (SPEAKER_125, 108, 119). Never empty output, no Latin, no loops | — |

## Decoding fixes (no training)

| Decoding | CER as scored | CER, fair spelling |
|---|---|---|
| Greedy (the app today) | 24.77% | 19.13% |
| **Beam 5, best-of 5** | **24.44%** | **18.43%** |
| Greedy, no temperature fallback | 24.65% | 19.04% |
| Greedy, suppress non-speech tokens | 24.77% | 19.13% |
| Greedy, suppress Latin and digit tokens | 24.80% | 19.16% |
| Greedy + prompt of 18 Hawrami words from `Spelling.json` | 25.80% | 21.18% (worse) |

## Conclusions

- **Before → after: 24.77% → 18.43%** with the fair spelling normalisation plus beam 5. Of the 6.3-point gain, 5.6 points are scoring conventions and 0.7 is decoding.
- **About 18% is real recognition error.** Decoding can't fix it; it needs training on Hawrami data (DOLMA train 18.3 h and hawrami_speech train 3.9 h, both CC BY, on the approval list).
- **Recommendations:**
  - Score Hawrami with level B (documented in `normalise.py`). Fold ك→ک and drop format marks in `score.py` for every variety, because those are pure encoding.
  - Beam 5 is worth only 0.3–0.7 points and costs several times the decode time, so don't use it on the phone until its iPhone cost is measured.
  - Don't use a prompt: it made CER worse.
- Not checked: CER on the iPhone, and whether training would teach the model the sukun convention.

Re-run: `python3 engine/evals/asr/hawrami/normalise.py engine/evals/asr/hawrami/outputs/<config>.json`. `decode.py` produced the outputs, at about 5 min per config on the Mac.
