# 인도자의 지팡이 셋(holy_light, holy_light_t1, holy_light_t2. 01-02까지 이름은 "성광"). 손으로 찍은 글자 그림 하나이고, 단마다 자루의 테와 돌의 빛만 다르다. 생성 0회.
# 실행: uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/staffs.py [--copy], 그다음 Godot --import
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The cleric's staff: plain wood that forks at its head, a pale stone held in the fork. The stone is pointed and its top is out of the fork (round and shut in it, it was a
looking glass), and the fork closes round its foot (wide open it was a slingshot). Its band is the other weapons' metal: bronze, the iron armour's grey, silver's blue;
the stone is dull, then lit, then shines past its edge. The stars are the other tiers' own (build.py)."""
import shutil
import sys

from PIL import Image

from build import GAME, MARK2, MARK2_COLOURS, OUT, S, TIER_COLOURS, TIER_MARK

WOOD = {"k": "#2a1610", "w": "#b98048", "W": "#8f5a30"}
# m, M: the band, dark and light; c, C, L, *: the stone from its shaded side to its brightest dot; r: the light past it
TIERS = {
    "holy_light": {"m": "#734430", "M": "#c98f5a", "c": "#5a6f9c", "C": "#8ba3c9", "L": "#b9cbe2", "*": "#d3deec"},
    "holy_light_t1": {"m": "#6f7171", "M": "#e6e5e0", "c": "#4a72c4", "C": "#84b4f0", "L": "#d2e8ff", "*": "#ffffff"},
    "holy_light_t2": {"m": "#5b7096", "M": "#eaf4ff", "c": "#5fa0f0", "C": "#b4e2ff", "L": "#ffffff", "*": "#ffffff", "r": "#d2ecff"},
}
MARKS = {"holy_light_t1": (TIER_MARK, TIER_COLOURS), "holy_light_t2": (MARK2, MARK2_COLOURS)}
STAFF = [
    "............rkk.",
    "........kk.kkLLk",
    ".......kwwkL*Ckr",
    "......kwwkLLCCk.",
    "......kwkLLCCck.",
    "......kwkLCCckkk",
    "......kWkkcckwwk",
    "......kWWWkkwWWk",
    ".....kkWWWWWWkk.",
    "....kMMmkkkkk...",
    "...kMMmmk.......",
    "...kkwWkk.......",
    "...kwWk.........",
    "..kwWk..........",
    ".kwWk...........",
    "..kk............",
]


def staff(name):
    im = Image.new("RGBA", (S, S))
    ink = WOOD | TIERS[name]
    for y, r in enumerate(STAFF):
        for x, c in enumerate(r):
            if c in ink:
                im.putpixel((x, y), tuple(bytes.fromhex(ink[c][1:])) + (255,))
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
        staff(name).save(OUT / f"{name}_f01.png")
        if "--copy" in sys.argv:
            shutil.copyfile(OUT / f"{name}_f01.png", GAME / f"{name}_f01.png")
