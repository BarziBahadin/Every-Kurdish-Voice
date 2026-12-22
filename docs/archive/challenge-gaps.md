# Challenge check: what we meet and what we don't

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

**14 December 2026.** This compares the app against the Ovanya challenge text the owner pasted today. The challenge is about Kurdish speech recognition: live words, all four varieties, offline, on an ordinary phone, and only Apache-2.0, MIT, CC BY or CC0 licences.

| Requirement | Now | Gap |
| --- | --- | --- |
| Words while you speak, first words ≤ 300 ms | Sorani only. Final text arrives 45 ms after speech ends | Kurmanji, Southern and Hawrami show text only after Stop |
| 160 ms slices, INT8, CPU | Sorani live model steps **320 ms**; INT8 ✅ | Needs a 160 ms model |
| Final text ≤ 800 ms | ✅ Sorani about 45 ms after the end, plus the owner's 3 s pause | The 3 s pause is a product choice. Report finalisation time separately from the pause |
| RTF ≤ 0.3 on a mid-range phone | 0.12 on an iPhone 17 Pro Max (high-end) | No mid-range phone. Approximate by limiting to 1–2 CPU threads and report that |
| 4 varieties | Sorani live; the other three after Stop | Live for all four |
| Weakest dialect reaches a minimum | Southern and Hawrami are weakest, with little data | Measure on public test audio (running), then improve the weakest |
| **Allowed licences only** | ❌ The live Sorani model (Amin-khattab) has **no licence**. ❌ The spoken-reply voices (Vekol, berfin_renas) are **non-commercial**. ✅ OmniASR CTC is Apache-2.0 | **Owner decision 2026-12-14:** accept the risk and keep the Amin-khattab model; not treated as a blocker. Lower priority: train our own live model from an Apache-2.0 base on CC0 and CC BY data. Keep the non-commercial voices out of the entry |
| Older voices, street noise, phone calls, mixed English | Not tested yet | Test with older-speaker audio (Hewramî over 60, MacKenzie), add noise, and add phone-band (8 kHz) copies of the test clips |
| Open data with consent | CV (CC0), FLEURS (CC BY), DOLMA and hawrami_speech (CC BY) | Owner chose no volunteer recordings, so the community donations are skipped |

## The fix: one model of our own, trained free on Kaggle

Train one streaming Zipformer at **160 ms**, INT8, starting from the Apache-2.0 English 20M model (desh2608). Train it on:

| Variety | Data | Licence |
| --- | --- | --- |
| Sorani | Common Voice ckb + FLEURS ckb train | CC0, CC BY |
| Kurmanji | Common Voice kmr + FLEURS-Kobani train | CC0, CC BY |
| Southern Kurdish | DOLMA Southern train | CC BY |
| Hawrami | DOLMA Hawrami + hawrami_speech train | CC BY |

Keep every test clip out of training, and add noise and phone-band copies to the training audio. Kaggle's free GPU gives about 30 hours a week; the estimate is about 5–15 A100-hours, so 1–2 weeks of free sessions. The result is fully licensed, steps 160 ms, and covers all four varieties in one model.

**The current Kaggle run** fine-tunes the Amin-khattab model. The owner decided (2026-12-14) to keep using it despite the missing licence, knowing the disqualification risk. Our own licensed model continues in the background at lower priority.

## Owner steps

1. Download Common Voice Sorani and Kurmanji with a free Mozilla Data Collective account. Only the owner can sign in.
2. Decide on spoken replies: keep the non-commercial voices for personal use only and leave them out of the entry, or turn them off.

## Licence note for the entry (2026-12-14, final)

~~The owner would ask Amin-khattab for a licence.~~ Dropped: Hugging Face's new-account limit stopped the post, and the owner decided to skip contacting the developer. The entry uses this disclaimer, and must not claim the developer was contacted:

> No licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, CC BY or CC0.
