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
| 2026-12-14 | No money will be spent (owner). Training must use free compute (e.g. Kaggle's free weekly GPU hours) or none. | Owner answer to D2. |
| 2026-12-14 | No volunteer recordings; test with Kurdish voices from the internet. Consent-form work cancelled. | Owner answer to D3. |
| 2026-12-14 | Locked-screen use is required. Wake word "Bradar". Android is required later. | Owner answers to D5, D8 and the wake-word question. |
| 2026-12-14 | Priority order: live text, answering questions, reminders, calling, spoken replies, others. | Owner ranking. |

- **2026-12-14** · No model training: no time and no compute. Use the best publicly available model as-is (owner: "if this is the best publicly available model use it and that is it"). The Sorani training plan in `.scratch/sorani-training-data/` is shelved, not deleted.
| 2026-12-14 | Fine-tune the live Sorani model on Kaggle's free GPU (no money). Owner creates the Kaggle account. | Owner: "Yes, use Kaggle". Supersedes "no training" for free compute only. |
| 2026-12-14 | Keep the unlicensed Amin-khattab live Sorani model (and its Kaggle fine-tune) in the app and the entry, despite the challenge licence rule. Owner was told the disqualification risk. No contact with the developer. Our own licensed model continues at lower priority. | Owner in side chat: "continue with this no licence and tell project manager this will not be a problem". |
| 2026-12-14 | Ask Amin-khattab for an Apache-2.0 or MIT licence via a discussion on the Hugging Face model page. The owner posts it with their own sign-in (not posted yet; record the date once posted). Keep the model meanwhile. If no reply: the entry carries an honest disclaimer (no licence listed, developer asked with no reply, used for research/demo, full credit; everything else Apache-2.0, CC BY or CC0). Supersedes "no contact" above. | Owner in side chat. |
| 2026-12-14 | sherpa-onnx swapped to the TTS-enabled build (same version 1.13.4) for spoken replies. | Owner approved the voice downloads in chat: "do the voice also", "Yes, all three". |
| 2026-12-14 | Torch and brightness run without a «بەڵێ» confirmation: harmless and instantly reversible. Calls, messages, reminders and deletes still always confirm. | Manager decision under the owner's "decide small things yourself". |
| 2026-12-14 | The emergency contact shows as a red Help tile in the family grid. | Manager decision. |
| 2026-12-14 | No Android phone available. Android code is written but can't be run on a device yet; no emulator (project rule). | Owner. |
| 2026-12-14 | Licence request dropped: the owner could not post on Hugging Face (new-account limit). Keep the Amin-khattab model. The entry says: "No licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, CC BY or CC0." Do not claim the developer was contacted. Supersedes the licence-request row above. | Owner in side chat: "yes do that, skip this". |
| 2026-12-14 | Keep WhatsApp calling as a Settings switch, off by default. | Owner: "ya add that". |
| 2026-12-14 | Kurdish wording: «سەعات» for o'clock, «مۆبایل» for phone, «قوفڵ» for locked, «بوەستە» for Stop, «نا» for Cancel on yes/no screens, short command-style buttons. Android: small command-line install (JDK 17 + Android cmdline-tools + Gradle, about 500 MB), no Android Studio. | Owner: "OK to all". |
| 2026-12-14 | Competition entry build uses the sherpa-onnx `no-tts` library (no espeak-ng, which is GPL-3.0) and no spoken-reply voices. The disclaimer is corrected to read "Everything else is Apache-2.0, MIT, CC BY or CC0", because whisper.cpp, ONNX Runtime and Whisper are MIT. The owner's personal build keeps the voices. | Manager decision, so the owner's disclaimer stays true. |
| 2026-12-14 | ~~UI design: direction A (calm and minimal, Voice Memos style).~~ (struck 2026-12-14: replaced by v5 deep teal) | Owner: "Design A". |
| 2026-12-14 | Focus on the core from now on: our own fast streaming model for all 4 varieties (160 ms, Apache/CC data, Kaggle free). Extras (reminders, calling, answers, voices, Android, UI) are paused after their current work. | Owner: "Yes, focus on core". |
| 2026-12-14 | Core-model downloads approved: items 1–7 in docs/core-model.md (desh2608 base 83 MB to the Mac; on Kaggle FLEURS ckb, FLEURS-Kobani, DOLMA Southern and Hawrami, hawrami_speech, icefall, about 5.8 GB). Common Voice skipped (its terms forbid re-hosting). Training on free Kaggle approved. | Owner: "Yes, approve". |
| 2026-12-14 | Milestone M1 (competition entry) removed. Target dates removed from the WBS; the owner manages time. Work on M2 now, and do every step that needs only development without asking. | Owner. |
| 2026-12-14 | UI design: v5 indigo with a gold accent (premium, restrained). Replaces Design A. | Owner: "Indigo". |
| 2026-12-14 | UI design changed: v5 **deep teal** with a gold accent, not indigo. | Owner: "I like the deep teal colour more, not the indigo". |
| 2026-12-14 | UI design: v5 "deep teal" with a warm gold accent (premium, restrained; teal orb with a gold glow). Indigo was picked first, then swapped. | Owner: "Indigo", then "I like the deep teal colour more, not the indigo". |
| 2026-12-14 | Cancelled the 20M desh2608 160 ms Kaggle run (ekv-live160) and removed it from the plan. A better approach for M2 is to be chosen. | Owner: "cancel that and remove it in the plan, we will move to a better solution". |
| 2026-12-14 | Time left: 1 day. M2 path: today's fine-tuned Sorani model (Amin-khattab base) re-exported at 160 ms. If CER drops, run one short 160 ms fine-tune on Kaggle. Our own licence-clean model is postponed until after the deadline; the honest licence disclaimer stays. | Owner: "1 day". |
| 2026-12-14 | Let ekv-live160 (20M, 160 ms) finish on Kaggle as a side experiment; it isn't on the critical path. | Owner: "let the Kaggle run, it won't bother me". |
| 2026-12-14 | UI "de-AI" pass on v5 teal: flat grouped cards (no shadows or gradients), gold only on the orb, plain text rows, leading alignment, system type sizes (title3/body/footnote) and default margins. The orb glow stays. | Owner on the phone: "better than before… it looks heavily AI-generated". |
| 2026-12-14 | App icon: F3 Three waves, owner pick: a gilded gold ribbon wave over three faint background waves on teal. It replaces the green sun + speech-bubble icon. Dark variant uses the deeper F5 teal; tinted is the same in greys on black. Made by `docs/design/icons/src/appicon.py` (5 rounds in `docs/design/icons/`). | Owner picked D, then E2, then F3. |

- **2026-12-15** · Owner: forget the submission and its deadline; there is no information on how to submit. Don't ask for the rules again. Work continues on the app and models. The tag `entry-v1` stays.
- **2026-12-15** · Train Kurmanji on free Kaggle with the open Common Voice 15 copy (no Mozilla account). Owner: "Yes, start it".
- **2026-12-17** · Voice commands: 100, in code only, all dialects at once, after the button and «برادەر». Only calls, messages and deleting ask «بەڵێ». Unsure → the 3 closest as buttons. The app writes a message, the person taps Send. Permissions asked at first use. A command that keeps being confused is reworded or removed. Owner, in the grilling.
- **2026-12-22** · Saying Help again («یارمەتی») while the app is asking the Help question places that call at once, without «بەڵێ». The only exception to "calls always ask"; it applies only to the Help question. Approved by the owner.
- **2026-12-22** · Answering a question without «برادەر»: only a strict yes or no, alone, for 60 s, and never the app's own voice. Help from the room still needs «برادەر» or the button. Part of the audit plan the owner approved (step 4.2). Known risk: a TV saying only «بەڵێ» in those 60 s.
- **2026-12-22** · Android keeps calling from a locked phone after a yes, as before; an iPhone can't, so it asks to unlock first. Manager's choice, easy to undo.
- **2026-12-22** · «دەرمانەکەم خوارد» (I took my medicine) asks for a yes before it logs a dose, unless «ئێستا» (now) or «تازە» (just now) is said. Manager decision.
- **2026-12-22** · Without «برادەر», only «بەڵێ», «ئەرێ», "erê", "belê" and their spellings count as yes. «باشە», «تەواو» and "ok" don't: people say them all day. Manager decision.
- **2026-12-22** · Locked phone: no saved reminder is read aloud, even when it is named. Manager decision.
- **2026-12-22** · After a tap on Speak, listening for «برادەر» starts again by itself. Manager decision.
- **2026-12-22** · Reminders stay normal notifications; they don't ring like an alarm (owner). Known limit: silent mode mutes them and Do Not Disturb can hide them.
- **2026-12-22** · New look chosen: `.scratch/ui-v3/round-2.png` (one big button in a fixed place, two large family photos, calm teal on a warm background, red only for Help). Build it on iPhone, then Android (owner).
- **2026-12-22** · Store release plan (owner): the App Store and Play Store download is 200 MB at most; setup then downloads only the chosen dialect's model from our own server. Planned, not built. All models together are about 1.3 GB.
- **2026-12-22** · The app never fills the family list from Contacts by itself; only people someone chose are shown, and family setup has "Remove all family members" (owner; checked on their iPhone).
- **2026-12-22** · When the app doesn't understand, it offers Google's results inside the app, without an API. Only after a tap, because the words then leave the phone (owner asked for the search; the tap is the manager's choice).
