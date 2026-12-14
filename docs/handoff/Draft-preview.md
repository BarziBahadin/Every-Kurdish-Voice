# Every Kurdish Voice · 14 December development build

Private source snapshot. The current Debug and Release builds compile for iOS. This revision has no recorded device results. The historical results and original installation guide cover the earlier final-only demo. Keep it available separately.

## How this revision behaves

- Choose Automatic when the OmniASR files are present, or select an installed model. Fresh installations without those files start in Hawrami. For the bundled samples choose Hawrami explicitly. The microphone path uses the selected model for short drafts. Fixed-variety choices remain available.
- **Recent speech** covers up to about six seconds, never an accumulated transcript. This local window is submitted after about 960 ms of incoming audio or a 400 ms pause when enough voice energy has been detected. Capture continues while decoding. Only the newest waiting draft is kept. Short recordings or slow inference can finish before any draft appears.
- **Stop** or the 29-second limit triggers one final transcription request using the entire WAV. Automatic mode starts with multilingual CTC. If vocabulary matches lead by at least two distinct words, a specialist can decode the audio again. Ambiguity and mixed Arabic and Latin text retain the multilingual output. This heuristic is sensitive to recognition errors and unequal dictionary coverage. The mixed-script check cannot recover words the first decoder missed.
- The bell menu offers an optional stop after 1.2 seconds of quiet and separate opt-in background recording. Pauses can cut off a sentence. Starting while locked or waking a suspended app is unsupported. Discard, cancellation and interruptions are intended to abandon the request.
- Optional voice level setup lasts five seconds. It measures the room and speech level in memory. No audio file or speaker identity is saved by setup. The threshold persists locally until deleted and affects draft and pause sensitivity only.
- The final review keeps the original, offers spelling and spacing suggestions and lets the user edit. Copy and Share use the displayed version. Drafts, manual edits and public samples cannot confirm a reminder.
- Spoken commands are parsed after final recognition. Examples include “Every Kurdish Voice remind appointment tomorrow at 9:30 morning”, “ئۆڤانیا بیرخستنەوەی داهاتوو” then “دواتر”, or “ئۆڤانیا ئەمڕۆ” then “ڕۆژی دواتر”. Confirm changes by recording a separate yes within 60 seconds. The user starts each turn. New conversation clears pending questions and temporary context while leaving scheduled alerts intact. Read reply requires a matching system voice. No general Kurdish question-answering or four-variety speech synthesis is bundled.

## Evidence and handoff boundaries

The decoder still processes clips. This build has no stateful 160 ms Kurdish CPU INT8 graph. No live latency, accuracy, real-time factor, reminder delivery, recording continuity or ordinary-phone claim has been verified on this revision.

For authorized future device checks, the Debug launch argument `--preview-reviewed-audio` uses the seven verified files and manifest specified in the project audio review. It leaves the older audio-only arguments intact. Public draft and final events include the raw hypothesis and a monotonic state-update time. The normal microphone timing markers omit transcript text. Run the project’s `.scratch/ovanya/report_drafts.py` on a saved single-run console log to summarize the seven development clips. A missing final counts as deletions. Inspect missing drafts even if the audio transport passes. State times exclude the display and cannot prove a first complete visible word.

Use the accompanying SHA256SUMS to identify this snapshot. The signing route, independent installation, source rights, checkpoint provenance, team details and judge access are open. Do not use this experimental revision as measured evidence.
