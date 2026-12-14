# Round 3: variations D1-D5 of option D (one unbroken gold ribbon wave). Writes SVGs to argv[1].
import sys, os
OUT = sys.argv[1]
GOLD = '<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F0CF88"/><stop offset="1" stop-color="#D9A64C"/></linearGradient>'
TEAL = '<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14736B"/><stop offset="1" stop-color="#0A4541"/></linearGradient>'
def svg(body, defs=TEAL + GOLD):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n<defs>{defs}</defs>\n<rect width="1024" height="1024" fill="url(#bg)"/>\n{body}\n</svg>\n'
def meander(x0, step, ends, lead_in=None, lead_out=None):
    """Vertical runs at x0, x0+step...; ends = start y, turn ys..., end y. Turns alternate over/under as half circles."""
    r = step/2; n = len(ends) - 2
    d = f"M{lead_in[0]} {lead_in[1]} L{x0} {ends[0]}" if lead_in else f"M{x0} {ends[0]}"
    for i in range(n):
        up = ends[i+1] < ends[i]
        d += f" L{x0+i*step} {ends[i+1]} A{r} {r} 0 0 {1 if up else 0} {x0+(i+1)*step} {ends[i+1]}"
    d += f" L{x0+n*step} {ends[-1]}"
    if lead_out: d += f" L{lead_out[0]} {lead_out[1]}"
    return d
def stroke(d, w, col="url(#gold)", cap="round"):
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="{cap}" stroke-linejoin="round"/>'
icons = {}

# D1 Calm: three slow turns, a thicker ribbon.
icons["D1-calm"] = svg(stroke(meander(272, 160, [640, 330, 720, 290, 560]), 84))

# D2 Lively: seven quick turns, a finer ribbon, like fast speech.
icons["D2-lively"] = svg(stroke(meander(211, 86, [600, 420, 650, 300, 760, 250, 700, 360, 540]), 52))

# D3 Edge to edge: the ribbon enters from the left edge and leaves at the right, bigger and cropped.
# Rounded entry and exit: a quarter turn from the edge line into the first run and out of the last.
d3 = meander(330, 120, [452, 250, 800, 190, 700, 572])
d3 = "M-60 512 L270 512 A60 60 0 0 0 330 452" + d3[d3.index(" L"):] + " A60 60 0 0 1 870 512 L1084 512"
icons["D3-edge-to-edge"] = svg(stroke(d3, 70))

# D4 Two-tone: a deep gold ribbon with a light gold inlay down its middle, like a gilded cord.
d4 = meander(272, 120, [660, 300, 770, 230, 700, 430])
icons["D4-two-tone"] = svg(stroke(d4, 74, "#C38C36") + "\n" + stroke(d4, 30, "#F6DFA4"))

# D5 Night teal: the original D, larger, on a deeper, richer teal with a soft centre light.
RICH = '<radialGradient id="bg" cx="0.5" cy="0.42" r="0.75"><stop offset="0" stop-color="#0E5650"/><stop offset="1" stop-color="#031917"/></radialGradient>'
icons["D5-night-teal"] = svg(f'<g transform="translate(512 512) scale(1.12) translate(-512 -500)">{stroke(meander(272, 120, [660, 300, 770, 230, 700, 430]), 66)}</g>', RICH + GOLD)

os.makedirs(OUT, exist_ok=True)
for k, v in icons.items(): open(f"{OUT}/{k}.svg", "w").write(v)
print("\n".join(icons))
