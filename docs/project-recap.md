# Every Kurdish Voice · Project recap

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](roadmap.md). All pages: [documentation index](README.md).

**13 December 2026 · Erbil time**

## What we agreed

The [Ovanya challenge](../.scratch/ovanya/spec.md) calls for words to appear during speech. The current iPhone demo displays final text after Stop. Closing this gap is the highest engineering priority. Accuracy has the highest weight in the supplied FAQ. Judges need a running demonstration and private team repository access. The planned readiness review is **14 December at noon**. The supplied submission deadline is **15 December at 23:59**. The four-week pilot runs through **8 January 2027**. [Implementation plan](implementation-plan.md)

The first platform is iPhone. We considered a hosted API, then chose offline inference. The iPhone runs its own recognizer. The Mac browser studio is a local test tool for recording or importing audio and comparing model output. Xcode, the source project and the local models are set up. [Engine decisions](design.md) · [Startup checklist](startup-checklist.md)

The eventual product covers Sorani, Hawrami, Southern Kurdish and Kurmanji including Badini. It should recognize the variety automatically, handle Kurdish-English mixing and let people start speaking without voice enrollment. Later assistant work includes Kurdish spoken replies, follow-up questions and recurring reminders with spoken confirmation. Background listening and wake-phrase activation still require iOS feasibility tests. [Assistant requirements](design.md#confirmed-requirements)

## What we built and measured

| Work | Evidence | Open question |
| --- | --- | --- |
| Native recorder | SwiftUI prototype supports Start, Stop, Reset and up to 29 seconds of local audio. | Can a second tester repeat three microphone dictations from a cold launch in airplane mode? |
| Hawrami | Whisper returned text on the Mac, simulator and iPhone. The owner confirmed three offline microphone dictations with Reset. | Independent rehearsal and new speakers. |
| Sorani | Meta OmniASR-LLM-300M transcribed three initial test clips and then all 20 separate development clips on the Mac. The latter gave 7.14% normalized character error and 33.33% normalized word error. Recognition took 2.40 seconds per second of audio. | Five clips await fluent review. Speaker identities are unknown and the set contains only male-labeled read speech. |
| Physical iPhone | Signed launch succeeded on iPhone 17 Pro Max, iOS 27.2.1 (24B156). [Sorani CTC](week-two-review.md) transcribed all 20 public clips twice with 8.51% normalized character error and 47.20% word error. | Test spontaneous Sorani with consent. |
| Kurmanji | [Whisper Small on iPhone](kurmanji-benchmark.md) gave a median of 0.92 s over two runs on 20 Kobani clips. Normalized character error was 18.89% and word error was 54.48%. The same model led the [Badini and Bakur comparisons](regional-benchmark.md). | More speakers and fluent review of regional speech. |
| Southern Kurdish | [The phone comparison](regional-benchmark.md) covered 73 public recordings. The app offers a separate Arabic-script model. | Check suspect references and recruit speakers outside the training split. |
| Delivery materials | The handbook, isometric visuals and 28 daily prompts were created. The current Markdown roadmap records later changes. | Confirm model/data eligibility and judge access before the competition handoff. |

[Hawrami evidence](../.scratch/kurdish-dictation-day-two/README.md) · [Sorani benchmark and review clips](sorani-benchmark.md) · [Delivery handbook](<delivery-kit/Every Kurdish Voice Delivery Handbook.docx>) · [Presentation visuals](<delivery-kit/Every Kurdish Voice Presentation Visuals.zip>)

An earlier Whisper experiment saved three-clip Sorani comparisons and gathered research samples for Kurmanji, Southern Kurdish, Laki and Zazaki. The current Sorani evaluation uses Meta alone. Laki and Zazaki were research samples outside the four-variety product scope. [Earlier experiment](../.scratch/offline-whisper/local/whisper-base-ckb/Sorani-auto-fp16.json)

## Latest engineering result

[Week 2 phone results](week-two-review.md) · The first 5.46-second clip took 39.99 s with the original Meta LLM and 2.85 s with the replacement CTC. The faster model makes more word errors. The Mac studio keeps the [Day 10 BF16 baseline](sorani-benchmark.md#day-10-speed-and-memory-trials).

## Where the work resumes

**All seven [audio replay checks](../.scratch/ovanya/issues/01-audio.md) passed.** Missing-model recovery passed. Resume with [new model releases and independent speakers](implementation-plan.md#next-step). The [Ovanya work order](../.scratch/ovanya/spec.md) takes priority over the remaining weekly tasks. [Research](streaming-research.md)

The [private preview folder and readiness record](release-status.md) are prepared. Confirm competition access, model eligibility and signing arrangements before external handoff. The current [installation guide](handoff/README.md) supersedes earlier setup notes.

1. **Week 2.** Complete the [fluent Sorani review](sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer) and [independent Hawrami rehearsal](week-two-review.md#independent-rehearsal). Live auto-stop and real interruption checks remain open.
2. **Week 3.** Collect approved recordings for the other varieties, evaluate automatic variety detection and measure partial text if a local runtime supports it.
3. **Week 4.** Freeze the build and model revisions, evaluate on held-out speakers, test repeated phone use and have a second person reproduce the demo.

[Day-by-day tasks](daily-prompt-plan.md) · [Week 1 and competition readiness](week-one-plan.md)
