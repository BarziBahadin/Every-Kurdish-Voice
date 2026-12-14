# Saved history

Owner need (2026-12-14): save a history of what people said.

[History.swift](../../EveryKurdishVoice/History.swift) keeps each final transcript with the action taken (`none`, `reminder`, `call`, `answer`) and a time stamp. Newest first.

- Stored only in `Application Support/history.json` on the phone. No network. Excluded from iCloud backup. File protection: readable after first unlock, so it works with the phone locked.
- API: `record(text:action:)`, `delete(_ id:)`, `deleteAll()`, `entries`.
- A damaged file is moved aside (`history.json.damaged-<time>`), not overwritten.
- No size limit yet. shortcut: fine for years of short sentences; add a cap if the file passes a few MB.

## Hook-up (for the integrator)

1. Add `History.swift` to `project.pbxproj` (Sources). The project lists files by hand, so the app doesn't compile it until then.
2. In the app: `@StateObject private var history = History()`.
3. After each final transcript, call `history.record(text: text, action: …)`. Example: `.reminder` when `ReminderParser.parse(text) != nil`, `.call` or `.answer` from those features, else `.none`.
4. A list screen with a delete button per row (`history.delete(entry.id)`) and a "delete all" button (`history.deleteAll()`), with a confirm step.

## Tests

```bash
.scratch/history/run-tests.sh
```

14 Dec 2026: 10/10 pass on the Mac (record, trim, skip blank, order, actions, reload, backup exclusion, delete one, delete all, damaged file). Also type-checks for iOS. Not run on the iPhone.
