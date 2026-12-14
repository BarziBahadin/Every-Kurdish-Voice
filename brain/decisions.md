# Decisions

What was decided, when, by whom and why. Newest at the bottom. Open decisions live in [the roadmap](../docs/roadmap.md#decisions-only-you-can-make) until they're made, then move here.

| Date | Decision | Why |
| --- | --- | --- |
| by 2026-12-13 | Run recognition on the phone, offline, instead of a hosted API. | Privacy, airplane mode, competition credit for on-device. |
| by 2026-12-13 | The user rejected a required manual dialect selector. Detection must be automatic. | Product requirement. |
| 2026-12-13 | Replace Meta OmniASR LLM with OmniASR CTC for Sorani on the phone. | 2.85 s vs 39.99 s on the first clip; some extra word errors accepted. |
| 2026-12-13 | Stop rerunning existing models; only check new releases. | Owner request; the results were already saved. |
| 2026-12-14 | Claude Code replaces Codex as the main agent. Codex's skills stay. | Owner's choice. |
| 2026-12-14 | `docs/roadmap.md` is the single current plan; older plan files are history. | Six overlapping trackers hid the real state. |
| 2026-12-14 | The GitHub repo is public. | Owner's choice, made knowing the docs include internal planning. |
| 2026-12-14 | The owner has entered the competition; the focus is now all product requirements. | Owner's choice. |
| 2026-12-14 | Implementation started. App code and dependencies may change; training, paid compute and deployment still need approval. | Owner said "start coding". |
| 2026-12-14 | First live-text step: sherpa-onnx with a free English streaming model, to prove the pipeline on the phone before training. | Tests runtime speed without spending on training. |
| 2026-12-14 | ONNX Runtime upgraded to 1.27.0 from Microsoft's official NuGet package (not a third-party repack). | sherpa-onnx needs API 27; official source keeps licence records simple. |
| 2026-12-14 | Set up the agent system from Greg Isenberg's guide: memory folder, briefs, skills, evals, taste, routines. | Owner request. |
| 2026-12-14 | Drop the English streaming test model. Live text will be tested only with a Kurdish model. | Owner: "we don't need" the English voice model. Consequence: no on-phone streaming speed test until a Kurdish model is trained (D2). |
