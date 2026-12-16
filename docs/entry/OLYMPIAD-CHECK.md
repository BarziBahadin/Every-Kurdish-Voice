# Check against the official Q&A · 16 December 2026

Source: "AI Olympiad 2026 - Participant QA Answers", issued 8 December, all 12 pages read. Only Section A (all teams) and Section D (Every Kurdish Voice) apply to us. ✅ have it · 🟡 partly · ❌ missing.

## Submission

| Rule | Us |
| --- | --- |
| Deadline 15 Dec, 23:59 Erbil; no resubmission after it (Q15, Q17) | ❌ Passed, and no submission is recorded |
| Code in the team's repository inside the AI Olympiad GitHub organisation (Q16, Q17) | ❌ The owner's GitHub account is in no organisation and has no open invitation |
| Repository private, judges only (Q18) | ❌ Ours is public |
| Judges can test it themselves: code plus a running version (Q16) | ❌ The app runs only on the owner's iPhone; the models aren't in the repository |
| Demo video and slides, welcome but optional (Q16) | ❌ None found in the project; the README has screenshots |
| Commit history from the beginning (Q19) | 🟡 About 290 commits, but the history starts on 14 December |

The code was on GitHub (our own repository) before the deadline: tag `entry-v1`, and `main` at dc3da85, pushed on the afternoon of 15 December.

### Update, same day: the organisers' submission message

The owner forwarded it and is sorting out the GitHub access. Each team already has one private repository in the `AI-Olympiad-2026` organisation, joined by an email invitation. The last version on `main` before the deadline counts.

| They ask for | Us |
| --- | --- |
| README: title, team, members, problem, solution, how to run, work steps, results, tools | 🟡 All written except the team name, members and advisers (TODO) |
| Screenshots or a demo link | ✅ `docs/images/` |
| Data samples | ✅ `samples/`, one clip per dialect |
| No secrets | ✅ The whole Git history was searched for common key formats; none found |
| No file over 100 MB | ✅ Largest in history is 7.6 MB |
| Big files on Google Drive, linked in the README | ❌ Ready in `.scratch/submission/every-kurdish-voice-models` (1.6 GB, checksums pass); needs uploading |

## What to declare

| Rule | Us |
| --- | --- |
| Hardware and cost (Q6, Q34) | ✅ In the README, "Results" |
| Data sources and licences (principle 5, Q11) | ✅ LICENSES.md |
| Advisers' names and why (Q2) | ❌ Not written; only the owner knows if there were any |
| How AI assistants were used and what the team did (Q1) | ✅ In the README, "Work steps" |

## Speech engine

| Target | Us |
| --- | --- |
| First word ≤300 ms (Q53) | ❌ 394 ms, Sorani only |
| Final text ≤800 ms, speed ≤0.3 (Q53) | ✅ Live Sorani: 53 ms and 0.19, after a deliberate 3 s pause. The others take about 1 s per sentence after Stop |
| Four dialects (Q53, Q57) | 🟡 All four work; only Sorani is live, and the others make more errors |
| Runs on the phone's own power (Q56, Q62) | ✅ Offline; measured only on an iPhone 17 Pro Max |
| Right script for each dialect (Q60) | ✅ Arabic script, and Latin for Kurmanji |
| Switching script: a plus (Q60) | ❌ Not built |
| Choosing the dialect by hand (Q61) | ✅ |
| Detecting it automatically: much higher score (Q61) | 🟡 Experimental |
| Spelling correction: extra credit (Q64) | ✅ Suggestions |
| Punctuation: extra credit (Q64) | ❌ No punctuation step of our own |
| Model licence (Q10) | 🟡 The live Sorani model has none; the rule itself was still "to be confirmed" |

## Answers we never received

The organisers promised these for 9 December and they aren't in this PDF: Q10 (model licences), Q13 and Q14 (sharing, commercial use), Q20 (jury), Q22 (demo day), Q24 (sessions, bonus points), Q25 (hosting costs), in-person demonstrations, and more on how Problem 03 is scored.
