# 활 셋(bow, bow_t1, bow_t2). 메긴 활 하나를 대각선에 맞춰 절반만 찍고 나머지는 비춘다. 단마다 활대의 금속만 다르다. 생성 0회.
# 실행: uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/bows.py [--copy], 그다음 Godot --import
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""A bow drawn with an arrow on it, aslant as the other weapons are. Upright and at rest it was read as the letter D; aslant with its string straight, as a pickaxe.
The limbs are the tier's: wood, the iron armour's grey, silver's blue, and gold at the silver one's tips alone: with
it on the grey one too the two were taken for each other. The stars are theirs too (build.py)."""
import shutil
import sys

from PIL import Image

from build import GAME, MARK2, MARK2_COLOURS, OUT, S, TIER_COLOURS, TIER_MARK

FOLD = 17  # the arrow lies on x + y = FOLD, and the bow's lower half is its upper one seen over that line
INK = "#2a1610"
# t: the tips, W and w: a limb toward its end and toward the hand, s: the string
TIERS = {
    "bow": {"t": "#c98f5a", "W": "#8f5a30", "w": "#b98048", "s": "#f1ddb3"},
    "bow_t1": {"t": "#e6e5e0", "W": "#6f7171", "w": "#b7b9ba", "s": "#cfcbc4"},
    "bow_t2": {"t": "#f6c567", "W": "#5b7096", "w": "#b4cdf0", "s": "#ffffff"},
}
HALF = {
    "s": [(5, y) for y in range(3, 11)],
    "W": [(7, 2), (8, 2), (8, 3), (9, 3)],
    "w": [(10, 3), (10, 4), (11, 4), (11, 5)],
    "t": [(5, 2), (6, 2)],
}
SHAFT, FEATHER, FEATHER_DARK = "#e0c08c", "#d4553a", "#a5392a"
HEAD = {(13, 2): "#e6e5e0", (14, 2): "#cfd3d6", (15, 2): "#ffffff", (14, 3): "#ffffff", (15, 3): "#9a9c9b", (15, 4): "#9a9c9b"}
MARKS = {"bow_t1": (TIER_MARK, TIER_COLOURS), "bow_t2": (MARK2, MARK2_COLOURS)}


def rgb(h):
    return tuple(bytes.fromhex(h[1:])) + (255,)


def bow(name):
    dots, lined = {}, set()
    for part, half in HALF.items():
        for x, y in half:
            for p in ((x, y), (FOLD - y, FOLD - x)):
                dots[p] = TIERS[name][part]
                if part != "s":  # a dark line round the string too, and it was a frame
                    lined.add(p)
    for x in range(3, 15):
        dots[x, FOLD - x] = SHAFT
    for p, c in {(3, 13): FEATHER, (4, 12): FEATHER, (4, 14): FEATHER_DARK, (5, 13): FEATHER_DARK}.items():
        dots[p] = c
    dots |= HEAD
    lined |= set(HEAD) | {(3, 14), (4, 13), (3, 13), (4, 12), (4, 14), (5, 13)}
    im = Image.new("RGBA", (S, S))
    for (x, y), c in dots.items():
        im.putpixel((x, y), rgb(c))
    for x, y in lined:
        for p in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= p[0] < S and 0 <= p[1] < S and p not in dots:
                im.putpixel(p, rgb(INK))
    rows, colours = MARKS.get(name, ([], {}))
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c in colours and (c != "k" or not im.getpixel((x, y))[3]):
                im.putpixel((x, y), colours[c] + (255,))
    return im


if __name__ == "__main__":
    if any(a != "--copy" for a in sys.argv[1:]):
        sys.exit("only: [--copy]")
    for name in TIERS:
        bow(name).save(OUT / f"{name}_f01.png")
        if "--copy" in sys.argv:
            shutil.copyfile(OUT / f"{name}_f01.png", GAME / f"{name}_f01.png")
