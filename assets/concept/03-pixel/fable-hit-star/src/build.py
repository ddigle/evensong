# 맞은 적 위의 불꽃: 손으로 찍은 네 장(26x27 칸, 가운데 (13, 14)), 둘째 장부터 가운데가 비어 맞은 이가 보인다.
# 실행: uv run -q --no-project --with pillow python -B assets/concept/03-pixel/fable-hit-star/src/build.py [--copy]
# 출력 ../hit_star_f01.png (3x2 칸, 뒤 두 칸은 빔: hit_spark.png와 같은 틀). --copy: game/art/vfx/hit_star.png로 바이트 복사.
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The spark on a struck foe, four 26x27 frames drawn here by hand."""
import shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).parent.parent / "hit_star_f01.png"
GAME = OUT.parents[4] / "game" / "art" / "vfx" / "hit_star.png"
W, H, COLUMNS = 26, 27, 3
PAL = {"k": "#190c08", "w": "#ffffff", "y": "#ffe896", "o": "#ffa63a"}
# frame: {row: map}; the rows left out are empty
FRAMES = [
    {   # the blow: a star with a small heart, so that a face shows round it
        6: "             k            ", 7: "            kok           ", 8: "            kyk           ", 9: "            kwk           ",
        10: "            kwk           ", 11: "         kk kwk kk        ", 12: "         kokkwkkok        ", 13: "     kkkkkkwwwwwkkkkkk    ",
        14: "    koywwwwwwwwwwwwwyok   ", 15: "     kkkkkkwwwwwkkkkkk    ", 16: "         kokkwkkok        ", 17: "         kk kwk kk        ",
        18: "            kwk           ", 19: "            kwk           ", 20: "            kyk           ", 21: "            kok           ",
        22: "             k            "},
    {   # its rays fly out
        3: "             k            ", 4: "            kok           ", 5: "            kok           ", 6: "            kyk           ",
        7: "       k    kyk    k      ", 8: "      kok   kwk   kok     ", 9: "       kyk  kwk  kyk      ", 10: "        k    k    k       ",
        13: "   kkkkkk         kkkkkk  ", 14: "  kooyywwk       kwwyyook ", 15: "   kkkkkk         kkkkkk  ", 18: "        k    k    k       ",
        19: "       kyk  kwk  kyk      ", 20: "      kok   kwk   kok     ", 21: "       k    kyk    k      ", 22: "            kyk           ",
        23: "            kok           ", 24: "            kok           ", 25: "             k            "},
    {   2: "             k            ", 3: "            kok           ", 4: "            kok           ", 5: "            kyk           ",
        6: "     k      kyk      k    ", 7: "    kok      k      kok   ", 8: "     k               k    ", 13: "  kkkk               kkkk ",
        14: " kooyyk             kyyook", 15: "  kkkk               kkkk ", 20: "     k               k    ", 21: "    kok      k      kok   ",
        22: "     k      kyk      k    ", 23: "            kyk           ", 24: "            kok           ", 25: "            kok           ",
        26: "             k            "},
    {   2: "             k            ", 3: "            kok           ", 4: "             k            ", 13: "  k                     k ",
        14: " kok                   kok", 15: "  k                     k ", 24: "             k            ", 25: "            kok           ",
        26: "             k            "},
]

sheet = Image.new("RGBA", (W * COLUMNS, H * 2))
for i, rows in enumerate(FRAMES):
    for y, row in rows.items():
        assert len(row) == W, (i, y, len(row))
        for x, c in enumerate(row):
            if c != " ":
                sheet.putpixel((i % COLUMNS * W + x, i // COLUMNS * H + y), (*bytes.fromhex(PAL[c][1:]), 255))
sheet.save(OUT)
if "--copy" in sys.argv:
    shutil.copyfile(OUT, GAME)
print("wrote", OUT.name)
