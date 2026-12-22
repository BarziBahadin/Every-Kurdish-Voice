# Repository layout plan

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

**14 December 2026 · Owner asked for clear top-level folders: `web`, `ios`, `android`, `engine`. Done in commit 5a82666 (`ios/`, `engine/evals/`, `docs/design.md`); `android/` arrives when its branch merges; training scripts move into `engine/` after the Kaggle runs finish.**

## Target

```
vi/
├── ios/          iPhone app: ios/EveryKurdishVoice/, ios/EveryKurdishVoice.xcodeproj, widget extension
├── android/      Android app (Kotlin, Compose), from the android-dev branch
├── web/          web demo (already here)
├── engine/       shared speech and model work, not app code
│   ├── engine/evals/        accuracy scoring (moved from engine/evals/)
│   ├── training/     Kaggle notebook and recipes (from .scratch/live-sorani/kaggle, sorani-training-data)
│   ├── tts/          voice conversion scripts
│   ├── shared/       Kurdish phrases and test sentences both apps read (JSON)
│   └── models/       git-ignored model files (.onnx, .bin), with a README of where each comes from
├── docs/         plans and research (design.md moves here as design.md)
├── brain/  briefs/  .agents/  .claude/   agent memory and tools (stay at the root)
├── AGENTS.md  CLAUDE.md  README.md
└── .scratch/     agent scratch work (stays)
```

## How and when

- **When:** in one commit, right after `integration` is merged into `main`, while no agent is building. Moving folders mid-task would break the agents' builds, because their worktrees link to `ios/EveryKurdishVoice/LocalAssets`.
- **iOS:** move `ios/EveryKurdishVoice/` and `ios/EveryKurdishVoice.xcodeproj` into `ios/` together, so the Xcode project's relative paths still work. Move the git-ignored `LocalAssets/` with them, and leave a temporary symlink at the old path for any worktree still using it.
- **Fix every path that mentions the old locations:** skills (`phone-test`, `add-dependency`), scripts, docs, README and AGENTS.md. Check with `grep -rn "ios/EveryKurdishVoice/" --exclude-dir=.git`.
- **Verify:** an iOS device build succeeds, the Mac self-tests pass, and `engine/evals/asr/score.py` runs from its new place.
