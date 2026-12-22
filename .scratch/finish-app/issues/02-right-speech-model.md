# 02 · The right speech model
Status: done (merged 22 Dec 2026)

Goal: a Sorani speaker sees live words by default, and short commands are written by the live model.

Files: `EveryKurdishVoiceApp.swift` (`SpeechModel`, `DictationSession` model choice, `preloadModels`, `languageChosen`, `startRecording`, `finishRecording`, `detectDialect`, `LocalRecognizer`, model picker in `SetupView`), `LanguageSettings.swift`, `KurdishText.swift`, `OmniASRTranscriber.swift`, `OmniASRBridge.mm`. Tests: `.scratch/language/`, `.scratch/live-model/`, `.scratch/kurdish-only/`.

## Do
1. **Default.** Put the choice in one small pure function (chosen dialect, installed models, saved manual choice → model) in a file the Mac tests can compile. Sorani uses `.soraniLive` when its files are installed, else OmniASR, else a clear Kurdish "model missing" message, never the Hawrami model. Kurmanji/Badini, Southern and Hawrami keep their Whisper models.
2. **Remember** a model picked by hand and the "stop by itself" setting across restarts. "Detect automatically" stays available. Choosing a dialect clears the manual pick.
3. **Switch at once** when the dialect changes, including back to Sorani.
4. **Memory.** Load OmniASR only when it will be used and free it when another model is chosen or on a memory warning (not in the middle of a decode). Prepare only the chosen model at launch, plus the live model if wake listening needs it.
5. **Dialect detection** must never delay the next recording: run it when idle, cancel it when a recording starts, and check cancellation between models.
6. **Letters.** For Sorani, Southern and Hawrami, OmniASR's token mask also blocks Latin letters; Kurmanji and "Detect automatically" keep them.
7. **Main actor.** Use the first match in `handle` instead of matching the same sentence twice (pass it into `VoiceCommands.receive` with a default argument), run the match off the main actor, and load the voice off the main actor.
8. Build **Release** once as well as Debug. Debug-only code must not be needed by a user.

## Don't
Change decoding parameters, the blank penalty, `FirstWordRace` or model files. Keep every `--…` Debug test argument working.

## Done when
Model-choice tests cover each dialect × installed files × manual pick, letter tests pass, both builds succeed. Say what the phone must confirm (`EKV_LIVE_TEXT` after a fresh start, peak memory).
