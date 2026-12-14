# Domain docs

## Layout

This project uses one shared context:

- `GLOSSARY.md` at the project root defines domain vocabulary.
- `docs/adr/` holds architecture decision records.

## Before exploring

Read the glossary if it exists, then read ADRs relevant to the area being explored. If these files are absent, proceed silently. Create them through `/domain-modeling` when terminology or decisions are actually settled.

## Vocabulary

Use the glossary's terms consistently in plans, issues, hypotheses and code. If a needed concept is missing, determine whether it is an existing term or a real gap before adding terminology.

## Decisions

If a proposal conflicts with an existing ADR, identify the conflict and explain why the decision should be reconsidered. Keep proposals distinct from accepted decisions.
