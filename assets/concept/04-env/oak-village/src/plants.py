"""Flowers, tufts, wheat: our own PixelLab props of 2026-12 (fable-draft/props_small) in the village's colours, some made smaller. They
only sway. (Provenance: prompts.md.)"""
import colorsys
from pathlib import Path
import numpy as np
from PIL import Image
import kit
SRC = Path(__file__).resolve().parents[2] / "fable-draft/props_small"
TONES = np.array(sorted({tuple(int(v) for v in c) for r in (kit.WOOD, kit.PLAS, kit.STON, kit.RED, kit.BLUE, kit.HAY, kit.PLUM, kit.GLOW, kit.LEAF, kit.GRASS) for c in r.rgb} | {(0xff, 0xf4, 0xdc), (0xf0, 0xdc, 0xc0), (0xd4, 0x8f, 0x81), (0x2a, 0x18, 0x14)}))
#        name: (prop, width, sway)
PLANTS = {"grass_a": (0, 13, 1.), "grass_b": (0, 9, 1.), "daisy": (2, 16, .8), "daisy_big": (2, 21, .7), "cup": (3, 16, .8), "cup_big": (3, 20, .7), "blue": (4, 15, .8), "blue_big": (4, 20, .7), "poppy": (5, 15, .8), "poppy_big": (5, 20, .7), "wheat": (1, 17, 1.), "leaves": (14, 18, 0.), "cap": (12, 13, 0.)}


def lab(c):
    v = np.asarray(c, float) / 255; v = np.where(v > .04, ((v + .055) / 1.055) ** 2.4, v / 12.92); l = (v @ np.array([[.4122, .2119, .0883], [.5363, .6807, .2817], [.0514, .1074, .63]])) ** (1 / 3)
    return l @ np.array([[.2105, 1.978, .0259], [.7936, -2.4286, .7828], [-.0041, .4506, -.8087]])


def make(name):
    n, w, _ = PLANTS[name]; im = Image.open(SRC / f"p{n:02d}.png").convert("RGBA"); a = np.array(im); on = a[..., 3] > 127; tones = lab(TONES)
    for y, x in zip(*np.nonzero(on)):
        h, s, v = colorsys.rgb_to_hsv(*(a[y, x, :3] / 255)); d = h * 360
        if 62 < d < 170: d, s, v = 50 + (d - 62) * .1, min(1, s * .95), min(1, v * 1.18 + .03)      # the greens go to the meadow's
        if 180 < d < 300 and s > .15: s, v = s * .85, min(1, v * 1.4 + .06)        # and the blues would be black on it
        q = lab(np.round(np.array(colorsys.hsv_to_rgb(d / 360, s, v)) * 255)); a[y, x, :3] = TONES[int((((tones - q) ** 2) @ np.array([1, 1.6, 1.6])).argmin())]
    a[..., 3] = on * 255; a[~on] = 0; im = Image.fromarray(a); im = im.crop(im.getbbox()); return im.resize((w, max(1, round(im.height * w / im.width))), 0)
