# Private preview readiness

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](roadmap.md). All pages: [documentation index](README.md).

**13 December 2026 · Keep the package local.** The working iPhone has a development build. This source snapshot contains dependencies and models. It has no signed installer or confirmed judge access. Nothing has been submitted.

[Setup and demo](handoff/README.md) · [Measured results](handoff/Results.md) · [Licences](handoff/Notices.md) · [Private folder](../.scratch/kurdish-dictation/handoff-local/EveryKurdishVoice-0.1.0-1/)

## Decision for the team

Lead with the bundled Hawrami example. Present the other varieties as experimental and explain the speaker limits. The simplest proposed route for in-person judging is a prepared phone. Confirm the judges can use it and that the models are eligible first. Even a Hawrami-only demonstration uses pretrained weights.

The [supplied 8 December FAQ](design.md#organiser-participant-q-and-a-reviewed-on-11-december) gives a **15 December 2026, 23:59 Erbil** deadline. The internal review is 14 December at noon. The handoff target is 15 December at 18:00. The [public organizer page](https://aiolympiad.krd/) lists December. I could not verify an updated participant FAQ or a resolution to Q10 there.

| Pending | Evidence needed |
| --- | --- |
| Private team repository | Organization repository URL, access and exact source revision. This workspace has no Git checkout. The connected GitHub integration returned no repositories. Team access elsewhere is unknown. |
| Judge access | Agreed device or signing route, who installs, how long access must last and how to deliver weights. |
| Permitted material | Written clarification of Q10 on pretraining data and permission to distribute the package. Keep sample credits and notices with the app. |
| Contributors and cost | Confirm registered roles, advisers, actual costs and who handles submission. |
| Independent rehearsal | Record a second tester's results from a clean installation. |

**Draft for the authorized team contact, unsent**

> Could you share the latest participant FAQ and our private GitHub repository link? Please confirm whether the pretrained Whisper and OmniASR checkpoints are eligible under Q10, how judges should access the app and how to deliver the weights separately from source. Can judges use a prepared iPhone, and how long must access remain available?
>
> The brief mentions a minimum score for the weakest variety, while Q55 indicates none. Which rule applies? What starts and stops the 300 ms and 800 ms clocks, which percentile is scored, and which phones qualify as mid-range?

## What is in the snapshot

The [SHA-256 inventory](../.scratch/kurdish-dictation/handoff-local/EveryKurdishVoice-0.1.0-1/SHA256SUMS) identifies the source, resources, frameworks, weights and handoff material. Preserve an unchanged copy before configuring another signing team. The Xcode project contains team and bundle identifiers. The copy excludes personal Xcode state, build products, signing credentials, phone backups and private recordings.

Use the current guide for button names and files. See the detailed [Sorani](week-two-review.md), [Kobani](kurmanji-benchmark.md) and [regional](regional-benchmark.md) measurement records. This preparation used previously collected results only.

## Reporting rules for the pilot

- Preserve raw references and predictions. For normalized scores apply NFC, remove punctuation, collapse whitespace and retain case and script. Divide total edit distance by total reference units. Use Unicode code points including spaces for character error rate (CER) and whitespace-separated words for word error rate (WER). Report failures separately and count missing text as deletions.
- Report the four main varieties separately. Show Badini, Bakur and Kobani under Kurmanji. Pool their edit and reference counts once for combined Kurmanji on a fixed set. For comparable independent phone data, report the unweighted mean of four CERs and the highest CER. Leave both unreported until all four have comparable data.
- Record cold launch to ready, model initialization, processing and Stop to visible final text separately. For auto-stop start timing at recording end. For future streaming, measure first visible text and first complete word from speech onset. Report delay after the aligned first word end separately. The current build produces final text only.
- Processing real-time factor is processing seconds divided by audio seconds. Record sample counts, median, nearest-rank p95, maximum, failures, peak process memory and device conditions. Identify interruptions. File processing time cannot establish display latency.
