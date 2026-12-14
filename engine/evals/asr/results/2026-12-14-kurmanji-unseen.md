# Kurmanji on an unseen speaker · 14 December 2026

WBS 3.4.4. The Kurmanji challenge number (13.23% CER, FLEURS-Kobani test) may include speakers the model trained on: samil24/whisper-small-kurmanji-v10 publishes no training data, and Kobani's 34 test speakers are about all of its speakers. This is the honest check.

| Set | Audio | Speakers | CER | WER |
| --- | --- | ---: | ---: | ---: |
| Challenge (FLEURS-Kobani test, read sentences) | 100 clips | 20 | 13.23% | 45.75% |
| **Kurmanji-unseen, 28 s pieces (as the app decodes)** | 20 min, 52 pieces | 1 | **22.79%** | 63.29% |
| Kurmanji-unseen, whole file in one whisper.cpp run | 20 min | 1 | 48.51% | 76.46% |

Model: whisper-small-kurmanji-v10 q5_1 (SHA `0f3aee2a…`, the app's file), whisper.cpp greedy, `-l tr`, 2 threads, on the M1 Mac, not the iPhone. Scored with `score.py` (13,848 reference characters, 2,787 words).

## The set

- **Audio:** WOWA corpus, Northern Kurdish, Muş, recording A (Bamberg fd-repo, CC BY 4.0; `.scratch/test-audio/wowa/`, already on the Mac, nothing downloaded). One narrator tells a folk tale (Harûnê Reşît and his son Mihemed), recorded 2014. The same recordings are published as Multi-CAST Northern Kurdish (muserz).
- **Why unseen:** a 2014 field recording held only in a linguistics archive, with paragraph-style PDF transcripts and no timestamps. It is not in FLEURS-Kobani, Common Voice or any Hugging Face Kurmanji speech set we know of. We can't prove it, since the model's training data is unpublished.
- **List:** [`sets/kurmanji-unseen.tsv`](../sets/kurmanji-unseen.tsv), 207 numbered utterances. Built by [`kurmanji-unseen/make_set.py`](../kurmanji-unseen/make_set.py): the PDF font shifts every code point by 29, so the script decodes it, keeps the Kurmanji column and drops `[unclear]` marks.
- **Recording B dropped:** WAV B and PDF B are different stories. The audio is about a girl, a horse and a «dêyar»; the PDF is about the daughter of the «şahê perîyan». Only A is a checked pair.
- **Scoring:** there are no timestamps, so the whole recording is one scored item (total edits ÷ total reference characters, the usual rule).

## Reading the numbers

- **22.79% is the number to quote.** The app decodes one utterance of at most 30 s. [`kurmanji-unseen/cut.py`](../kurmanji-unseen/cut.py) cuts at the quietest 100 ms between 18 and 28 s, giving 52 pieces. Outputs: [`results/kurmanji-unseen-2026-12-14/`](kurmanji-unseen-2026-12-14/).
- The whole-file run drops about 30% of the speech (10k output characters vs 14k reference), so 48.51% is mostly whisper.cpp's long-form skipping, not the model.
- Unseen spontaneous speech is **about 1.7× the challenge error** (22.8% vs 13.2%). This is no longer far from Hawrami (18.4% fair-normalised); on honest data Kurmanji may be the weakest variety.
- **Not all of the gap is the speaker.** This is spontaneous storytelling, not read sentences, recorded in the field in Muş (a regional variety), with transcripts in WOWA's conventions (e.g. «Harunê» and «Harûnê» both appear). WER (63%) is inflated by word boundaries («di dinyayê da» vs «di dînîyayêda»).
- **Limits:** one speaker and one recording; Mac, not iPhone. Next: more WOWA Northern (Ankara texts have PDFs but no local audio) or Multi-CAST muserz02/03, whose audio is in `.scratch/test-audio/multicast-nkurd/` but whose transcripts are a separate, undownloaded record.

## Reproduce

```bash
# PDFs: unzip iran_kurdish_northern+mus/*_A.pdf from wowa__sources-pdf.zip; WAV A from the northern+mus zip
python3 -I engine/evals/asr/kurmanji-unseen/make_set.py wowa_iran_kurdish_northern+mus_A.pdf > engine/evals/asr/sets/kurmanji-unseen.tsv
afconvert -f WAVE -d LEI16@16000 -c 1 wowa_iran_kurdish_northern+mus_A.wav mus_A.16k.wav
python3 -I engine/evals/asr/kurmanji-unseen/cut.py mus_A.16k.wav chunks/
for f in chunks/*.wav; do whisper-cli -m q5_1.bin -l tr -t 2 -bs 1 -bo 1 -nt -np -f $f | tr '\n' ' '; echo; done > out.txt
python3 engine/evals/asr/kurmanji-unseen/results_json.py out.txt > outputs.json && python3 engine/evals/asr/score.py outputs.json
```
