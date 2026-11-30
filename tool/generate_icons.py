"""Generates the LineGuard app icon for Windows (.ico), Android (mipmaps) and web from one design.

Design: blue rounded square with the white Material "precision_manufacturing" (robot arm) glyph, matching the
in-app logo. Run from the repo root: python3 tool/generate_icons.py <path-to-MaterialIcons-Regular.otf>
Requires Pillow.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

FONT = sys.argv[1]
GLYPH = chr(0xf00b9)  # Icons.precision_manufacturing_rounded
BLUE_TOP, BLUE_BOTTOM = (59, 120, 255), (30, 70, 200)


def gradient(size):
    img = Image.new('RGBA', (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / max(1, size - 1)
        c = tuple(round(BLUE_TOP[i] + (BLUE_BOTTOM[i] - BLUE_TOP[i]) * t) for i in range(3))
        d.line([(0, y), (size, y)], fill=c + (255,))
    return img


def icon(size, *, radius=0.23, glyph_scale=0.62, full_bleed=False):
    """full_bleed: square background (Android adaptive / maskable), otherwise rounded square on transparency."""
    s = size * 4  # supersample for smooth edges
    bg = gradient(s)
    mask = Image.new('L', (s, s), 0)
    if full_bleed:
        mask.paste(255, (0, 0, s, s))
    else:
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], radius=int(s * radius), fill=255)
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    img.paste(bg, (0, 0), mask)
    font = ImageFont.truetype(FONT, int(s * glyph_scale))
    d = ImageDraw.Draw(img)
    l, t, r, b = d.textbbox((0, 0), GLYPH, font=font)
    d.text(((s - (r - l)) / 2 - l, (s - (b - t)) / 2 - t), GLYPH, font=font, fill=(255, 255, 255, 255))
    return img.resize((size, size), Image.LANCZOS)


# Windows: multi-size .ico used by the runner (exe, taskbar, title bar) and the installer.
master = icon(256)
master.save('windows/runner/resources/app_icon.ico', sizes=[(16, 16), (20, 20), (24, 24), (32, 32), (40, 40), (48, 48), (64, 64), (128, 128), (256, 256)])

# Android launcher icons.
for folder, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    icon(px).save(f'android/app/src/main/res/mipmap-{folder}/ic_launcher.png')

# Web / PWA.
icon(192).save('web/icons/Icon-192.png')
icon(512).save('web/icons/Icon-512.png')
icon(192, full_bleed=True, glyph_scale=0.5).save('web/icons/Icon-maskable-192.png')
icon(512, full_bleed=True, glyph_scale=0.5).save('web/icons/Icon-maskable-512.png')
icon(32).save('web/favicon.png')
os.makedirs('assets/icon', exist_ok=True)
icon(1024).save('assets/icon/app_icon_1024.png')  # master for stores / documentation
print('icons written')
