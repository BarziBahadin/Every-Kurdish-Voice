import math, subprocess, sys, os
OUT = sys.argv[1]
TEAL, DEEP, NIGHT, GOLD, CREAM = "#0F5E59", "#0A4541", "#061A19", "#E3B661", "#F2F6F5"
def svg(body, bg):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n<rect width="1024" height="1024" fill="{bg}"/>\n{body}\n</svg>\n'
def bar(cx, cy, r0, r1, a, w, col):  # radial bar from r0 to r1 at angle a
    x0, y0 = cx + r0*math.cos(a), cy + r0*math.sin(a)
    x1, y1 = cx + r1*math.cos(a), cy + r1*math.sin(a)
    return f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="{col}" stroke-width="{w}" stroke-linecap="round"/>'
icons = {}

# 1 Sun of voices: the 21 rays of the Kurdish sun, each ray a level bar of a spoken word.
half = [1.0,0.55,0.8,0.4,0.95,0.5,0.7,0.35,0.85,0.45,0.6]
lv = half + half[1:][::-1]
b = [f'<circle cx="512" cy="512" r="140" fill="{GOLD}"/>']
for i, l in enumerate(lv):
    a = -math.pi/2 + i*2*math.pi/21
    b.append(bar(512, 512, 200, 220 + 175*l, a, 42, GOLD))
icons["1-sun-of-voices"] = svg("\n".join(b), DEEP)

# 2 Kilim lozenge: square-ended level bars whose heights step like a kilim diamond, with the woven "eye" at its heart.
hs = [1, 3, 5, 7, 5, 3, 1]; u = 72; w = 92; gap = 24
x = 512 - (len(hs)*w + (len(hs)-1)*gap)/2
b = []
for h in hs:
    H = h*u
    b.append(f'<rect x="{x:.0f}" y="{512-H/2:.0f}" width="{w}" height="{H:.0f}" fill="{GOLD}"/>')
    x += w + gap
b.append(f'<path d="M512 444 L580 512 L512 580 L444 512 Z" fill="{DEEP}"/>')
icons["2-kilim-voice"] = svg("\n".join(b), DEEP)

# 3 Deng: the Sorani word for voice, دەنگ, in gold (Geeza Pro Bold outlines, so no font is needed), over one level line.
o = subprocess.run(["./glyph", "GeezaPro-Bold", "دەنگ"], capture_output=True, text=True).stdout.split("\n")
x0, y0, x1, y1 = map(float, o[0].split()); s = 800/(x1-x0); gh = (y1-y0)*s
ty = 512 - gh/2
b = [f'<g transform="translate({512-400} {ty:.1f}) scale({s:.4f}) translate({-x0} {-y0})"><path d="{o[1]}" fill="{GOLD}"/></g>']
lv3 = [0.3,0.6,0.4,0.9,0.5,1,0.7,0.45,0.8,0.35,0.6,0.3]
n = len(lv3); xs = 512 - (n-1)*30
for i, l in enumerate([]):
    X = xs + i*60; H = 20 + 70*l
    b.append(f'<line x1="{X}" y1="{790-H/2:.0f}" x2="{X}" y2="{790+H/2:.0f}" stroke="{GOLD}" stroke-opacity="0.55" stroke-width="26" stroke-linecap="round"/>')
icons["3-deng"] = svg("\n".join(b), TEAL)

# 4 The orb: the app's own talk button, a teal orb in a gold ring, crossed by one spoken thread, like a weft line in a kilim.
pts = []
for i in range(0, 361):
    x = 222 + i*580/360; t = (x-512)/290
    amp = 150*math.exp(-3.2*t*t)
    pts.append((x, 512 - amp*math.sin(i/360*2*math.pi*3.5)))
d = "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts)
b = [f'<circle cx="512" cy="512" r="360" fill="{TEAL}"/>',
     f'<circle cx="512" cy="512" r="388" fill="none" stroke="{GOLD}" stroke-width="18"/>',
     f'<path d="{d}" fill="none" stroke="{GOLD}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>']
icons["4-orb-thread"] = svg("\n".join(b), NIGHT)

# 5 Rising sun, light: a gold half-sun rising from a teal hill, its 11 rays the levels of a voice.
lv5 = [0.5,0.8,0.6,1.0,0.7,0.95,0.7,1.0,0.6,0.8,0.5]
cx, cy = 512, 660
b = [f'<circle cx="{cx}" cy="{cy}" r="185" fill="{GOLD}"/>']
for i, l in enumerate(lv5):
    a = math.pi + (i+0.5)*math.pi/11
    b.append(bar(cx, cy, 240, 250 + 170*l, a, 44, GOLD))
b.append(f'<rect x="0" y="{cy}" width="1024" height="{1024-cy}" fill="{TEAL}"/>')
b.append(f'<rect x="0" y="{cy}" width="1024" height="26" fill="{DEEP}"/>')
icons["5-rising-sun-light"] = svg("\n".join(b), CREAM)

os.makedirs(OUT, exist_ok=True)
for k, v in icons.items():
    open(f"{OUT}/{k}.svg", "w").write(v)
print("\n".join(icons))
