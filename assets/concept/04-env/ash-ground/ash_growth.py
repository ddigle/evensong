"""What stands on the corrupted land (R107, look lane): six 16x16 pictures in a row, drawn by code: dead grass (3), thorns (2), ribs (1). Nothing
that looks like a thing to pick up (no skull, no violet shard). Run: uv run --with pillow python assets/concept/04-env/ash-ground/ash_growth.py  ->  game/art/fable/decor_ash_f01.png"""
import random
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[4] / "game/art/fable/decor_ash_f01.png"
DARK, STEM, TIP = (40, 34, 36, 255), (116, 100, 88, 255), (164, 146, 124, 255)
THORN, THORN_HI = (30, 24, 32, 255), (62, 46, 70, 255)
BONE, BONE_LOW = (208, 196, 174, 255), (142, 126, 112, 255)
sheet = Image.new("RGBA", (96, 16), (0, 0, 0, 0))


def put(k, x, y, c):
    if 0 <= x < 16 and 0 <= y < 16:
        sheet.putpixel((k * 16 + x, y), c)


for k in range(3):  # dead grass: bent over, broken
    r = random.Random(70 + k)
    for b in range(5 + k):
        x, tall, way = 4 + r.random() * 8, r.randint(4, 9), r.choice((-1, 1))
        for i in range(tall):
            t = i / max(tall - 1, 1)
            put(k, round(x + way * t * t * 4), 15 - i + int(t * t * 2.4), DARK if t < 0.3 else STEM if t < 0.8 else TIP)
THORNS = (
    ["..........h.....", "...h.....t......", "....t....t..h...", "....tt..tt.t....", "..h..t..t.tt....", "...t.tt.tt......", "....t.ttt...h...",
     ".....tth..tt....", "......tt.tt.....", "...h..httt......", "....tt.tt.......", "......tth......."],
    ["................", "............h...", "..h........t....", "...t..h...tt....", "...tt..t..t.....", "....t..tt.t.h...", ".h..tt..ttttt...",
     "..tt.t..tth.....", "....tth.t.......", ".....tttt.......", "...h..ttt.......", "....tttth......."])
for k, rows in enumerate(THORNS):
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                put(3 + k, x, 4 + y, THORN if c == "t" else THORN_HI)
for i, rib in enumerate((5, 7, 6)):  # ribs out of the ground
    x = 3 + i * 4
    for y in range(rib):
        put(5, x + (1 if y > rib - 3 else 0) + (1 if y > rib - 2 else 0), 15 - y, BONE if y > 1 else BONE_LOW)
    put(5, x + 1, 15, BONE_LOW)
sheet.save(OUT)
