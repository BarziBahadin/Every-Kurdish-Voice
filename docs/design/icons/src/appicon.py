# The app icon (owner pick 2026-12-14: F3 Three waves) in the three looks the AppIcon set needs: light, dark, tinted.
# Usage: python3 appicon.py <AppIcon.appiconset folder>
import os, sys, subprocess
from PIL import Image
OUT = sys.argv[1]
sys.argv = [sys.argv[0], OUT]
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen5.py")).read().split("\nicons = {}")[0])
RICH = '<radialGradient id="bg" cx="0.5" cy="0.46" r="0.75"><stop offset="0" stop-color="#147A71"/><stop offset="0.6" stop-color="#0A4C47"/><stop offset="1" stop-color="#042825"/></radialGradient>'  # F5's deeper teal
three = lambda: W1("#C9913A", 0.45) + W2("#F2D79A", 0.35) + W3("#7FCBBE", 0.35)
GREY = '<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F2F2F2"/><stop offset="1" stop-color="#BDBDBD"/></linearGradient>'
looks = {
    "icon-light": svg(DEFS, BG + three() + gilded()),
    "icon-dark": svg(RICH + GOLD + SHADOW + EMBOSS, BG + three() + gilded()),
    # Tinted: iOS colours a greyscale icon on black, so the marks are greys only.
    "icon-tinted": svg('<linearGradient id="bg"><stop stop-color="#000"/></linearGradient>' + GREY + SHADOW + EMBOSS,
                       BG + W1("#8A8A8A", 0.5) + W2("#BDBDBD", 0.4) + W3("#9A9A9A", 0.4) + gilded()),
}
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), "ekv-appicon"); os.makedirs(tmp, exist_ok=True)
for name, s in looks.items():
    src = f"{tmp}/{name}.svg"; open(src, "w").write(s); png = f"{OUT}/{name}.png"
    subprocess.run([chrome, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                    "--window-size=1024,1024", f"--screenshot={png}", f"file://{src}"], capture_output=True, check=True)
    Image.open(png).convert("RGB").save(png)  # opaque
    print(png)
