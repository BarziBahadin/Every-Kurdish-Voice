# Running several agents at once

Use this when two or more briefs in `briefs/backlog/` don't depend on each other.

## Rules

- **One worktree per agent.** Two sessions editing the same folder overwrote each other's README on 2026-12-14. Give each agent its own branch and worktree:
  ```bash
  git worktree add ../vi-<task> -b <task>
  ```
  `LocalAssets/` and model files are git-ignored, so a new worktree needs them copied or linked before it can build.
- **One phone.** Only one agent at a time may install and test on the iPhone. The others prepare code and wait.
- **Strongest model for planning and review, a cheaper one for the bulk of the work.**
- **A different model reviews.** Use Codex (ChatGPT) to review Claude's work, or the other way round, against `brain/taste.md` and the matching eval.
- **Batch your reviews.** Each agent appends progress to `briefs/log.md`; read it twice a day rather than after every message.

## Manager prompt

```
Read AGENTS.md and the briefs in briefs/backlog/ marked "ready".
Start one agent per brief, each in its own git worktree.
When an agent finishes, run the matching eval and a review against brain/taste.md.
Send me one summary: what's done, what failed, and what needs my decision.
Don't ask me anything until every agent is finished or stuck.
```
