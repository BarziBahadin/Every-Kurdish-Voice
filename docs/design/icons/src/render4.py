import subprocess, sys, os
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; names = sys.argv[2:]
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
for n in names:
    png = f"{D}/{n}.png"
    subprocess.run([chrome, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                    "--window-size=1024,1024", f"--screenshot={png}", f"file://{D}/{n}.svg"], capture_output=True)
    Image.open(png).convert("RGB").resize((1024, 1024)).save(png)  # opaque, square: iOS masks the corners
# Contact sheet: each icon masked like iOS at 1024 (scaled to 360 for the sheet) and at a true 60 px, labelled 1-5.
def masked(im, s):
    im = im.resize((s, s), Image.LANCZOS)
    m = Image.new("L", (s*4, s*4), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, s*4-1, s*4-1), radius=int(s*4*0.2237), fill=255)
    bg = Image.new("RGB", (s, s), "#ffffff"); bg.paste(im, (0, 0), m.resize((s, s), Image.LANCZOS)); return bg
big, pad = 360, 50
W = pad + len(names)*(big+pad); H = 640
for mode, bgc, ink in (("", "#ffffff", "#111114"),):
    sheet = Image.new("RGB", (W, H), bgc); dr = ImageDraw.Draw(sheet)
    f = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 44); fs = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 24)
    for i, n in enumerate(names):
        x = pad + i*(big+pad); im = Image.open(f"{D}/{n}.png")
        sheet.paste(masked(im, big), (x, 90))
        m60 = masked(im, 60); sheet.paste(m60, (x + big//2 - 30, 500))
        dr.text((x, 20), n.split("-")[0] + (" (round 2)" if n == "D-one-voice" else ""), fill=ink, font=f)
        dr.text((x + big//2 - 60, 580), "60 px", fill="#52615F", font=fs)
        dr.text((x + 50, 465), "", fill=ink, font=fs)
    # Also a dark strip behind the 60 px row would hide edges; keep a real home-screen look instead.
    sheet.save(f"{D}/contact-sheet-4.png")
