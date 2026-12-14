---
name: ship-to-github
description: Commit work and push it to the public Every Kurdish Voice GitHub repo. Use when the user says "commit", "push", "put it on GitHub" or "ship it".
---

# Ship to GitHub

The repo (github.com/BarziBahadin/Every-Kurdish-Voice) is **public**. Anything pushed can be read and copied by anyone, forever.

1. **Check who else is editing.** Other sessions may share this folder. Run `git status` and stage only the paths your task changed (`git add <paths>`), never `git add -A` while another session has uncommitted work.
2. **Check size.** No file over 5 MB unless the user agreed. Model weights (`*.bin`, `*.onnx`, `*.onnx.data`, `*.safetensors`, `*.pt`) and `LocalAssets/` must never be staged; `.gitignore` covers them, but check with:
   ```bash
   git diff --cached --stat
   ```
3. **Check for secrets and personal data.** Search staged files for keys, tokens, passwords and e-mail addresses. `brain/me.md`, `voice.md`, `taste.md`, `inbox.md`, `people/` and `proposed/` are personal and git-ignored; never force-add them.
4. **Commit** with a one-line message saying what changed, ending with the co-author line from the system reminder.
5. **Ask before pushing.** Pushing publishes. Say how many commits and what they contain, and wait for a yes. A yes covers that push only.
6. **Push** to `origin main` and confirm `git status` shows the branch is up to date.

## Before you finish

- `git status -sb` shows `main...origin/main` with nothing ahead.
- You told the user what was published.

## Mistakes to avoid

- 2026-12-14 · Two sessions each wrote a README in the same folder; one overwrote the other. Check `git log -3` and `git status` before writing shared files.
- 2026-12-14 · Assumed the repo was private. Check visibility first (`curl -s https://api.github.com/repos/<owner>/<repo> | grep private`) when the target is new.
