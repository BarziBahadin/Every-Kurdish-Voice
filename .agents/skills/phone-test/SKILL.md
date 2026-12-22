---
name: phone-test
description: Build, install and run a test of Every Kurdish Voice on the owner's iPhone, then collect the log. Use when the user says "test it on the phone", "run it on my iPhone", "time it on the device", "run the replay" or after any change to recognition or audio code.
---

# Test on the owner's iPhone

The owner's iPhone 17 Pro Max (bundle `com.barzy.everykurdishvoice`) is the only test device. Never build for or start a simulator: `AGENTS.md` forbids it, and simulator timings say nothing about the phone. Only one agent uses the phone at a time.

**Device ID.** The repo is public, so the ID is never in a tracked file, a log you commit or a report. It lives in the git-ignored `.env.local` in the main checkout, as one line: `EKV_DEVICE=<id>`. If the file is missing, plug the phone in, find the ID with `xcrun devicectl list devices` and add the line. Shell state doesn't carry over between commands, so start every command below that uses `$EKV_DEVICE` with this line (it works in a worktree too):

```bash
source "$(git rev-parse --path-format=absolute --git-common-dir)/../.env.local"
```

1. **Compile first, unsigned.** It's faster, and it finds errors before signing gets involved.
   ```bash
   xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath <scratchpad>/dd CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E 'error|BUILD (SUCCEEDED|FAILED)'
   ```
2. **Build signed for the phone.** Team `26VZ5SFQ34` is in the project; `-allowProvisioningUpdates` lets Xcode refresh the profile.
   ```bash
   xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Debug -destination "id=$EKV_DEVICE" -derivedDataPath <scratchpad>/dd -allowProvisioningUpdates build
   ```
3. **Install over the existing app.** That keeps its Documents folder (models, fixtures). Read the output: a silent failure means the old build is still running.
   ```bash
   xcrun devicectl device install app --device "$EKV_DEVICE" <scratchpad>/dd/Build/Products/Debug-iphoneos/EveryKurdishVoice.app
   ```
4. **Copy test files into the app's Documents folder**, one file at a time, only the ones the test needs. Models and public clips only: no private recordings.
   ```bash
   xcrun devicectl device copy to --device "$EKV_DEVICE" --domain-type appDataContainer --domain-identifier com.barzy.everykurdishvoice --source <file> --destination Documents/<folder>/<file>
   xcrun devicectl device info files --device "$EKV_DEVICE" --domain-type appDataContainer --domain-identifier com.barzy.everykurdishvoice --subdirectory Documents/<folder>
   ```
   Compare the listed sizes with the source files. The app rejects models whose byte sizes differ.
5. **Make sure the phone is unlocked**, then launch with the Debug argument for the test and capture the console. Each test prints `EKV_` lines. Launch arguments live in `DictationView`'s DEBUG `onAppear`.
   ```bash
   timeout 90 xcrun devicectl device process launch --device "$EKV_DEVICE" --console --terminate-existing com.barzy.everykurdishvoice -- --<test-argument> > <scratchpad>/run.log 2>&1
   grep -E 'EKV_|Locked|error' <scratchpad>/run.log
   ```
6. **Run it twice.** Results that differ between runs hide problems. Report both, plus the spread.
7. **Save the log in the repo** as `.scratch/<feature>/iphone-<test>-<n>.txt`, and write the numbers into `.scratch/<feature>/README.md`. Measure from the log's nanosecond timestamps, never from the wall clock. Score accuracy with the `score-transcripts` skill.

## Before you finish

- Every result names the build, device, iOS version and run count.
- Timings come from `EKV_` timestamps in the saved log.
- The test files used are public clips, with their hashes recorded.
- Nothing under `LocalAssets/` or any model file is staged in Git.
- `brain/projects/<workstream>.md` has a dated line with the result.

## Mistakes to avoid

- 2026-12-14 · Launched while the phone was locked: `devicectl` failed with "device was not, or could not be, unlocked", and the log had no `EKV_` lines. Check for `Locked` in the log and ask the owner to unlock.
- 2026-12-14 · Chained the install with `> /dev/null &&`, which hid the result. Read the install output every time.
- 2026-12-14 · Read the first live-text time as first-word latency, but the model had skipped the opening words. Compare the text with the reference before reporting latency.
- 2026-12-17 · Left a loop relaunching the app with `--terminate-existing` until the test passed. The owner was using the phone and saw the app open and close again and again. Launch once, by hand, and never retry in a loop; if the phone is locked, ask and wait.
- 2026-12-22 · **Never use `devicectl … copy to --remove-existing-content`.** It empties the app's whole data container (family, history, notes, settings), not only the folder you name. Copy files over the old ones instead, and ask before removing anything on a phone.
