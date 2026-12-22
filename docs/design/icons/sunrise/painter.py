"""A small painter: works out colour and light on a grid, then lays vector strokes and feathers that take their colour from it."""
import math, re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 512; K = N / 1024
yy, xx = np.mgrid[0:N, 0:N]; X, Y = (xx + .5) / K, (yy + .5) / K

def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
def hx(c): return '#' + ''.join(f'{int(round(255 * min(1, max(0, v)))):02x}' for v in c)
def sm(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t); return a + (b - a) * (t[..., None] if t.ndim == 2 else t)
def blur(a, r):
    """Gaussian blur, r in picture units."""
    r = max(.5, r * K); k = np.exp(-.5 * (np.arange(-int(3 * r) - 1, int(3 * r) + 2) / r) ** 2); k /= k.sum(); p = len(k) // 2
    a = np.pad(a, p, mode='edge'); a = np.apply_along_axis(lambda v: np.convolve(v, k, 'valid'), 0, a); return np.apply_along_axis(lambda v: np.convolve(v, k, 'valid'), 1, a)
def noise(sx, sy, seed, octaves=4):
    out, amp, tot = np.zeros((N, N)), 1, 0; r = np.random.default_rng(seed)
    for _ in range(octaves):
        g = r.random((max(2, int(1024 / sy) + 3), max(2, int(1024 / sx) + 3))).astype('float32')
        im = Image.fromarray(g).resize((int(g.shape[1] * sx * K), int(g.shape[0] * sy * K)), Image.BICUBIC)
        out += amp * np.asarray(im)[:N, :N]; tot += amp; amp *= .5; sx, sy = sx / 2, sy / 2
    return out / tot
def spline(pts, closed=False, n=14):
    """Points along a smooth curve through pts."""
    p = np.array(pts, float); m = len(p); out = []
    for i in range(m if closed else m - 1):
        g = (lambda j: p[j % m]) if closed else (lambda j: p[min(max(j, 0), m - 1)])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in np.arange(n) / n: out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(p[-1])
    return np.array(out)
def area(poly, soft=0):
    im = Image.new('L', (N * 2, N * 2)); ImageDraw.Draw(im).polygon([(x * K * 2, y * K * 2) for x, y in poly], fill=255)
    a = np.asarray(im.resize((N, N), Image.BOX)) / 255.; return blur(a, soft) if soft else a
def along(line):
    """For every grid point: distance to the line, and how far along it (0..1)."""
    a, b = line[:-1], line[1:]; d = b - a; l = np.hypot(*d.T); s = np.r_[0, np.cumsum(l)]; best = np.full((N, N), 1e9); pos = np.zeros((N, N))
    for i in range(len(a)):
        t = np.clip(((X - a[i, 0]) * d[i, 0] + (Y - a[i, 1]) * d[i, 1]) / (l[i] ** 2 + 1e-9), 0, 1); q = np.hypot(X - a[i, 0] - t * d[i, 0], Y - a[i, 1] - t * d[i, 1])
        w = q < best; best = np.where(w, q, best); pos = np.where(w, (s[i] + t * l[i]) / s[-1], pos)
    return best, pos
def at(m, x, y): return m[min(N - 1, max(0, int(y * K))), min(N - 1, max(0, int(x * K)))]
def field(guides, power=2.4):
    """Direction field from short guides (x, y, dx, dy)."""
    u, v = np.zeros((N, N)), np.zeros((N, N))
    for gx, gy, dx, dy in guides:
        l = math.hypot(dx, dy); w = 1 / ((X - gx) ** 2 + (Y - gy) ** 2 + 400) ** (power / 2); u += w * dx / l; v += w * dy / l
    l = np.hypot(u, v) + 1e-9; return u / l, v / l
def path(pts, closed=True): return 'M' + 'L'.join(f'{x:.0f} {y:.0f}' for x, y in pts) + ('Z' if closed else '')

def normals(blobs, mask, k=26):
    """Rounded form from ellipsoids (cx, cy, a, b, height), melted together and into the outline."""
    z = np.zeros((N, N))
    for cx, cy, a, b, h in blobs: z += np.exp((h * np.sqrt(np.clip(1 - ((X - cx) / a) ** 2 - ((Y - cy) / b) ** 2, 0, 1))) / k)
    z = blur(k * np.log(z), 16) + 70 * np.sqrt(np.clip(blur(mask, 26) * 2 - 1, 0, 1))
    gy, gx = np.gradient(z, 1 / K); l = np.sqrt(gx ** 2 + gy ** 2 + 1); return -gx / l, -gy / l, 1 / l

def under(col, mask, step, r):
    """Soft first coat, so that nothing shows between the feathers."""
    return ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{hx(at(col, x, y))}"/>' for y in range(0, 1025, step) for x in range(0, 1025, step) if at(mask, x, y) > .5)
def shoulder(c, knee=.74):
    """Rolls bright colours off softly instead of burning them out."""
    m = c.max(-1, keepdims=True) + 1e-6; return c * np.where(m > knee, knee + (1 - knee) * (1 - np.exp(-(m - knee) / (1 - knee) * .8)), m) / m
def range_(img, h, shade, light, haze, depth, mist, seed, snow=0, side=1, snowlit='#FFF1E0', snowdark='#A9C3DA'):
    """One line of mountains; slopes that fall towards the light are lit."""
    b = np.clip((Y - h[None, :]) / depth, 0, 3); w = (noise(150, 110, seed, 4) - .5) * 150 * b + (noise(40, 60, seed + 1, 3) - .5) * 26
    xs = np.clip((X + w) * K, 0, N - 1); ga = np.gradient(blur(np.tile(h, (3, 1)), 7)[1]) * K; gb = np.gradient(blur(np.tile(h, (3, 1)), 24)[1]) * K
    s = side * (np.interp(xs, np.arange(N), ga) * np.exp(-b * 2.2) + np.interp(xs, np.arange(N), gb) * 1.5); lit = .5 + .5 * np.tanh(s * 2.6 + (noise(24, 50, seed + 2, 3) - .5) * 1.6)
    c = mix(rgb(shade), rgb(light), lit)
    if snow: c = mix(c, mix(rgb(snowdark), rgb(snowlit), lit), sm(.1, -.1, b - snow * (.35 + 1.3 * noise(36, 90, seed + 3, 4))) * .92)
    c = mix(c, rgb(mist), np.clip(haze + (1 - haze) * sm(.3, 1.25, b), 0, 1)); return mix(img, c, sm(-1.2, 1.2, Y - h[None, :])), np.where(Y > h[None, :], np.where(lit > .5, .8, 2.3), np.nan)
def ridge(base, amp, scale, seed, peaks=()):
    r = np.random.default_rng(seed); x = np.arange(N) / K; h = np.zeros(N); a, s = 1., scale
    for _ in range(6):
        g = r.random(int(1024 / s) + 4); h += a * np.interp(x / s, np.arange(len(g)), g); a *= .52; s /= 2
    h = base - amp * (h / 1.97 - .5) * 2
    for px, ph, pw in peaks: h -= ph * np.clip(1 - np.abs(x - px) / pw, 0, 1) ** 1.2
    return h

# ---- lighter brushwork: many strokes of nearly one colour share a single path
def num(v): v = round(v, 1); return ('%d' % v if v == int(v) else '%.1f' % v).replace('0.', '.', 1) if abs(v) < 1 and v != int(v) else ('%d' % v if v == int(v) else '%.1f' % v)
def rel(*v): return ''.join((' ' if i and not n.startswith('-') else '') + n for i, n in enumerate(num(a) for a in v))
def palette(cols, n):
    a = Image.fromarray((np.clip(np.array(cols), 0, 1) * 255).astype('uint8')[None]); q = a.quantize(min(n, 255), Image.MEDIANCUT, dither=Image.NONE)
    ids = np.asarray(q)[0].astype(int); rgb8 = np.array(cols) * 255
    for _ in range(4):                                                      # settle: every stroke joins its nearest colour
        cen = np.array([rgb8[ids == i].mean(0) for i in np.unique(ids)]); ids = ((rgb8[:, None] - cen[None]) ** 2).sum(-1).argmin(1)
    return ids, {i: hx(rgb8[ids == i].mean(0) / 255) for i in np.unique(ids)}
def merged(items, n, widths=2, fine=False, extra=''):
    """items: (x, y, cx, cy, ex, ey, colour, width), all in picture units."""
    if not items: return ''
    ids, pal_ = palette([i[6] for i in items], n); w = np.array([i[7] for i in items]); cuts = np.quantile(w, np.linspace(0, 1, widths + 1)[1:-1]); wi = np.searchsorted(cuts, w); g = {}
    r = (lambda v: round(v, 1)) if fine else round
    for i, c, k in zip(items, ids, wi):
        x, y = round(i[0]), round(i[1]); g.setdefault((c, k), []).append(f'M{x} {y}q' + rel(r(i[2] - i[0]), r(i[3] - i[1]), r(i[4] - i[0]), r(i[5] - i[1])))
    return ''.join(f'<path d="{"".join(v)}" stroke="{pal_[c]}" stroke-width="{w[wi == k].mean():.1f}"{extra}/>' for (c, k), v in g.items())
def strokes(img, count, size, ang, seed, mask=None, jitter=.03, op=1, thick=.35, chunk=900, n=40):
    r = np.random.default_rng(seed); out = []
    for _ in range(count):
        x, y = r.uniform(-20, 1044, 2)
        if mask is not None and at(mask, x, y) < .5: continue
        a = at(ang, x, y) + r.normal(0, .12); l = size * r.uniform(.6, 1.4); c = np.clip(at(img, x, y) * (1 + r.normal(0, jitter)), 0, 1); dx, dy = math.cos(a) * l / 2, math.sin(a) * l / 2; b = r.normal(0, .18) * l
        out.append((x - dx, y - dy, x - b * math.sin(a), y + b * math.cos(a), x + dx, y + dy, c, size * thick * r.uniform(.7, 1.3)))
    return f'<g fill="none" stroke-linecap="round" opacity="{op}">' + ''.join(merged(out[i:i + chunk], n) for i in range(0, len(out), chunk)) + '</g>'
def feathers(col, mask, flow, tries, size, front, seed, dark=.62, shadow=.24, chunk=80):
    """Overlapping feathers, far ones first, drawn ring by ring."""
    r = np.random.default_rng(seed); pts = []; grid = {}
    for _ in range(tries):
        x, y = r.uniform(-60, 1084, 2)
        if at(mask, x, y) < .5: continue
        L, w = size(x, y); g = max(5.5, w * .66); k = (int(x // 40), int(y // 40))
        if any((a - x) ** 2 + (b - y) ** 2 < g * g for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in grid.get((k[0] + i, k[1] + j), ())): continue
        grid.setdefault(k, []).append((x, y)); pts.append((x, y, L, w))
    pts.sort(key=lambda p: -math.hypot(p[0] - front[0], p[1] - front[1])); out = []
    for s in range(0, len(pts), chunk):
        shape, cols, barbs, sh = [], [], [], []
        for x, y, L, w in pts[s:s + chunk]:
            a = math.atan2(at(flow[1], x, y), at(flow[0], x, y)) + r.normal(0, .13); L *= r.uniform(.85, 1.25); ca, sa = math.cos(a), math.sin(a); h = w / 2; tone = 1 + r.normal(0, .045)
            o = lambda u, v: (u * ca - v * sa, u * sa + v * ca); x0, y0 = x - L * .35 * ca, y - L * .35 * sa
            pick = lambda u, v: at(col, x + o(u, v)[0], y + o(u, v)[1]) if at(mask, x + o(u, v)[0], y + o(u, v)[1]) > .5 else at(col, x, y)
            f = (lambda v: v) if L < 17 else round
            c1 = [f(z) for z in (*o(L * .25, -h * 1.1), *o(L * .8, -h * 1.1), *o(L * .97, 0))]; c2 = [f(z) for z in (*o(-L * .17, h * 1.1), *o(-L * .72, h * 1.1), *o(-L * .97, 0))]
            d = 'c' + rel(*c1) + 'c' + rel(*c2) + 'z'; shape.append(f'M{x0:.0f} {y0:.0f}{d}'); cols.append(np.clip(pick(L * .3, 0) * tone, 0, 1))
            if L > 17: sh.append(f'M{x0 + ca * L * .07:.0f} {y0 + sa * L * .07 + 1:.0f}{d}')
            n = 0 if L < 14 else 3 if L < 24 else 4 if L < 40 else 6
            for i in range(n):
                v = -1 + 2 * (i + .5) / n; e = L * (.66 - .3 * v * v) * r.uniform(.92, 1.1); q0, q1, q2 = o(-L * .1, v * h * .35), o(L * .22, v * h * 1.02), o(e, v * h * .86)
                barbs.append((x + q0[0], y + q0[1], x + q1[0], y + q1[1], x + q2[0], y + q2[1], np.clip(pick(e * .75, v * h * .8) * tone * r.uniform(.93, 1.09), 0, 1), w / n * r.uniform(.8, 1.2)))
        if sh: out.append(f'<path d="{"".join(sh)}" fill="{hx(np.mean(cols, 0) * dark * np.array([.8, .82, 1]))}" opacity="{shadow}"/>')
        ids, pl = palette(cols, 20); out += [f'<path d="{"".join(d for d, i in zip(shape, ids) if i == k)}" fill="{pl[k]}"/>' for k in pl]
        out.append('<g fill="none" stroke-linecap="round" opacity=".85">' + merged(barbs, 26, 1) + '</g>')
    return ''.join(out)

def wisps(col, mask, flow, count, length, seed, op, width, jitter=.07):
    """Hairs that are only drawn where the colour stays the same from root to tip: no dark hair crosses a pale bar."""
    r = np.random.default_rng(seed); out = []
    for _ in range(count):
        x, y = r.uniform(0, 1024, 2)
        if at(mask, x, y) < .5: continue
        a = math.atan2(at(flow[1], x, y), at(flow[0], x, y)) + r.normal(0, .14); L = length(x, y) * r.uniform(.6, 1.3); ex, ey = x + L * math.cos(a), y + L * math.sin(a); c0, c1 = at(col, x, y), at(col, ex, ey)
        if abs(c0 - c1).sum() > .42: continue
        b = r.normal(0, .12) * L; c = np.clip((c0 + c1) / 2 * (1 + r.normal(0, jitter)), 0, 1)
        out.append((x, y, (x+ex)/2-b*math.sin(a), (y+ey)/2+b*math.cos(a), ex, ey, c, width*r.uniform(.6, 1.4)))
    return f'<g fill="none" stroke-linecap="round" opacity="{op}">' + merged(out, 90, 2, True) + '</g>'

def compact(s):
    '''The same curves with offsets in place of full positions: a smaller file.'''
    f = lambda v: f'{v:.1f}'.rstrip('0').rstrip('.').replace('-0.', '-.') if abs(v) >= .05 else '0'
    def go(k):
        n = [float(v) for v in k.groups()]; return f'd="M{k[1]} {k[2]}q' + ' '.join(f(n[i] - n[i % 2]) for i in range(2, 6)) + '"'
    v = r'(-?[\d.]+)'; return re.sub(rf'd="M{v} {v}Q{v} {v} {v} {v}"', go, s)
