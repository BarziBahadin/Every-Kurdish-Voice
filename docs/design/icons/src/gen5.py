# Round 5: small tweaks F1-F5 of E2 (Layered voices). Reuses round 4's ribbon, filters and helpers. Writes SVGs to argv[1].
import os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen4.py")).read().split("icons = {}")[0])
def gilded(w=72, scale=1.0):
    g = f'<g filter="url(#shadow)"><g filter="url(#emboss)">{stroke(RIB, w, "url(#gold)")}</g></g>'
    return f'<g transform="translate(512 512) scale({scale}) translate(-512 -500)">{g}</g>' if scale != 1 else g
W1 = lambda col, op, w=34: stroke(sine(560, 150, 1.6, 0.9), w, col, f'opacity="{op}"')
W2 = lambda col, op, w=26: stroke(sine(470, 190, 1.25, 3.6), w, col, f'opacity="{op}"')
W3 = lambda col, op, w=22: stroke(sine(520, 110, 2.1, 1.9), w, col, f'opacity="{op}"')
DEFS = TEAL + GOLD + SHADOW + EMBOSS
icons = {}
# F1 Clearer waves: the two background waves in a lighter teal, a little more visible.
icons["F1-teal-waves"] = svg(DEFS, BG + W1("#6CC3B6", 0.42) + W2("#9AD8CD", 0.32) + gilded())
# F2 Muted gold waves: both background waves in a soft, desaturated gold.
icons["F2-muted-gold-waves"] = svg(DEFS, BG + W1("#B8975E", 0.5) + W2("#D8C291", 0.36) + gilded())
# F3 Three voices: a third, quicker wave joins the two behind.
icons["F3-three-waves"] = svg(DEFS, BG + W1("#C9913A", 0.45) + W2("#F2D79A", 0.35) + W3("#7FCBBE", 0.35) + gilded())
# F4 Bolder: a thicker front tube and the whole mark slightly larger.
icons["F4-bolder"] = svg(DEFS, BG + W1("#C9913A", 0.45, 38) + W2("#F2D79A", 0.35, 30) + gilded(84, 1.1))
# F5 Rich teal: a deeper teal ground with a soft light behind the ribbon.
RICH = '<radialGradient id="bg" cx="0.5" cy="0.46" r="0.75"><stop offset="0" stop-color="#147A71"/><stop offset="0.6" stop-color="#0A4C47"/><stop offset="1" stop-color="#042825"/></radialGradient>'
icons["F5-rich-teal"] = svg(RICH + GOLD + SHADOW + EMBOSS, BG + W1("#C9913A", 0.45) + W2("#F2D79A", 0.35) + gilded())
os.makedirs(OUT, exist_ok=True)
for k, v in icons.items(): open(f"{OUT}/{k}.svg", "w").write(v)
print("\n".join(icons))
