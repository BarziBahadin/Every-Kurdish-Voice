# 08 · Android copies every fix
Status: ready-for-agent
Blocked by: each merge into main

The Android dev session (branch `claude/android-dev-57b338`) copies the behaviour of 01, 02 (where it applies), 03, 05, 06 and 07, using the tests' sentences.

## Extra Android points from the audit
- During an open call question the wake service hears without the wake word: room speech must never confirm. Same strict yes.
- A Help button on the home screen, 112 when there is no emergency contact.
- `showWhenLocked` must not show History or family over the lock screen.
- Reminders are set again after a time zone change.
- The first-word fix (blank penalty 1 and `FirstWordRace`).
- A dialect choice at first start.

Done when `android/tools/ios-export/export.sh` is run again, `:core:test` passes, `assembleDebug` builds, and the APK has no INTERNET permission.
