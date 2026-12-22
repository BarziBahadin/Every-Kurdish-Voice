# Every Kurdish Voice daily prompt plan

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

**Offline pilot · 12 December 2026 to 8 January 2027.** All dates are Erbil checkpoints. Run all new app and model tests on the owner's physical iPhone only. Earlier Mac measurements remain historical evidence.

[Project plan](implementation-plan.md) · [Week 1 owners and estimates](week-one-plan.md) · [Checklist](startup-checklist.md)

## Next implementation session

**P0 · [Ovanya streaming plan](../../.scratch/ovanya/spec.md)** takes precedence over the dated work order below. The [audio replay checks](../../.scratch/ovanya/issues/01-audio.md) passed. Missing-model recovery passed. Resume with [new model releases and independent speakers](implementation-plan.md#next-step). Continue Days 19–20 alongside data preparation from Days 15–17 and 22–24. Preserve the sealed evaluation until the build is frozen. [Research and candidate constraints](streaming-research.md)

Use only the owner's physical iPhone, public recordings and simulated interruptions. Leave microphone, real interruption and other-device checks pending. Existing days remain the accountability record. Planning a goal does not complete it.

## Progress on 13 December

[Private handoff status](release-status.md) · [Installation and microphone-free demo](../handoff/README.md) · [Measured results](../handoff/Results.md)

**7 of 28 daily goals complete.** Of the 21 unfinished goals, 10 have partial results and 11 still await their main check. The calendar is on Day 2 with 26 scheduled days after today. A day counts as complete only when its stated outcome is documented.

| Week | Complete | Partial | Main check pending |
| --- | --- | --- | --- |
| 1 | 1, 2, 5 | 3, 6, 7 | 4 |
| 2 | 8, 10, 11, 12 | 9, 13, 14 | — |
| 3 | — | 15, 16, 20 | 17, 18, 19, 21 |
| 4 | — | 27 | 22, 23, 24, 25, 26, 28 |

**Parallel deadline · Days 3–4.** At the 14 December noon [readiness review](week-one-plan.md#readiness-review), confirm the private team repository, how judges can use the app, permitted models and data, team roles and current organizer instructions. Record the decision and blockers. Rehearse the public Hawrami example first. The internal handoff target is 15 December at 18:00. The supplied deadline is 23:59 that day.

| Remaining goals | What would close them |
| --- | --- |
| 6, 13 · Live recording | [Public-file recovery passed for Hawrami and Sorani](week-two-review.md#reliability). Check permission denial, real interruptions, microphone auto-stop at 29 seconds and cleanup with consent. Cover Kurmanji recovery too. |
| 7, 9, 14 · Independent checks | A second tester reproduces the sample and rehearses from cold launch. A fluent speaker reviews the [five Sorani clips](../sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer). |
| 15–17 · Language coverage | [Kobani](../kurmanji-benchmark.md) has 20 clips. [Regional iPhone runs](../regional-benchmark.md) cover 13 Badini, 20 Bakur and 73 Southern Kurdish clips. Expand speaker coverage, check actual training overlap and have fluent reviewers check references, scripts, names and mixed English. |
| 18–21 · Live dictation and performance | The app uses manual selection and final text. Assess automatic variety detection and partial text, measure actual Stop-to-display latency, separate cold load from inference and agree supported coverage. File timings exclude capture and display. |
| 22–24 · Independent accuracy | Freeze versions, permissions and test inputs. Score unseen speakers, including older voices, spontaneous speech, noise and code-switching. Review errors without tuning on the release set. |
| 25–28 · Private pilot | The [guide](../handoff/README.md), [notices](../handoff/Notices.md) and [figures](../handoff/Results.md) are ready for review. Stress, recovery, independent installation and the release decision remain open. |

The [assistant goals](../design.md#confirmed-requirements) follow the dictation pilot. They include Kurdish conversation and spoken replies, memory, confirmed reminder changes, optional voice setup, a wake phrase and locked-screen feasibility.

## Week 1

Establish the baseline and rehearse the demo.

| Day | Prompt | Done when |
| --- | --- | --- |
| 1 · Dec 12 | Reproduce the Hawrami baseline twice and check signing and installation. | Two predictions and the actual phone launch status are recorded. |
| 2 · Dec 13 | Exercise the local recorder. Review Whisper on Hawrami and Meta on Sorani separately. | Save sample counts, scores and device gaps. |
| 3 · Dec 14 | Verify the Meta checkpoint, tokenizer and three existing Sorani WAVs. List candidates for the development set. Review competition readiness at noon. | Checksums and scores agree or have documented differences. Record the judge route or blocker. |
| 4 · Dec 15 | Rehearse the best eligible offline build. Verify private repository access, usage rights and organizer instructions. | Document the decision and, if authorized and submitted, the receipt. Target 18:00 before the 23:59 deadline. |
| 5 · Dec 16 | Review 20 new Sorani references and speaker metadata where available. | Record actual eligible count and exclusions. Keep previously viewed test examples separate. |
| 6 · Dec 17 | Test denied microphone access, silence, repeated recordings, interruption, Reset and the 29-second limit. | Record behavior and audio cleanup per case and device. |
| 7 · Dec 18 | Reproduce a local sample with a second tester and freeze the Week 2 inputs. | Save instructions, versions, sample hashes and named gaps. |

## Week 2

Measure Sorani on **Meta OmniASR only**. Carry device checks forward if the phone is unavailable.

| Day | Prompt | Done when |
| --- | --- | --- |
| 8 · Dec 19 | Run the [local Sorani evaluation](../../.scratch/kurdish-dictation/issues/07-sorani-local.md) using the pinned checkpoint and up to 20 reviewed development clips. | Completed 12 December. [20/20 returned text](../sorani-benchmark.md). Normalized CER 7.14%, WER 33.33%. |
| 9 · Dec 20 | Calculate raw and normalized character and word errors. Review the five largest character errors with a fluent speaker. | Scores verified. [Five clips](../sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer) await fluent review of spelling, meaning, spacing, numerals and names. |
| 10 · Dec 21 | Repeat short, medium and long Sorani clips on the Mac. Separate initialization, inference and total time. | Verified 13 December. [18 fresh-process trials](../sorani-benchmark.md#day-10-speed-and-memory-trials) across three lengths and two formats reproduced the saved transcripts. Peak process footprint reached 5.72 GiB. |
| 11 · Dec 22 | Verify signed launch, bundled Hawrami Whisper and microphone input on iPhone 17 Pro Max. | [Verified 13 December](week-two-review.md). Both samples matched and the owner confirmed three offline dictations with Reset. |
| 12 · Dec 23 | Verify Meta assets and measure Sorani on the phone. | [Verified 13 December](week-two-review.md#sorani-speed-and-accuracy). 39.99 s fell to 2.85 s on clip 1545. CTC completed two 20-clip runs. |
| 13 · Dec 24 | Test silence, interruptions, 29 seconds, Reset during recognition and immediate retry. | [File and simulated checks passed](week-two-review.md#reliability). Live microphone auto-stop and real interruptions remain open. |
| 14 · Dec 25 | Rehearse from cold launch with a second tester. Summarize evidence by device and variety. | [Coverage and instructions ready](week-two-review.md). Rehearse Hawrami independently. Improve Sorani word accuracy next. |

## Week 3

Evaluate broader coverage and live behavior. [Kobani](../kurmanji-benchmark.md) and [regional development runs](../regional-benchmark.md) ran early on 13 December. Badini has only one contributor. All Southern Kurdish speaker IDs overlap the public training split. Days 15–16 still need independent speakers and reviewed references.

| Day | Prompt | Done when |
| --- | --- | --- |
| 15 · Dec 26 | Prepare authorized Kurmanji, Badini and Southern Kurdish samples. Check speaker, prompt and audio overlap across splits. | Record usable counts by region and missing data. Exclude demo fixtures from release scoring. |
| 16 · Dec 27 | Run suitable local candidates on reviewed development clips, aiming for 20 per variety. Keep Sorani on Meta only. | Record actual sample sizes, revisions, CER and WER by variety. |
| 17 · Dec 28 | Review Arabic-based and Latin output, names and mixed English with fluent speakers. | Report Badini, Rojava and Bakur separately where represented. |
| 18 · Dec 29 | Evaluate automatic variety detection on unseen speakers if a detector exists. Compare with a fixed model. | Report confusion, unknown rate and CER impact or mark detection unmeasured. |
| 19 · P0 now · Dec 30 review | Implement stateful streaming with visible revisions. Compare with the fixed final-only build. | [Goals 01, 03–05](../../.scratch/ovanya/spec.md) require real words before Stop, 300 ms first word and 800 ms finalization. Missing model evidence stays open. |
| 20 · P0 now · Dec 31 review | Instrument from the first paced input. Measure CPU INT8, peak memory, sustained performance and missing device coverage. | [Goal 06](../../.scratch/ovanya/issues/06-phone.md) tracks RTF ≤0.30, offline behavior and the distinct mid-range requirement. |
| 21 · Jan 1 | Choose supported coverage from development results and keep a known working build. | A reviewer signs off the coverage table, settings and unresolved gaps. |

## Week 4

Verify and release the private pilot.

| Day | Prompt | Done when |
| --- | --- | --- |
| 22 · Jan 2 | Freeze the app, runtime, model, tokenizer, test manifest and consent records. | A second tester can identify and rebuild the components. |
| 23 · Jan 3 | Run the held-out benchmark once. Aim for 100 clips and 10 independent speakers per variety where available. | Report actual sizes, raw and normalized CER and WER, macro-average, weakest result and unmeasured varieties. |
| 24 · Jan 4 | Inspect errors with fluent speakers, including spontaneous speech, older voices, noise and mixed English. | Attach permitted examples and counts without tuning on the release set. |
| 25 · Jan 5 | Run ten minutes of repeated offline phone dictation with interruptions. | Save build, peak memory, timing, heat observations and failures or a device blocker. |
| 26 · Jan 6 | Test recovery from missing model files, cancellation and relaunch on a disposable installation. Restore the working build. | Confirm useful errors, temporary file cleanup and a successful sample after recovery. |
| 27 · Jan 7 | [Private source and model snapshot](release-status.md) prepared 13 December with setup steps, notices and measured results. | A second tester still needs to reproduce the demo. Confirm distribution terms. |
| 28 · Jan 8 | Review the release with a second tester. Verify private access if authorized. | Record supported, experimental and unmeasured coverage, remaining defects and the next assistant decision. |
