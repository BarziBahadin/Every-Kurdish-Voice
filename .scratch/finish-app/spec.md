# Finish the app: shared rules for every agent

Goal: fix everything in [the audit](../../docs/audit-2026-12-22.md) that code can fix, on iOS and Android.
Owner approved on 22 Dec 2026: break the plan into tasks, assign subagents, finish the app.

| Issue | Task | Wave | Owns |
| --- | --- | --- | --- |
| 01 | Safe Help and calls | 1 | `Calling`, `Routing`, `VoiceCommands` (yes check), Help button |
| 02 | Right speech model | 1 | `DictationSession` model choice and `LocalRecognizer` in the App file, `LanguageSettings`, `KurdishText`, `OmniASR*` |
| 03 | Reminders | 1 | `Reminders`, `SpokenTime`, reminder views |
| 04 | Documents and CI | 1 | `docs/`, READMEs, `.github/` |
| 05 | Easier to use | 2 | home, results, command list |
| 06 | «برادەر» | 2 | `WakeWord`, `WakeListener`, wake code in the App file |
| 07 | Privacy and safe storage | 2 | delete-all, damaged files, locked replies |
| 08 | Android | after each merge | `android/` |

## Before you start

1. Work only in your own worktree and branch. Run `git log --oneline -3`. If the commit "Finish-app briefs" is missing, run `git merge --ff-only main`.
2. Read `AGENTS.md`, `docs/audit-2026-12-22.md`, your issue, `brain/facts.md`, `brain/decisions.md`, and `~/.codex/skills/ponytail/SKILL.md` (full level). Follow the `tdd` skill in `.agents/skills/tdd/SKILL.md`. The seams are agreed: the Swift types your issue names, tested by the Mac scripts in `.scratch/*/`.
3. Line numbers in the audit are from `9d9bda3` and drift. Search for the names.

## How to work

- Failing test first, then the smallest fix. Extend the existing Mac test script for that area; every sentence in your issue becomes a test. Kurdish only.
- Reproduce a bug before you fix it. If it doesn't reproduce, say so and leave the code alone.
- Stay in the files you own. For a one-line change elsewhere, make it and report it. For more, stop and report.
- Avoid new Swift files (they need `project.pbxproj` edits that collide). Don't reformat files. In `Localizable.xcstrings` add only your keys, keep Xcode's formatting and key order. New texts need `ckb` and `kmr`; `sdh` and `hac` copy the Sorani as today. List new texts under "needs a native speaker" in your report.
- Never invent medical, emergency or prayer information.

## This Mac: 8 GB, shared with other agents

- Mac tests (`swiftc`) are cheap: run them whenever you like, several independent scripts in one command.
- Xcode or Gradle only through the lock, so one runs at a time:
  ```bash
  lockf -k /private/tmp/claude-501/ekv-build.lock xcodebuild -project ios/EveryKurdishVoice.xcodeproj -scheme EveryKurdishVoice -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath <your scratch folder>/dd-<issue> CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E 'error|BUILD (SUCCEEDED|FAILED)'
  ```
  Run it in the background if it may pass two minutes.
- A worktree has no `LocalAssets/`. Before building: `cp -cR <main checkout>/ios/EveryKurdishVoice/LocalAssets/. ios/EveryKurdishVoice/LocalAssets/`. Symlinks fail.
- Keep 15 GB free. Delete your own `dd-*` folder and temporary files at the end.

## Never

Push, open a PR, use the phone, start a simulator or emulator, download anything, add a dependency, spend money, contact or record anyone, touch `main` or another worktree, delete anything you didn't create, or read git-ignored personal files in `brain/`. Never dial or open a real `tel:` link in a test: replace `opener`.

## Finish

1. All Mac test scripts for areas you touched pass, and the iOS app builds (code issues only).
2. Read your own diff once as a strict reviewer and fix what you find.
3. Commit named paths on your branch, message ending `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
4. Report in under 350 words: branch, worktree path and commit; each done-point as done, not done or not reproduced; test counts; behaviour changes the Android dev must copy; new texts; what only a phone can prove; which document lines are now wrong. Never claim something you didn't run.
