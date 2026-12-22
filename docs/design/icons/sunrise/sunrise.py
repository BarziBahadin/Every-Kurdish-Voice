"""The chosen picture: a partridge at sunrise. `sunrise.py light` or `sunrise.py dark`: the same bird in day or dusk light.
light writes iphone-light.svg, android-foreground.svg and android-background.svg; dark writes iphone-dark.svg and iphone-tinted.svg."""
import sys
from painter import *
DUSK = sys.argv[1:] == ['dark']
CROP = '96 92 880 880'                                                       # a little closer on head and chest
SUN = (890, 560)
SKY = [(0, '#101F3E'), (.2, '#1F3762'), (.36, '#454A7E'), (.48, '#8A5F8C'), (.58, '#CB8287'), (1, '#8A6A8A')] if DUSK else [(0, '#4C86B2'), (.18, '#73A5C6'), (.33, '#A9BCD0'), (.45, '#E9BFB4'), (.57, '#FCD5A6'), (1, '#F6DCC0')]
RANGES = [('#5D6A9C', '#C99BAA', .16, 230, '#A97F9B', 40, .75), ('#3E4F82', '#8F7396', .10, 210, '#80698F', 50, .22), ('#243A62', '#5D5478', .05, 230, '#5C5680', 60), ('#172B4C', '#3C3F60', .02, 300, '#3F4668', 70)] if DUSK else \
         [('#7597BB', '#F3C4A4', .22, 230, '#FBDCC0', 40, .75), ('#5F87A8', '#DDA98F', .16, 210, '#F6D3BB', 50, .22), ('#3F6A88', '#B58878', .08, 230, '#DDBBAE', 60), ('#27506C', '#7F7072', .02, 300, '#8F9AA6', 70)]
SNOW = dict(snowlit='#F0C6C0', snowdark='#7C86B4') if DUSK else dict(snowlit='#FFF1E0', snowdark='#A3BDD6')
AMB, KEY, RIM = (np.array([.30, .36, .60]), np.array([.70, .54, .50]), np.array([.40, .20, .16])) if DUSK else (np.array([.50, .58, .72]), np.array([1.12, .90, .66]), np.array([.40, .22, .06]))

def background():
    img = np.zeros((N, N, 3)); t = Y / 1024
    for c in range(3): img[..., c] = np.interp(t, [a for a, _ in SKY], [rgb(b)[c] for _, b in SKY])
    d = np.hypot(X - SUN[0], (Y - SUN[1]) * 1.1); img = mix(img, rgb('#F0A488' if DUSK else '#FFE6B4'), (.45 if DUSK else .85) * np.exp(-(d / 190) ** 2))
    cl = noise(620, 70, 5, 4); img = mix(img, rgb('#5A5E92' if DUSK else '#E4D3D2'), .30 * sm(.45, .75, cl) * sm(400, 60, Y)); ang = (noise(300, 200, 9) - .5) * .4      # a calm sky: one faint veil
    hs = [ridge(560, 34, 200, 3, [(150, 250, 250), (1000, 60, 200)]), ridge(655, 40, 220, 8, [(40, 130, 220), (330, 60, 200), (985, 130, 220)]), ridge(790, 36, 200, 12, [(110, 90, 240), (930, 90, 200)]), ridge(930, 30, 180, 21, [(980, 70, 200)])]
    for h, r in zip(hs, RANGES):
        img, g = range_(img, h, *r, **SNOW); ang = np.where(np.isnan(g), ang, g); ang = np.where(np.abs(Y - h[None, :]) < 17, np.arctan(np.gradient(blur(np.tile(h, (3, 1)), 9)[1]) * K)[None, :], ang)      # along the ridge line, not across it
    return np.clip(img, 0, 1), ang

OUT = spline([(708, 300), (694, 248), (656, 206), (592, 184), (518, 192), (456, 230), (414, 300), (388, 392), (338, 492), (248, 590), (140, 690), (40, 800), (-50, 930), (-70, 1120), (790, 1120), (872, 980), (884, 850), (850, 728), (792, 624), (742, 540), (712, 462), (700, 402), (704, 352)], True)
EYE, ER = (612, 295), 31
BAND = spline([(708, 318), (664, 304), (612, 296), (552, 308), (506, 354), (484, 430), (500, 520), (556, 594), (640, 636), (730, 640), (800, 618)])
FLOW = field([(700, 260, -1, -.55), (640, 215, -1, -.25), (560, 200, -1, .12), (470, 250, -.7, .7), (420, 340, -.35, 1), (680, 300, -1, .05), (560, 300, -1, .3), (690, 380, -.7, .75), (620, 400, -.75, .8), (540, 420, -.5, 1), (700, 470, -.3, 1),
              (380, 470, -.6, 1), (250, 640, -1, .95), (100, 800, -1, .9), (560, 560, -.2, 1), (700, 600, -.1, 1), (800, 700, 0, 1), (840, 860, -.25, 1), (640, 780, -.25, 1), (480, 760, -.5, 1), (300, 850, -.9, .8), (700, 980, -.5, 1), (450, 980, -.8, .8), (60, 1000, -1, .6)])
FL = area(spline([(300, 800), (450, 750), (610, 810), (710, 950), (720, 1120), (160, 1120), (200, 900)], True)); LEAN = lambda y: .20 * y + .0006 * (y - 700) ** 2; GROW = sm(.42, .98, blur(FL, 52) + (noise(30, 60, 17) - .5) * .30)      # bars fade in over a long way

_k = .9 * sm(.1, .6, GROW); _s = -(.20 + .0012 * (Y - 700)) / .95; _l = np.hypot(_s, 1); FLOW = tuple(f * (1 - _k) + b * _k for f, b in zip(FLOW, (_s / _l, 1 / _l)))      # flank feathers lie along the bars
def bird():
    m = area(OUT); dB, tB = along(BAND); wob = (noise(26, 26, 3) - .5)
    xl = np.interp(Y, [0, 330, 560, 760, 1024], [380, 400, 420, 400, 250]); back = sm(130, -130, X - xl + wob * 80)
    a = np.broadcast_to(rgb('#8AA0BC'), (N, N, 3)); a = mix(a, rgb('#A9B7C9'), .6 * sm(.4, .7, noise(120, 120, 7)))
    a = mix(a, rgb('#C0A084'), back * .85); a = mix(a, rgb('#A98F88'), .5 * sm(330, 190, Y) * sm(720, 560, X))
    a = mix(a, rgb('#E3BC8C'), sm(860, 1040, Y + (X - 700) * .25 + wob * 50) * sm(420, 620, X))
    u = ((X * .95 + LEAN(Y) + wob * 8) / 100) % 1; bar = np.zeros((N, N, 3)) + rgb('#F7E8CC'); thin = .10 * (1 - GROW)      # each bar starts as a narrow point
    for lo, hi, c in ((.44, .58, '#23212E'), (.58, .84, '#A4583A'), (.84, .97, '#23212E')):
        lo, hi = lo + thin * (.72 - lo) * 5, hi + thin * (.72 - hi) * 5; bar = mix(bar, rgb(c), sm(lo - .03, lo + .03, u) * sm(hi + .03, hi - .03, u) * sm(.25, .8, GROW))
    a = mix(a, bar, GROW)
    thr = area(np.vstack([BAND, [(860, 560), (860, 300)]]), 5); a = mix(a, mix(rgb('#FDF0D8'), rgb('#F7DAB6'), sm(480, 640, Y)), thr)
    a = mix(a, rgb('#F1EBE4'), .8 * sm(44, 14, np.abs(dB - 34)) * sm(.36, .2, tB) * (thr < .5))                                            # pale brow
    ear = np.exp(-(((X - 540) / 30) ** 2 + ((Y - 362) / 24) ** 2)); a = mix(a, rgb('#B77C55'), .6 * ear)
    w = np.interp(tB, [0, .07, .16, .3, .6, .85, 1], [9, 12, 16, 19, 22, 24, 22]) + wob * np.interp(tB, [.3, .6], [3, 12]); a = mix(a, rgb('#1C1D2A'), sm(w + 3, w - 3, dB))
    nx, ny, nz = normals([(580, 320, 190, 170, 150), (540, 510, 250, 280, 175), (620, 830, 320, 330, 280), (230, 930, 400, 380, 230)], m)
    L = np.array([.80, -.38, .46]); L /= np.linalg.norm(L); dif = np.clip((nx * L[0] + ny * L[1] + nz * L[2] + .25) / 1.25, 0, 1)
    dif = dif + .20 * np.exp(-(((X - 345) / 110) ** 2 + ((Y - 545) / 90) ** 2))                  # opens the dark hollow at the shoulder
    c = a * (AMB * (.74 + .25 * np.clip(-ny, 0, 1))[..., None] + KEY * (dif ** 1.35)[..., None])
    rim = 1.3 * sm(.55, .97, nx * .88 - ny * .45); c = c + rim[..., None] * RIM * (.3 + .7 * a)
    c = c * (1 + (.12 if DUSK else .06) * thr)[..., None]; c = c * (1 - .22 * np.exp(-(((X - 580) / 150) ** 2 + ((Y - 706) / 56) ** 2)))[..., None]
    return m, np.clip(shoulder(c), 0, 1), dB

def eye(x, y, r):
    """Round and warm, with a relaxed lid that follows its curve; a pale rim lifts it off the dark band."""
    top = lambda k, e=0: f'M{x - r - e} {y + r * .02}C{x - r * .74} {y - r * k} {x + r * .74} {y - r * k} {x + r + e} {y - r * .04}'
    return f'''<ellipse cx="{x}" cy="{y}" rx="{r + 8}" ry="{r + 6.5}" fill="#EBC9B4" opacity="{.45 if DUSK else .6}" filter="url(#b1)"/><ellipse cx="{x}" cy="{y}" rx="{r + 5.5}" ry="{r + 4}" fill="url(#ring)"/>
<ellipse cx="{x}" cy="{y}" rx="{r + 1}" ry="{r}" fill="#2A1512"/><clipPath id="ball"><ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r - 1}"/></clipPath><g clip-path="url(#ball)"><circle cx="{x}" cy="{y}" r="{r}" fill="url(#iris)"/><circle cx="{x + 1}" cy="{y}" r="{r * .60}" fill="#120B0C" filter="url(#b1)"/>
<path d="M{x - r * .62} {y + r * .48}Q{x} {y + r * 1.04} {x + r * .66} {y + r * .42}" fill="none" stroke="#F2B878" stroke-width="{r * .16}" opacity=".75" filter="url(#b1)" stroke-linecap="round"/>
<path d="{top(.92, 2)}V{y - r * 1.3}H{x - r - 2}Z" fill="url(#lid)"/><path d="{top(.92, 2)}" fill="none" stroke="#2A1A20" stroke-width="3.6"/></g>
<circle cx="{x + r * .30}" cy="{y - r * .18}" r="{r * .25}" fill="#FFFDF6"/><ellipse cx="{x - r * .34}" cy="{y + r * .36}" rx="{r * .15}" ry="{r * .10}" fill="#FFE6C8" opacity=".7"/>'''
UP = 'M688 292C712 279 744 285 764 305C776 317 783 330 783 340C782 347 775 348 764 345C742 339 716 339 688 344Z'
LO = 'M688 342C716 338 742 339 764 345C770 347 775 348 778 348C770 360 750 366 730 366C712 366 698 363 688 360Z'
def beak():
    r = np.random.default_rng(2); marks = ''.join(f'<path d="M{x:.0f} {y:.0f}q{r.uniform(8, 16):.0f} {r.uniform(0, 5):.0f} {r.uniform(16, 30):.0f} {r.uniform(5, 14):.0f}" stroke="{c}" stroke-width="{r.uniform(1.5, 4):.1f}" opacity=".16"/>' for x, y, c in [(r.uniform(690, 745), r.uniform(290, 334), r.choice(['#FFC79E', '#C4523C', '#F9A880'])) for _ in range(26)])
    return f'''<clipPath id="ku"><path d="{UP}"/></clipPath><path d="{LO}" fill="url(#blo)"/><path d="{UP}" fill="url(#bup)"/><g clip-path="url(#ku)" fill="none" stroke-linecap="round">{marks}
<path d="M698 292C726 285 750 296 767 317" stroke="#FFD9B4" stroke-width="7" opacity=".65" filter="url(#b4)"/><path d="M690 342C720 335 754 338 780 347" stroke="#9A3A2A" stroke-width="7" opacity=".3" filter="url(#b4)"/></g>
<path d="M690 343C716 339 742 339 764 345C770 347 775 348 779 347" stroke="#7E3024" stroke-width="2.2" fill="none" stroke-linecap="round" opacity=".7"/><path d="M714 311C721 305 731 305 737 310C730 314 721 314 714 311Z" fill="#8A3A2C" opacity=".6"/>'''
B = '#D08A72 #C4583F #8C3A34 #A8483A #7C3230' if DUSK else '#FBA77E #EC7552 #C5523A #D0604A #A8432F'; B = B.split()
DEFS = f'''<radialGradient id="iris" cx=".5" cy=".66" r=".62"><stop offset="0" stop-color="{"#A8683C" if DUSK else "#C98246"}"/><stop offset=".6" stop-color="{"#6E3A22" if DUSK else "#8A4A26"}"/><stop offset="1" stop-color="#43200F"/></radialGradient>
<linearGradient id="ring" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#D9694C"/><stop offset="1" stop-color="#F28A66"/></linearGradient><linearGradient id="lid" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{"#4A3F5E" if DUSK else "#6E5A60"}"/><stop offset="1" stop-color="{"#7C6480" if DUSK else "#A98678"}"/></linearGradient>
<linearGradient id="bup" x1=".2" y1="0" x2=".45" y2="1"><stop offset="0" stop-color="{B[0]}"/><stop offset=".5" stop-color="{B[1]}"/><stop offset="1" stop-color="{B[2]}"/></linearGradient><linearGradient id="blo" x1="0" y1="0" x2=".2" y2="1"><stop offset="0" stop-color="{B[3]}"/><stop offset="1" stop-color="{B[4]}"/></linearGradient>
<radialGradient id="sun"><stop offset="0" stop-color="#FFF9E8"/><stop offset=".17" stop-color="#FFF6DC" stop-opacity=".95"/><stop offset=".25" stop-color="#FFE9BC" stop-opacity=".5"/><stop offset="1" stop-color="#FFDFA0" stop-opacity="0"/></radialGradient>
<filter id="b1"><feGaussianBlur stdDeviation="1.1"/></filter><filter id="b4" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="4"/></filter><filter id="soft" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="5"/></filter>'''

def fluff(col, seed, count):
    """Short down that leans along the outline: a soft edge without steps or stray hairs."""
    r = np.random.default_rng(seed); out = []; T = np.roll(OUT, -1, 0) - np.roll(OUT, 1, 0); n_ = np.c_[T[:, 1], -T[:, 0]] / (np.hypot(*T.T)[:, None] + 1e-6)
    if at(area(OUT), *(OUT[60] + n_[60] * 12)) > .5: n_ = -n_
    seg = np.hypot(*(np.roll(OUT, -1, 0) - OUT).T)
    for i in r.choice(len(OUT), count, p=seg / seg.sum()):
        t = r.random(); x, y = OUT[i] * (1 - t) + OUT[(i + 1) % len(OUT)] * t; n = n_[i]
        if y > 1040 or x < -30 or (x > 660 and 280 < y < 368): continue
        L = np.interp(math.hypot(x - 690, y - 320), [0, 160, 400, 900], [9, 13, 22, 34]) * r.uniform(.7, 1.25); dep = r.uniform(3, 6 + L * .4); sx, sy = x - n[0] * dep, y - n[1] * dep
        f = np.array([at(FLOW[0], sx, sy), at(FLOW[1], sx, sy)]); o = f @ n; f = f - n * o + n * r.uniform(.05, .30); f /= np.hypot(*f) + 1e-6; ex, ey = sx + f[0] * L, sy + f[1] * L; b = r.normal(0, .08) * L
        c = np.clip(at(col, sx - n[0] * 6, sy - n[1] * 6) * (1 + r.normal(0, .045)), 0, 1); out.append((sx, sy, (sx + ex) / 2 - b * f[1], (sy + ey) / 2 + b * f[0], ex, ey, c, r.uniform(1.2, 2.6) * np.interp(L, [8, 34], [.8, 1.5])))
    return '<g fill="none" stroke-linecap="round" opacity=".8">' + merged(out, 60, 2, True) + '</g>'

def scenery():
    img, ang = background(); g = blur(sum(np.abs(np.gradient(img[..., c])[k]) for c in range(3) for k in (0, 1)), 5); fine = (g > np.quantile(g, .62)) * (Y > 280) * 1.
    mist = ''.join(f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" fill="url(#mist)" opacity="{o}"/>' for x, y, a, b, o in [(120, 650, 330, 80, .6), (960, 715, 270, 74, .6), (990, 870, 250, 74, .4)])
    return f'''<rect x="-9" y="-9" width="1042" height="1042" fill="{hx(img[N // 2, N // 2])}"/><g filter="url(#soft)">{strokes(img, 800, 130, ang, 1, jitter=.006, thick=.7)}{strokes(img, 2300, 54, ang, 2, jitter=.008, thick=.42)}</g>
<g filter="url(#b1)">{strokes(img, 1500, 34, ang, 3, jitter=.008, thick=.4, op=.8)}{strokes(img, 23000, 14, ang, 4, fine, jitter=.008, thick=.34, op=.95)}</g>{'' if DUSK else f'<circle cx="{SUN[0]}" cy="{SUN[1]}" r="210" fill="url(#sun)"/>'}{mist}'''

def partridge():
    m, col, dB = bird(); inner = blur(m, 40); far = lambda x, y: math.hypot(x - 690, y - 320); near = lambda b, L: (lambda x, y: np.interp(far(x, y), b, L))
    def size(x, y):
        q = far(x, y); L = np.interp(q, [0, 90, 200, 320, 520, 900], [9, 13, 21, 34, 52, 76]) * (.5 + .5 * float(sm(.5, .95, at(inner, x, y)))) * (1 - .32 * float(at(GROW, x, y))); return L, L * np.interp(q, [0, 200, 500], [.42, .5, .64])
    off = np.hypot((X - EYE[0]) / 46, (Y - EYE[1]) / 44) > 1; edge = m * (dB < np.where(Y < 330, 95, 60)) * off; fine = m * (np.hypot(X - 650, Y - 330) < 330) * off; brow = m * (np.hypot(X - EYE[0], Y - EYE[1]) < 105) * (Y < EYE[1] - 22) * (dB > 24); tuft = m * (X > 684) * (X < 704) * (Y > 284) * (Y < 366)
    return f'''{beak()}<clipPath id="bd"><path d="{path(OUT)}"/></clipPath><g clip-path="url(#bd)">{under(col, m, 40, 36)}{feathers(col, m, FLOW, 60000, size, (720, 330), 4, shadow=.2)}
{wisps(col, edge, FLOW, 64000, near([0, 90, 330], [11, 14, 22]), 41, 1, 3.4, .035)}{wisps(col, brow, FLOW, 60000, lambda x, y: 13, 43, 1, 4.6, .03)}{wisps(col, sm(.35, .8, GROW) * m, FLOW, 9000, lambda x, y: 32, 26, .8, 4.4, .04)}{wisps(col, m, FLOW, 5000, near([0, 330, 900], [9, 26, 44]), 6, .5, 1.5)}{wisps(col, fine, FLOW, 9000, near([0, 330], [8, 19]), 7, .7, 1.2)}</g>
{fluff(col, 9, 3000)}{wisps(col, tuft, field([(700, 325, 1, .08)]), 90000, lambda x, y: 15, 14, .95, 2.2, .05)}{eye(*EYE, ER)}'''

def svg(box, body, extra=''): return compact(f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="{box}"><defs>{DEFS}<radialGradient id="mist"><stop offset="0" stop-color="{MIST}" stop-opacity=".9"/><stop offset=".45" stop-color="{MIST}" stop-opacity=".45"/><stop offset="1" stop-color="{MIST}" stop-opacity="0"/></radialGradient></defs>{body}</svg>')
MIST = '#A77F9C' if DUSK else '#FFE6CC'
def grey(s, gain=1.):
    """Greyscale; gain lifts the bird so that it stands out strongly from the dark backdrop."""
    def go(k):
        v = float(rgb(k[0]) @ [.30, .59, .11]); v = min(1, gain * v ** (1.25 if gain > 1 else 1)); return hx([v] * 3)
    return re.sub(r'#[0-9a-fA-F]{6}\b', go, s)
def save(name, s): open(name, 'w').write(s); print(name, len(s) // 1000, 'KB')
if __name__ == '__main__':
    b, p = scenery(), partridge()
    if DUSK:
        save('iphone-dark.svg', svg(CROP, b + p))
        dim = f'<rect x="-9" y="-9" width="1042" height="1042" fill="#0A0A0A" opacity=".62"/>'
        save('iphone-tinted.svg', grey(svg(CROP, b + dim + '@')).replace('@', grey(p, 1.32)))
    else:
        save('iphone-light.svg', svg(CROP, b + p)); save('android-background.svg', svg('0 0 1024 1024', f'<g transform="translate(-60 -20) scale(1.12)">{b}</g>')); save('android-foreground.svg', svg('123 -102 1024 1024', p))
