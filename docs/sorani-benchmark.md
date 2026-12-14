# Sorani dictation with Meta OmniASR

**12 December 2026 · Day 8 · Apple M1 Mac, 8 GB**

OmniASR returned text for **20 of 20 recordings**. Two transcripts matched the reference exactly after normalization. The model took 2.40 seconds to process each second of audio, excluding startup. This configuration is too slow for live dictation on this Mac.

[All references, predictions, hashes and timings](../.scratch/omniasr-evaluation/sorani-dev.json) · [Reproduce the run](../.scratch/omniasr-evaluation/README.md#sorani-development-benchmark) · [Daily plan](daily-prompt-plan.md#week-2)

## Accuracy

| Measure | Raw | Normalized |
| --- | ---: | ---: |
| Character error rate | 8.80% (235 / 2,669) | **7.14% (187 / 2,619)** |
| Word error rate | 39.56% (163 / 412) | **33.33% (137 / 411)** |

Each rate divides total insertions, deletions and substitutions by total reference units. Normalization uses Unicode NFC, removes punctuation and collapses whitespace. Word scoring splits on whitespace. Spelling, word boundaries and written numbers still count. An independent edit-distance implementation reproduced all four counts for every recording.

## Timing

The 20 clips lasted 224.70 seconds in total, ranging from 5.46 to 21.96 seconds. Inference took 539.92 seconds. The complete batch took 17 minutes 33 seconds, including fresh process startup for every clip. The project target for inference is 0.30 seconds per second of speech.

| Time per clip | Median | 95th percentile |
| --- | ---: | ---: |
| Model and tokenizer load | 16.69 s | 18.88 s |
| Transcription call | 21.70 s | 52.13 s |
| End to end, including startup and file checks | 48.73 s | 76.53 s |

Percentiles use nearest rank for p95. The separate shared-model trial took 42.03 and 347.11 seconds for the first two calls including scoring. Both transcripts matched the fresh-process runs. The table uses only the 20 fresh processes. See the [subsequent physical phone measurements](week-two-review.md#sorani-speed-and-accuracy) for the original LLM and replacement CTC. Streaming remains unmeasured.

## Five clips for a fluent Sorani reviewer

These five clips account for 104 of 187 normalized character edits. They are ranked by edit count. Listen to each recording and mark whether the difference changes the meaning, reflects formatting, or needs a corrected reference. Keep the raw baseline intact.

| Clip | Edits | Reference excerpt | Model excerpt | Check by ear |
| --- | ---: | --- | --- | --- |
| [1532](../.scratch/omniasr-evaluation/local/sorani-dev/10433190303413508291.wav) | 32 | ١٠٨ | سەد و هەشت | Verify spoken numbers and the expanded abbreviation later in the clip. |
| [1620](../.scratch/omniasr-evaluation/local/sorani-dev/10718237189896345645.wav) | 23 | گوێز هیندیی | جوێ زوویندی | Check substitutions and word boundaries in the longest recording. |
| [1655](../.scratch/omniasr-evaluation/local/sorani-dev/1006257020025016188.wav) | 17 | ١٩٩٥ | پێنج | Check how much of the year was spoken and captured. |
| [1563](../.scratch/omniasr-evaluation/local/sorani-dev/10623784092146445277.wav) | 16 | پێشنیاری ئەوەیان کردووە | پێشنیاریەوە ناکردووە | Check for a possible change in meaning from negation. |
| [1575](../.scratch/omniasr-evaluation/local/sorani-dev/10759086146241334010.wav) | 16 | فەلەستین | فەلسی | Verify the place name and the later duration. |

The audio links point to the prepared Mac. The reproduction steps restore them on another machine. The [AI listening review](../.scratch/ovanya/review.md) covers all five cases and distinguishes the older predictions from phone output. Independent human review is pending.

## Scope and source

The run used only `facebook/omniASR-LLM-300M` at revision `bf1698a8f6979db673a8bb5f059d03b82d5c7376` with Mac MPS, BF16, one beam and no language prompt. Each recording ran locally. The first 20 eligible distinct prompts in the Sorani development archive were selected before scoring. Their IDs, normalized references and PCM audio are distinct from one another and the [three earlier test clips](../.scratch/omniasr-evaluation/sorani-test.json).

The dataset labels all 20 recordings male and omits speaker IDs. Speaker count and independence are unknown. The score describes this small read-speech development sample. Broader coverage needs more speakers and spontaneous recordings.

Google FLEURS by Conneau et al., `ckb_iq/dev`. The evaluation converted the 16 kHz mono recordings from float WAV to PCM16 and used the dataset’s original transcript column. [Pinned source](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ckb_iq) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## Day 10 speed and memory trials

Verified 13 December 2026 on the 8 GiB M1 Mac. We replayed the shortest, a median-length, and the longest clip from Day 8. Each of the two 16-bit number formats ran three times per clip with the same model revision, beam setting and audio. **All 18 runs reproduced their Day 8 transcript exactly.** These are three distinct recordings. The 20-clip Day 8 run provides the broader accuracy measurement.

| Audio length | Format | Model load | Decode | End to end | Decode seconds per audio second | Peak memory |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 5.46 s | BF16 | 19.57 s | 11.13 s | 39.53 s | 2.04 | 4.21 GiB |
| 5.46 s | FP16 | 20.17 s | 13.84 s | 43.29 s | 2.54 | 4.21 GiB |
| 10.20 s | BF16 | 19.30 s | 23.06 s | 49.14 s | 2.26 | 4.48 GiB |
| 10.20 s | FP16 | 17.62 s | 25.77 s | 54.73 s | 2.53 | 4.48 GiB |
| 21.96 s | BF16 | 20.30 s | 56.37 s | 91.22 s | 2.57 | 5.72 GiB |
| 21.96 s | FP16 | 18.30 s | 51.56 s | 81.78 s | 2.35 | 5.71 GiB |

Timing columns show medians of three fresh processes. End-to-end time includes Python startup, asset verification, model loading, decoding and process exit. Peak memory is the largest process footprint observed with macOS time across each group. Warm inference remains unmeasured in this series.

Keep BF16 as the Mac studio setting. FP16 improved the long clip’s median decoding time by 4.81 seconds, while BF16 was faster on the other two clips. Long-clip BF16 decoding varied from 43.00 to 101.69 seconds. Both formats exceeded real time at all three median durations. [Per-trial transcripts and timings](../.scratch/omniasr-evaluation/sorani-timing.json) · [Run instructions](../.scratch/omniasr-evaluation/README.md#sorani-speed-and-memory-trials)
