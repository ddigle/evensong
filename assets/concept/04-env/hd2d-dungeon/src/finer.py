# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""A pixel texture four times as fine, for the look whose picture is of whole dots, four to a px (game/view3d MapCam.dotted): its steps are cut twice into finer ones
(the rule known as Scale2x: a quarter of a px takes the colour of the two neighbours it lies between, if those are one and the other two are not), so a crack runs
and a pebble is round. No colour is made that was not there. bake.py calls it for each patch of its atlases; by itself it does the built walls' sheet, of which
fable-stations/src/walls_fine.py draws the walls and the doors anew (run it after this):

  uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-dungeon/src/finer.py
"""
from pathlib import Path
import numpy as np
from PIL import Image

TIMES = 4
STATIONS = Path(__file__).resolve().parents[5] / "game/art/fable/stations"
ASSETS = Path(__file__).resolve().parents[2] / "fable-stations"
# game/world/build_view.gd: y, the cells' height, how many rows of them. A cell is 16 wide. The corner dots (y 96) are a px each and stay as they are.
WALLS = (0, 16, 6), (112, 16, 1), (128, 24, 1), (152, 24, 1), (176, 16, 16)


def twice(im):
    p = np.pad(im, ((1, 1), (1, 1), (0, 0)), "edge"); same = lambda a, b: (a == b).all(-1)
    up, down, left, right = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    out = im.repeat(2, 0).repeat(2, 1); lu, ur, ld, rd = same(left, up), same(up, right), same(left, down), same(right, down)
    for y, x, on, c in ((0, 0, lu & ~ld & ~ur, left), (0, 1, ur & ~lu & ~rd, right), (1, 0, ld & ~rd & ~lu, left), (1, 1, rd & ~ur & ~ld, right)): out[y::2, x::2][on] = c[on]
    return out


def finer(im, had=1):
    """had: how many dots to a px it already is"""
    n = TIMES // had
    while n > 1: im = twice(im); n //= 2
    return im.repeat(had, 0).repeat(had, 1)


def walls():
    im = np.array(Image.open(STATIONS / "build_f01.png").convert("RGBA")); out = im.repeat(TIMES, 0).repeat(TIMES, 1); n = TIMES
    for y0, h, rows in WALLS:
        for r in range(rows):
            for x in range(0, im.shape[1], 16): y = y0 + r * h; out[y * n:(y + h) * n, x * n:(x + 16) * n] = finer(im[y:y + h, x:x + 16])
    Image.fromarray(out).save(ASSETS / "build_fine_f01.png", optimize=True); print("build_fine_f01", out.shape[1::-1])


if __name__ == "__main__": walls()
