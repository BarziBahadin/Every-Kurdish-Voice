# Issue tracker: Local Markdown

Issues and specs live as Markdown files in `.scratch/`.

## Conventions

- One feature per directory: `.scratch/<feature-slug>/`.
- The spec is `.scratch/<feature-slug>/spec.md`.
- Implementation issues are separate files at `.scratch/<feature-slug>/issues/<NN>-<slug>.md`, numbered from `01`.
- Record triage state in a `Status:` line near the top of each issue. Use the role strings in `triage-labels.md`.
- Append comments and conversation history under `## Comments` at the bottom.

## Tracker operations

When a skill says to publish to the issue tracker, create the appropriate local file under `.scratch/<feature-slug>/`.

When a skill says to fetch a ticket, read the referenced issue file. Resolve a number within the feature directory provided by the user or current task.

## Wayfinding operations

For `/wayfinder`, use one map and separate child tickets:

- Map: `.scratch/<effort>/map.md`, containing Notes, Decisions-so-far and Fog.
- Child: `.scratch/<effort>/issues/NN-<slug>.md`, numbered from `01`, with the question in the body.
- `Type:` records `research`, `prototype`, `grilling` or `task`; `Status:` records the current wayfinding state, including `claimed` and `resolved`.
- `Blocked by: NN, NN` lists dependencies. A ticket is unblocked when every dependency is resolved.
- Find the frontier by scanning for open, unblocked, unclaimed tickets; select by number.
- Claim a ticket by saving `Status: claimed` before work.
- Resolve it by appending `## Answer`, saving `Status: resolved`, and adding a gist plus a link to the map's Decisions-so-far.
