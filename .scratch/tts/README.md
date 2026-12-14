# Spoken replies (text-to-speech) · 14 December 2026

Agent 5 of the [parallel plan](../../briefs/2026-12-14-parallel-plan.md). Goal: the app reads Kurdish text aloud, offline.

## Result

- **Sorani pick:** RevgeAI **Vekol** (`RevgeAI/vekol-tts-ckb-edge`). Piper VITS, 22.05 kHz, 77 MB ONNX. Reads Arabic-script letters directly, so it needs no espeak.
- **Kurmanji pick:** **berfin_renas** (`vits-piper-ku_TR-berfin_renas-medium-int8`). Piper VITS with espeak `ku`, 2 voices, 23.6 MB. Already packaged for sherpa-onnx.
- **Code:** `EveryKurdishVoice/Speaker.swift` typechecks and links for iOS arm64 against the app's current sherpa-onnx 1.13.4 and ONNX Runtime 1.27.
- **Update, 14 Dec 2026:** the owner approved non-commercial voices and the three downloads; the manager downloaded them (checksums OK). Done in this worktree:
  - `LocalAssets/sherpa-onnx.xcframework` is now the **TTS build** v1.13.4. The old no-tts build is kept as `LocalAssets/sherpa-onnx-no-tts.xcframework.backup`. `c-api.h` is identical, so the streaming API is unchanged.
  - The app **builds for iPhone** (Debug, generic iOS device) with the new library. `Speaker.swift` links against it, with the real TTS code (espeak inside, no "not enabled" stub).
  - Vekol converted with `convert_vekol.py`: `LocalAssets/tts/sorani/` (`model.onnx` 77 MB with sherpa-onnx metadata, `tokens.txt` with 47 letters, `NOTICE`).
  - Kurmanji ready: `LocalAssets/tts/kurmanji/` (`model.onnx` 22 MB int8, `tokens.txt`, `espeak-ng-data/`, `MODEL_CARD`).
- **Not done:** nothing has been heard yet. sherpa-onnx can't run on this Mac (iOS-only library), so the first sound will be on the iPhone, when the manager says it's free.
- **Main risk:** Vekol is a Piper voice that reads letters. sherpa-onnx normally uses that mode for MMS voices, and Piper voices for espeak. If Sorani sounds wrong or doesn't load, the fix is in the metadata (`convert_vekol.py`), not the app.

## Candidates (checked on Hugging Face and GitHub, nothing downloaded)

| Model | Variety | Type | Size | Licence | sherpa-onnx ready | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| **RevgeAI/vekol-tts-ckb-edge** | Sorani | Piper VITS, characters | 77 MB | CC-BY-NC-4.0 | convert: make `tokens.txt` and metadata from `model.onnx.json` | 27 h Sorani base plus voice fine-tune. Only small Sorani model trained on real Sorani data. No MOS. |
| razhan/mms-tts-ckb | Sorani | MMS VITS | 145 MB | none stated (MMS base is NC) | convert (`vits-mms.py`) | Empty model card. Fallback. |
| roshna-omer/mms-vits-ckb | Sorani | MMS VITS | 145 MB | says MIT, base is NC | convert | Hobby fine-tune, no evaluation. |
| PawanKrd/tts-ckb | Sorani | MMS VITS | 145 MB | gated | convert | Needs login; not checked. |
| VITS-OpenBible-Central-Kurdish | Sorani | Coqui VITS | ~1 GB .pth | CC-BY-SA-4.0 | export effort unknown | The only Sorani voice with a commercial-use licence. Bible-reading style. |
| aranemini/central-kurdish-tts | Sorani | F5-TTS | 5.4 GB | CC-BY-NC-ND | no | Too big for the phone. |
| Sorani SpeechT5 / LLM-TTS models | Sorani | various | 0.6–2.5 GB | mixed | no | Too big, or need a vocoder. |
| **vits-piper-ku_TR-berfin_renas-medium-int8** | Kurmanji | Piper + espeak `ku` | 23.6 MB (fp32 80 MB) | CC-BY-NC-4.0 | **yes** | 2.7 h studio data, 2 speakers. |
| atenax/kurmanci-tts-piper | Kurmanji | Piper + espeak `ku`, 90 speakers | 77 MB | MIT (Common Voice CC0 data) | convert (add metadata) | DNSMOS ~3.4 for the best speakers. Best licence for Kurmanji. |
| facebook/mms-tts-kmr-script_latin | Kurmanji | MMS VITS, 16 kHz | 145 MB | CC-BY-NC-4.0 | convert | Bible voice. No uroman needed. |

Facts: Meta MMS has **no Sorani voice** (`facebook/mms-tts-ckb` does not exist). espeak-ng has Kurdish only in Latin script (Kurmanji), so Sorani voices must read characters. No Badini, Southern Kurdish or Hawrami voice was found.

## What the "no-tts" build means

The app links `sherpa-onnx v1.13.4 ios-no-tts`. Its TTS functions exist but are stubs: `SherpaOnnxCreateOfflineTts` logs "TTS is not enabled. Please rebuild sherpa-onnx" and returns nil. So `Speaker.swift` compiles and links today, and `Speaker(...)` throws `.modelLoad` at run time.

Options:

1. **Swap in the TTS build of the same version (recommended).** `sherpa-onnx-v1.13.4-ios.xcframework.zip`, 17.0 MB, from the k2-fsa/sherpa-onnx GitHub release v1.13.4. Same C API, so `StreamingTranscriber.swift` keeps working. It adds espeak-ng and piper-phonemize code, so the app grows a few MB.
2. ONNX Runtime directly: possible for the Sorani character voice (look up each letter in the id map, run one model), but Kurmanji needs espeak phonemes, which means building espeak-ng ourselves. More code, no gain.

## Approvals (given 14 Dec 2026: NC voices OK for now, all three downloads)

1. **Licence.** All the picks are **non-commercial** (CC-BY-NC-4.0). `brain/projects/assistant.md` says MMS voices were excluded for that reason; today's decision says to use the best public models for research and testing. Is NC fine for now?
2. **Downloads:**
   - `sherpa-onnx-v1.13.4-ios.xcframework.zip`, 17.0 MB, github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.4 (replaces the no-tts xcframework in `LocalAssets/`).
   - Vekol `model.onnx` (77.1 MB) and `model.onnx.json` (2 KB), huggingface.co/RevgeAI/vekol-tts-ckb-edge.
   - `vits-piper-ku_TR-berfin_renas-medium-int8.tar.bz2`, 23.6 MB, github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models.

## Hook-up the manager needs to do

- Add `Speaker.swift` **and `SpokenText.swift`** to the app target in `project.pbxproj`.
- Replace `LocalAssets/sherpa-onnx.xcframework` with the TTS build (after approval).
- Copy `LocalAssets/tts/sorani` and `LocalAssets/tts/kurmanji` from this worktree to the app's `Documents/tts/` on the phone (Files app or Xcode's Devices window). The folders are ready to copy.
- Sorani clean-up: Latin `? , ;` become `؟ ، ؛` (the voice knows only Arabic marks). Numbers, times, dates and phone numbers are turned into words first (`SpokenText.swift`, see below).
- Locked screen: add `audio` to `UIBackgroundModes` in `Info.plist`.
- Use: `let speaker = try Speaker(.sorani)` once (loading takes time), then `try await speaker.speak(answer)`. Cancel the task to stop. `speaker.save(text, to:)` writes a WAV for tests.
- If the microphone is running, `Speaker` keeps its play-and-record session; otherwise it sets `.playback` with `.spokenAudio`.

## Next steps (after approval)

1. ~~Convert Vekol~~ done 14 Dec 2026.
2. On the iPhone, call `save(_:to:)` on a few public Kurdish sentences, pull the WAVs and listen.
3. On the iPhone (after the manager queues it), log `EKV_TTS_COST` (render time per sentence) and check the voice is warm enough.

## Badini, Southern Kurdish and Hawrami · 14 December 2026

**There is no open on-device voice for any of the three.** Meta MMS has none (`mms-tts-sdh`, `-hac` and `-lki` don't exist), espeak-ng has no `ckb`, `sdh` or `hac`, and the only Badini voices (computeram CosyVoice3) are 6.7 GB. So the options are our two voices, or training a voice later (needs owner approval).

### Test: do our two voices carry over?

`roundtrip.py`: the Sorani voice (Vekol, run with ONNX Runtime on the Mac) speaks public sentences in each dialect. That dialect's own Whisper recogniser types back what it heard, and we score the character error rate (CER). The Sorani-on-Sorani row is the baseline: it includes the recogniser's own mistakes. Samples are tiny (2–8 sentences), so read these as rough signals. Full output: `roundtrip-2026-12-14.json`. The audio, ready to listen to, is in `LocalAssets/tts/samples/` (git-ignored).

| Dialect | Text | Recogniser | Round-trip CER | Same recogniser on real people |
| --- | --- | --- | --- | --- |
| Sorani (baseline) | 8 FLEURS sentences | whisper-base-ckb | 18.5% | not measured |
| Hawrami | 2 public sentences | app's Hawrami Whisper | 23.3% | 6.3% |
| Southern Kurdish (Kalhori/Feyli) | 3 public sentences | whisper-base-sdh | 34.4% | 14.1% |
| Laki | 3 public sentences | whisper-base-sdh | 48.3% | not measured |
| Badini in Arabic script | 7 reply phrases, transliterated from Latin | Kurmanji Whisper | 33.9% | 18.9% |

What it shows:
- **Hawrami and Southern Kurdish:** the Sorani voice is understood, close to its Sorani baseline. It will sound like a Sorani speaker reading the dialect. Their extra letters (ۊ ڎ ۉ) are now mapped to the nearest Sorani letters in `Speaker.swift`.
- **Laki:** much weaker. It's usable only as a fallback.
- **Badini:** the Sorani voice reads Badini written in Arabic script poorly. Badini is a Kurmanji dialect, so the Kurmanji voice (berfin_renas, Latin text through espeak `ku`) is the natural fit. It can't be tested on the Mac (no espeak here); test it on the iPhone.

### Recommendation

- **Badini → Kurmanji voice** (berfin_renas, already in the app). Badini text written in Arabic script must first be converted to Latin. That is a mechanical letter mapping (`to_arabic` in `roundtrip.py`, reversed) and still to be written.
- **Southern Kurdish and Hawrami → Sorani voice** (Vekol, already in the app) with the letter mapping. No download needed.
- **Later, if the owner approves training:** a real Hawrami voice from `razhan/hawrami_speech` (CC-BY-4.0, about 4 h, 102 speakers). Southern Kurdish has no training data under a licence that allows it (the Bestun set is CC-BY-NC-ND).
- **Not recommended now:** `facebook/mms-tts-kmr-script_arabic` (145 MB, CC-BY-NC) as an Arabic-script Badini voice. It's over the 100 MB limit, and the Kurmanji voice already covers Badini.

## iPhone test · 14 December 2026

Build: branch `claude/spoken-replies-b2cdef` at d67f2dc plus a temporary test hook (Speaker added to the target, plus a `--speak-test` launch argument; neither committed, so the manager's hook-up stays separate). Debug build on the owner's iPhone 17 Pro Max, iOS 27.2.1, with sherpa-onnx v1.13.4 (TTS). Test: `Speaker.phoneTest()` (`--speak-test`). Log: `iphone-speak-test-1.txt`.

| Voice | Load | Render speed | Played aloud |
| --- | --- | --- | --- |
| Sorani (Vekol) | 436 ms | 80–253 ms per sentence, about 16× faster than real time | yes, 2 lines |
| Kurmanji (berfin_renas int8) | 568 ms | 244–500 ms per sentence, about 7× faster than real time | yes, 2 lines |

**Does it sound right?** The phone's WAVs were pulled back and typed out by the Mac's Whisper recognisers:
- Sorani "بەڵێ، گوێم لێتە." → "بەڵێ گوێم لێتە" (exact). The FLEURS sentence came back with only small slips. So the Vekol conversion (Piper voice through sherpa-onnx's character mode) works.
- Kurmanji "Erê, ez guhdarî te dikim." → "Ere ez guhdariy tedîkim"; "Wexta dermanê te hat." → "Waxta dermane tehat". Clear.
- Spoken times are weaker ("nine and a half" was partly misheard by both recognisers), possibly the recogniser, not the voice. The owner should listen to `sorani-1.wav` / `kurmanji-1.wav`.

Run 2 failed: the phone was locked ("device was not, or could not be, unlocked"). The manager accepted run 1 alone; the temporary test hook was removed.

## Spoken times · 14 December 2026

On the phone, "nine and a half" was partly misheard. On the Mac (`try_times.py`), the Sorani voice read 6 reminder times in 5 wordings, and Whisper Sorani scored them. VITS output varies a little between runs, so the test ran twice.

| Wording | CER, run 1 | CER, run 2 |
| --- | --- | --- |
| Before: `کاتژمێر نۆ و نیو بەیانی بیرت دەخەمەوە` | 8.8% | not run |
| **Pauses: `کاتژمێر نۆ و نیو، بەیانی، بیرت دەخەمەوە`** | **6.6%** | **7.0%** |
| Izafe `نیوی بەیانی` / time at the end / time of day first | 7.7–13.7% | not run |
| Pause after `کاتژمێر` / `سەعات` instead / full stops | not run | 8.8–11.1% |
| Pauses, spoken slower (speed 0.87) | 8.3% | 5.3% |

Changed: commas around the time, in both Sorani and Kurmanji, and the default speed is now 0.9. "Nine" alone (نۆ) is still the hardest word; part of that is probably the recogniser. Kurmanji can't be tested on the Mac (no espeak), so it got the same commas by analogy.

## Numbers, times, dates and phone numbers · 14 December 2026

The voices can't read digits, so `SpokenText.spoken(_:_:)` writes them out before speaking. It is pure text, built test-first (`tdd` skill), and the tests run on the Mac:

```bash
.scratch/tts/tests/run.sh
```

What it does (Sorani / Kurmanji; Latin, Arabic ٠–٩ and Persian ۰–۹ digits all work):

| Written | Spoken (Sorani) | Spoken (Kurmanji) |
| --- | --- | --- |
| `2026` | دوو هەزار و بیست و شەش | du hezar û bîst û şeş |
| `٩:٣٠` / `9:30` | نۆ و نیو | neh û nîv |
| `17:45` | پێنج و چل و پێنج خولەک، ئێوارە | pênc û çil û pênc deqîqe, êvarê |
| `07501234567` | سفر حەوت پێنج سفر، یەک دوو سێ، چوار پێنج شەش حەوت | sifir heft pênc sifir, yek du sê, … |
| `14/12/2026`, `2026-12-14` | چواردە، مانگی دوازدە، دوو هەزار و بیست و شەش | çardeh, meha diwanzdeh, du hezar û bîst û şeş |

Rules:
- A written 9:30 has no part of the day, because it could be morning or evening. 24-hour times (13:00 and later, or 0:xx) add one.
- Phone numbers are numbers that start with 0 or +, at least 7 digits. They are read digit by digit, in the written groups or 4-3-4 for Iraqi mobiles.
- Any number over 9 digits is read digit by digit.
- Kurmanji 12 is now "diwanzdeh" (standard) instead of "dozdeh".

Not handled yet: decimals, percentages, money and ordinals ("the 3rd"). Kurdish month names aren't used ("month 12"), so the wording is the same in every region.

## Review fixes · 14 December 2026

From `.scratch/reviews/2026-12-14-integration.md`:
- **Digits dropped (high):** already fixed by `SpokenText.swift` (commit 1e4da15). The review saw the older Speaker; the integrator must add `SpokenText.swift` too.
- **An older reply stopped a newer one:** each `speak` now takes a turn number and only the newest call cleans up. A new reply first drops whatever is still queued. Buffers are scheduled directly on the actor, so none can land after a newer stop.
- **Other apps stayed quiet:** after speaking, the session is deactivated with `.notifyOthersOnDeactivation`, unless the microphone's play-and-record session is running (wake listening).
- **Out-of-date comment:** fixed.
- **Self-checks:** the tests now cover sentence splitting and reply phrases (`.scratch/tts/tests/run.sh`, all pass). These checks describe code that already worked, so they passed on their first run. The audio fixes (turns, session release) need the iPhone and are **not tested yet**.

## Round trip of every Sorani reply phrase · 14 December 2026

`phrase_check.py`: Vekol speaks each phrase (speed 0.9, exactly the text `SpokenText.normalised` gives the voice), and **the app's own live Sorani model** (INT8, greedy, 320 ms chunks, on the Mac) types it back. The phrase list comes from the Swift code (`tests/phrases/main.swift`), so the check always tests the real wording.

**Pass rule** (set before the fixes): the character error rate (spaces ignored, averaged over the takes) is at most 15%, **and** the key words (a reminder's hour, every phone digit, a date's day and month) are heard in at least 2 of 3 takes. The voice varies a little each time, so a single take is noisy.

| | Pass | Results |
| --- | --- | --- |
| Before | **13 / 18** (3 takes) | `phrase-check-before.json` |
| After | **18 / 18** (5 takes) | `phrase-check-after.json` |

Fixed:
- «باشە، کرا.» (done) → «باشە، تەواو بوو.»
- «باشە، نایکەم.» (no) → «باشە، هیچ ناکەم.» (it was heard as «پاشان نایکەم»)
- **9:30:** «نۆ و نیو» blended into one sound in every wording tried, and the hour was lost. Sorani now says «نیو سەعات دوای نۆ» (half an hour past nine) and «پازدە خولەک دوای نۆ» for 9:15. "Nine" alone and the other half hours (دوو، سێ، دە و نیو) are heard fine, so only 9 changed. **This replaces the earlier example «٩:٣٠ → نۆ و نیو».** Kurmanji is unchanged (not testable on the Mac).
- 1:00 failed in one run and passed in others: that's noise, not a wording problem.
- Zero: the recogniser writes it «سەفەر», which is how it is said. The check accepts that spelling.

Caveat: this measures what the app's recogniser understands, which is a stand-in for an older listener. The owner should still listen.
