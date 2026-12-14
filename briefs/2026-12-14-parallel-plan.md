# Parallel plan · 14 December 2026

The owner's priority order: live text, answering questions, reminders, calling, spoken replies. Rules: no training, use the best public models as they are, no spending, test with Kurdish clips only.

## Why the last three sessions failed

All three were started at 07:09 in the shared folder, with no worktree and no file ownership, and none of them got past its first moment. Fix: give each agent its own git worktree and its own files, and have one manager do the merges.

## Agents

| # | Agent | Owns (new files) | Done looks like |
| --- | --- | --- | --- |
| 1 | **Live text** (this session) | `StreamingTranscriber.swift`, `Microphone.swift`, `.scratch/live-sorani/` | Amin-khattab Sorani model converted to ONNX; live words on the iPhone; first-word and final timing measured; final text after 3 s of silence. |
| 2 | **Answers** | `Assistant.swift`, `.scratch/assistant/` | The best public small Kurdish-capable language model, running on the iPhone, answering in Kurdish text. |
| 3 | **Reminders** | `Reminders.swift` | "Remind me at 5 to take my pills", spoken in Kurdish, creates a local notification. Works offline. |
| 4 | **Calling** | `Calling.swift` | "Call Mum", spoken in Kurdish, finds the contact and opens the call. |
| 5 | **Spoken replies** | `Speaker.swift`, `.scratch/tts/` | The best public Kurdish voice (sherpa-onnx TTS) reads the answer aloud on the iPhone. |

## Rules for every agent

- Work in your own worktree and branch, and create only the files you own. Don't edit `EveryKurdishVoiceApp.swift` or `project.pbxproj`: note the hook-up you need in your branch's README, and the manager wires it in.
- **One phone at a time.** Build anywhere; ask the manager before installing on the iPhone. The manager queues phone runs.
- Ask the owner first for downloads (say the file, source and size). Never push.
- Commit on your own branch only. The manager (session 1) merges the branches into `main` in priority order.
