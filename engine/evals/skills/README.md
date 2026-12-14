# Skill evals

Tests for the project's own skills (`add-dependency`, `ship-to-github`, `score-transcripts`, and later `phone-test`). Build one only after a skill has run about ten times, from real sessions.

## Layout

```
engine/evals/skills/<skill>/
  cases/<date>/input.md    what was asked, plus the state of the repo
  cases/<date>/great.md    what a great result looked like
  cases/<date>/notes.md    why, and what went wrong if it failed
  grader.md                3–6 pass/fail questions, each from a real failure
  results/<date>.md        scores, cost and time
  log.md                   what was changed and whether the score went up
```

At least a third of the cases should be hard ones, including past failures. Keep five cases aside and only run them every few weeks.

## Grader template

```
You are grading the <skill> skill's work.
Here is the input, the output, and an example of a great answer.

Answer each question with PASS or FAIL and one sentence of reasoning:
1. <question from a real failure>
2. ...

Be strict. If you're unsure, it's a FAIL.
```

Use a different lab's model as the judge (ChatGPT/Codex for Claude's work), because models go easy on their own output. Grade ten results by hand first and fix the questions until the judge mostly agrees with you.

## Improvement loop (run only after the grader is trusted)

```
Your job is to improve .agents/skills/<skill>/SKILL.md.
That is the only file you may edit. Never touch the cases or the grader.

Repeat up to 20 times:
1. Run the eval and record the pass rate.
2. Read the failures and pick the most common one.
3. Make one small change to the skill that should fix it.
4. Run the eval again. If the pass rate went up, commit. If not, undo.
5. Add a line to engine/evals/skills/<skill>/log.md: what you tried, what happened.

Stop early at 95%. Then run the held-back cases once and report.
```
