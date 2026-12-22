# Saved history

Owner need (2026-12-14): save a history of what people said.

[History.swift](../../ios/EveryKurdishVoice/History.swift) keeps each final transcript with the action taken (`none`, `reminder`, `call`, `answer`) and a time stamp. Newest first.

- Stored only in `Application Support/history.json` on the phone. No network. Excluded from iCloud backup. File protection: readable after first unlock, so it works with the phone locked.
- API: `record(text:action:)`, `delete(_ id:)`, `deleteAll()`, `entries`.
- A damaged file is moved aside (`history.json.damaged-<time>`), not overwritten.
- Keeps the newest 500 entries (`limit`, set in `init`); older ones drop off.
- Since 2026-12-22: before the first unlock, what is said waits in memory and the file is not overwritten. A failed save sets `saveFailed`; `takeFailure()` is true once, so the app says it once. A failed delete keeps the entry.
- `PersonalData.deleteAll` in the same file is "Delete all my data". What it covers: [privacy.md](../../docs/privacy.md#delete-all-my-data).

## Hook-up (for the integrator)

1. Add `History.swift` to `project.pbxproj` (Sources). The project lists files by hand, so the app doesn't compile it until then.
2. In the app: `@StateObject private var history = History()`.
3. After each final transcript, call `history.record(text: text, action: …)`. Example: `.reminder` when `ReminderParser.parse(text) != nil`, `.call` or `.answer` from those features, else `.none`.
4. A list screen with a delete button per row (`history.delete(entry.id)`) and a "delete all" button (`history.deleteAll()`), with a confirm step.

## Tests

```bash
.scratch/history/run-tests.sh
```

22 Dec 2026: 28 checks pass, with "Delete all my data" over every store in a temporary folder. 14 Dec 2026: 13/13 pass on the Mac (record, trim, skip blank, order, actions, reload, backup exclusion, delete one, delete all, damaged file, 500 cap). Also type-checks for iOS. Not run on the iPhone.
