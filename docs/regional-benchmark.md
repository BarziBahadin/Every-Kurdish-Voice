# Southern Kurdish, Badini and Bakur on iPhone

**13 December 2026 · iPhone 17 Pro Max · iOS 27.2.1 · Every Kurdish Voice 0.1.0 (1)**

Choose **Southern Kurdish** to use Whisper Small ME Q5_1. Choose **Kurmanji (Badini, Bakur)** to use the existing Kurmanji Whisper Small Q5_1. Each file is 190 MB. The models work locally. Selection is manual.

## Installed build

All 106 transcripts matched the comparison runs exactly. The existing Hawrami comparison clip and Sorani fixture also reproduced their saved transcripts. Peak process footprint across the complete run was 0.48 GiB. These are timings from the app's normal file transcription path. The screen must stay active for sustained testing.

| Set | Clips | CER | WER | Median | p95 | Longest |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Southern Kurdish | 73 | 14.07% | 43.70% | 1.13 s | 1.59 s | 13.36 s |
| Badini | 13 | 0.73% | 4.40% | 1.00 s | 1.12 s | 1.12 s |
| Bakur · Mêrdîn and Qersî | 20 | 0.56% | 1.96% | 0.94 s | 1.03 s | 1.03 s |

The Southern model made 253 word edits across 579 reference words. Expect to correct transcripts. The Badini and Bakur samples are too narrow to forecast general performance. In the Kurmanji screening run, all four Badini edits came from one clip, including splitting “Jûpîter” into two words. The Mêrdîn contributor had one error in 48 words (2.08%). The Qersî contributor had one in 54 (1.85%).

## Why this Southern model

The three leading configurations used the same 73 recordings with the same fixed decoder token. The 190 MB version improved on the 82 MB model by 47 word edits. The 264 MB file saved three more edits while increasing median latency and storage. We chose 190 MB for this phone. This is a development choice, subject to review with new speakers.

| Whisper ME | Size | CER | WER | Median | p95 | Longest |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Base Q8_0 | 82 MB | 15.53% | 51.81% | 0.35 s | 0.50 s | 1.36 s |
| Small Q5_1 | 190 MB | 14.07% | 43.70% | 0.96 s | 1.41 s | 11.51 s |
| Small Q8_0 | 264 MB | 14.03% | 43.18% | 1.10 s | 1.64 s | 9.31 s |

Disabling temperature fallback on the 190 MB model caused repeated phrases on clips 1019 and 1055. WER rose to 45.42%. The installed build restores normal retries. They can take several seconds on difficult input. The rejected run had a foreground interruption on clip 1003 and is excluded from the installed timings. Review both clips against the source audio.

## What the regional names mean

Use **Kurmanji (Badini, Bakur)** for Latin-script dictation. Badini is a regional variety of Kurmanji. “Bakur” here means Kurmanji spoken in northern Kurdistan, where speech varies by region. We use the contributors’ own accent labels as narrow proxies. They establish neither a speaker's present location nor broad coverage. See [Öpengin and Haig on regional Kurmanji](https://kurdishstudies.net/menu-script/index.php/KS/article/view/62) and the [Badini model card](https://huggingface.co/computeram/badini-w2v-bert-normalized).

The existing [Kurmanji Whisper Small](https://huggingface.co/samil24/whisper-small-kurmanji-v10/tree/01ca81023ffb9b2d9133a00129c76fa4f5c4e409) won on both regional sets. Both use the same 190 MB file as [Kobani](kurmanji-benchmark.md). The Badini Wav2Vec2-BERT checkpoint targets Arabic-script output. It was excluded from this Latin-script comparison. There is no automatic dialect selection.

## Recordings and overlap

- **Badini** uses 13 Badinî clips from one contributor in the test split, 48.13 seconds total. **Bakur** uses 10 Mêrdîn and 10 Qersî clips from two contributors in the validation split, 74.88 seconds total. These are read prompts. Even a correct transcription of a prompt does not show that an engine understands spontaneous dialect vocabulary.
- We matched [Common Voice KMR audio](https://huggingface.co/datasets/computeram/commonvoice-kmr/tree/09a6718fb7457e540d00a8074144f852d03b6409/data) to the [validated Latin references](https://huggingface.co/datasets/SECT19N/Preprocessed-CVS-24-KMR/tree/3d09061b5b0b1840aba46a5afad1f106b7b7d225) by filename stem, client ID and accent. We took the first eligible distinct prompts per label, skipping exact repeats from the Kobani development set. The audio mirror's transliterated text was unused. We found no matching contributor IDs, clip IDs, normalized prompts or exact encoded audio hashes in this mirror's 2,994 training rows. The model's actual training data may differ. [Amedcj](https://huggingface.co/amedcj/whisper-kurmanji) explicitly reports training on Common Voice. Treat unusually low error rates with caution.
- **Southern Kurdish** uses 73 [DOLMA-speech test recordings](https://huggingface.co/datasets/razhan/DOLMA-speech/tree/43d6ebcb40d354dc2e152355b61f8882584ae19b/southern_kurdish), 341.78 seconds in all. We skipped the three earlier preview rows, took distinct prompts in round-robin order across eight speaker IDs and continued the same order for the additional 53. All eight IDs appear in the 5,912 training rows. Clip IDs, normalized prompts and encoded audio hashes had no matches there. IDs do not independently verify speaker identity.
- **Mismatched references.** The [AI listening review](../.scratch/ovanya/review.md) identified mismatches in sample 1019 (DOLMA 4101) and sample 1055 (11243). Both recordings contain a short comment about the language. The original results retain both errors. Exclude those pairs from future scoring.

These public recordings were converted to mono 16 kHz PCM16. Source IDs, row numbers, WAV hashes, anonymized speaker numbers, references, predictions and latency are in the [device report](../.scratch/offline-whisper/regions-iphone.json). Keep these clips out of any independent release score.

## Method

All speech recognition ran serially on the owner's iPhone 17 Pro Max using a signed Debug build, with public WAV files and the microphone off. Earlier disconnected or restarted runs are excluded. Network settings were not reconfirmed for these runs. The models use local files. Timings include local WAV reading and recognition, exclude audio capture and UI rendering, and include the first call in each run. Runs occurred sequentially, so cache and thermal conditions may differ.

Whisper used whisper.cpp 1.7.5, Metal, greedy decoding, two threads, no translation and no previous context. The app loads Whisper anew per file. [Meta CTC v2](archive/week-two-review.md) used the existing FP16 CPU implementation. The token labels are internal Whisper controls. Automatic decoding chose `nl` for 33 of 40 Southern Kurdish decodes across the two multilingual runs, which motivated testing that fixed token. The requested output is Arabic-based Southern Kurdish.

Error rates use corpus edit distance divided by total reference units, counting Unicode code points including spaces for character error rate (CER) and space-separated words for word error rate (WER). Both sides use NFC, punctuation removal and collapsed whitespace. Case and script are preserved. Repetition can push rates past 100%. The 95th percentile uses nearest rank.

## Screening results

The first 20 Southern Kurdish clips were shared across all candidates. The finalists continued on another 53. The same 13 Badini and 20 Bakur clips were used for the two Kurmanji checkpoints and Meta. Timing includes any interruptions within a completed run.

| Group | Model | Token | Clips | CER | WER | Median | p95 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Badini | Samil Small Q5_1 | tr | 13 | 0.73% | 4.40% | 0.54 s | 0.67 s |
| Badini | Meta CTC FP16 | — | 13 | 14.08% | 62.64% | 0.76 s | 1.25 s |
| Badini | Amedcj Small Q5_1 | auto | 13 | 95.15% | 138.46% | 1.17 s | 9.96 s |
| Badini | Amedcj Small Q5_1 | en | 13 | 107.52% | 149.45% | 0.79 s | 39.39 s |
| Bakur | Samil Small Q5_1 | tr | 20 | 0.56% | 1.96% | 0.54 s | 0.59 s |
| Bakur | Meta CTC FP16 | — | 20 | 10.43% | 48.04% | 0.82 s | 1.40 s |
| Bakur | Amedcj Small Q5_1 | auto | 20 | 127.00% | 183.33% | 1.23 s | 9.37 s |
| Southern | Small ME Q8_0 | nl | 20 | 19.25% | 47.13% | 1.15 s | 1.45 s |
| Southern | Small ME Q5_1 | nl | 20 | 19.38% | 49.68% | 0.79 s | 1.07 s |
| Southern | Base ME Q8_0 | nl | 20 | 20.05% | 52.87% | 0.22 s | 0.29 s |
| Southern | Base ME FP16 | nl | 20 | 20.05% | 52.87% | 0.27 s | 0.36 s |
| Southern | Small ME Q5_1 | auto | 20 | 21.53% | 54.78% | 1.34 s | 3.96 s |
| Southern | Base ME Q5_1 | auto | 20 | 21.40% | 55.41% | 0.44 s | 0.54 s |
| Southern | Base ME Q5_1 | nl | 20 | 21.67% | 56.05% | 0.21 s | 0.29 s |
| Southern | Base ME FP16 | fa | 20 | 24.36% | 59.87% | 0.30 s | 0.42 s |
| Southern | Base ME Q8_0 | fa | 20 | 24.23% | 59.87% | 0.22 s | 0.35 s |
| Southern | Base ME Q5_1 | fa | 20 | 25.03% | 63.69% | 0.25 s | 0.33 s |
| Southern | Small ME Q8_0 | fa | 20 | 24.63% | 63.69% | 0.84 s | 2.19 s |
| Southern | Small ME Q5_1 | fa | 20 | 25.17% | 65.61% | 0.67 s | 2.77 s |
| Southern | Base SDH Q5_1 | fa | 20 | 28.40% | 71.34% | 0.23 s | 0.37 s |
| Southern | Base SDH FP16 | fa | 20 | 29.21% | 71.97% | 0.30 s | 0.42 s |
| Southern | Meta CTC FP16 | — | 20 | 55.45% | 88.54% | 1.01 s | 1.79 s |

The second Amedcj configuration completed Badini but was stopped during Bakur after seven returned transcripts. It often repeated phrases. That partial Bakur run is listed only in the raw results. The multilanguage Whisper candidates were [Base ME](https://huggingface.co/razhan/whisper-base-me) and [Small ME](https://huggingface.co/razhan/whisper-small-me). The specialist was [Base SDH](https://huggingface.co/razhan/whisper-base-sdh). All converted file hashes and pinned checkpoint revisions are in the device report.

## Repeat the selected configuration on the physical phone

1. Install the signed Debug build on the physical iPhone. Keep the existing [Kurmanji Q5_1](kurmanji-benchmark.md#reproduction-on-the-physical-phone) file as `Documents/kurmanji-q5_1.bin`.
2. Use [Whisper Small ME, pinned revision](https://huggingface.co/razhan/whisper-small-me/tree/29f66d85243f5ca2a52ba17b1045dcf5a24112c8), converted via GGML FP16 to Q5_1 with whisper.cpp 1.7.5. Copy it to `Documents/southern-q5_1.bin`. SHA-256 is `3a901e4a204f4eaf62392467f78922dfee7b2cee13e6eeae970a262ff80fbc8c`. Both weights are 190,085,504 bytes. Verify hashes before transfer because file size alone cannot distinguish the models.
3. Copy WAV files 1000–1019, 2000–2012 and 3000–3019 to `Documents/regional-dev` and files 1020–1072 to `Documents/regional-more`. The first digit identifies Southern Kurdish, Badini and Bakur respectively. These folders are only needed for the public-file check.
4. Launch with `--transcribe-regions` and keep the app visible. Check for 106 pairs of `EKV_SAMPLE_RESULT` and `EKV_DEVICE_METRICS` followed by `EKV_BATCH complete`. This Debug path selects the same models and invokes the same transcription code as dictation. Launch normally to leave the test. Live speech, background operation, automatic detection and other phone models remain outside this check.
