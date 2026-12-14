# Pre-freeze review, 14 Dec 2026

Scope: `bece2b0..main` (f3c49ae), with extra care on `ef61f09..main` (user profile, F3 icon, entry docs).
Skill: `code-review`, run inline and bug-focused (no sub-agents, no builds: M1 shared). Read-only; nothing changed in code.
Areas: user profile (gender → wife/husband, first-run screen, storage), `KurdishText` guard, streaming recognizer + `model.json`, App Intents.
Entry docs: relative links in `README.md`, `docs/entry/README.md`, `docs/entry/RESULTS.md` all resolve; 12.86% / 439 ms agree across files.

Ranked by risk to the app or the entry tomorrow.

## 1. High: lock-screen listening says "Listening" when the live model can't load

- **Where:** `ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift:1378-1408` (`startWakeListening`), with `LocalRecognizer.prepare` swallowing errors at `:2210` and `try? await finished.value` at `:1405`.
- **Failure:** the streaming folder is missing a file, or `model.json` has a typo (easy during the 160 ms drop-in). Action Button → intent → mic starts, Live Activity shows «Listening · say برادەر», but every pass throws in `recognizer.live` and `try?` drops it. Nothing ever answers; no error anywhere.
- **Fix:** before `isWakeListening = true`, load the model with a throwing call (e.g. a `LocalRecognizer.prepareLive() throws` that calls `streamingDecoder()`), so `StartListeningIntent`'s catch ends the activity with `failed: true`. Optionally `stopWakeListening(failed: true)` after N consecutive pass errors.

## 2. Medium: a bad `model.json` gives a raw decoding error and no fallback

- **Where:** `ios/EveryKurdishVoice/LiveModel.swift:26`; cache at `EveryKurdishVoiceApp.swift:2226`.
- **Failure:** `model.json` without `name` or `chunkMs` (or a string `"160"`) throws `DecodingError`, not `.invalidConfig`; the user sees "The data couldn't be read…" and Live Sorani is dead even if the old v1 files are still there. Also, the decoder is cached for the app's lifetime, so a new model dropped in via Files only takes effect after the app is force-quit.
- **Fix:** wrap the decode: `do { … } catch { throw Failure.invalidConfig }`; consider `name` optional. Add "force-quit after swapping" to `docs/entry/SUBMIT-CHECKLIST.md` / the drop-in note.

## 3. Medium: changing gender orphans the spouse link

- **Where:** `ios/EveryKurdishVoice/Calling.swift:22-24` (`Role.choices`), used by `role(in:gender:)` `:184-187` and the Family list `EveryKurdishVoiceApp.swift:620`.
- **Failure:** user links «ژن» while gender is unset (or male), later picks Woman (or fixes a wrong tap). `roles[.wife]` stays in the file but the row is hidden, so it can't be seen or removed, and «خێزان / هاوسەر» now resolves to `.husband` (unlinked) → falls back to Contacts guessing or "ئەو کەسەم نەدۆزییەوە".
- **Fix:** in `saveProfile()` (`EveryKurdishVoiceApp.swift:910`), when gender changes, move `roles[.wife]` ↔ `roles[.husband]`; or show any role that has links regardless of gender.

## 4. Low-medium: gender left blank → spouse words always mean wife

- **Where:** `Calling.swift:110-111` and `:186`; first-run screen lets «Start» through with no gender (`EveryKurdishVoiceApp.swift:875`).
- **Failure:** a woman skips «About you», links her husband under «مێرد», says «پەیوەندی بە هاوسەرەکەم بکە». `choices(for: nil)` lists `.wife` first, «هاوسەر» matches wife → no link → Contacts search for «ژن…» → wrong person or "not found".
- **Fix:** when gender is nil and the word is a shared spouse form, prefer whichever of `.wife`/`.husband` has links in the book.

## 5. Low: an unreadable `family.json` is silently replaced by an empty book

- **Where:** `Calling.swift:45-55` (`FamilyBook.load`).
- **Failure:** the file exists but fails to decode (corrupt write, or a future build adds/renames a `Role` case and the owner installs an older build). `load` returns `FamilyBook()`; the next save (any gender tap, any Family edit) overwrites the file. All family links and the emergency contact are lost.
- **Fix:** if the file exists and decoding fails, rename it to `family.bad.json` before returning the empty book.

## 6. Low (verify on phone): Lock Screen Stop button may not stop the mic

- **Where:** `ios/EveryKurdishVoice/ListenIntent.swift:64-76`, used by `Button(intent:)` in `ios/ListeningWidget/ListeningWidget.swift:40`. `ListenIntent.swift` is compiled into both targets.
- **Failure:** if iOS runs `StopListeningIntent.perform()` in the widget-extension process, `Listening.shared.stop` is nil there: the activity ends but the app keeps recording (orange dot stays).
- **Check:** start via Action Button, lock, tap Stop on the Live Activity, watch for the orange mic dot. **Fix if it fails:** conform `StopListeningIntent` to `LiveActivityIntent` (runs in the app's process).

## 7. Low: `KurdishText.transcript` drops decomposed Kurmanji accents

- **Where:** `ios/EveryKurdishVoice/KurdishText.swift:36-40`.
- **Failure:** text with `e` + U+0302 (decomposed ê) keeps `e` and drops the accent; Arabic presentation forms (U+FB50–FEFF) are dropped whole. Today's models emit precomposed text, so this is latent.
- **Fix:** start with `letters(text.precomposedStringWithCanonicalMapping)`.
- Note: tokens 1 and 2 of the OmniASR vocabulary are empty strings, so `allowedTokens` allows them (`canWrite("")` is true). Harmless (they add no text), no change needed.

## 8. Low: drop-in assumes 80-dim fbank at 16 kHz

- **Where:** `ios/EveryKurdishVoice/StreamingTranscriber.swift:34`; `chunkMs` is only used by `warmUp()` (`:96`).
- **Failure:** a future drop-in with different features loads but decodes garbage or fails only at runtime.
- **Fix:** document the assumption next to `model.json`, or add an optional `featureDim` field.

## Checked, no issue found

- Profile storage: optional `gender`/`name` decode from older `family.json` (synthesised `decodeIfPresent`); file is protected until first unlock and excluded from backup.
- Settings ↔ Family screen: `saveProfile` mutates `calling.book` in place and `FamilySetupView` re-reads it `onAppear`, so neither overwrites the other.
- `LiveModel` path validation rejects `/` and leading `.`; missing files throw `.missingModel`.
- Streaming actor: sherpa calls don't suspend, so reentrancy at `await` points can't interleave decodes on one stream.
- `ListeningShortcuts` is in the app target only, as its comment requires.
