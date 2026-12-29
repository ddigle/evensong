# 시프의 단검 셋(dagger, dagger_t1, dagger_t2). 손으로 찍은 하나에서 build.py의 bronze(), tier1(), tier2()가 청동과 철과 은을 만든다(다른 무기와 같은 법). 생성 0회.
# 실행: uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/daggers.py [--copy], 그다음 Godot --import
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The thief's two daggers, crossed (his mark is the pair on his back). Short, broad and pointed: long ones read as crossed swords, two side by side as
one forked blade. The outermost dots of the plain one are empty; the tiers' first star
covers the left one's point, as it does a dot or two of the bow and the pickaxe."""
import shutil
import sys

from PIL import Image

from build import GAME, OUT, S, bronze, tier1, tier2

INK = {"B": "#bc8440", "G": "#d09902", "b": "#9b663a", "c": "#cfe3bb", "d": "#353834", "g": "#f6c567", "k": "#441f0e", "p": "#ffdd9f", "s": "#8c8b8f", "w": "#e6e5f4"}
DAGGER = [
    "................",
    "................",
    "...d........d...",
    "..dwd......dwd..",
    "...dwdd..ddwd...",
    "....dcwddwcd....",
    "....dscdwcsd....",
    "...k.ddwcsd.k...",
    "..kgkdwcsddkgk..",
    "...kgwcsdcwgk...",
    "....kGsddsGk....",
    "...kBkGkkGkBk...",
    "..kbk.kGkk.kbk..",
    ".kpk...kk...kpk.",
    "..k..........k..",
    "................",
]


def base():
    im = Image.new("RGBA", (S, S))
    for y, r in enumerate(DAGGER):
        for x, c in enumerate(r):
            if c != ".":
                im.putpixel((x, y), tuple(bytes.fromhex(INK[c][1:])) + (255,))
    return im


if __name__ == "__main__":
    if any(a != "--copy" for a in sys.argv[1:]):
        sys.exit("only: [--copy]")
    plain = base()
    for name, im in {"dagger": bronze("dagger", plain), "dagger_t1": tier1("dagger", plain), "dagger_t2": tier2("dagger", plain)}.items():
        im.save(OUT / f"{name}_f01.png")
        if "--copy" in sys.argv:
            shutil.copyfile(OUT / f"{name}_f01.png", GAME / f"{name}_f01.png")
