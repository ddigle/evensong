# 작은 것(땅 랜턴, 자루)의 스타일 그림 24x24. 실행: uv run -q --python 3.14.6 .../src/style24.py
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
PROPS = SRC.parents[1] / "start-village" / "props"
OUT = SRC / "style"


def put(name, im):
    im = im.crop(im.getbbox())
    im = im.crop((0, max(im.height - 23, 0), min(im.width, 24), im.height))
    out = Image.new("RGBA", (24, 24))
    out.alpha_composite(im, ((24 - im.width) // 2, 23 - im.height))
    out.save(OUT / f"{name}_24.png")


def prop(name):
    return Image.open(PROPS / f"{name}.png").convert("RGBA")


put("lantern", prop("lamp").crop((5, 14, 15, 28)))
put("crate", prop("crate_l"))
barrel = prop("house_back_r").crop((85, 85, 101, 104))
for box in ((0, 0, 4, 1), (13, 0, 16, 3), (14, 17, 16, 19), (0, 17, 3, 19)):  # the wall and the grass behind it
    barrel.paste((0, 0, 0, 0), box)
put("barrel", barrel)
put("wood", prop("wood_chapel").crop((0, 22, 36, 48)).resize((36, 26), 0).crop((6, 0, 30, 26)))
