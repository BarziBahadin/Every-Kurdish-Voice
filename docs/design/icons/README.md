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
