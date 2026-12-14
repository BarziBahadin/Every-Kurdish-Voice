# 05 · Finalize within 800 ms

Status: needs-info

[Ovanya plan](../spec.md) · P0 · Decoder and iOS · Requires 03 and the display timestamps from 04

1. Continue decoding throughout speech. Maintain a separate end-of-speech decision. Compare 240, 320 and 400 ms trailing silence on the same public development clips, using real word boundaries and natural or controlled internal pauses.
2. On normal endpoint or Stop, deliver the last partial block exactly once. Flush only as required by the graph and mark the final text immutable. Do not restart recognition on the whole recording. Keep the 29-second safety limit and an explicit Stop path. On interruption or Cancel, discard the session and ignore late results.
3. Start with 400 ms for silence, 160 ms for the remaining step and 240 ms for delayed delivery, flush, decoding and presentation. Measure all three. Watch for words lost after a pause. Preserve long pauses by continuing the recording session after a segment is finalized.
4. Compare final strings with the full reference and count missing final words, early cutoffs, duplicate text and stale callbacks. Exercise silence, near-limit clips, immediate retry and simulated interruption with public files. Repeat any apparent endpoint error with a human-checked boundary.

**Done when** p95 last speech to visible final ≤800 ms per variety. Record separate Stop timings. Require a single final per completed segment, zero stale results after cancellation, no output on digital silence and no endpoint-induced missing last words on the reviewed regression set. If a whole-file fallback is used, disclose its own time separately.

## Saved-trace comparison, 13 December

Using the [estimated speech ends](../speech-marks.json), assume continuous silence from each mark. The 800 ms deadline starts at that mark. The last column assumes waiting until the next 160 ms boundary from file start and excludes clips too short to reach it. All figures are budgets before processing and display.

| Silence | Original clips reaching next step | Time left with immediate partial flush | Time left after next full step |
| --- | ---: | ---: | ---: |
| 240 ms | 6/7 | 560 ms | 460–560 ms |
| 320 ms | 5/7 | 480 ms | 340–470 ms |
| 400 ms | 5/7 | 400 ms | 300–390 ms |

Keep 400 ms as the first candidate. All five Sorani recordings leave at least 300 ms after step alignment. No internal pause or cutoff safety has been verified. [Per-recording calculations](../timing.json) include hypothetical budgets for short clips. Check fullStepFits before using them.

Hawrami 5381 ends 130 ms after speech and 16535 ends 280 ms after speech. [Preparation script](../prepare_tails.py) appends 670 and 520 ms of digital silence respectively to make controlled [5381](../conditions-audio/hawrami-5381-tail800.wav) and [16535](../conditions-audio/hawrami-16535-tail800.wav) variants. Original speech and timing marks are unchanged. Source is DOLMA by Razhan Hameed and coauthors, CC BY 4.0, with [source IDs and revisions](../review-clips.json). These derivatives have no device results. Keep them separate from original replays and independent evaluation.
