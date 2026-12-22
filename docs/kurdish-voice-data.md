# Kurdish voice data: what else is out there

**15 December 2026 · Web research only.** No audio or dataset was downloaded, no account made, no form sent, nobody contacted. Skill standard: `research`.

How to read it:

- **[V]** = I read it on the owner's page, its API, or the host's computed statistics. **[S]** = only a secondary source says it.
- "HF stats" = hours worked out from Hugging Face's own statistics (clip count × mean length).
- **Clean** = has transcripts, the licence is CC0 or CC BY, and I found no sign of scraped broadcasts. Only clean hours are counted. CC BY-SA, NC and ND are outside the challenge's licence list ([challenge-gaps.md](archive/challenge-gaps.md)).

## Summary

### Best usable sources, ranked

**Kurmanji (top need)**

1. **Common Voice 28.0 Kurmanji**: 81.99 validated hours, 717 speakers, CC0. We knew of it but do not train on it. It is by far the best answer to "many speakers". Needs the owner's Mozilla account.
2. **WOWA Northern Kurdish, Ankara** (new as a test set): 30 short spoken stories with 30 different speaker codes (20 M, 10 F), Latin script, CC BY 4.0, open, 300.9 MB. Hours not stated; the texts are only about 5,000 words, so expect well under an hour. **This is the best next step for testing unseen speakers**: today's unseen test has one speaker. The transcripts are already on the Mac; only the audio is missing.
3. **Kurmanji open audio (deng)**: raw CC BY and public-domain broadcasts, mostly without transcripts. Useful only with machine-made labels.

**Badini**: nothing clean. BKSTT (about 8 h, 3 narrators) is on request and research-only.

**Sorani**

1. **Common Voice 28.0 Sorani**: 136.88 validated hours, 2,077 speakers, CC0. Already planned. 10.5% of clips are from people in their sixties.
2. **KOSAR**: 260,571 clips, 496 speaker IDs, CC BY 4.0, gated. Already flagged. The card does not state hours or where the audio comes from.
3. **Studio sets, one speaker each**: Gigant KTTS 13.63 h (new), SoraniTTS 19 h, Melbourne 2.3 h. All CC BY 4.0. Little help for new speakers.

**Hawrami**

1. **Melbourne Hawrami TTS** (new): 5.25 h, CC BY 4.0, Arabic script, 1 male speaker from Tawella.
2. **Hewramî folktales** (new, September 2026): 31 stories, 4 speakers, time-aligned, CC BY 4.0, open, 3.27 GB. Hours and ages not stated.
3. **Common Voice Spontaneous, Gorani** (new): 11.19 h, 19 speakers, CC0, but only 0.37 h has validated transcripts. 45.8% of clips are from people in their forties, 14.3% fifties, 9.3% seventies.

**Southern Kurdish**: no new clean source. The one good set, **Bestun** (about 30 h, 208 speakers), is CC BY-NC-ND. Asking its authors for another licence is the only quick way forward.

### New clean transcribed hours

"New" means not used for training today, even if we already knew about it.

| Variety | Sum | Total | Many speakers? |
| --- | --- | ---: | --- |
| Kurmanji | Common Voice 81.99 | **81.99 h** + Ankara (hours not stated) | Yes, 717 |
| Badini | none | **0 h** | – |
| Sorani | Common Voice 136.88 + SoraniTTS 19 + Gigant 13.63 + Melbourne 2.30 | **171.81 h** | Yes for 136.88 h; the other 34.93 h is 3 speakers |
| Hawrami | Melbourne 5.25 + Gorani validated 0.37 | **5.62 h** + folktales (hours not stated) | No |
| Southern | none | **0 h** | – |

- **Keep Common Voice dev and test out of training.** That removes about 10.9 h of Kurmanji (9,320 clips × 4.217 s), leaving about **71 h**, and 12.4 h of Sorani (10,910 × 4.102 s), leaving about **124 h**. Also dropping any clip that shares a speaker or sentence with them lowers this further.
- **Not counted:** KOSAR (hours and origin not stated; the repo's "about 300 h" is our own estimate), Zainab 28.89 h (cut from broadcasts), the 1,683 h Halabja set (origin not stated), OpenBibleTTS (about 85 h, share-alike).
- **For scale, what we train on now** (HF stats): Kurmanji 13.8 h, Southern 7.0 h, Hawrami 18.4 + 3.9 h, Sorani 10.46 h.

### What is still missing

- **Southern Kurdish and Badini** have no clean new training speech.
- **Speaker variety in Southern and Hawrami is thin.** In DOLMA train, one speaker has 3,918 of 5,912 Southern clips, and one has 7,136 of 10,166 Hawrami clips [V, HF stats].
- **Older Kurmanji speakers:** in Common Voice Kurmanji, 4.0% of clips are from people in their fifties and 0.06% sixties; 43.2% give no age [V].
- **Women:** 8.4% of Kurmanji and 5.0% of Sorani Common Voice clips are marked female [V].

### Three warnings for our own tests

1. **FLEURS-Kobani is not a test of unseen speakers.** 33 of the 34 speaker IDs in its test split are also in train [V, HF stats]. This agrees with our own note that 13.2% may be too kind. (The [paper](https://arxiv.org/html/2603.29892v1) says 31 speakers; the data has 44 IDs.)
2. **Do not use KMR-Tatoeba as an unseen test.** All 30 of its speaker IDs match FLEURS-Kobani IDs (first 16 characters, [V]). Its card also warns that sentences overlap with Common Voice.
3. **Common Voice would leak into our regional tests.** Our Mêrdîn, Qersî and Badini fixtures come from Common Voice repacks. Remove those speakers and sentences before training.

### What the owner must do

| Step | Why |
| --- | --- |
| Log in to Mozilla Data Collective and accept its terms | Common Voice (Kurmanji, Sorani, Gorani), both Melbourne sets |
| Decide if a private Kaggle upload is allowed | The [terms](https://mozilladatacollective.com/terms) ban "hosting, storing or making the Dataset available on any platform" other than theirs, unless the dataset's licence allows it. Our training README plans exactly such an upload. Ask Mozilla, or fetch it inside the session if their terms allow. |
| Log in to Hugging Face and accept terms | KOSAR (manual approval), Badini spontaneous parts 1 and 2 |
| Contact someone | Bestun (other licence), BKSTT (access), Badini Duhok sets (licence) |
| Approve a download, no account | WOWA Ankara audio 300.9 MB; Hewramî folktales 3.27 GB |

**Suggested order:** WOWA Ankara first (small, open, fixes the one-speaker test), then Common Voice Kurmanji, then the Hawrami sets.

## Full table

"Used?" says whether the project already has it. "Known" = noted in the repo but not used.

### Kurmanji and Badini

| Source | Hours | Speakers | Transcripts, script | Licence | Access | Used? |
| --- | --- | --- | --- | --- | --- | --- |
| [Common Voice 28.0 Kurmanji](https://mozilladatacollective.com/datasets/cmxnw5hwm00dv06mnlj9tcvpp) ([stats](https://github.com/common-voice/cv-dataset/blob/main/datasets/scripted-speech/cv-corpus-28.0-2026-12-04.json)) | 119.02 total, 81.99 validated [V] | 717 [V] | Yes, Latin | "CC0-1.0"; no re-hosting, no identifying or cloning speakers [V] | Login, terms | Known (v25); small repacks used in tests |
| [WOWA, Ankara set](https://fd-repo.uni-bamberg.de/records/gyws0-g4218) | Not stated | 30 codes, 20 M / 10 F (from the PDFs we hold); ages not stated; recorded 2018 [S] | Yes, Latin, with pauses and fillers marked | "cc-by-4.0" [V] | Open | PDFs on disk, audio not |
| WOWA, Muş set (same record) | 0.53 (32.1 min, measured) | One narrator in A; B not stated | Yes; B's PDF does not match its audio | CC BY 4.0 [V] | Open | **Yes** (A is our unseen test) |
| WOWA, Lachin set (same record) | No audio file listed [V] | Not stated | PDF | CC BY 4.0 [V] | Open | PDF on disk |
| [Multi-CAST Northern Kurdish](https://zenodo.org/records/14859603) | 1.2 [S, deng list] | 2: M about 50, F about 60 [S] | Yes, Latin | "cc-by-4.0" [V] | Open | Audio on disk; annotations are in this separate record |
| [FLEURS-Kobani](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs) | 18.4 [V] | 31 per paper, 44 IDs in data [V] | Yes, Latin | None on card; paper: "CC BY 4.0" [V] | Open | **Yes** |
| [KMR-Tatoeba](https://huggingface.co/datasets/aranemini/kmr-tatoeba) | 0.44 [V] | 30, all in Kobani [V] | Yes, Latin | "cc-by-4.0" [V] | Open | No; leaks |
| [Multidialect benchmark, kmr](https://huggingface.co/datasets/aranemini/kurdish-multidialect-asr-benchmark) | 1.34 [V] | 14 labels, some are spelling variants [V] | Yes, Latin; about 110 sentences | Not stated | Open | Known |
| [Kurmanji open audio (deng)](https://huggingface.co/datasets/deng-kurdi/kurmanji-open-audio) | Not stated on the card. Project's [source list](https://github.com/marmarok/deng/blob/HEAD/cavkani/cavkaniyen-vekiri.csv) estimates, per whole channel: Orient 872.7, VOA video 879.8, Avesta 73.3, Nezir Turga 35.4, Banga Heq 20.6 | Not stated | Audio only; some human subtitles | "cc-by-3.0", VOA "public domain", as each uploader marked it [V] | Open, about 49 GB | Known |
| VOA Kurdish radio archive (same list) | about 1,021.8 [S] | Not stated | Audio only | VOA's terms: material produced "exclusively" by VOA is public domain; agency clips are not [S] | Open website | No |
| [LIDA Stories](https://lidastories.net/uk/stories/kmr/) | about 0.5 [S] | 1 reader [S] | 30 stories, Latin [V] | Site footer: CC BY 4.0 [V] | Open | No |
| [Balaxan](https://lindat.mff.cuni.cz/repository/items/ca03a45a-b0ef-4910-acce-d096dd648b99) | Not stated; 58 utterances [V] | Not stated | Yes, Latin and English | "CC BY 4.0" [V] | Open | No; tiny |
| [Northern Kurdish raw audio](https://huggingface.co/datasets/aranemini/northern-kurdish-raw-audio) and [pseudolabels](https://huggingface.co/datasets/aranemini/northern-kurdish-pseudolabel) | over 2,000 / about 2,000 [V] | Not stated | None / machine-made | None. **Rudaw and Sterk TV**; rights stay with owners | Open | Raw: known |
| [kmr-bible](https://huggingface.co/datasets/cpalenmichel/kmr-bible) (copy: farukclk/kmr_bible_splits) | 22.9 [V] | Not stated | Yes | Not stated; origin not stated | Open | No |
| [kmr_ebook](https://huggingface.co/datasets/farukclk/kmr_ebook) | 7.2 [V] | Not stated | Yes | Not stated; origin not stated | Open | No |
| [IARPA Babel Kurmanji, LDC2017S22](https://catalog.ldc.upenn.edu/LDC2017S22) | about 203, phone calls [S] | Count not found; ages 16–70 [S] | Yes | LDC agreements; fee not found | Paid | Known |
| [KASET, LDC2024S01](https://catalog.ldc.upenn.edu/LDC2024S01) (Kurmanji + Sorani) | about 147; about 60 transcribed [S] | Not found | Partly | LDC agreement; fee for non-members [S] | Paid | Known |
| [BKSTT Badini](https://zenodo.org/records/24967512) | about 8 [V] | 3 of 6 narrators [V] | Yes, children's stories; Arabic script | "research use only. Redistribution … not permitted" [V] | Contact (University of Kurdistan Hewlêr) | No |
| [Badini ASR benchmark](https://huggingface.co/datasets/BadiniSpeechNLP/badini-asr-benchmark) | 3.0 [V]; paper says 2 h 46 min | 5 [V] | Yes, Arabic | None on card; [paper](https://aclanthology.org/2026.dialres-1.11/): CC BY-NC-ND 4.0 | Open | Known |
| [FLEURS-Badini](https://huggingface.co/datasets/BadiniSpeechNLP/fleurs-badini) | 5.8 [V] | 17 [V] | Yes, Arabic | "cc-by-nc-nd-4.0" [V] | Open | Known, excluded |
| Badini spontaneous [part 1](https://huggingface.co/datasets/BadiniSpeechNLP/badini-spontaneous-asr-part1), [part 2](https://huggingface.co/datasets/BadiniSpeechNLP/badini-spontaneous-asr-part2) | Not stated | Not stated | Text column listed | Not stated | Login, terms | No |
| Common Voice Badini ([1](https://huggingface.co/datasets/BadiniSpeechNLP/commonvoicebadini), [2](https://huggingface.co/datasets/aranemini/commonvoicebadini)) | Text for Common Voice clips, not new audio | Same people | Arabic | **Conflict:** CC BY 4.0, CC0, and NC-ND in the paper | Open | Known |
| [Manchester dialect samples](https://kurdish.humanities.manchester.ac.uk/general-information/) | Samples of about 5 min [V] | Not stated | Yes, linguistic Latin | Not found; repo notes say © 2016 | Listen online | Known |
| [Yezidi oral tradition, OSA archive](https://catalog-legacy.osaarchivum.org/catalog/osa:3b368149-53c5-4c06-8c78-5e1e186675a0) | Not stated | Not stated | Not confirmed | Varies, e.g. "Rights Reserved - Free Access" [S] | Online | No; many are sung laments |

### Sorani

| Source | Hours | Speakers | Transcripts, script | Licence | Access | Used? |
| --- | --- | --- | --- | --- | --- | --- |
| [Common Voice 28.0 Sorani](https://mozilladatacollective.com/datasets/cmxnw6w8100e106mn1gyvz32j) | 196.69 total, 136.88 validated [V] | 2,077 [V] | Yes, Arabic | "CC0-1.0", same limits as Kurmanji [V] | Login, terms | Known |
| [KOSAR](https://huggingface.co/datasets/aranemini/kosar) | Not stated; 260,571 clips, 80.3 GB [V] | 496 IDs [V] | Yes, Arabic; 136,285 clips checked by people, the rest by machine [V] | "cc-by-4.0" [V] | Login, manual approval | Known |
| [Gigant KTTS](https://data.mendeley.com/datasets/zhnvwsd7hs) | 13.63 [V] | 1 M, studio [V] | Yes | "CC BY 4.0" [V] | Open | No |
| [SoraniTTS v6](https://data.mendeley.com/datasets/jmtn248cc9) | about 19 [V] | 1 M, studio [V] | Yes | "CC BY 4.0" [V] | Open | Known |
| [Melbourne Central Kurdish TTS](https://mozilladatacollective.com/datasets/cmj77njd701ljmb07m97pw1p3) | 2.30 [V] | 1 M, Mariwan [V] | Yes, Arabic | "CC-BY-4.0"; no deceptive cloning [V] | Login, terms | Known |
| [Zainab](https://data.mendeley.com/datasets/75vzr9vpg4) | 28.89 [V] | Not stated | Yes, by hand | "CC BY 4.0" [V], but "taken from real Kurdish broadcasts" | Open | Known |
| [Halabja sound dataset](https://data.mendeley.com/datasets/gft65z43hs) ([audio part 1](https://zenodo.org/records/12711004)) | 1,683 [V] | Not stated; teens to fifties [V] | Yes, CSV/TSV; method not stated | "CC BY 4.0" [V]; **audio origin not stated** | Open, over 100 GB | Known |
| [OpenBibleTTS, Central Kurdish](https://huggingface.co/datasets/multilingual-tts/open-bible) | about 85 (30,565 × 10.05 s; mean from a partial sample) | 1 label in the sample [V] | Yes, Arabic | "cc-by-sa-4.0", **share-alike** [V] | Open | No |
| [TTS4All](https://huggingface.co/datasets/aranemini/central-kurdish-tts4all) | 35.3 [V] | 3 [V] | Yes | "cc-by-nc-nd-4.0" [V]; "giganet" part (13 h 35 min) looks like Gigant | Open | No |
| [WorldSpeech ckb](https://huggingface.co/datasets/disco-eth/WorldSpeech) | 33.5 train [V] | Not stated | Yes | "cc-by-nc-4.0" [V]; Kurdistan Parliament YouTube | Open | No |
| [KurFemTTS](https://data.mendeley.com/datasets/ynhh724ysk) | 10 [V] | 1 F, studio [V] | Yes | "CC BY-NC-ND 4.0" [V] | Open | No |
| [Speaker identification corpus](https://data.mendeley.com/datasets/7rv22xjmdx) | about 24 (86,505 × 1 s) | 200; 62 aged 41–60, 3 over 60 [V] | **None** | "CC BY 4.0" [V] | Open | No; usable as noise or babble only |
| [yt-ckb](https://huggingface.co/datasets/razhan/yt-ckb) | Not stated; 775,172 clips [V] | None given | Automatic | None; **YouTube**, "not a licence grant" [V] | Open | No |
| [Audiobooks](https://huggingface.co/datasets/aranemini/central-kurdish-audiobook-raw), [pseudolabels](https://huggingface.co/datasets/aranemini/central-kurdish-pseudolabel) | about 4,300; about 3,200 [V] | Not stated | None; machine-made | None / "unknown"; **third-party audiobooks** | Open | No |
| [Ranj Sangawi](https://huggingface.co/datasets/farmanOthman/kurdish-voice-dataset) | 166 [V] | 1 M, TV host | Yes | "cc-by-nc-4.0" [V]; **Rudaw TV** | Open | Known |
| [BD-4SK-ASR](https://github.com/KurdishBLARK/BD-4SK-ASR) | Not stated | Not stated | Yes | "CC BY-NC-SA 4.0" [V] | Open | Known |
| AsoSoft/[Jira](https://arxiv.org/abs/2102.07412) | 43.68 [S] | 516 in the Telegram part [S] | Yes | None found | Not found | Known |
| [asr-ckb-v2](https://huggingface.co/datasets/PawanKrd/asr-ckb-v2), [asr_ckb](https://huggingface.co/datasets/Karzan/asr_ckb) | Not stated; 216,864 and 39,352 clips [V] | Not stated | Yes | Not stated | Login, manual approval | No |

FLEURS Sorani, WOWA Sanandaj (66.9 min) and MacKenzie are already in use or on disk; see `.scratch/test-audio/sources.md`.

### Southern Kurdish and Laki

| Source | Hours | Speakers | Transcripts, script | Licence | Access | Used? |
| --- | --- | --- | --- | --- | --- | --- |
| [Bestun](https://huggingface.co/datasets/aranemini/southern-kurdish-asr) | about 30 + 1.45 test [V] | 208 (ages 18–49) + 8 [V] | Yes, Arabic | "CC BY-NC-ND 4.0" [V] | Open | Known, excluded |
| [Multidialect benchmark, sdh](https://huggingface.co/datasets/aranemini/kurdish-multidialect-asr-benchmark) | 1.45 [V] | 8 [V] | Yes, Arabic | Not stated; same size as **Bestun's test set** (773 clips, 8 speakers) | Open | Known |
| [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) Southern; Laki | 7.0 + 0.9 test; Laki 0.9 train [V] | 14 in train; Laki 5 [V] | Yes, Arabic | "cc-by-4.0" [V] | Open | **Southern yes**; Laki test only |
| [WOWA Bijar](https://fd-repo.uni-bamberg.de/records/gyws0-g4218) | 1.02 (61.1 min, measured) | Not stated | PDF, linguistic Latin | "cc-by-4.0" [V] | Open | On disk |
| [Laki of Harsin](https://fd-repo.uni-bamberg.de/records/53x0k-zxv69) | Not stated | Not stated | PDF | "cc-by-4.0" [V] | Open | On disk |
| [Raw audio](https://huggingface.co/datasets/aranemini/southern-kurdish-raw-audio), [pseudolabels](https://huggingface.co/datasets/aranemini/southern-kurdish-pseudolabel) | about 170; pseudolabels not stated (143,268 clips) [V] | Not stated | None; machine-made by its name (no card) | None; **Aryen TV, Kurd Channel** | Open | Raw: known |

### Hawrami / Gorani

| Source | Hours | Speakers | Transcripts, script | Licence | Access | Used? |
| --- | --- | --- | --- | --- | --- | --- |
| [Melbourne Hawrami TTS](https://mozilladatacollective.com/datasets/cml0wtouz026wno075aq7v201) | 5.25 [V] | 1 M, Tawella [V] | Yes, Arabic, 3 spelling variants | "CC-BY-4.0"; no deceptive cloning [V] | Login, terms | No |
| [Hewramî folktales](https://zenodo.org/records/22945735) | Not stated; 31 stories, 3.27 GB [V] | 4 [V]; ages not stated | Yes, time-aligned; script not stated | "cc-by-4.0" [V] | Open | No |
| [Common Voice Spontaneous 6.0, Gorani](https://mozilladatacollective.com/datasets/cmxnwrqbs00er07o0o05085kh) | 11.19; 0.37 validated [V] | 19 [V] | 27 of 421 clips [V]; script not stated | "CC0-1.0"; no re-hosting [V] | Login, terms | No |
| [Hewramî narratives](https://zenodo.org/records/15419952) | 1.6 (96.3 min, measured) | 5, all over 60 [V] | Yes, time-aligned PDF | "cc-by-4.0" [V] | Open | On disk. The folktales record continues it; speakers may overlap |
| DOLMA Hawrami; [hawrami_speech](https://huggingface.co/datasets/razhan/hawrami_speech) | 18.4 + 1.9 test; 3.89 + 0.16 test [V] | 17 in train; 102 [V] | Yes, Arabic | "cc-by-4.0" [V] | Open | **Yes** |
| [WOWA Gawraju](https://fd-repo.uni-bamberg.de/records/gyws0-g4218) | 1.41 (84.5 min, measured) | Not stated | PDF, linguistic Latin | "cc-by-4.0" [V] | Open | On disk |
| [Hawrami raw audio](https://huggingface.co/datasets/aranemini/hawrami-kurdish-raw-audio) | about 500 [V] | Not stated | None | None; **Sterk TV** | Open | Known |
| [Halabja dialect set](https://data.mendeley.com/datasets/srkp2j4v93) (Sorani, Badini, Hawrami) | 1.7 in 1-second clips [V] | Not stated | None | "CC BY 4.0" [V], but **TV recordings** | Open | No; dialect detection only |

## Repacks: not new voices

- **Common Voice again:** atenax/kmr_tts (v24, 56,499 clips), SECT19N/kurdish-cv24-ckb-kmr (v24), commonvoice22_sidon, fsicoli and other `common_voice_*` copies. farukclk/kmr_cv_splits and computeram/commonvoice-kmr look the same by name and columns.
- **FLEURS again:** the many `*/fleurs*` copies on Hugging Face, belebele-fleurs, sib-fleurs, fleurs-lance, central-kurdish-fleurs-revised. Their Sorani clips are in our tests.
- **Gigant again:** TTS4ALL/Kurdish_TTS has the same 6,078 clips count.

## Searched, and what I could not verify

- **LDC's catalogue was down for maintenance.** The Babel and KASET figures come from search results that quote it. No fee was found.
- **KOSAR:** hours, audio origin and the exact terms are hidden or not stated. It may overlap with other Sorani sets.
- **Hidden behind gates:** both Badini spontaneous sets, asr-ckb-v2, asr_ckb. [AAdonis/WS2](https://huggingface.co/datasets/AAdonis/WS2) lists ckb but is closed until its paper is published.
- **BKSTT numbers disagree:** Zenodo says 19,193 segments is about 8 h from 3 narrators; the [paper](https://arxiv.org/html/2508.09957v1) gives the same count for nearly 15 h from 6.
- **Hours not stated:** WOWA Ankara, the folktales, Laki of Harsin.
- **Halabja 1,683 h:** no page says how it was recorded or transcribed. Ask before using.
- **Searched by name, no Kurdish speech found:** [OpenSLR](https://www.openslr.org/resources.php) list, Meta's [omnilingual-asr-corpus](https://huggingface.co/datasets/facebook/omnilingual-asr-corpus) folder list. [YODAS2 (sidon)](https://huggingface.co/datasets/sarulab-speech/yodas2_sidon) has 59 `ku` rows from YouTube.
- **Kaggle:** three name searches found only synthetic-voice detection sets for Sorani speech (KSTTS, KSVC and similar). Not checked further.
- **Pangloss** lists one Central Kurdish recording with one annotation; its page blocked me. **ELRA's** search page returned an error. **OLAC and PARADISEC** lookups returned nothing readable, and web searches for **ELAR** showed no Kurdish deposit. These four are **not ruled out**.
- **Lang\*Reg** ([Zenodo](https://zenodo.org/records/13889198)) has Kurdish conversations, CC BY-NC-ND 3.0; the variety and whether audio is included were not confirmed. The [RUEG Kurmanji subcorpus](https://zenodo.org/records/10810768) (CC0) is 2 MB; I did not open it.
- **Not searched in depth:** MMS-ulab (non-commercial) and Global Recordings Network (licence unclear).

## Kurmanji without a Mozilla account (added 15 December 2026)

Mozilla's current site forbids storing its data on another platform, so a private Kaggle dataset is out. Checked instead, reading only metadata and a few subtitle files:

| Source | What we found | Verdict |
| --- | --- | --- |
| [Common Voice 15 copy on Hugging Face](https://huggingface.co/datasets/fsicoli/common_voice_15_0) | Validated: 52,890 clips, 62.1 h, 465 speakers, one 1.08 GB file. About 53 h after removing dev (4.3 h) and test (4.5 h). Open, no login. The card gives CC-0 / public domain | **Best option.** It is still Mozilla's data, from an older release, re-posted by a third party |
| [VOA in the deng set](https://huggingface.co/datasets/deng-kurdi/kurmanji-open-audio) | 983 videos (75 h) have "human subtitles", but in all 9 we sampled they are on-screen headlines, not transcripts | **Not usable as transcripts.** Over 2,100 h of audio in the whole set could be machine-labelled later |

- VOA's [terms](https://www.voanews.com/p/5338.html): material "produced exclusively by the Voice of America is in the public domain"; AP, AFP and Reuters clips inside it are not.
- Our Kurmanji model may already have seen Common Voice; its maker does not publish the training data. So the gain is uncertain. Test any new model on [WOWA Ankara](../engine/evals/asr/results/2026-12-15-kurmanji-ankara.md), and keep our Common Voice fixtures out of training.
