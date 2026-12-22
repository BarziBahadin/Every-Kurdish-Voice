# Public Kurdish test audio (Batch A)

> **Deleted on 17 December 2026** to free disk space, with the owner's OK. This page says where to download each file again. Ask the owner first.

Downloaded 14 Dec 2026 from public pages, no accounts. Source list: [sources.md](sources.md), "Top 10", items #1–7 and #10. Every file matched the size and checksum (MD5 or SHA-256) given by its host's API. Each folder has a `SHA256SUMS`. This folder is git-ignored; keep the files (owner, 14 Dec 2026).

Total: 35 files, 4.27 GB downloaded; 4.7 GB on disk including the extracted FLEURS audio.

| Folder | Source and credit | Licence | Files | Size |
|---|---|---|---|---|
| `fleurs-ckb/` | Google, FLEURS (Conneau et al. 2022), `ckb_iq`, test split. https://huggingface.co/datasets/google/fleurs | CC BY 4.0 | `test.tar.gz` (extracted to `extracted/test/`, 922 WAV), `test.tsv` | 563.8 MB + 0.8 MB |
| `hewrami-zenodo/` | Corpus of Hewramî recordings, Zenodo record 15419952. https://zenodo.org/records/15419952 | CC BY 4.0 | `Corpus of Hewramî recordings.zip` | 930.9 MB |
| `mackenzie/` | D. N. MacKenzie, Kurdish recordings from 1950s Iraqi Kurdistan, and *Kurdish Dialect Studies* (1962), University of Bamberg fd-repo. https://fd-repo.uni-bamberg.de/records/byste-7j596 | CC BY 4.0 | 17 MP3s (`kurd_mackenz_1A`–`9A`), `mackenzie_1962_complete.pdf` | 251.1 MB + 32.6 MB |
| `wowa/` | WOWA corpus, University of Bamberg fd-repo. https://fd-repo.uni-bamberg.de/records/gyws0-g4218 | CC BY 4.0 | Southern (Bijar) 567.4 MB, Central (Sanandaj) 121.2 MB, Gorani (Gawraju) 363.0 MB, Northern (Muş) 149.1 MB, Northern (Ankara, added 2026-12-15) 300.9 MB WAV zips, `wowa__sources-pdf.zip` 155.6 MB | 1.66 GB |
| `fleurs-kobani/` | FLEURS-Kobani, Northern Kurdish (aranemini). https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs, paper https://arxiv.org/abs/2603.29892 | CC BY 4.0 per the paper; the dataset card has no licence tag | `test-00000-of-00002.parquet`, `test-00001-of-00002.parquet` | 464.5 MB |
| `dolma-speech/` | DOLMA-speech (razhan). https://huggingface.co/datasets/razhan/DOLMA-speech | CC BY 4.0 | test parquets for Southern, Hawrami, Laki (renamed `<dialect>_test-00000-of-00001.parquet`) | 92.8 MB |
| `hawrami-speech/` | hawrami_speech (razhan). https://huggingface.co/datasets/razhan/hawrami_speech | CC BY 4.0 | `test-00000-of-00001.parquet` | 18.2 MB |
| `multicast-nkurd/` | Multi-CAST Northern Kurdish, University of Bamberg fd-repo. https://fd-repo.uni-bamberg.de/records/6sbd4-r0868 | CC BY 4.0 | `mc_nkurd__mp3.zip` | 49.3 MB |
| `laki-harsin/` | Laki of Harsin corpus, University of Bamberg fd-repo. https://fd-repo.uni-bamberg.de/records/53x0k-zxv69 | CC BY 4.0 | `laki-harsin_audio-files.zip`, `laki-harsin_all-texts.pdf` | 514.0 MB + 1.4 MB |

CC BY 4.0 requires attribution: cite the source above in anything published that uses these files, and note any changes.

## Missing

- **Not fetched (Batch B):** Common Voice 25.0 Kurmanji and Central Kurdish (#8, #9). They need the owner's own Mozilla Data Collective sign-in.
- **Not fetched by choice:** WAV versions of MacKenzie and Multi-CAST (MP3 taken as listed), the other WOWA languages, `wowa__annotations.zip`, Laki corpus overview PDF, Multi-CAST annotations (a separate record).
- Zips other than FLEURS were not extracted.
- Not checked: speaker ages and hours for #2–4 and #10; see the source list.
