# Round 2 app icon options (A-E). Writes SVGs to argv[1]. Shapes only: no fonts needed.
import math, sys, os
OUT = sys.argv[1]
DEFS = '''<defs>
<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14736B"/><stop offset="1" stop-color="#0A4541"/></linearGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F0CF88"/><stop offset="1" stop-color="#D9A64C"/></linearGradient>
</defs>'''
def svg(body, bg='url(#bg)', defs=DEFS):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n{defs}\n<rect width="1024" height="1024" fill="{bg}"/>\n{body}\n</svg>\n'
def wave(x0, x1, cy, amp, periods, k=3.0, n=400):
    pts = []
    for i in range(n+1):
        x = x0 + (x1-x0)*i/n; t = (x-(x0+x1)/2)/((x1-x0)/2)
        pts.append((x, cy - amp*math.exp(-k*t*t)*math.sin(i/n*2*math.pi*periods)))
    return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts)
icons = {}

# A Speech wave: a solid gold speech bubble cut through by one voice line (negative space).
bubble = 'M430 220 H594 A250 250 0 0 1 594 720 H470 L300 830 Q330 760 322 700 A250 250 0 0 1 430 220 Z'
icons["A-speech-wave"] = svg(f'''<mask id="m"><path d="{bubble}" fill="#fff"/>
<path d="{wave(150, 874, 470, 130, 3.0, 2.6)}" fill="none" stroke="#000" stroke-width="54" stroke-linecap="round" stroke-linejoin="round"/></mask>
<rect width="1024" height="1024" fill="url(#gold)" mask="url(#m)"/>''')

# B Listening ear: the outer rim and inner fold of an ear as two thick gold strokes.
ear = 'M418 742 C 300 650 262 520 300 400 C 345 262 470 200 590 222 C 720 246 790 360 762 470 C 742 552 680 585 640 640 C 600 695 610 770 520 800'
fold = 'M462 500 C 450 410 520 368 586 386 C 645 402 656 470 612 506'
icons["B-listening-ear"] = svg(f'''<g transform="translate(512 512) scale(1.12) translate(-530 -510)"><path d="{ear}" fill="none" stroke="url(#gold)" stroke-width="84" stroke-linecap="round" stroke-linejoin="round"/>
<path d="{fold}" fill="none" stroke="url(#gold)" stroke-width="72" stroke-linecap="round" stroke-linejoin="round"/></g>''')

# C Kaf: the Kurdish letter ک drawn as one bold geometric monoline.
kaf = 'M780 236 L452 392 L736 652 Q756 712 690 712 L332 712 Q262 712 262 642 L262 548'
icons["C-kaf-mark"] = svg(f'<path transform="translate(-9 38)" d="{kaf}" fill="none" stroke="url(#gold)" stroke-width="96" stroke-linecap="round" stroke-linejoin="round"/>')

# D One voice: a single continuous ribbon folding up and down, a waveform drawn without lifting the pen.
# Turn heights alternate top/bottom so each turn is a true half circle.
xs = [272, 392, 512, 632, 752]; r = 60
ends = [660, 300, 770, 230, 700, 430]  # start, turn 1..4, end
seg = [f"M{xs[0]} {ends[0]}"]
for i in range(4):
    y = ends[i+1]; up = i % 2 == 0
    seg.append(f"L{xs[i]} {y} A{r} {r} 0 0 {1 if up else 0} {xs[i+1]} {y}")
seg.append(f"L{xs[4]} {ends[5]}")
icons["D-one-voice"] = svg(f'<path d="{" ".join(seg)}" fill="none" stroke="url(#gold)" stroke-width="66" stroke-linecap="round" stroke-linejoin="round"/>')

# E Two voices (off-palette): two overlapping speech bubbles, the person and the phone, on night ink; the overlap is where they meet.
DE = '''<defs><linearGradient id="ink" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#24203A"/><stop offset="1" stop-color="#14111F"/></linearGradient>
<clipPath id="c1"><path id="b1p" d="M420 200 A220 220 0 1 1 300 605 L210 660 L248 560 A220 220 0 0 1 420 200 Z"/></clipPath></defs>'''
b1 = 'M420 200 A220 220 0 1 1 300 605 L210 660 L248 560 A220 220 0 0 1 420 200 Z'
b2 = 'M604 384 A220 220 0 1 0 724 789 L814 844 L776 744 A220 220 0 0 0 604 384 Z'
icons["E-two-voices-coral"] = svg(f'''<path d="{b1}" fill="#FF7A59"/><path d="{b2}" fill="#FFC15E"/>
<path d="{b2}" fill="#F04E3A" clip-path="url(#c1)"/>''', 'url(#ink)', DE)

os.makedirs(OUT, exist_ok=True)
for k, v in icons.items(): open(f"{OUT}/{k}.svg", "w").write(v)
print("\n".join(icons))
