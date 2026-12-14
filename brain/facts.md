# Facts

True things agents may rely on and repeat. Add new facts with the date. If a fact changes, strike it through with the date and add the new one, never delete it.

## The project

- **2026-12-14** · Every Kurdish Voice is an offline Kurdish speech-to-text app for iPhone, built for the AI Olympiad 2026 (Kurdistan Region). The owner has entered the competition. Submission is no longer the planning driver; meeting all product requirements is.
- **2026-12-14** · The product goal: four varieties (Sorani, Kurmanji incl. Badini, Southern Kurdish, Hawrami), live text while speaking, automatic variety detection, voice reminders, Kurdish answers with spoken replies, all on the phone. Full list: [docs/design.md](../docs/design.md#confirmed-requirements).
- **2026-12-14** · Audience: every Kurdish speaker, of all ages (older and younger people) and all dialects. Owner's words.
- **2026-12-14** · Design rules from the owner: large text, a Kurdish interface (no English), and every action in two taps at most, ideally immediate.
- **2026-12-14** · Interface language: Sorani by default. Switch to the speaker's detected dialect, and let the user pick or change it at first launch or later.
- **2026-12-14** · Hard rule from the owner: the app never goes online. No network calls, no uploads, no analytics.
- **2026-12-14** · Setup is done by a family member (son, daughter, grandchild), not the older user: installing, choosing the language, adding contacts. Setup screens can be more detailed; daily use must stay simple.
- **2026-12-14** · Owner answers (interview Q10–21):
  - Always repeat back and confirm before acting on a request.
  - Wake word: "Bradar" (برادەر, "friend").
  - Must work with the phone locked. This is a requirement, not a wish.
  - All app output in Kurdish. Keep English interface text for now, for debugging only.
  - Wait about 3 seconds of silence before deciding the person has finished (older speakers pause).
  - Save a history of what people said.
  - All four dialects, mostly Sorani.
  - Priority: 1 live text, 2 answering questions, 3 reminders, 4 calling, 5 spoken replies, 6 everything else.
  - Android is needed later; plan it in docs/android-plan.md.
  - No spending at all: no paid GPUs, no subscriptions. Use free compute only.
  - No volunteer recordings. Test with Kurdish voices found online (prefer Creative Commons or public sources).
  - The owner works alone; no team.
- **2026-12-14** · Today the app shows text only after Stop. No public Kurdish model streams in 160 ms steps under a usable licence (88 model revisions checked). Live text needs a model we train ourselves.
- **2026-12-14** · Targets: first word on screen ≤ 300 ms, final text ≤ 800 ms after speech ends, processing ≤ 0.3× real time. These are competition targets, not pass/fail rules.

- **2026-12-14** · Sorani spelling for app text: ی (not ي/ى), ک (not ك), ە for the vowel, ه (not ھ) for /h/, no ZWNJ, digits ٠–٩. iOS's `ckb` locale (CLDR) misspells some names («کانونی یەکەم», «ھەینی»), so the app uses its own month and weekday lists. Sources: `.scratch/kurdish-qa/spelling-sources.md`.

## Code and tools

- **2026-12-14** · Public GitHub repo: https://github.com/BarziBahadin/Every-Kurdish-Voice (branch `main`). Anyone can read it.
- **2026-12-14** · Model weights are never in Git. They ship separately with a `SHA256SUMS` file. `ios/EveryKurdishVoice/LocalAssets/` is git-ignored.
- **2026-12-14** · Runtimes: whisper.cpp 1.7.5 (Hawrami, Kurmanji, Southern), ONNX Runtime 1.27.0 from Microsoft's NuGet package (Sorani; upgraded from 1.24.4 so sherpa-onnx can run), sherpa-onnx 1.13.4 (streaming test).
- **2026-12-14** · Test phone: the owner's iPhone 17 Pro Max, iOS 27.2.1. Mac: Apple M1, 8 GB RAM, Xcode 27.2. The Mac cannot train models.
- **2026-12-14** · Codex worked on this project before Claude Code. Its skills live in `.agents/skills/` and are linked into `.claude/skills/`. `CLAUDE.md` loads `AGENTS.md`, so both agents follow the same rules.

- **2026-12-14** · Interface (branch `claude/simple-ui-daeb16`): one big Speak button, auto-stop on by default, model picker and samples moved to Settings (samples Debug-only), first-launch family setup for the interface language. Strings live in `ios/EveryKurdishVoice/Localizable.xcstrings`: Sorani done; Kurmanji, Southern and Hawrami need a fluent reviewer (Southern and Hawrami are Sorani placeholders). English shows only in Debug builds. Xcode stores Kurmanji as `ku.lproj`.
- **2026-12-14** · The auto-stop pause is 1.2 s, set by `quiet >= 19_200` in `Microphone.swift` (`SpeechWindow.append`). The owner wants about 3 s (`48_000`); not yet changed.
- **2026-12-14** · Local branch `integration` (not pushed) joins main + iOS-native UI + reminders + calling. Calling is asked first on every transcript, then reminders; a call needs a spoken or tapped «بەڵێ». Spoken replies and answers are not merged yet. ~~Spoken replies and answers are not merged yet.~~ (2026-12-14: both merged now.)
- **2026-12-14** · `integration` has a second target, `ListeningWidget` (Live Activity + Control Center button). Action Button → «گوێ بگرە» → listens locked for «برادەر». Not yet tested on the iPhone.
- **2026-12-14** · UI polish (branch `claude/ui-polish-d5da23`): Siri-style wave and a green ring while listening, start/stop system sounds (1113/1114) and haptics, a family photo grid on the main screen (one tap → «بەڵێ» → call), Settings → Display (light/dark/system, in-app high contrast), Kurdish flag accent colour (`AccentColor` asset, with dark and Increase Contrast variants), and a code-drawn app icon (`tools/make-app-icon.swift`). ~~The family grid uses contacts named with family words, else contacts with photos; iOS gives apps no access to Phone favourites. Switch it to the setup roles once `claude/calling-420690`'s roles are merged.~~ (struck 2026-12-14)
- **2026-12-14** · Family grid: setup roles (`FamilyBook`) first; with none, only contacts saved with a family word (`FamilyPicker`, Mac check in `.scratch/ui-polish/`). Never strangers. iOS gives apps no access to Phone favourites.
- **2026-12-14** · On `integration` the family photo grid reads the calling roles (`FamilyBook`): linked roles first, labelled with the role word (دایک, باوک…). Settings → «خێزان و کەسی فریاکەوتن» sets each role and the emergency contact. All 6 phone checks passed on the iPhone; History cleared.
- **2026-12-14** · `integration` review fixes: reminders and prayer-time questions are routed before calling (`Routing.swift`); a confirmed call is spoken first, then dialled (`speakThenDial`); an interruption keeps a pending «بەڵێ» question; the Lock Screen shows only states, never words or contact names.
- **2026-12-14** · A confirmed call is dropped if its spoken reply is cancelled (Stop, Cancel, a newer request). If the wake mic dies, the Lock Screen shows «مایکرۆفۆن کار ناکات» for a minute. Open owner questions are in `.scratch/reviews/2026-12-14-integration-2.md` (main checkout).
- **2026-12-14** · WhatsApp calls are behind a Settings switch, off by default, until the owner decides. The family grid has a red «یارمەتی» tile for the emergency contact. A reply that is not yes or no now drops the waiting question and is routed as a new request. One shared letter normaliser: `KurdishText.letters`. Lock Screen text follows the app language.
- **2026-12-14** · Language: Settings and first launch offer five varieties (Sorani default). The app asks «switch language?» once, after two sentences in another detected dialect (Automatic model only). The choice sets the interface language, not the recogniser (detection stays automatic, per decisions).
- **2026-12-14** · Action Button: App Shortcuts must be declared only in the app target (a copy in the widget extension can hide them). The easiest owner path is Settings → Action Button → Controls → «گوێ بگرە»; family setup has a guide. Check: `.scratch/simple-ui/check-app-intents.sh`.

## Measured results (development clips, not independent)

- **2026-12-13** · Sorani CTC on iPhone: 8.51% CER, 47.20% WER, 20 FLEURS clips, about 2.1 s per clip.
- **2026-12-13** · Kurmanji Whisper on iPhone: 18.89% CER, 54.48% WER, 20 Kobani clips.
- **2026-12-13** · Southern Kurdish on iPhone: 14.07% CER, 43.70% WER, 73 DOLMA clips. All 8 speakers are also in that model's training data.
- **2026-12-13** · Hawrami Whisper on Mac: 6.30% CER, 37.68% WER, 10 clips. No phone benchmark yet.
- Score with [engine/evals/asr](../evals/asr/README.md), using the rules in [release-status.md](../docs/release-status.md#reporting-rules-for-the-pilot).
- **2026-12-14** · Latency bench (Mac, busy, 20 FLEURS ckb test clips): final text 73 ms median ✅, RTF 0.175 (2 threads) / 0.309 (1 thread), first word 672 ms median ❌ (target 300). The 320 ms model is the limit; iPhone run pending. `engine/evals/asr/results/2026-12-14-latency-mac.md`.
- **2026-12-14** · iPhone latency bench (1 run per variant): first word 569 ms median ❌, final 38–48 ms ✅, RTF 0.112 (2 threads) / 0.127 (1 thread) ✅, 177 MB. The 320 ms model limits the first word. `engine/evals/asr/results/2026-12-14-latency-iphone.md`.
- **2026-12-14** · RTL: SwiftUI views follow `.environment(\.layoutDirection)`, but navigation bars, alerts, menus, swipe actions and text fields are UIKit and follow the iPhone's language. iOS's `Locale` also calls sdh and hac left to right. The app now sets `AppleLanguages` and forces UIKit's direction from `InterfaceLanguage` (Mac check: `.scratch/rtl/`). Not yet seen on the iPhone.
- **2026-12-14** · UI v2 prototypes (A calm, B warm) are in `.scratch/ui-v2/` on branch `prototype/ui-v2`; the owner picks one before the full build.
- **2026-12-14** · Older voices: the Hawrami model gets 37% CER on Hewramî speakers aged 75–85, against 18% on younger speakers (20 segments, references unchecked). Long pauses make the model add words. [Results](../engine/evals/asr/results/2026-12-14-older-voices.md)
- **2026-12-14** · Design A (calm) is built on branch `claude/ui-polish-d5da23`: shared views in `ios/EveryKurdishVoice/DesignA.swift`, Mac checks in `.scratch/ui-v2/check/`, Mac renders of the real views via `.scratch/ui-v2/render-screens.sh`. Arabic-script Kurdish gets 0.35× line spacing. Not yet seen on the iPhone.
- **2026-12-14** · Entry submission: the organisers haven't fully explained how to submit yet. The owner will handle the email and the second-person test. Deadline in the roadmap: 15 Dec 23:59. Keep main ready to freeze.
- **2026-12-14** · Russian output bug: Automatic mode uses OmniASR CTC, which is multilingual; on unclear speech it wrote Cyrillic («срачепа»). Fix: greedy decoding now picks only tokens Kurdish can be written with (`KurdishText.allowedTokens`; 177 Cyrillic tokens and every other script blocked). AppleLanguages is now [interface language, en]. Whisper fine-tunes already force their language token. Check: `.scratch/kurdish-only/`.
- **2026-12-14** · Live engine is model-agnostic: Documents/streaming/model.json names encoder, decoder, joiner, tokens and chunkMs (default: today's Sorani model, 320 ms). Partials are sent after every chunk; the bench logs firstPartialMs. See `.scratch/live-model/README.md`.
- **2026-12-14** · UI rejected rounds: Design A "bland", v3 (Sunrise/Kilim) "bland", v4 (glass/playful/dark/Kurdish art) "childish… a colouring book". What the owner wants: premium and restrained (Apple Weather/Fitness, Revolut, Things), one brand colour + gold, no illustrations or patterns. Prototypes on branches `prototype/ui-v3..v5`.
- **2026-12-14** · v5 deep teal is built on branch `claude/ui-indigo` (name kept from the first pick). Colours are tokens in `Palette` (`Theme.swift`); every text and icon pair is measured for WCAG AA in `.scratch/ui-v2/check/` (74 checks). Filled buttons use one fill (`brandFill`) in both modes, since no single dark-mode teal is both readable on the dark card and readable under white text. Not yet seen on the iPhone.
- **2026-12-14** · First-word gap: scorecard 934 ms vs bench 569 ms is clip choice (3 dev clips vs 20 test). The app path adds ~0 ms in replay; the model returns blanks for up to 2 s. Non-model cuts (683ddbb): preload and warm up the live model, 10 ms mic buffers. Tap sizes still to check on the phone (EKV_MIC_TAP). `engine/evals/asr/results/2026-12-14-latency-gap.md`.
- **2026-12-14** · Phone has main f1f7cef plus the fine-tuned Sorani live model (amin-khattab-sorani-320-ft-fleurs, via Documents/streaming/model.json; old files kept, delete model.json to fall back). The app loaded it and transcribed a FLEURS clip in Kurdish.
- **2026-12-14** · Hawrami 24.77% CER (Mac, 100 hawrami_speech test clips): 5.6 pts are spelling and encoding conventions (sukun vowels, ك, LRM), so it is 19.1% with fair normalisation and 18.4% with beam 5. About 18% is real recognition error, which needs training. See `engine/evals/asr/results/2026-12-14-hawrami-errors.md`.
- **2026-12-14** · Owner: the deadline is tomorrow (15 Dec). Plan: 160 ms Sorani on the phone today, then freeze tomorrow (engine/tools/freeze-entry.sh is ready).
- **2026-12-14** · De-AI pass on `claude/ui-indigo`: `Color.gold` is gone (only `orbGold`, the orb), so gold elsewhere cannot compile. The Mac checks also scan the view sources: no shadows or gradients, and no centred text in DesignA. Before/after renders: `.scratch/ui-deai/before-after.png`. Not yet seen on the iPhone.
- **2026-12-14 ~17:10 · Pause point (owner left with the Mac open in the car):**
  - The 160 ms Sorani scoring (3 Python workers) is running on the Mac, ETA about 17:30.
  - The 160 ms model is ACTIVE on the iPhone but untested there; the 320 ms backup is in Documents/streaming-320.
  - Kaggle ekv-live160 v3 is running, result about 22:30.
  - The ekv-sorani-160 fine-tune notebook is ready but not launched (launch only if 160 ms is >0.5 pt worse).
  - Main is at 0cdb144, not pushed.
  - Next: score 160 ms → iPhone bench → fill the docs/entry 160 ms row → freeze tomorrow.
- **2026-12-14** · 160 ms ft Sorani model on iPhone (1 run): first word median 439 ms (p95 1940), final 54 ms, RTF 0.186. It is the active model; the 320 ms backup is in Documents/streaming-320.
- **2026-12-14** · App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner picks before the icon is replaced. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.
- **2026-12-14** · 160 ms Sorani accuracy (Mac, 922 FLEURS ckb test, INT8, greedy, folding scorer): 12.86% CER, 40.38% WER; 320 ms on the same scorer 12.03% / 38.35%. The older 12.31% predates letter folding. Entry docs, WBS 3.2.x and root README now carry these numbers. Freeze dry run 2 with the local 160 ms copy: 12 checksums, nothing flagged; the real freeze must use the phone's Documents copy.
- **2026-12-14** · App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five ("none"). Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) is waiting for the owner. The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.
- **2026-12-14** · App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five ("none"). Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) went to the owner, who picked D (one unbroken gold ribbon wave); round 3 (D1–D5, `contact-sheet-3.png`) varies it. The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.
- **2026-12-14** · App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five ("none"). Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) went to the owner, who picked D (one unbroken gold ribbon wave); round 3 (D1–D5) was "too plain"; round 4 (E1–E5, `contact-sheet-4.png`) adds lighting, glow, pattern and gem gradients. Note: names E1–E5 (round 4) differ from E-two-voices-coral (round 2). The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.
- **2026-12-14** · Phone now runs main ef61f09 (teal de-AI UI), installed over the old app; 160 ms ft Sorani still active (model.json, chunkMs 160), 320 ms backup kept in Documents/streaming-320. --live-replay: 3/3 FLEURS ckb clips pass, flush 31–61 ms, RTF 0.199. Log: .scratch/live-sorani/iphone-live-replay-main-ef61f09.txt. Worktree builds need LocalAssets symlinked from the main checkout.
