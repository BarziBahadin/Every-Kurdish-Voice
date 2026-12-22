# 05 · Easier to use
Status: done (merged 22 Dec 2026)
Blocked by: 01, 02, 03

Goal: an older person can always get home, and knows what to say when the app didn't understand.

Files: `EveryKurdishVoiceApp.swift` views (`DictationView`, result screen), `DesignA.swift`, `CommandListScreen.swift`, `HomeCard` tests in `.scratch/ui-v2/check/`.

## Do
1. One-tap Home from every result. It clears the screen, not the History, so no confirmation. Open questions are cancelled, not hidden.
2. A visible "What can I say?" button on the home screen that opens the command list.
3. When a sentence looks like a request (starts with a request word or contains a command verb) but nothing matched, show and say one short hint with that button. Ordinary dictation gets no hint.
4. A clear message when recording stops at the 29-second limit.
5. A person who says a reminder without a time while locked hears a reply.
6. Every new control: a VoiceOver label, 44 pt or larger, works at the largest text size and right to left.
7. Kurmanji: list every place a Kurmanji user still gets Sorani (calls, Help, command buttons, camera, dial pad, microphone permission) and give them Kurmanji. Mark each new text for a native speaker.

## Done when
Mac checks cover the hint rule (at least 20 ordinary sentences give none) and home behaviour; the app builds.
