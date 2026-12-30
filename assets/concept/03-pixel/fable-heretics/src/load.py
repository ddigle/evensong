"""달아나는 자의 등짐(heretic_load_f01): 철광석이 담긴 바구니. 생성 없음, 글자 격자로 찍었다.
한 줄 두 칸(16x14): 0 등에서 본 것(앞과 뒤를 볼 때), 1 옆(동쪽을 볼 때). 자리는 game/actors/heretic.gd의 LOAD_AT.
돌리기: uv run --python 3.14 --with pillow load.py [--copy]  (--copy: game/art/enemies에도)
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[1]
GAME = Path(__file__).resolve().parents[5] / "game" / "art" / "enemies"
NAME = "heretic_load_f01.png"
W, H = 16, 14
# O 외곽선 / d b m l h 바구니 어두운 데서 밝은 데로 / n e f g 광석(떨어지는 철광석의 색) / r 광석의 녹 / R q 핏빛 끈과 그 그늘
INK = {"O": "19100f", "d": "3f221f", "b": "734430", "m": "916a45", "l": "bb905f", "h": "d9b381", "e": "54565e", "f": "7c8088",
       "g": "a5adb2", "n": "34343c", "r": "a8502a", "R": "8e2a22", "q": "5c1010"}
BACK = """
.....OOOO.......
...OOggfeOOOO...
..OgfrfeeOgfeO..
.OgfeeOOOgfreeO.
.OfrenOgfOfernO.
OOOOOOOOOOOOOOOO
OhhlhhlhhlhhlhlO
OObbbbbbbbbbbbOO
.OhlOlhmOhlmOmO.
.OlmbmlbblmbbbO.
.OROhlOhlmOlRmO.
.OqOmlbmlbbmqbO.
.OlmOhmOlmOmbbO.
..OOOOOOOOOOOO..
"""

SIDE = """
....OOOO........
..OOggfeOO......
.OgfrOgfeOO.....
.OfeeOgfreeO....
.OernOfeeenO....
OOOOOOOOOOOOO...
OhhlhhlhhlhlO...
OObbbbbbbbbOO...
.OhlOlhmOlmO....
.OlmbmlbbmbO....
.OROhlOlmRmO....
.OqOmlbmbqbO....
.OlmOhmOmbbO....
..OOOOOOOOO.....
"""


def picture(text):
    rows = text.strip("\n").split("\n")
    assert len(rows) == H and all(len(r) == W for r in rows), [len(r) for r in rows]
    im = Image.new("RGBA", (W, H))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                im.putpixel((x, y), (*bytes.fromhex(INK[c]), 255))
    return im


sheet = Image.new("RGBA", (2 * W, H))
for i, text in enumerate((BACK, SIDE)):
    sheet.paste(picture(text), (i * W, 0))
for folder in (OUT, GAME) if "--copy" in sys.argv else (OUT,):
    sheet.save(folder / NAME)
