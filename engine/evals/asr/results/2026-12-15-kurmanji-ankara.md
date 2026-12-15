# Kurmanji on 30 speakers · 15 December 2026

| Set | Speakers | CER | WER |
| --- | ---: | ---: | ---: |
| FLEURS-Kobani test (read sentences; speakers also in its train split) | 20 | 13.23% | 45.75% |
| WOWA Muş A (one folk tale) | 1 | 22.79% | 63.29% |
| **WOWA Ankara (short spoken stories)** | **30** | **23.90%** (95% range over speakers 22.1% to 25.8%) | 61.50% |

Per speaker: median 24.8%, best 15.4%, worst 35.2%. Men 24.2% (20), women 23.2% (10). With hesitation sounds and cut-off words kept in the references: 27.11% CER, 63.61% WER.

- **Audio:** [WOWA corpus](https://fd-repo.uni-bamberg.de/records/gyws0-g4218), Northern Kurdish, Ankara, CC BY 4.0, transcripts collected by Kateryna Iefremenko. 30 recordings, 33.9 minutes, one speaker code each. Everyone describes a small traffic accident, so the vocabulary is narrow. Zip MD5 checked against the publisher's.
- **Model:** whisper-small-kurmanji-v10 q5_1 (SHA `0f3aee2a…`, the app's file), whisper.cpp greedy, `-l tr`, 2 threads, 18–28 s pieces, on the M1 Mac, not the iPhone.
- **Reference clean-up** was fixed before seeing any output: `kurmanji-ankara/make_set.py`. One hesitation, "imm", slipped through and was left in.
- **Pairing:** every recording scores 35% or better, so each WAV matches its PDF.
- **Limits:** we can't prove the speakers are unseen, because the model's training data is unpublished. The speech is spontaneous, so the gap to Kobani is not only about new speakers. Ages aren't stated.

## Reproduce

Unzip the Ankara PDFs (from `wowa__sources-pdf.zip`) and WAVs, run `make_set.py`, convert to 16 kHz mono with `afconvert`, cut with `kurmanji-unseen/cut.py`, decode with `whisper-cli -l tr -t 2 -bs 1 -bo 1 -nt -np`, join the pieces per recording, then run `score.py results/kurmanji-ankara-2026-12-15/outputs.json --check 23.90% 61.50%`.
