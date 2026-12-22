# 06 · «برادەر» in a real room
Status: done (merged 22 Dec 2026)
Blocked by: 01, 02

Goal: the wake word is answered with a TV on, and a locked person can answer «بەڵێ».

Files: `WakeWord.swift` (`WakeGate`), `WakeListener.swift`, wake code in `DictationSession`, `ListenIntent.swift`. Tests: `.scratch/wake-word/`, `.scratch/vad/`.

## Do
1. Check the wake word on each live update, not only after 2 s of quiet. Answer once per wake word.
2. Limit how long one segment can stay open; keep a wake word that crosses the cut.
3. Wait 3 s of quiet before a command ends (owner's rule).
4. While a yes/no question is open, a strict yes or no (`CallMatcher.answer`) counts without «برادەر». Other speech in the room must not answer it. Ignore the app's own voice.
5. Check microphone permission before showing "listening"; handle a Bluetooth or audio-route change; if listening stops, the Lock Screen says so.
6. The Lock Screen says "understood" only after something was understood.

## Safety
Room speech must never place a call. Test open call questions against at least 20 ordinary sentences.

## Done when
Tests feed blocks to the gate for: steady noise with a wake word, a long sentence, a wake word on the cut, a 2.5 s pause. The app builds. List what needs the phone, with battery and heat.
