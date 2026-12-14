# App icon options (2026-12-14)

Five options in the v5 deep teal + gold palette (`ios/EveryKurdishVoice/Theme.swift`). Each is an SVG and an opaque 1024×1024 PNG with square corners (iOS masks them). `contact-sheet.png` shows all five at full size and at 60 px. The app's icon is not replaced until the owner picks.

1. **Sun of voices**: the 21-ray Kurdish sun in gold; each ray is a level bar of a voice.
2. **Kilim voice**: square level bars that step like a kilim lozenge, with the woven diamond "eye" at the centre.
3. **Deng**: دەنگ ("voice" in Sorani) set in gold Geeza Pro Bold, converted to outlines.
4. **Orb thread**: the app's talk orb, teal inside a gold ring, crossed by one voice line like a kilim weft thread.
5. **Rising sun (light)**: a gold half-sun with 11 level-bar rays rising over a teal hill on the light background.

Rebuild: `cd src && swiftc -O glyph.swift -o glyph && python3 gen.py .. | xargs python3 render.py ..` (needs Google Chrome for the SVG render and Pillow).

## Round 2 (2026-12-14): A–E

The owner rejected round 1 ("none"). Round 2 aims for one bold silhouette with subtle gradients: no suns, kilim steps, calligraphy words or orbs. `contact-sheet-2.png` shows A–E at full size and at 60 px.

- **A Speech wave:** a solid gold speech bubble cut through by one voice line (negative space).
- **B Listening ear:** the rim and inner fold of an ear as two thick gold strokes.
- **C Kaf mark:** the Kurdish letter ک as one bold geometric line.
- **D One voice:** a waveform drawn as one unbroken ribbon with half-circle turns.
- **E Two voices (off-palette):** coral and amber speech bubbles overlapping on night ink, for the person and the phone.

Rebuild: `cd src && python3 gen2.py .. | xargs python3 render2.py ..`

## Round 3 (2026-12-14): variations of D

The owner picked D (One voice) and asked for more in that direction. `contact-sheet-3.png` shows the round 2 D and D1–D5 at full size and at 60 px.

- **D1 Calm:** three slow turns and a thicker ribbon.
- **D2 Lively:** seven quick turns and a finer ribbon, like fast speech.
- **D3 Edge to edge:** a bigger ribbon that comes in from the left edge with a rounded turn and leaves at the right.
- **D4 Two-tone:** a deep gold ribbon with a light gold line down its middle, like a gilded cord.
- **D5 Night teal:** the original D, slightly larger, on a deeper teal with a soft light at the centre.

Rebuild: `cd src && (echo D-one-voice; python3 gen3.py ..) | xargs python3 render3.py ..`

## Round 4 (2026-12-14): richer ribbon, E1–E5

The owner found round 3 "too plain". Round 4 keeps the one gold ribbon but adds craft. `contact-sheet-4.png` shows E1–E5 at full size and at 60 px. The look comes from SVG lighting and blur filters, so the PNG (rendered in Chrome) is the reference and other SVG viewers may differ.

- **E1 Gilded:** a solid gold tube, lit from the top left, casting a soft shadow on the teal.
- **E2 Layered voices:** the gilded ribbon in front of two faint waves of other voices.
- **E3 Warm glow:** on deep night teal the ribbon gives off a soft amber glow, with a bright core.
- **E4 Kilim ground:** the gilded ribbon on teal with a fine kilim diamond lattice at very low contrast.
- **E5 Gem:** an emerald-to-teal ground, a gold-to-amber ribbon with a glass highlight on its top edge, and a faint glass sheen over the top of the icon.

Rebuild: `cd src && python3 gen4.py .. | xargs python3 render4.py ..`

## Round 5 (2026-12-14): tweaks of E2, F1–F5

The owner picked E2 (Layered voices). `contact-sheet-5.png` shows E2 first, then F1–F5, at full size and at 60 px.

- **F1 Teal waves:** the two background waves in a lighter teal, a little more visible.
- **F2 Muted gold waves:** both background waves in a soft, muted gold.
- **F3 Three waves:** a third, quicker light-teal wave joins the two behind.
- **F4 Bolder:** a thicker gold tube and the whole mark about 10% larger.
- **F5 Rich teal:** a deeper teal background with a soft light behind the ribbon.

Rebuild: `cd src && (echo E2-layered; python3 gen5.py ..) | xargs python3 render5.py ..` (gen5.py reuses gen4.py, so keep them together).
