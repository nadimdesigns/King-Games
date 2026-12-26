#!/usr/bin/env python3
"""Builds an app's launcher icons, native splash logo and colours from one hero picture.

usage: make_icons.py <app dir> <hero.png> <colour top-left #rrggbb> <colour bottom-right #rrggbb>
(hero.png comes from packages/olimpin_core/tool/render_hero_test.dart)
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter

app, hero_path, c1, c2 = sys.argv[1:5]
res = os.path.join(app, 'android/app/src/main/res')
hexrgb = lambda h: tuple(int(h.lstrip('#')[i:i + 2], 16) for i in (0, 2, 4))
c1, c2 = hexrgb(c1), hexrgb(c2)
hero = Image.open(hero_path).convert('RGBA')
box = hero.getchannel('A').point(lambda a: 255 if a > 90 else 0).getbbox()  # the solid part, not the soft shadow
hero = hero.crop(box)

def gradient(n):
    g = Image.new('RGB', (n, n))
    px = g.load()
    for y in range(n):
        for x in range(n):
            t = (x + y) / (2 * n - 2)
            px[x, y] = tuple(round(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    glow = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((-n * .1, -n * .35, n * .85, n * .6), fill=(255, 255, 255, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(n * .12))
    return Image.alpha_composite(g.convert('RGBA'), glow)

def place(canvas_n, frac):
    """hero fitted into frac of the canvas height/width, centred, with a soft drop shadow under it."""
    s = frac * canvas_n / max(hero.size)
    h = hero.resize((max(1, round(hero.width * s)), max(1, round(hero.height * s))), Image.LANCZOS)
    layer = Image.new('RGBA', (canvas_n, canvas_n), (0, 0, 0, 0))
    pos = ((canvas_n - h.width) // 2, (canvas_n - h.height) // 2)
    sh = Image.new('RGBA', layer.size, (0, 0, 0, 0))
    sh.paste((0, 0, 0, 110), (pos[0], pos[1] + round(canvas_n * .015)), h.getchannel('A'))
    sh = sh.filter(ImageFilter.GaussianBlur(canvas_n * .012))
    layer = Image.alpha_composite(layer, sh)
    layer.alpha_composite(h, pos)
    return layer

adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
BIG = 1296
bg_big = gradient(BIG).convert('RGB')
fg_big = place(BIG, .56)  # inside the 66 % safe zone of an adaptive icon
for d, n in adaptive.items():
    os.makedirs(f'{res}/mipmap-{d}', exist_ok=True)
    bg_big.resize((n, n), Image.LANCZOS).save(f'{res}/mipmap-{d}/ic_launcher_background.png')
    fg_big.resize((n, n), Image.LANCZOS).save(f'{res}/mipmap-{d}/ic_launcher_foreground.png')
full = Image.alpha_composite(bg_big.convert('RGBA'), place(BIG, .66))
for d, n in legacy.items():
    im = full.resize((n, n), Image.LANCZOS)
    mask = Image.new('L', (n * 4, n * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, n * 4 - 1, n * 4 - 1), radius=n * 4 * .22, fill=255)
    im.putalpha(mask.resize((n, n), Image.LANCZOS))
    im.save(f'{res}/mipmap-{d}/ic_launcher.png')
os.makedirs(f'{res}/mipmap-anydpi-v26', exist_ok=True)
open(f'{res}/mipmap-anydpi-v26/ic_launcher.xml', 'w').write(
    '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_background" />\n    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n</adaptive-icon>\n')
os.makedirs(f'{res}/drawable-nodpi', exist_ok=True)
place(576, .62).save(f'{res}/drawable-nodpi/splash_logo.png')
print('icons written to', res)
