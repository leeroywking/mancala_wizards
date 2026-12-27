#!/usr/bin/env python3
"""Turn raw renders (on white) into game assets.

  python3 process.py raw_dir ../../assets/art

Cut-outs: the white backdrop is flood-filled from the borders and removed;
soft paint bleeding past the edge keeps partial alpha so it sits on any paper.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def cutout(im, tol=22, seal=13, floor=0.04):
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    white = (rgb.min(axis=2) > 255 - tol).astype(np.uint8) * 255
    # Shrink the white first so the fill cannot leak through gaps in an outline
    # (a white beard, say), then grow the filled backdrop back out.
    m = Image.fromarray(white).filter(ImageFilter.MinFilter(seal)).copy()
    w, h = m.size
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1), (0, h // 2), (w - 1, h // 2)]:
        if m.getpixel((x, y)) == 255:
            ImageDraw.floodfill(m, (x, y), 128)
    grown = Image.fromarray(((np.asarray(m) == 128) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(seal + 2))
    bg = (np.asarray(grown) == 255) & (white == 255)
    inside = Image.fromarray((~bg).astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(1.2))
    inside = np.asarray(inside).astype(np.float32) / 255
    # Colour-to-alpha against white for everything outside the solid shape.
    soft = 1 - rgb.min(axis=2) / 255
    alpha = np.clip(np.maximum(inside, soft * 1.15), 0, 1)
    a = np.clip(alpha, 1e-3, 1)[..., None]
    col = np.clip((rgb - (1 - a) * 255) / a, 0, 255)
    alpha[alpha < floor] = 0
    return Image.fromarray(np.dstack([col, alpha[..., None] * 255]).astype(np.uint8), "RGBA")


def trim(im, pad=0.04):
    box = im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    if not box:
        return im
    p = int(max(im.size) * pad)
    box = (max(0, box[0] - p), max(0, box[1] - p), min(im.width, box[2] + p), min(im.height, box[3] + p))
    return im.crop(box)


def fit(im, size):
    im = im.copy()
    im.thumbnail((size, size), Image.LANCZOS)
    return im


def square(im):
    s = max(im.size)
    out = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    out.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    return out


SIZES = {"wiz": 360, "fam": 256, "stone": 112, "spell": 192, "rune": 160, "coin": 96, "boon": 192, "pit": 288, "store": 560}


def recolour(im, hue, sat=1.0, val=1.0):
    """Shift every pixel's hue to [hue] (0..255), keeping light and shade."""
    a = im.getchannel("A")
    h, s, v = im.convert("RGB").convert("HSV").split()
    h = h.point(lambda _: hue)
    s = s.point(lambda x: min(255, int(x * sat)))
    v = v.point(lambda x: min(255, int(x * val)))
    out = Image.merge("HSV", (h, s, v)).convert("RGB")
    out.putalpha(a)
    return out


# The other glass stones are recoloured copies of the blue one so the set matches.
TINTS = {"green": (95, 0.75, 1.0), "rose": (240, 0.7, 1.12), "amber": (28, 0.95, 1.15), "plum": (200, 0.75, 1.05)}


def main():
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for f in sorted(raw.glob("*.png")):
        k = f.stem
        im = Image.open(f)
        if k == "spell_gust":
            im = im.crop((0, 0, im.width, int(im.height * 0.586)))  # a stray figure sits below the wind
        if k in ("wood", "paper"):
            # Crop off the unpainted margin; deepen the wood so bowls stand out.
            w, h = im.size
            m = 0.06 if k == "wood" else 0.04
            im = im.convert("RGB").crop((int(w * m), int(h * m), int(w * (1 - m)), int(h * (1 - m))))
            if k == "wood":
                im = Image.blend(im, Image.new("RGB", im.size, (120, 78, 40)), 0.28)
            im.resize((1280, 714), Image.LANCZOS).save(out / f"{k}.jpg", quality=86)
        elif k.startswith("biome_"):
            # Journey panels: wide scenes, no cutout. Picked seeds are renamed biome_<land>.png first.
            im.convert("RGB").resize((768, 384), Image.LANCZOS).save(out / f"{k}.jpg", quality=84)
        elif k.startswith("intro_"):
            # Opening scenes: full-screen paintings, no cutout.
            im.convert("RGB").resize((1280, 714), Image.LANCZOS).save(out / f"{k}.jpg", quality=84)
        elif k == "title":
            im.convert("RGB").resize((900, 900), Image.LANCZOS).save(out / "title.jpg", quality=88)
        else:
            kind = k.split("_")[0]
            if k in ("stone_" + t for t in TINTS):
                continue  # made from the blue stone below
            # Pale glass stones have faint outlines: seal harder so they stay solid.
            # A white animal on grainy paper needs a looser idea of "white".
            tol = {"fam_hare": 40}.get(k, 22)
            c = trim(cutout(im, seal=45) if kind in ("stone", "coin") else cutout(im, tol=tol, floor=0.1 if tol > 22 else 0.04))
            if kind not in ("store",):
                c = square(c)
            fit(c, SIZES[kind]).save(out / f"{k}.png", optimize=True)
        if k == "stone_blue":
            blue = Image.open(out / "stone_blue.png")
            for name, (hue, sat, val) in TINTS.items():
                recolour(blue, hue, sat, val).save(out / f"stone_{name}.png", optimize=True)
        print(k)


if __name__ == "__main__":
    main()
