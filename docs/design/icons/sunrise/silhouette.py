"""One flat shape for Android themed icons: plain paths with holes (even-odd), all inside the safe circle."""
from painter import spline
import numpy as np
S, C = .91, (552, 474)                                                       # size, and the point that sits in the middle
put = lambda p: (np.array(p) - C) * S + 512
def line(p): q = put(p); return 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in q) + 'Z'
body = spline([(702, 296), (692, 248), (656, 206), (592, 184), (518, 192), (456, 230), (414, 300), (388, 392), (340, 486), (268, 566), (262, 610), (330, 690), (450, 758), (580, 784), (710, 766), (806, 700), (812, 660), (778, 600), (738, 532), (712, 462), (702, 402), (702, 366)], True, 10)
beak = spline([(690, 288), (726, 283), (762, 304), (783, 338), (770, 352), (738, 366), (690, 368)], True, 10)
throat = spline([(560, 336), (620, 326), (680, 340), (684, 402), (696, 466), (720, 536), (752, 596), (690, 606), (620, 596), (556, 548), (520, 478), (518, 396)], True, 10)
def ring(x, y, r): (x, y), r = put((x, y)), r * S; return f'M{x - r:.1f} {y:.1f}a{r:.1f} {r:.1f} 0 1 0 {2 * r:.1f} 0a{r:.1f} {r:.1f} 0 1 0 {-2 * r:.1f} 0Z'
far = max(np.hypot(*(put(p) - 512).T).max() for p in (body, beak)); assert far < 1024 * 33 / 108, far
open('android-monochrome.svg', 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><path d="{line(beak)}"/><path fill-rule="evenodd" d="{line(body)}{line(throat)}{ring(608, 270, 29)}{ring(610, 270, 16)}"/></svg>'); print(f'furthest point {far:.0f} of 313')
