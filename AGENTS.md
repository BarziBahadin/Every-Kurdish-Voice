# Every Kurdish Voice

## Working mode

Implementation started on 14 December 2026, at the owner's instruction. App code and app dependencies may change. Model training, paid compute and deployment still need the owner's explicit approval.

`docs/roadmap.md` is the single current plan; it wins over older plan files. For speech-engine background, read `docs/design.md`. Treat its model choices and performance budgets as proposals until validated on the target phone.

## Memory: read first, update last

- Before any task, read `brain/facts.md` (its index names the topic page in `brain/facts/` your task needs), `brain/decisions.md` and, if present, `brain/me.md`, `brain/voice.md` and `brain/taste.md`. If the task touches live text, accuracy or the assistant, read its page in `brain/projects/`.
- Never delete anything in `brain/`. Add new facts with the date; strike out outdated ones with the date. If two files disagree, or you're unsure something is true, ask instead of guessing.
- Before you finish a task, update the brain: what did you learn about the owner, this project or a workstream that the next session should know? Add it to the right file, dated, and say what changed.
- `me.md`, `voice.md`, `taste.md`, `inbox.md`, `annoyances.md`, `people/` and `proposed/` are personal and git-ignored because the repo is public. Never force-add them.
- Keep each brain file to about one page; split it when it grows.

## Briefs, sessions and parallel work

- Big tasks start from a brief (`briefs/TEMPLATE.md`): goal, context, done looks like, avoid, check your work. Ask up to five questions first; for big work, show a plan and say what you'd do differently.
- One session per task. When a session gets long or starts repeating itself, write a handoff (`handoff` skill) and start fresh. Send research to a subagent and keep only its summary.
- Two agents never edit the same files in the same folder. Parallel work uses a git worktree per agent; only one agent at a time uses the iPhone. See `briefs/manager.md`.

## What you may do without asking

- **Decide alone:** anything easy to undo. Reading, research, notes and docs in this repo, local commits, refactors inside a task, builds for a device, running evals and phone tests with public clips.
- **Always ask first:** pushing to GitHub (the repo is public), downloads (say the file, source and size), adding or upgrading a dependency, replacing files in `LocalAssets/`, deleting data, spending money (cloud GPUs, subscriptions), training runs, recording anyone, contacting anyone, scheduling routines.

## Collaboration

- Keep chat answers short and direct; put detailed findings in project documents.
- Work autonomously: take one request and deliver the result with as few questions and check-ins as possible. Bundle any unavoidable approvals into one short list (owner, 2026-12-14).
- Never spend money: no paid GPUs, APIs or subscriptions. Use free compute or none (owner, 2026-12-14).
- When interviewing or grilling the owner, send all the questions at once as a numbered list; the owner dislikes back-and-forth (2026-12-14). Check settled decisions in the project files first.
- When interpreting the user's shorthand, consult the reference linked in `docs/design.md` if context is unclear.
- State consequential assumptions, make the smallest scoped change and verify the result.
- Test with Kurdish speech only, never English: our users speak Kurdish (owner, 2026-12-14).
- The Mac is an M1 with 8 GB: run at most 2 heavy jobs (model runs, builds) at once across all agents; check `uptime` and `memory_pressure` first, and keep at least 15 GB of disk free (2026-12-14).
- Every change to the iOS app is also handed to the Android dev, so both apps match (owner, 2026-12-17).
- Run all app and model tests on the owner's physical iPhone only. Never start a simulator. Use the Mac for preparation, building, transfer and collecting results.
- For coding and code reviews, read `~/.codex/skills/ponytail/SKILL.md` and apply full level unless the user changes it or opts out.

## Agent skills

Always use the skills, not just know them (owner, 2026-12-14): `tdd` for new features and fixes, `diagnosing-bugs` for anything broken or slow, `code-review` before merging into `main` or pushing, `research` for look-ups, `grilling` to stress-test plans. Say which skill you used in your report.

Project skills, written from real work: `add-dependency`, `ship-to-github`, `score-transcripts`. The rest of `.agents/skills/` comes from mattpocock/skills. When a correction repeats, add it to the skill's "Mistakes to avoid" with the date. Evals: `engine/evals/asr/` for model accuracy, `engine/evals/skills/` for skills.

### Issue tracker

Track issues and specs as local Markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Use a single-context layout with root `GLOSSARY.md` and `docs/adr/`, created when needed. Before exploring domain concepts or decisions, follow `docs/agents/domain.md`.
