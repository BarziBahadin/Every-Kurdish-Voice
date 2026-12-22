# Old notes

Kept because nothing in `brain/` is deleted. Nothing here is current.

- **2026-12-14 ~17:10 · Pause point:**
  - The 160 ms Sorani scoring (3 Python workers) is running on the Mac, ETA about 17:30.
  - The 160 ms model is ACTIVE on the iPhone but untested there; the 320 ms backup is in Documents/streaming-320.
  - Kaggle ekv-live160 v3 is running, result about 22:30.
  - The ekv-sorani-160 fine-tune notebook is ready but not launched (launch only if 160 ms is >0.5 pt worse).
  - Main is at 0cdb144, not pushed.
  - Next: score 160 ms → iPhone bench → fill the docs/entry 160 ms row → freeze tomorrow.

**Pause point, 14 Dec 2026 ~23:30 (manager)**

- ~~main is local only, NOT pushed since ef61f09. New on main: F3 app icon, user profile (+ one-time sheet), 3 pre-freeze fixes, first-word fix (439 → 394 ms, 333 quiet-start), Kurmanji unseen-speaker set (22.8% CER), Android teal/icon/profile, side run ekv-live160 failed (NaN).~~ (struck 2026-12-22: all pushed on 15 December)
- ~~Phone runs main 8ea2d38 with 160 ms model; 320 ms backup in Documents/streaming-320.~~ (struck 2026-12-22: the phone has had newer builds since)
- ~~Tomorrow: freeze (`engine/tools/freeze-entry.sh`, use the model files from the phone), code review, push, owner submits.~~ (struck 2026-12-22: done on 15 December, except the submission, which was dropped)

- **2026-12-14** · ~~App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner picks before the icon is replaced. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.~~ (struck 2026-12-22: overtaken by the next entries; F3 was chosen)
- **2026-12-14** · ~~App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five. Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) is waiting for the owner. The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.~~ (struck 2026-12-22: overtaken by the next entries; F3 was chosen)
- **2026-12-14** · ~~App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five. Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) went to the owner, who picked D (one unbroken gold ribbon wave); round 3 (D1–D5, `contact-sheet-3.png`) varies it. The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.~~ (struck 2026-12-22: overtaken by the next entries; F3 was chosen)
- **2026-12-14** · ~~App icon: the current green icon (sun + speech bubble, drawn by `ios/tools/make-app-icon.swift`) is disliked by the owner. Five teal + gold options are in `docs/design/icons/` (contact sheet there); the owner rejected all five. Round 2 (A–E, `contact-sheet-2.png`: speech bubble + wave, ear, geometric ک, ribbon wave, off-palette coral bubbles) went to the owner, who picked D (one unbroken gold ribbon wave); round 3 (D1–D5) was rejected; round 4 (E1–E5, `contact-sheet-4.png`) adds lighting, glow, pattern and gem gradients. Note: names E1–E5 (round 4) differ from E-two-voices-coral (round 2). The icon is not replaced until they pick. Arabic-script text: Geeza Pro Bold shapes دەنگ correctly; KufiStandardGK, Diwan Kufi and Farah break the ە or گ forms.~~ (struck 2026-12-22: overtaken by the next entries; F3 was chosen)
