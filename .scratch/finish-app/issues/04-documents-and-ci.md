# 04 · Documents and CI
Status: done (merged 22 Dec 2026)

Goal: a new reader gets the truth in one page, and GitHub checks the logic on every push.

Files: `docs/`, `README.md`, `ios/README.md`, `engine/README.md`, `web/README.md` and `web/index.html` numbers, `.github/workflows/`, `.agents/skills/phone-test/SKILL.md`. Not `brain/`, not app code, not `android/`.

## Do
1. **Roadmap.** Rewrite `docs/roadmap.md` to one page: where we are, what is open (from the audit's plan), what waits for the owner. Move the old text to `docs/archive/roadmap-2026-12-14.md`. Correct `docs/wbs.md` where it is false.
2. **Honest results** in `README.md`, `docs/entry/RESULTS.md` and `web/index.html`: Kurmanji 23.9% on 30 new speakers next to 13.2% read speech; older speakers 37% against 18%; Southern is effectively 2 speakers; the shipped 160 ms model 12.69% against 12.22% for the original 320 ms with today's scorer; Hawrami's scoring rule; Southern final text 1,125 ms. Check each number in `engine/evals/asr/results/` first. State that nobody has measured real spoken commands. Don't alter tag `entry-v1`.
3. **Live text.** Issue 02 is making it the Sorani default. Write the docs for that behaviour, but say it is in progress until the manager confirms.
4. **History pages** move to `docs/archive/` with `git mv`; fix every link to them. Keep `docs/backend/fixtures.json` where it is, `docs/design.md` and `docs/android-plan.md` too. Run a link check over all tracked Markdown and fix broken links.
5. **Device and private paths.** Replace the iPhone's device ID in tracked files with `$EKV_DEVICE`, read from a git-ignored `.env.local`; say in the phone-test skill how to find it (`xcrun devicectl list devices`). Scripts that need it must still work: update them. Replace `/Users/…` paths where the file stays usable; leave raw logs alone. Never print the ID in your report.
6. **Scripts without audio.** A one-line note where the audio deleted on 17 Dec is needed.
7. **CI** `.github/workflows/ci.yml`, push and pull request, read-only permissions, only GitHub's own actions: scorer tests on Linux; Swift Mac test scripts on macOS (only those that work in a fresh clone; try them in a clean `git worktree` or clone in your scratch folder); Android `:core:test`. Say plainly it has not run on GitHub.
8. **Build guide.** State the minimum iOS version from the project file and the bundle-ID step in `ios/README.md`; list the missing test scripts in `docs/testing.md`.

## Don't
Pick a code licence, change the Google Drive link, delete old pages, or edit `.scratch/submission`.

## Done when
No broken links in tracked Markdown (show the count), the CI commands pass locally, and the device ID is in no tracked file. Writing style: short sentences, plain words, few bold parts.
