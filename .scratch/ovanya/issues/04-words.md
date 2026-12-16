# 04 · Show the first word within 300 ms

Status: needs-info

[Ovanya plan](../spec.md) · P0 · iOS and ASR · Requires real hypotheses from 03

1. Add revisable text in the recording view. The existing [view](../../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift) uses nonempty final text to change screens. Keep provisional text separate so it cannot hide Stop, trigger sharing, or clear the active recording. Replace the changing suffix. Allow the model to correct earlier words.
2. Timestamp speech onset, first ready features, encoder completion, first emitted token, complete word, UI update and estimated display frame. Keep audio and word-end alignment external to recognition. Preserve Latin words in right-to-left text. Record the number of changed or withdrawn words and the first word that survives to final.
3. Use a provisional first-decode budget of 250 ms to collect features, 30 ms for inference and decoding, and 20 ms for queueing and rendering combined. Verify actual delivery. A 160 ms step does not ensure a word at that time. Vary speech start offset across the step, including cold speech with no leading silence.
4. If too much audio is required, choose a compatible model with less initial context. If the model emits late, evaluate emission-delay training only with authorization. If scheduling dominates, remove blocking work and unnecessary UI throttling. If the first partial is wrong, record that failure separately.

**Done when** the [timing contract](../spec.md#measurement-contract) shows p95 ≤300 ms for a complete visible word per variety, with missed deadlines, correct stable-word lag and revisions disclosed. Aim for ≥95% of eligible speech clips with a complete word before end-of-speech. Never count prerecorded text or single-token fragments. Keep actual microphone latency unmeasured during public-file runs.

## 14 December · Fixed build protocol

One signed Debug build, one run of `--preview-reviewed-audio` in the original [manifest order](../paced-inputs.json). Five Sorani clips use CPU OmniASR CTC and two Hawrami clips use CPU Whisper. Keep all seven, including the cold session, incorrect early output and missing results. Compare Hawrami 5381 with the [earlier state timestamps](../hawrami-preview-iphone.txt). No model switching based on results.

The first request uses 160 ms from the first above-threshold block with at least 60 ms of above-threshold audio. Keep up to 80 ms of leading context. Request revisions every 160 ms for the next five updates during continuous speech. The queue retains one pending snapshot. The first-second Whisper draft uses 64 encoder positions, one greedy decoder and no temperature retries. For inputs up to 500 ms, limit decoded tokens and omit an unfinished trailing word if the cap is hit. The CTC session permits runtime weight prepacking. Normal app use begins CTC preparation when the model is selected. The replay starts preparation alongside playback to expose cold costs.

After replay, [score the console trace](../report_drafts.py) against the [external marks](../speech-marks.json). Associate each distinct draft and final state with its own foreground display-link refresh estimate. A missing refresh never qualifies. Report first text, first exact normalized opening word, first match that survives all subsequent shown revisions including the final, and time from last speech to final. Count a prediction before word end separately. For 1532 compare with spoken سەد and disclose the digit transcription separately. Screen presentation is estimated and microphone latency remains unmeasured.

## Results on the owner's iPhone 17 Pro Max

**0 of 7 correct opening words under 300 ms.** The fixed build produced 81 distinct draft updates, all with refresh estimates. All 1,272,960 samples arrived in order without loss, repeats or early blocks. Each clip had one final. Six finals had refresh estimates. The seventh had already missed 800 ms at state assignment. The device's `pass=true` flag refers to replay integrity.

[Console events](../first-word-iphone.txt) · [Scored results](../first-word-results.json) · [Sources and credits](../review-clips.json)

Times below are estimated milliseconds from speech onset, except the last column which starts at speech end. A dash means no qualifying event. A stable word may first appear in the final.

| Clip | Spoken first word duration | Any draft | Exact opening in draft | Stable exact opening | Final |
| --- | ---: | ---: | ---: | ---: | ---: |
| Sorani 1575 | 480 | 1,282 | 2,407 | — | 4,101 |
| Sorani 1620 | 470 | 526 | 3,927 | 3,927 | 5,219 |
| Sorani 1563 | 610 | 482 | — | — | 3,457 |
| Sorani 1532 | 300 | 798 | — | — | 5,830 |
| Sorani 1655 | 100 | 631 | — | — | 2,853 |
| Hawrami 5381 | 650 | 268 | — | — | frame missing, state 1,062 |
| Hawrami 16535 | 490 | 267 | 1,492 | 3,342 | 1,272 |

The five Sorani finals matched the earlier [CTC outputs](../../omniasr-evaluation/iphone-ctc.json) exactly, including the 1532 error `1٨` for 108. Normalized final CER on these development subsets was 9.64% for Sorani and 6.67% for Hawrami. Any-draft median and nearest-rank p95 were 631 and 1,282 ms for Sorani, 267 and 268 ms for Hawrami. Correct drafts appeared on only 2/5 and 1/2 respectively. These samples do not establish a population p95. There was no correct prediction before word end.

Cold CTC preparation took 1,088 ms. On 1655 the first decode began 161 ms after onset and took 89 ms but returned no displayed word. The first shown fragment was ن. On 5381 the decoder took 72 ms after 161 ms, then the screen estimate added 34 ms. The text repeated an unrelated English apology. On 16535 the opening repeated سەڎ. Both short-context decodes subsequently looped. Reprocessing overlapping audio cost 0.605 Sorani and 0.957 Hawrami seconds of decoder work per second of audio, including final calls and excluding startup and display. Peak process footprint through the run was 2,007,387,944 bytes. No verified radio, thermal, live microphone, automatic routing, Kurmanji or Southern results in this run.

### Separate regression check on the installed build

The [guarded Whisper build](../../../ios/EveryKurdishVoice/HawramiTranscriber.swift) limits draft generation to approximately 20 tokens per second with a minimum budget of 10. It rejects incomplete decodes and repeated words in inputs shorter than 1.02 seconds. This can hide genuine repetitions. At 1.02 seconds it resumes the standard encoder context. The full recording still supplies the final.

Only [5381](../first-word-guard-iphone.txt) was checked again using `--preview-sample`. The first decode started 161 ms after onset and finished at 235 ms. The short guesses were withheld. One draft appeared without the loop. Its first word ئاسایەن still differed from ئاسایین. First draft state regressed from [1,733 ms](../hawrami-preview-iphone.txt) to 2,497 ms, with a 2,531 ms frame estimate. Final state improved from 1,271 to 1,055 ms with a 1,118 ms frame estimate. The final text matched the original baseline. All 57,600 frames were consumed, with 100 ms waiting for the cancelled draft and 822 ms in final decoding. Whisper logged an encoder failure during cancellation. Finalization completed once. No other clip was rerun on this build.

**Decision.** Keep the deadline open. The first call can finish in time yet return unusable text. Prioritize a [licensed incremental model](03-stream.md) that can emit reliable Kurdish prefixes, with independent onset and word-end timing. No training was run. The 650 ms opening word cannot be heard in full in 300 ms.

Reproduce the seven-clip report from the project root with `python3 -B .scratch/ovanya/report_drafts.py .scratch/ovanya/first-word-iphone.txt`. The traces retain EKV events only. Signed Debug library SHA-256 was `cc7218d0794965c87f38d03727d48d60329d9f237d59cd9eb996fbb33956c03c` for the seven clips and `64d42b801a7462c7e0968b0e450a7397dbeb001ba9bc7122acbab38e2a88da03` for the installed fix.
