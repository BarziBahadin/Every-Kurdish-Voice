# App icon options (2026-12-14)

Five options in the v5 deep teal + gold palette (`ios/EveryKurdishVoice/Theme.swift`). Each is an SVG and an opaque 1024×1024 PNG with square corners (iOS masks them). `contact-sheet.png` shows all five at full size and at 60 px. The app's icon is not replaced until the owner picks.

1. **Sun of voices**: the 21-ray Kurdish sun in gold; each ray is a level bar of a voice.
2. **Kilim voice**: square level bars that step like a kilim lozenge, with the woven diamond "eye" at the centre.
3. **Deng**: دەنگ ("voice" in Sorani) set in gold Geeza Pro Bold, converted to outlines.
4. **Orb thread**: the app's talk orb, teal inside a gold ring, crossed by one voice line like a kilim weft thread.
5. **Rising sun (light)**: a gold half-sun with 11 level-bar rays rising over a teal hill on the light background.

Rebuild: `cd src && swiftc -O glyph.swift -o glyph && python3 gen.py .. | xargs python3 render.py ..` (needs Google Chrome for the SVG render and Pillow).
