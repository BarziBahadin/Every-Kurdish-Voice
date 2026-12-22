"""render.py picture.svg out.png [512|1024]: Chrome with few processes; full size is drawn as four small tiles to save memory. Add 'clear' to keep transparency."""
import os, shutil, subprocess, sys, tempfile
from PIL import Image
C = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
CLEAR = 'clear' in sys.argv; MODE = 'RGBA' if CLEAR else 'RGB'
FLAGS = [*(['--default-background-color=00000000'] if CLEAR else []), '--headless', '--disable-gpu', '--hide-scrollbars', '--disable-extensions', '--renderer-process-limit=1', '--disable-site-isolation-trials', '--disable-component-extensions-with-background-pages', '--disable-default-apps', '--in-process-gpu', '--enable-features=NetworkServiceInProcess2,NetworkServiceInProcess', '--disable-sync', '--disable-features=PreloadTopChromeWebUI,WebUIOmniboxPopup,WebUIOmniboxFullPopup,InitialWebUI,WebUIReloadButton,SpareRendererForSitePerProcess,IsolateOrigins,site-per-process,Translate,OptimizationHints,MediaRouter,GlicActorUi,Glic', '--no-first-run', '--disable-background-networking', '--disable-component-update', ]
def tile(svg, x, y, scale, size):
    d = tempfile.mkdtemp(); out = d + '/o.png'
    open(d + '/a.html', 'w').write(f'<!doctype html><meta charset=utf8><style>body{{margin:0;overflow:hidden}}svg{{position:absolute;left:{-x}px;top:{-y}px}}</style>' + svg)
    subprocess.run([C, *FLAGS, f'--user-data-dir={d}/u', f'--force-device-scale-factor={scale}', f'--window-size={size},{size}', f'--screenshot={out}', f'file://{d}/a.html'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    im = Image.open(out).convert(MODE); im.load(); shutil.rmtree(d, ignore_errors=True); return im
svg = open(sys.argv[1]).read()
if '1024' in sys.argv:
    im = Image.new(MODE, (1024, 1024)); [im.paste(tile(svg, x, y, 1, 512), (x, y)) for x in (0, 512) for y in (0, 512)]
else: im = tile(svg, 0, 0, .5, 1024)
im.save(sys.argv[2]); print(im.size)
