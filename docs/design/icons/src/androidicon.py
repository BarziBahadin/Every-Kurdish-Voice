# Android adaptive icon from the F3 app icon (owner pick 2026-12-14): teal background with the three faint waves,
# the gold ribbon as foreground, the ribbon alone as monochrome (themed icons). Vector drawables cannot do the
# iOS emboss and shadow, so the ribbon is a flat gold gradient.
# Usage: python3 androidicon.py <android/app/src/main/res>
import os, re, sys
RES = sys.argv[1]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "F3-three-waves.svg")).read()
paths = re.findall(r'<path d="([^"]+)"([^>]*)/>', src)
waves, ribbon = paths[:3], paths[3][0]
# The 1024 art fills the 72 dp visible part of the 108 dp adaptive canvas: viewport 1536, art offset 256.
HEAD = ('<?xml version="1.0" encoding="utf-8"?>\n<!-- Made by docs/design/icons/src/androidicon.py from F3-three-waves.svg. -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" xmlns:aapt="http://schemas.android.com/aapt"\n'
        '    android:width="108dp" android:height="108dp" android:viewportWidth="1536" android:viewportHeight="1536">\n')
def grad(attr, y1, y2, c1, c2):
    return (f'        <aapt:attr name="android:{attr}"><gradient android:type="linear" android:startX="0" android:startY="{y1}"'
            f' android:endX="0" android:endY="{y2}" android:startColor="{c1}" android:endColor="{c2}"/></aapt:attr>\n')
def stroke(d, width, colour=None, alpha=1.0, gradient=""):
    c = f' android:strokeColor="{colour}"' if colour else ""
    body = f'    <path android:pathData="{d}" android:strokeWidth="{width}"{c} android:strokeAlpha="{alpha}"\n' \
           f'        android:strokeLineCap="round" android:strokeLineJoin="round" android:fillColor="#00000000"'
    return body + (f'>\n{gradient}    </path>\n' if gradient else '/>\n')
GROUP = '  <group android:translateX="256" android:translateY="256">\n'
# Background: the teal gradient covers the whole 108 dp canvas; the waves run past the mask on both sides.
bg = HEAD + '    <path android:pathData="M0,0h1536v1536h-1536z">\n' + grad("fillColor", 256, 1280, "#FF14736B", "#FF083F3B") + '    </path>\n' + GROUP
for d, attrs in waves:
    colour = re.search(r'stroke="([^"]+)"', attrs)[1]; width = re.search(r'stroke-width="([^"]+)"', attrs)[1]
    alpha = re.search(r'opacity="([^"]+)"', attrs)[1]
    # Stretch the waves to the full canvas width so they never stop inside the mask.
    bg += f'  <group android:scaleX="1.5" android:pivotX="512">\n' + stroke(d, width, colour, alpha) + '  </group>\n'
bg += '  </group>\n</vector>\n'
fg = HEAD + GROUP + stroke(ribbon, 72, gradient=grad("strokeColor", 230, 830, "#FFE6B964", "#FFB57D2C")) + '  </group>\n</vector>\n'
mono = HEAD + GROUP + stroke(ribbon, 72, "#FFFFFFFF") + '  </group>\n</vector>\n'
for name, xml in [("ic_launcher_background", bg), ("ic_launcher_foreground", fg), ("ic_launcher_monochrome", mono)]:
    open(f"{RES}/drawable/{name}.xml", "w").write(xml); print(name)
