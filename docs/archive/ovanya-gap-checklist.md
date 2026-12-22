# Every Kurdish Voice · Ovanya gap checklist

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

14 December 2026. The owner’s iPhone 17 Pro Max has the signed Debug update. [Seven reviewed replays and a separate regression check](../../.scratch/ovanya/issues/04-words.md) missed both timing targets. The [earlier draft snapshot](../handoff/Draft-preview.md) retains the six-second rolling display. Earlier accuracy numbers predate the correction layer.

## Challenge pipeline

| Stage | Current evidence | Remaining work |
| --- | --- | --- |
| 37 Listen | The [microphone source](../../ios/EveryKurdishVoice/Microphone.swift) now queues up to one second of input, converts to 16 kHz mono PCM16 and writes 160 ms blocks plus a short tail, capped at 29 seconds. [Seven paced cases](../../.scratch/ovanya/issues/01-audio.md) verified audio delivery in Debug. | Verify live capture, Stop, interruptions, overflow, route changes and exact tail delivery on the authorized phone. The earlier replay checks used a separate Debug path. |
| 38 Stream | Debug replay accounts for 160 ms blocks. The latest queued update carries completed phrases and one revisable phrase. The draft splits at 400 ms of quiet, at a 100 ms pause after four seconds, or at six seconds even during speech. A forced split can cut through a word. The full WAV remains intact for final transcription. | Secure a [reusable Kurdish encoder](../../.scratch/ovanya/licensing/candidate-search.md) with bounded state, small look-ahead, matching features, tokens and decoder. Integrate CPU INT8 and compare with the same floating-point graph. |
| 39 Decode | Separate local routes exist for Sorani, Kurmanji including Badini, Southern Kurdish and Hawrami. Automatic uses multilingual text and vocabulary matches, with manual override. | The display keeps earlier phrases through final decoding. Replace periodic batch drafts with incremental decoding. Verify the experimental variety routing. Verify Arabic and Latin scripts, regional variants, names, numbers and English retention. |
| 40 Finalise | Stop, the 29-second limit or optional 1.2 s quiet cutoff triggers file transcription. | Detect speech end, preserve internal pauses, flush once, prevent late replacements after cancellation and continue into the next segment. Keep reviewed edits separate from the immutable recognition result. |
| 41 Deliver | Final text, copy, share, edit and original/reviewed views exist. Spelling and phrase suggestions cover four varieties. Limited verb rules cover Sorani and Kurmanji. | Record actual presentation of first and final words. Measure errors before and after automatic cleanup separately. Human edits do not count as recognition accuracy. |

### First draft timing

[SpeechWindow](../../ios/EveryKurdishVoice/Microphone.swift) requests the first draft after 160 ms from detected onset with at least 60 ms above threshold. Under continuous speech, it requests updates every 160 ms through 960 ms, then every 960 ms. Only the latest pending snapshot is retained. Normal use preloads CTC when selected. The replay includes cold preparation alongside playback.

**[Seven-clip benchmark](../../.scratch/ovanya/first-word-results.json).** Zero correct first words under 300 ms. Two wrong Hawrami drafts appeared in under 300 ms. All seven final UI states missed 800 ms. The [installed fix](../../.scratch/ovanya/first-word-guard-iphone.txt) suppressed looping drafts on Hawrami 5381 at the expense of a later first draft. That check covered one clip. Refresh estimates exclude live microphone capture. The current decoders still reprocess overlapping windows.

## Evidence needed for judging

- **Latency and phone cost.** Measure speech onset to first visible complete word ≤300 ms, last speech to visible final ≤800 ms and processing seconds divided by audio seconds ≤0.30. Record cold/warm runs, memory, misses and failures. Use p95 per variety internally pending official definitions. [Timing estimates](../../.scratch/ovanya/review.md#timing-budget-from-saved-replays) and file processing times cannot establish these targets. The iPhone 17 Pro Max does not establish mid-range performance. Agree on eligible hardware and obtain authorization before any second-device work.
- **Offline use.** Local file recognition is demonstrated. Verify installation of every required asset, airplane-mode operation and absence of cloud dependencies for the full live flow.
- **Accuracy.** Build a sealed, speaker-disjoint evaluation with provenance and training-overlap checks. Include older voices, spontaneous speech, genuine phone calls, street noise and Kurdish-English speech. Score all four varieties, pooling Kurmanji counts once and reporting Badini, Bakur and Kobani separately. Report mean and highest CER. No comparable four-way result exists. [Prior phone measurements](../handoff/Results.md) and [reference exclusions](../../.scratch/ovanya/review.md) explain why.
- **Rules.** The supplied brief requires a weakest-variety minimum. The [saved FAQ](../design.md#organiser-participant-q-and-a-reviewed-on-11-december) says no fixed cutoff. Request current written scoring rules. Check the brief’s licence list against every weight, training source, dictionary, sample and dependency. Exclude noncommercial material, document consent and preserve notices. Pretraining eligibility under Q10 remains open.
- **Handoff.** Refresh the frozen package for the chosen build, document the private revision and team costs, establish authorized judge access and rehearse clean installation independently. [Release checklist](release-status.md). No submission is recorded.

## Original roadmap crosswalk

| Step | Status | Remaining acceptance condition |
| --- | --- | --- |
| 1 Recovery | Passed on earlier build | Preserve the [missing-model recovery evidence](../../.scratch/ovanya/recovery-iphone.txt). |
| 2 Streaming model | Blocked | Obtain the eligible export and rights. No new training is authorized. |
| 3 Evaluation data | Partial | Seal independent sets with verified references and speakers. |
| 4 Live replay | Partial | The public draft path compiles. Verify visible words during paced replay and account for misses. |
| 5 Live microphone | Partial | Connect the live PCM blocks to incremental recognition and verify final delivery. |
| 6 Automatic recognition | Partial | Evaluate text-based routing, ambiguous results and mixed speech on new speakers. |
| 7 Device evidence | Partial | Complete the judging measurements above. |
| 8 Optional setup | Partial | Voice level calibration is opt-in and deletable. Verify it with real speakers. No speaker adaptation is implemented. |
| 9 Conversation | Partial | Time, date and reminder follow-ups are local. General answers and matched Kurdish voices remain open. |
| 10 Wake and lock | Partial | App-name routing runs after Stop. Opt-in continuation is coded. Verify lock behavior and implement supported live activation paths. |
| 11 Reminders | Partial | Local create, list, edit, cancel, recurrence and spoken confirmation are coded. Readback depends on installed system voices. Add hands-free follow-ups. Verify delivery, cancellation and persistence. |
| 12 Independent rehearsal | Open | Complete an offline clean-install rehearsal with a second tester on the authorized phone. |

The medicine prompt demonstrates speech recognition in the brief. Executing the reminder, enrollment and conversational replies are additional product goals. Prioritize steps 2–7 and the handoff evidence for Ovanya.
