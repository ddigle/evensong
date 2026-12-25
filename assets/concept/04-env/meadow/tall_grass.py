"""Tall meadow grass (R107, look lane): six 16x16 pictures in a row, drawn by code in the tuft's own colours (game/art/fable/decor_f01_1.png).
Run: uv run --with pillow python assets/concept/04-env/meadow/tall_grass.py  ->  game/art/fable/decor_tall_f01.png"""
import math
import random
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[4] / "game/art/fable/decor_tall_f01.png"
ROOT, STEM, TIP = (88, 77, 35), (112, 98, 36), (164, 140, 56)
EAR = (204, 172, 88)
KINDS = [  # blades, lowest and highest blade (px), ears
    (7, 6, 10, 0), (8, 7, 12, 2), (9, 8, 14, 3), (6, 5, 9, 0), (8, 8, 13, 4), (7, 9, 15, 3),
]

sheet = Image.new("RGBA", (16 * len(KINDS), 16), (0, 0, 0, 0))
for k, (blades, low, high, ears) in enumerate(KINDS):
    rnd = random.Random(40 + k)
    for b in range(blades):
        x0 = 4.0 + 8.0 * b / (blades - 1) + rnd.uniform(-0.6, 0.6)
        tall = rnd.randint(low, high)
        lean = (x0 - 8.0) * 0.45 + rnd.uniform(-1.6, 1.6)
        for i in range(tall):
            t = i / max(tall - 1, 1)
            x = min(max(round(x0 + lean * t * t), 0), 15)
            y = 15 - i
            c = ROOT if t < 0.25 else STEM if t < 0.7 else TIP
            sheet.putpixel((k * 16 + x, y), c + (255,))
        if b < ears * 2 and b % 2 == 0:
            for i in range(3):
                y = 15 - tall + i
                if 0 <= y:
                    sheet.putpixel((k * 16 + x, y), EAR + (255,))
sheet.save(OUT)
