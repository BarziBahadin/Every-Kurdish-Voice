# What the iPhone demonstrated

**13 December 2026 · iPhone 17 Pro Max · iOS 27.2.1 (24B156) · Signed Debug 0.1.0 (1)**

Recognition ran on the phone. The development computer was an Apple M1 Mac with 8 GB of RAM. The table gives normalized character error rate (CER), word error rate (WER) and median processing time per public recording. Lower is better. The sets differ in duration, speaker coverage and difficulty.

| Speech set | Distinct clips | CER | WER | Median |
| --- | ---: | ---: | ---: | ---: |
| Sorani · FLEURS | 20 | 8.51% | 47.20% | 2.14 s |
| Kurmanji · Kobani | 20 | 18.89% | 54.48% | 0.92 s |
| Badini · Badinî | 13 | 0.73% | 4.40% | 1.00 s |
| Bakur · Mêrdîn and Qersî | 20 | 0.56% | 1.96% | 0.94 s |
| Southern Kurdish · DOLMA | 73 | 14.07% | 43.70% | 1.13 s |

**Hawrami** is the preferred first demonstration. The owner completed three offline dictations on the phone. Both bundled samples reproduced earlier output. The ten-clip Hawrami accuracy benchmark ran on the Mac, so there is no comparable Hawrami phone error rate here.

## How to interpret these figures

- Sorani and Kobani medians include two passes each. The remaining rows are from one 106-clip verification run. The initial Kobani GPU call took 13.35 s. The slowest Southern Kurdish clip in the verification run took 13.36 s. The regional run peaked at 0.48 GiB of process memory. One Sorani run reached 1.89 GiB.
- The file timing starts when transcription is requested and stops when the text task finishes. It excludes recording, app launch and rendering. Whisper opens weights per clip. Sorani reuses a CPU session. These figures cannot establish live Stop-to-screen latency.
- Scores use NFC, remove punctuation, collapse whitespace and retain case. Divide total edit distance by total reference units. CER counts Unicode code points including spaces. WER counts whitespace-separated words.
- Badini covers one contributor, Bakur two. Southern Kurdish has eight speaker IDs, all also present in the public training split. The 3.53-second recording with DOLMA ID 4101 has a 21-word reference requiring review. Its errors remain included. Sorani lacks speaker IDs.
- These sets informed model choice. Hold out new speakers and prompts for release scoring. Avoid presenting the regional results as overall accuracy or dialect detection.

## Why these models

On the 5.46-second Sorani example, CTC took 2.85 s on its first call versus 39.99 s for the original LLM. CTC trades some word accuracy for speed. The same Kurmanji file led both regional comparisons. For Southern Kurdish, the 190 MB model made 47 fewer word edits than the 82 MB option. The 264 MB option saved only three more edits across 579 words.

The app has no inference server. Hardware acquisition, development time and paid account costs were not recorded. No cost figure is claimed.
