# Every Kurdish Voice

## Working mode

Keep the app in planning mode until the user explicitly starts implementation. Research, planning documents and agent-skill configuration are allowed. App code, app dependencies, model training and deployment wait for that instruction.

`docs/roadmap.md` is the single current plan; it wins over older plan files. For speech-engine background, read `desine.md`. Treat its model choices and performance budgets as proposals until validated on the target phone.

## Collaboration

- Keep chat answers short and direct; put detailed findings in project documents.
- During grilling, ask one question per turn and check settled decisions in the project files and conversation before asking.
- When interpreting the user's shorthand, consult the reference linked in `desine.md` if context is unclear.
- State consequential assumptions, make the smallest scoped change and verify the result.
- Run all app and model tests on the owner's physical iPhone only. Never start a simulator. Use the Mac for preparation, building, transfer and collecting results.
- For coding and code reviews, read `/Users/barzy/.codex/skills/ponytail/SKILL.md` and apply full level unless the user changes it or opts out.

## Agent skills

### Issue tracker

Track issues and specs as local Markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Use a single-context layout with root `GLOSSARY.md` and `docs/adr/`, created when needed. Before exploring domain concepts or decisions, follow `docs/agents/domain.md`.
