# Round 4: richer, crafted versions E1-E5 of the one-voice ribbon. Writes SVGs to argv[1].
import math, sys, os
OUT = sys.argv[1]
def meander(x0, step, ends):
    r = step/2; n = len(ends) - 2; d = f"M{x0} {ends[0]}"
    for i in range(n):
        up = ends[i+1] < ends[i]
        d += f" L{x0+i*step} {ends[i+1]} A{r} {r} 0 0 {1 if up else 0} {x0+(i+1)*step} {ends[i+1]}"
    return d + f" L{x0+n*step} {ends[-1]}"
RIB = meander(272, 120, [660, 300, 770, 230, 700, 430])
def sine(cy, amp, periods, phase):
    return "M" + " L".join(f"{x:.0f} {cy + amp*math.sin(x/1024*2*math.pi*periods + phase):.1f}" for x in range(-40, 1065, 8))
def stroke(d, w, col, extra=""):
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'
def svg(defs, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n<defs>{defs}</defs>\n{body}\n</svg>\n'
TEAL = '<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14736B"/><stop offset="1" stop-color="#083F3B"/></linearGradient>'
GOLD = '<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E6B964"/><stop offset="1" stop-color="#B57D2C"/></linearGradient>'
SHADOW = '<filter id="shadow" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="22" stdDeviation="22" flood-color="#021C1A" flood-opacity="0.55"/></filter>'
# A rounded tube: light from the top left on a blurred height map of the ribbon, added onto the gold.
EMBOSS = '''<filter id="emboss" x="-20%" y="-20%" width="140%" height="140%">
<feGaussianBlur in="SourceAlpha" stdDeviation="13" result="h"/>
<feSpecularLighting in="h" surfaceScale="9" specularConstant="1.1" specularExponent="22" lighting-color="#FFF4D2" result="spec"><feDistantLight azimuth="235" elevation="48"/></feSpecularLighting>
<feComposite in="spec" in2="SourceAlpha" operator="in" result="specIn"/>
<feDiffuseLighting in="h" surfaceScale="9" diffuseConstant="1" lighting-color="#ffffff" result="diff"><feDistantLight azimuth="235" elevation="55"/></feDiffuseLighting>
<feComposite in="SourceGraphic" in2="diff" operator="arithmetic" k1="1.15" k2="0" k3="0" k4="0" result="shaded"/>
<feComposite in="shaded" in2="SourceAlpha" operator="in" result="shadedIn"/>
<feComposite in="specIn" in2="shadedIn" operator="arithmetic" k1="0" k2="0.9" k3="1" k4="0"/>
</filter>'''
BG = '<rect width="1024" height="1024" fill="url(#bg)"/>'
icons = {}

# E1 Gilded: the ribbon as a solid metal tube, lit from the top left, casting a soft shadow on the teal.
icons["E1-gilded"] = svg(TEAL + GOLD + SHADOW + EMBOSS,
    BG + f'<g filter="url(#shadow)"><g filter="url(#emboss)">{stroke(RIB, 72, "url(#gold)")}</g></g>')

# E2 Layered voices: two faint waves of other voices behind, the gilded ribbon in front.
icons["E2-layered"] = svg(TEAL + GOLD + SHADOW + EMBOSS,
    BG + stroke(sine(560, 150, 1.6, 0.9), 34, "#C9913A", 'opacity="0.45"')
    + stroke(sine(470, 190, 1.25, 3.6), 26, "#F2D79A", 'opacity="0.35"')
    + f'<g filter="url(#shadow)"><g filter="url(#emboss)">{stroke(RIB, 72, "url(#gold)")}</g></g>')

# E3 Warm glow: on deep night teal the ribbon gives off a soft amber bloom, with a bright core.
NIGHT = '<radialGradient id="bg" cx="0.5" cy="0.48" r="0.72"><stop offset="0" stop-color="#0C4A45"/><stop offset="1" stop-color="#021412"/></radialGradient>'
BLOOM = '<filter id="bloom" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="26"/></filter><filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter>'
icons["E3-warm-glow"] = svg(NIGHT + GOLD + BLOOM,
    BG + stroke(RIB, 84, "#E8A43A", 'opacity="0.38" filter="url(#bloom)"')
    + stroke(RIB, 66, "url(#gold)") + stroke(RIB, 18, "#FFF3D1", 'opacity="0.85" filter="url(#soft)"'))

# E4 Kilim ground: a fine kilim lattice woven into the teal at low contrast, the gilded ribbon on top.
TILE = '''<pattern id="kilim" width="128" height="128" patternUnits="userSpaceOnUse">
<path d="M64 8 L120 64 L64 120 L8 64 Z M64 36 L92 64 L64 92 L36 64 Z" fill="none" stroke="#FFFFFF" stroke-width="5" stroke-opacity="0.07"/>
<path d="M64 56 L72 64 L64 72 L56 64 Z" fill="#FFFFFF" fill-opacity="0.08"/>
<path d="M0 0 L8 8 M128 0 L120 8 M0 128 L8 120 M128 128 L120 120" stroke="#FFFFFF" stroke-width="5" stroke-opacity="0.07"/></pattern>'''
icons["E4-kilim-ground"] = svg(TEAL + GOLD + SHADOW + EMBOSS + TILE,
    BG + '<rect width="1024" height="1024" fill="url(#kilim)"/>'
    + f'<g filter="url(#shadow)"><g filter="url(#emboss)">{stroke(RIB, 72, "url(#gold)")}</g></g>')

# E5 Gem: emerald-to-teal ground, a gold-to-amber ribbon, a glass highlight along its top edge and over the icon.
GEM = '''<radialGradient id="bg" cx="0.3" cy="0.2" r="1.1"><stop offset="0" stop-color="#14957F"/><stop offset="0.55" stop-color="#0B5E57"/><stop offset="1" stop-color="#053532"/></radialGradient>
<linearGradient id="amber" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFE7A6"/><stop offset="0.6" stop-color="#EAB04F"/><stop offset="1" stop-color="#D9832A"/></linearGradient>
<linearGradient id="glass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.16"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>
<mask id="rib"><path d="''' + RIB + '''" fill="none" stroke="#fff" stroke-width="70" stroke-linecap="round" stroke-linejoin="round"/></mask>'''
icons["E5-gem"] = svg(GEM + SHADOW,
    BG + f'<g filter="url(#shadow)">{stroke(RIB, 70, "url(#amber)")}</g>'
    + '<g mask="url(#rib)">' + stroke(RIB, 14, "#FFFFFF", 'opacity="0.6" transform="translate(-16 -14)"') + '</g>'
    + '<path d="M0 0 H1024 V430 Q512 560 0 400 Z" fill="url(#glass)"/>')

os.makedirs(OUT, exist_ok=True)
for k, v in icons.items(): open(f"{OUT}/{k}.svg", "w").write(v)
print("\n".join(icons))
