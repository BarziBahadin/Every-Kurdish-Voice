# Older voices: Hewramî speakers aged 75–85 · 14 December 2026

Do the app's models cope with older speakers? A small first look, **Mac only** (not the iPhone), one run.

## Sets

- **Older:** 20 short segments (2.5–6 s), 5 each from 4 narrators in the *Corpus of Hewramî recordings* (Zenodo 15419952, CC BY 4.0, recorded 2022): Salihaw Rahimi (man, about 80), Sey Muhammad (man, about 85), Amin (man, about 75), and a woman whose age isn't given (her grandson was present). **Independent:** not used to build or choose any model, as far as we know. The corpus gives Latin transcriptions; **we transliterated them into Kurdish Arabic script by hand** (`older-voices/references.json`, rules inside). 3 of 20 are marked unsure, and no native speaker has checked them.
- **Younger baseline:** 20 clips (2.5–6 s) from the `hawrami_speech` test split, 11 speakers, ages not given. The same group made the Hawrami model, so these speakers may be close to its training data.
- **FLEURS reference:** the live Sorani model scored 13.71% CER on 50 clean FLEURS ckb test clips ([robustness](2026-12-14-robustness.md)).

## Results (CER; scored with `score.py`; tolerant = Hewramî spelling variants folded, `older-voices/tolerant.py`)

| Model | Set | CER | Tolerant CER | WER |
| --- | --- | ---: | ---: | ---: |
| Hawrami Whisper (app) | Younger baseline (11 speakers) | 24.94% | **17.87%** | 73.61% |
| Hawrami Whisper (app) | **Older, 4 narrators** | 39.59% | **36.95%** | 99.25% |
| Live Sorani (app) | Older, 4 narrators | 45.67% | 44.90% | 101.50% |
| Live Sorani (app) | FLEURS ckb, clean (50 clips) | 13.71% | n/a | 44.00% |

Without the 3 unsure references, Hawrami Whisper on older voices is 36.86% tolerant CER, so the unsure ones don't change the picture.

**Rescored 22 Dec** with today's `score.py`, same saved outputs: younger 17.35% tolerant CER, older 36.95%. The headline doesn't change.

**Headline:** on older Hewramî voices, the app's Hawrami model makes about **twice the character errors** it makes on younger speakers (37% vs 18%). WER is near 100% because almost every word has at least one wrong letter or a wrong word boundary.

## What goes wrong (from the 20 outputs)

- **Pauses → extra words.** The slowest segments are the worst: ZHA-2 (0.97 words/s) 70% and HB-5 (1.53 words/s) 64% CER. Whisper adds words in the silences, e.g. «هەواری هینیز» before ZHA-2 and «هاڎەوو» after HB-5. The app's 3-second end-of-speech wait is right, but the model fills pauses.
- **Old and rare words.** «قڕۆلوو» (tree hollow) → «قڵنو», «میا وەر گەل وزاش» → «دا ۋارگرگ بجاز», the place name «جافرسانوو» split into «جا پرسان». Everyday words (قوربان, ماچۆ, پشت, تەمام) are mostly right.
- **Word boundaries.** Suffixes and clitics are joined or split differently («بیارېسۋەرە» for «بییارێ چا»). This drives WER more than CER.
- **Speed isn't the main problem:** median 2.1 words/s, and the faster segments (HB-2, 2.6 words/s, 26%) did fine. Long pauses hurt; slow speech itself doesn't.
- **The live Sorani model** reads Hewramî as Sorani words (45%), as expected: Hewramî needs its own model. Auto-detection matters.

## Limits

- 4 speakers and 20 segments: a signal, not a benchmark.
- Age and recording conditions are mixed up: these are 2022 village field recordings (48 kHz stereo, room noise, others present), while the baseline is clean read speech.
- Our transliteration is a convention, not native-checked. The tolerant score removes spelling-only differences.
- **MacKenzie (1950s) is not scored.** The recordings have no time alignment, and the transcripts exist only in the scanned 1962 book, in phonetic notation. Matching segments would mean listening by ear.

## Reproduce

```bash
<venv python> -I engine/evals/asr/older-voices/cut_segments.py <unzipped Hewramî corpus> <segments dir>
<venv python> -I engine/evals/asr/older-voices/run.py <segments dir> engine/evals/asr/older-voices <scratch dir>   # from the main checkout root
python3 engine/evals/asr/score.py engine/evals/asr/older-voices/older-hawrami-whisper.json
python3 engine/evals/asr/older-voices/tolerant.py engine/evals/asr/older-voices/older-hawrami-whisper.json
```
