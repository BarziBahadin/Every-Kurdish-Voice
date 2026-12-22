# Plan the first offline Kurdish dictation release

Labels: `wayfinder:map`

## Destination

A four-week offline Kurdish dictation pilot on iPhone, with a separate decision for the December 15 competition submission and a path to the confirmed assistant MVP.

## Notes

- The [startup checklist](../../docs/archive/startup-checklist.md) owns confirmed scope and preparation. The [speech engine plan](../../docs/design.md) owns the existing architecture proposals and organiser FAQ record.
- Local prototype work has started. The [four-week implementation plan](../../docs/archive/implementation-plan.md) tracks the offline pilot.
- Use the [local tracker conventions](../../docs/agents/issue-tracker.md). Ask one question at a time and check existing decisions before asking again.

## Decisions so far

- 13 December 2026. The [Ovanya engineering queue](../ovanya/spec.md) comes first. Begin [paced public audio](../ovanya/issues/01-audio.md) and [rights review](../ovanya/issues/02-rights.md). Preserve the measured preview for the separate competition decision.

- 12 December 2026. The owner removed online hosting. Keep all inference local. The [20-clip Sorani run](../../docs/sorani-benchmark.md) used Meta OmniASR alone. [Fluent review](issues/07-sorani-local.md) remains open. Keep Hawrami Whisper as the Hawrami baseline.
- [Phone access](issues/03-test-iphone.md) · Signed offline Hawrami dictation worked on the iPhone 17 Pro Max. [Meta CTC replaced the slow LLM on iPhone](../../docs/archive/week-two-review.md).

- [Identify the Kurdish models and data worth benchmarking](issues/01-model-and-data.md) · Compare Kurdish checkpoints first and try one small shared streaming adaptation when the data, checkpoint and compute are ready.
- [Establish what an offline iPhone pilot can verify](issues/02-iphone-and-assistant.md) · Start with a signed native build on the confirmed phone and validate the judge route, hardware floor and assistant lifecycle separately.

## Not yet specified

- Independent judge access, permitted weights and recordings, fluent reviewers and independent rehearsal.

- Exact remediation for whichever variety or phone metric is weakest in the first measurements.
- Final iOS support floor and deployment model revision, pending target-phone and benchmark evidence.
- Assistant release estimate once local Kurdish replies, speech synthesis and locked-screen behaviour have been tested.

## Out of scope

- Remote inference, a Mac-to-phone service, publication and competition submission without separate authorization.
- Android delivery for the first pilot.
