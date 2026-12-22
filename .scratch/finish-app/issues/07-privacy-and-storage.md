# 07 · Privacy and safe storage
Status: done (merged 22 Dec 2026)
Blocked by: 01, 03

Goal: people can delete everything the app keeps, nothing is lost by a damaged file, and private things stay private on a locked phone.

Files: `History.swift`, `Calling.swift` (`FamilyBook`), `VoiceCommands.swift` (storage, health replies), `FamilyPhotos.swift`, `SetupView`. Tests: `.scratch/history/`, `.scratch/voice-commands/actions/`, `.scratch/calling/`.

## Do
1. "Delete all my data" in Settings: one clear confirmation that lists what goes (history, family and emergency contact, notes, lists, health readings, profile, reminders and alarms, damaged copies). Models and settings such as language stay.
2. Delete single health readings and birth year from where they are shown, or by «سڕینەوە», with a yes.
3. A damaged family file is kept aside like History does, and the family is told on the setup screen; never overwritten silently. A file that can't be read because the phone hasn't been unlocked since restart is not "damaged".
4. Doctor's visit, medicine and "repeat" are not spoken on a locked phone when private; use the existing lock check. Logging a dose while locked may still say only "saved".
5. «دەرمانم خوارد؟» as a question must not log a dose. The recogniser writes no question mark, so also handle «ئایا…», and ask «بەڵێ» when unsure.
6. A failed save (full phone) is said and shown.

## Done when
Tests cover each point using temporary folders only, never real app data; the app builds; `docs/privacy.md` matches.
