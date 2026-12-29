"""Makes the website's pictures from the game's own art and store graphics.

Run from the repository root:  uv run --with pillow python tools/site/media.py
Every picture is saved again from its pixels, so nothing but the image
itself (no comments, no camera or tool data) goes on the site.
"""
import glob
import os
from PIL import Image

OUT = 'site'


def clean(im):
    flat = im.copy()
    flat.info = {}
    return flat


def save(im, path, **kw):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    clean(im).save(path, **kw)


def fit(im, width):
    if im.width <= width:
        return im
    return im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)


for f in sorted(glob.glob('store/screenshots/*.jpg')):
    im = Image.open(f).convert('RGB')
    name = os.path.basename(f)
    save(im, f'{OUT}/press/screenshots/{name}', quality=92)
    save(fit(im, 960), f'{OUT}/img/shot-{name}', quality=82)

for name in ['icon-512.png', 'feature-1024x500.png']:
    save(Image.open(f'store/{name}').convert('RGB'), f'{OUT}/press/{name}')

title = Image.open('assets/art/title.jpg').convert('RGB')
save(title, f'{OUT}/press/art/title.jpg', quality=92)
save(fit(title, 720), f'{OUT}/img/title.jpg', quality=84)
save(Image.open('store/feature-1024x500.png').convert('RGB'),
     f'{OUT}/img/share.jpg', quality=86)
save(Image.open('store/icon-512.png').convert('RGB').resize((180, 180), Image.LANCZOS),
     f'{OUT}/img/icon-180.png')
save(Image.open('store/icon-512.png').convert('RGB').resize((48, 48), Image.LANCZOS),
     f'{OUT}/img/favicon.png')

for f in sorted(glob.glob('assets/art/wiz_*.png') + glob.glob('assets/art/fam_*.png')):
    im = Image.open(f).convert('RGBA')
    name = os.path.basename(f)
    save(im, f'{OUT}/press/art/{name}')
    save(fit(im, 200), f'{OUT}/img/{name}')

for name in ['biome_wood.jpg', 'biome_mire.jpg', 'biome_peak.jpg']:
    im = Image.open(f'assets/art/{name}').convert('RGB')
    save(im, f'{OUT}/press/art/{name}', quality=92)
    save(fit(im, 640), f'{OUT}/img/{name}', quality=80)
