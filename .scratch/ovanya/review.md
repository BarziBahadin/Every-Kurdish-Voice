# Kurdish development audio review

**13 December 2026 · Roadmap step 3.** I listened to the seven flagged public clips and replayed the disputed phrases at reduced speed. I also checked the two bundled Hawrami examples for timing. These are AI listening judgments. No independent human sign-off has been recorded. Preserve the published references, raw predictions and original scores.

## Decisions by recording

| Public recording | What I hear | Decision |
| --- | --- | --- |
| Sorani [1532](../omniasr-evaluation/local/sorani-dev/10433190303413508291.wav) | سەد و هەشت and پەنجا و شەش mean 108 and 56. هەتا دوایی expands the abbreviation هتد. | Keep the reference. Count spoken number expansions separately from value errors. The phone's `1٨` loses the zero in 108. The older prediction preserves the value. |
| Sorani [1620](../omniasr-evaluation/local/sorani-dev/10718237189896345645.wav) | The passage about sugar contains a coconut phrase sounding close to جوێز هیندی, followed by a linking sound before جاڤایی. The precise spelling of the spoken form is uncertain. | Preserve گوێز هیندیی in the source. Flag pronunciation and word boundaries for follow-up. Avoid silently merging the words or replacing the reference. |
| Sorani [1655](../omniasr-evaluation/local/sorani-dev/1006257020025016188.wav) | The quiet ending gives the full year هەزار و نۆسەد و نەوەد و پێنج, 1995. | Keep ١٩٩٥. The older model kept only “five.” The phone's mixed digits `1٩٩5` preserve the value with a script inconsistency. |
| Sorani [1563](../omniasr-evaluation/local/sorani-dev/10623784092146445277.wav) | Affirmative پێشنیاری ئەوەیان کردووە, “they suggested.” The negative contrast نەوەک comes later in the sentence. | Keep the reference. The older prediction ناکردووە reverses polarity. The phone kept کردووە despite nearby spacing and spelling errors. |
| Sorani [1575](../omniasr-evaluation/local/sorani-dev/10759086146241334010.wav) | I hear Israel, ten years, Palestine, then only five years. The final پێنج is reduced in connected speech. | Preserve both place names and both durations in order. The older prediction فەلسی loses Palestine. The phone spelling فەڵەستین is closer. Check the shortened پێن for five separately from spacing. |
| Southern Kurdish [4101](../offline-whisper/local/regions/fixtures/1019.wav) and [11243](../offline-whisper/local/regions/more/1055.wav) | Two different recordings by the same labeled speaker. Both sound approximately like ئێ ڕستە کوردی خوارین نییە, “This sentence isn't Southern Kurdish.” Each published reference is a distinct, much longer sentence. | Exclude these exact pairs from new training and scoring manifests. Retain both with a mismatch flag for audit. The mismatch is clear even though the exact dialect spelling is uncertain. |

**Effect of the two mismatches.** Recomputing the saved Southern Kurdish iPhone predictions gives 394/2,801 character edits (14.07%) and 253/579 word edits (43.70%) across all 73 clips. Omitting just these two gives 251/2,627 (9.55%) and 216/542 (39.85%) on 71 clips. This sensitivity check uses the same predictions and a subset selected after inspection. Keep the original 73-clip result as the historical baseline. [Phone predictions](../offline-whisper/regions-iphone.json) · [Scoring rules](../../docs/release-status.md#reporting-rules-for-the-pilot)

## Timing references

The [marks](speech-marks.json) use zero-based 16 kHz sample offsets. Start is inclusive. Both ends are exclusive. I checked short audio cuts on each side of the proposed boundaries and inspected 10 ms signal levels. Treat the offsets as estimates, especially for soft starts and linked words. For 1532 the first spoken word is سەد. The whole number ends at about 1.47 seconds. Keep that distinction when comparing written digits to speech.

The [review index](review-clips.json) retains original text and exact WAV and PCM digests. Only the seven approved development inputs appear in [the replay list](paced-inputs.json). The list carries file locations, hashes and frame counts. Match the recorded WAV hash to the marks after replay. For each offset, the scheduled audio boundary in nanoseconds is `originNs + offset × 62500`. Screen timing still requires a live recognizer and visible word events.

**iPhone 17 Pro Max, 13 December.** The Debug app rejected a missing manifest. After staging the verified manifest, all seven replays completed, accounting for 1,272,960 frames over 79.56 seconds. No early blocks, holes, repeats or drops occurred. The largest per-clip p95 queue delay was 0.055 ms. Maximum arrival lateness was 3.037 ms. The seven original regression cases and missing-model recovery also passed on this build. [Console record](review-iphone.txt)

### Timing budget from saved replays

Five of seven estimated first words last longer than 300 ms. If decoding waits for the full word and advances every 160 ms from file start, six reach the decoder after the deadline even with zero compute time. Only Sorani 1655 leaves time for decoding and display. Keep the onset target and also report delay from word end, early guesses and revisions. Shortening the step alone cannot resolve long words.

| Clip | First word (ms) | Full step from onset (ms) | Remaining of 300 ms | Remaining of 800 ms if waiting for file end |
| --- | ---: | ---: | ---: | ---: |
| Sorani 1575 | 480 | 530 | −230 | −790 |
| Sorani 1620 | 470 | 540 | −240 | 10 |
| Sorani 1563 | 610 | 710 | −410 | −360 |
| Sorani 1532 | 300 | 430 | −130 | −1890 |
| Sorani 1655 | 100 | 200 | 100 | −140 |
| Hawrami 5381 | 650 | 670 | −370 | 670 |
| Hawrami 16535 | 490 | 550 | −250 | 520 |

Four clips have more than 800 ms of trailing audio. Prioritize speech endpoint detection for automatic finalization and keep manual Stop timing separate. The 10 ms margin on 1620 is within annotation uncertainty. Negative values indicate the assumed wait alone exceeds the budget. These estimates exclude arrival jitter, inference and display. No recognition deadlines were measured.

Run `python3 .scratch/ovanya/timing.py` from the project root to reproduce the [aligned clocks and budgets](timing.json). Use the replay ID with the WAV digest because the regression suite reuses files. Clock values belong only to these saved runs.

## Split audit

| Public source | Training rows / minutes | Other rows / minutes | Overlap |
| --- | --- | --- | --- |
| FLEURS Sorani | 3,040 / 627.33 | Dev 386 / 73.99, test 922 / 179.63 | No shared IDs, filenames or normalized prompts between splits. Speaker IDs unavailable. Audio identity across the full archives is unverified. |
| DOLMA Southern Kurdish | 5,912 / 415.20 | Test 757 / 53.68 | All 8 test speaker labels occur in training. All 757 rows are affected. |
| DOLMA Hawrami | 10,166 / 1,097.71 | Test 1,263 / 114.61 | All 13 test speaker labels occur in training. All 1,263 rows are affected. |
| Common Voice Kurmanji repack | 2,994 rows | Validation 3,901, test 1,998 | Speaker IDs and encoded audio hashes are disjoint. Normalized Latin text repeats across splits despite distinct prompt IDs. |

For Kurmanji, the three local audio files and Latin reference table matched their pinned publisher hashes. All 8,893 audio records matched a Latin reference by clip and contributor ID. After NFC, case folding, punctuation removal and whitespace collapsing, 10 validation and 8 test rows match training prompts. Eight test rows also match validation prompts. These are pairwise counts. The release still needs the original terms and checks against the model's own training inventory. [Audio repack](https://huggingface.co/datasets/computeram/commonvoice-kmr/tree/09a6718fb7457e540d00a8074144f852d03b6409) · [Reference repack](https://huggingface.co/datasets/SECT19N/Preprocessed-CVS-24-KMR/tree/3d09061b5b0b1840aba46a5afad1f106b7b7d225)

Neither DOLMA pair shared a Kurdish prompt or exact encoded audio hash across train and test. Shared normalized English translations flag 76 Hawrami test rows against Southern training, 151 Southern test rows against Hawrami training and one within Southern. Investigate these potential translated prompt overlaps before combining sources. DOLMA's speaker IDs are automatically derived. Treat counts as metadata and the durations as gross minutes. [DOLMA by Razhan Hameed and coauthors](https://huggingface.co/datasets/razhan/DOLMA-speech/tree/43d6ebcb40d354dc2e152355b61f8882584ae19b) · [Google FLEURS by Conneau and coauthors](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

**Independent evaluation stays open.** Exclude the reviewed material and the previously scored [Kobani](../../docs/kurmanji-benchmark.md), [Badini and Bakur](../../docs/regional-benchmark.md) sets. Kurmanji source permissions and model training overlap still need evidence. A new training split can reserve entire speaker groups before adaptation. An existing model needs independently sourced speakers or its own verified training inventory.

## Reproduce

Run `.scratch/omniasr-evaluation/local/venv/bin/python .scratch/ovanya/prepare_review.py` from the project root with the pinned local source files. It verifies the three Sorani TSV Git blobs and four DOLMA Parquet SHA-256 hashes. The Hawrami train and test files are cached as `licensing/local/hawrami-{train,test}.parquet`. The Southern files are the regional benchmark's `sdh-train.parquet` and `sdh.parquet`. Public samples were previously converted to mono 16 kHz PCM16. The bundled WAVs understate the outer RIFF size by eight bytes. Use the verified data payload to preserve their four trailing samples.

Stage only `paced-inputs.json` in the app's Documents alongside the existing Sorani fixtures. Launch Debug with `--replay-reviewed-audio`. Confirm all seven individual checks and the final suite status. The app pins the manifest SHA-256. Review and update that pin when the approved input set changes.

## Future draft replay

The [14 December source](../../docs/handoff/Draft-preview.md) adds a separate Debug argument `--preview-reviewed-audio`. Use the same verified manifest and files as the audio-only replay on the authorized phone. This path feeds elapsed PCM to the draft window and runs final recognition only after the file ends. It logs public hypotheses. Run `python3 .scratch/ovanya/report_drafts.py path/to/one-device-log.txt` to summarize state-update timing, missing drafts, failures, CER and WER. The report uses the original recognition output before corrections. No new device run has occurred.
