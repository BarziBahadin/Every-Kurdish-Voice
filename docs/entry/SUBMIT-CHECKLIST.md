# Submit checklist (WBS 2.6–2.8)

> **Current route (16 December 2026).** The organisers invite each team by email to the GitHub organisation `AI-Olympiad-2026`. Accept the invitation, then push this repository to the team's existing private repository. The last `main` before the deadline counts. The root README already has their required sections, and the models are on [Google Drive](https://drive.google.com/drive/folders/1u89209gPYvIdlmsh09krjLevxtMxlnyZ). Full check: [OLYMPIAD-CHECK.md](OLYMPIAD-CHECK.md).
>
> Still open: the invitation, and whether a late submission is accepted. The steps below were written before we knew the route.

Goal: from "we have the rules" to "submitted" in about 5 minutes. The work is done before; this is the order.

## Owner (you)

1. Send us the submission rules: where to submit, the deadline, what they want (repo link, app build, video, form). (WBS 2.4)
2. Check the licence line in `docs/entry/LICENSES.md` and say yes:
   "No licence was listed by the developer; used for research and demo, full credit to Amin-khattab. Everything else is Apache-2.0, MIT, CC BY or CC0."
3. Say yes to pushing to GitHub and to the organiser's repository (the repo is public).
4. Submit, and save the receipt (a screenshot or email) in `docs/entry/`. (WBS 2.8)

## Us (agents), once the rules are in

1. Merge everything for the entry into `main`. `git status` must be clean.
2. Prove the Entry build is clean and builds for the iPhone (one heavy job; check `uptime` first):
   ```bash
   zsh .scratch/entry-build/check.sh
   ```
   All 7 lines must say PASS: no voice, no GPL code, Speaker left out.
3. Copy the models the phone really uses into a scratch folder (the app's Documents, about 1 GB):
   ```bash
   source .env.local   # EKV_DEVICE; see .agents/skills/phone-test/SKILL.md
   xcrun devicectl device copy from --device "$EKV_DEVICE" --domain-type appDataContainer --domain-identifier com.barzy.everykurdishvoice --source Documents --destination <scratchpad>/Documents
   ```
   Remove `tts/` from the copy if it is there: the entry has no voices, and the script refuses it.
4. Freeze: write the checksums, commit them and tag the commit. The tag name comes from the rules (default `entry-v1`):
   ```bash
   engine/tools/freeze-entry.sh entry-v1 <scratchpad>/Documents
   ```
   It prints the commit. It stops, and tags nothing, if a model is missing, a voice is present, the tag exists or there are uncommitted changes. Test: `zsh engine/tools/freeze-entry.test.sh`.
5. Fill in `docs/entry/README.md` and `RESULTS.md` with anything the rules ask for.
6. With the owner's yes (owner step 3): push `main` and the tag, then push to the organiser's repository. (WBS 2.7)
   ```bash
   git push origin main entry-v1
   ```
7. Send the owner the commit, the tag and the link to submit.

## Notes

- `CHECKSUMS.txt` lists 3 files bundled in the app and 8–9 from the app's Documents folder (live Sorani, Kurmanji, Southern, OmniASR). When `Documents/streaming/model.json` exists (the fine-tuned or 160 ms Sorani model), it lists model.json and the 4 files it names.
- Dry run, 14 Dec: a temp clone of 24e51d5 with the local copies of the phone models gave 12 checksums, a commit and a tag in 12 s. Main was not tagged.
- Dry run 2, 14 Dec evening: a temp clone of ef61f09 with the local copy of the 160 ms model (`dropin-sorani-ft-160`) gave 12 checksums, a commit and a tag in 5 s; the script's own test passes 14 of 14. Nothing flagged. The real freeze must use the copy from the phone, not the local one.
- Nothing is pushed until the owner says yes.
