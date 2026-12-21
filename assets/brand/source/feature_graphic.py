"""Draws the 1024 x 500 store feature graphic (F-Droid and Google Play).

Same layout as banners/social-card-1200x630.png, worded for the app rather
than the browser. Needs only Pillow and the bundled brand fonts:

    python3 assets/brand/source/feature_graphic.py \
        fastlane/metadata/android/en-US/images/featureGraphic.png
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, '..', 'fonts')
C = dict(ink='#1F1E1C', paper='#F1EEE7', stone='#D9D4CA',
         graphite='#6E6B65', red='#A9554A')
W, H, PAD = 1024, 500, 60
SS = 4  # draw at 4x and scale down for smooth edges


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name + '.ttf'), size * SS)


def mark(d, x, y, s):
    """The folding table mark: a 72 x 54 unit box at (x, y), scale s."""
    def pt(px, py):
        return ((x + px * s) * SS, (y + py * s) * SS)
    d.rectangle([pt(0, 0), pt(72, 10)], fill=C['red'])
    d.polygon([pt(10, 10), pt(20, 10), pt(62, 54), pt(52, 54)], fill=C['ink'])
    d.polygon([pt(52, 10), pt(62, 10), pt(20, 54), pt(10, 54)], fill=C['ink'])


def text(d, xy, s, f, fill, anchor='ls', tracking=0.0):
    """Draws s with letter spacing `tracking` (fraction of the font size)."""
    x, y = xy[0] * SS, xy[1] * SS
    if tracking == 0:
        d.text((x, y), s, font=f, fill=fill, anchor=anchor)
        return
    for ch in s:
        d.text((x, y), ch, font=f, fill=fill, anchor=anchor)
        x += f.getlength(ch) + tracking * f.size


def main(out):
    img = Image.new('RGB', (W * SS, H * SS), C['paper'])
    d = ImageDraw.Draw(img)
    mark(d, PAD, PAD, 1.4)
    games = font('inter-latin-400-normal', 19)
    text(d, (W - PAD, PAD + 16), 'Hearts · Spades · Euchre · Cribbage', games,
         C['graphite'], anchor='rs')
    text(d, (W - PAD, PAD + 44), 'Gin Rummy · Solitaire · Hold\u2019em', games,
         C['graphite'], anchor='rs')
    text(d, (PAD - 4, 300), 'Folding Table',
         font('inter-tight-latin-600-normal', 116), C['ink'], tracking=-0.02)
    text(d, (PAD, 372), 'Classic card games, alone or with friends.',
         font('inter-latin-500-normal', 30), C['ink'])
    text(d, (PAD, 414), 'No accounts. No ads. Free and open source.',
         font('inter-latin-400-normal', 30), C['graphite'])
    d.rectangle([(PAD * SS, 446 * SS), ((W - PAD) * SS, 448 * SS)],
                fill=C['stone'])
    img.resize((W, H), Image.LANCZOS).save(out, optimize=True)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'featureGraphic.png')
