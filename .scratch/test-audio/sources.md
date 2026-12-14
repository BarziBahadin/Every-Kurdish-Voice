# Public Kurdish test audio

Research only, 14 Dec 2026. Nothing downloaded. Sizes from the Hugging Face, Zenodo and Bamberg fd-repo APIs on that day. Owner rule: test with Kurdish voices found online, not volunteers; older voices matter most.

Spot-checked by hand: the Hewramî Zenodo licence, size and speaker ages; the MacKenzie licence; the DOLMA licence; the FLEURS file sizes. The rest comes from a research agent's reading of the source pages. "Unverified" marks what it couldn't confirm.

## Top 10

| # | Source | Variety | Licence | Hours | Transcripts | Speakers / ages | Files to fetch | Size |
|---|---|---|---|---|---|---|---|---|
| 1 | [FLEURS ckb_iq](https://huggingface.co/datasets/google/fleurs/tree/main/data/ckb_iq) | Sorani | CC BY 4.0 | test 3.0 h (922 clips) | Arabic script | ages not stated | `data/ckb_iq/audio/test.tar.gz`, `data/ckb_iq/test.tsv` | 563.8 MB + 0.8 MB |
| 2 | [Hewramî narratives (Zenodo)](https://zenodo.org/records/15419952) | Hawrami | CC BY 4.0 | unverified | time-aligned PDF + ELAN, linguistic Latin (likely) | **5 speakers, all over 60** (4 M, 1 F), 2022 | `Corpus of Hewramî recordings.zip` | 930.9 MB |
| 3 | [MacKenzie tapes, 1950s Iraqi Kurdistan](https://fd-repo.uni-bamberg.de/records/byste-7j596) | Sorani, some **Badini** | CC BY 4.0 | about 1 h | in the bundled 1962 book (Latin) | oral history; ages not stated | 17 MP3s + `mackenzie_1962_complete.pdf` | about 250 MB + 32.6 MB |
| 4 | [WOWA corpus](https://fd-repo.uni-bamberg.de/records/gyws0-g4218) | Southern (Bijar), Sorani (Sanandaj), Gorani (Gawraju), Kurmanji (Muş) | CC BY 4.0 | unverified | PDF texts, linguistic Latin (likely) | spontaneous oral history; ages unverified | `wowa_iran_kurdish_southern+bijar__sources-wav.zip` 567.4 MB · `…central+sanandaj…` 121.2 MB · `wowa_iran_gorani_gawraju__sources-wav.zip` 363.0 MB · `…northern+mus…` 149.1 MB · `wowa__sources-pdf.zip` 155.6 MB | 1.36 GB |
| 5 | [FLEURS-Kobani](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs) | Kurmanji (Latin) | CC BY 4.0 per [paper](https://arxiv.org/abs/2603.29892); no tag on the card | 18.4 h total | Latin | 31 speakers (26 F, 5 M) | `data/test-00000-of-00002.parquet`, `data/test-00001-of-00002.parquet` | 464.4 MB |
| 6 | [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) | Southern, Hawrami, Laki | CC BY 4.0 | short clips (0.8–11 s) | Arabic script | gender only | `southern_kurdish/test-…parquet` 26.2 MB · `hawrami/test-…` 55.7 MB · `laki_kurdish/test-…` 10.8 MB | 92.7 MB |
| 7 | [hawrami_speech](https://huggingface.co/datasets/razhan/hawrami_speech) | Hawrami | CC BY 4.0 | test 0.16 h | Arabic script | 102 speakers; test shares speakers with train | `data/test-00000-of-00001.parquet` | 18.2 MB |
| 8 | [Common Voice 25.0 Kurmanji](https://datacollective.mozillafoundation.org/datasets/cmn2e7wkd01kimm070ofrk3ie) + [Badini spellings](https://huggingface.co/datasets/aranemini/commonvoicebadini) | Kurmanji (Badini spelling for some) | CC0; no re-hosting, no identifying speakers | about 104 h (70 h validated) | Latin; Arabic-script TSV | age field exists, numbers unverified | one archive (needs a Mozilla account) | 466.6 MB (unverified) |
| 9 | [Common Voice 25.0 Central Kurdish](https://datacollective.mozillafoundation.org/datasets/cmn2g9npx01g2o107hentahj9) | Sorani | CC0, same terms | 193 h (137 h validated), 2,005 speakers | Arabic script | age field exists, unverified | one archive (needs a Mozilla account) | 3.59 GB |
| 10 | [Multi-CAST Northern Kurdish](https://fd-repo.uni-bamberg.de/records/6sbd4-r0868) + [Laki of Harsin](https://fd-repo.uni-bamberg.de/records/53x0k-zxv69) | Kurmanji (Erzurum, Muş); Laki | CC BY 4.0 | small (3 + 7 narratives) | Kurmanji annotations separate; Laki PDF | 1 F, 1 M; ages unverified | `mc_nkurd__mp3.zip` 49.3 MB · `laki-harsin_audio-files.zip` 514.0 MB + `laki-harsin_all-texts.pdf` 1.4 MB | 564.7 MB |

Already used by the project: FLEURS ckb **dev** (to choose models, so not independent), Kobani validation, and DOLMA Southern and Hawrami test clips. The FLEURS **test** split is still unused, so it's a clean Sorani test.

## Download approval, one list

- **Batch A, no account needed, about 4.7 GB:** #1–7 and #10.
- **Batch B, about 4.1 GB:** #8 and #9. Each needs the owner's own Mozilla Data Collective sign-in, so the owner downloads it; an agent can't sign in.

Each file goes into its own empty folder under `.scratch/test-audio/` (git-ignored). Weights and audio are never committed.

## Older speakers

Confirmed only in #2: Hawrami, five speakers over 60. #3, #4 and #10 are oral history and tales, so they probably include older people, but ages aren't stated. FLEURS, DOLMA and Common Voice give no ages.

## Other sources (not recommended now)

- Non-commercial or no-derivatives licences, so excluded:
  - [Bestun Southern Kurdish](https://huggingface.co/datasets/aranemini/southern-kurdish-asr): CC BY-NC-ND.
  - [FLEURS-Badini](https://huggingface.co/datasets/BadiniSpeechNLP/fleurs-badini): CC BY-NC-ND.
  - [kurdish-voice-dataset](https://huggingface.co/datasets/farmanOthman/kurdish-voice-dataset): CC BY-NC.
- No licence stated:
  - [Kurdish multidialect benchmark](https://huggingface.co/datasets/aranemini/kurdish-multidialect-asr-benchmark): Sorani, Kurmanji and Southern on the same sentences.
  - [badini-asr-benchmark](https://huggingface.co/datasets/BadiniSpeechNLP/badini-asr-benchmark).
  - aranemini raw radio and TV audio for [Hawrami](https://huggingface.co/datasets/aranemini/hawrami-kurdish-raw-audio), [Southern](https://huggingface.co/datasets/aranemini/southern-kurdish-raw-audio), [Kurmanji](https://huggingface.co/datasets/aranemini/northern-kurdish-raw-audio) and [Sorani](https://huggingface.co/datasets/aranemini/central-kurdish-raw-audio), untranscribed.
- [deng-kurdi Kurmanji open audio](https://huggingface.co/datasets/deng-kurdi/kurmanji-open-audio): CC BY 3.0 and public-domain VOA broadcasts, about 49 GB, mostly untranscribed.
- [Mendeley Central Kurdish](https://data.mendeley.com/datasets/gft65z43hs/4): CC BY 4.0, said to be 1,683 h with speakers up to their fifties. Files and transcripts unverified.
- [Manchester Kurdish sound map](https://kurdish.humanities.manchester.ac.uk/kurdish-sound-samples-map/): 71 dialect clips (including 9 Bahdini) with transcripts, © 2016, no download.
- [Lingua Libre Kurmanji](https://commons.wikimedia.org/wiki/Category:Lingua_Libre_pronunciation-kmr): single words only.
- [Global Recordings Network](https://globalrecordings.net/en/language/hac): religious content, licence not found.
- LDC corpora (KASET, IARPA Babel Kurmanji): likely paid.

## Gaps

- No clearly licensed, sentence-level **Badini** test set. The only CC Badini audio is the 1950s MacKenzie tapes.
- The corpora with older speakers (#2–4, #10) use linguistic Latin transcription, not everyday Kurdish spelling. Scoring the app's output against them needs a re-spelled reference, or a listening check instead of CER.
- **Southern Kurdish:** only DOLMA's short read clips and WOWA Bijar.
