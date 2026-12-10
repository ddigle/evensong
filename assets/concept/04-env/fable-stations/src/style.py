# 새 화풍 제작 설비·건설 조각의 생성에 넣을 스타일 그림(우리 마을 그림에서 자른 조각)을 만든다. 출력: style/*.png
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-stations/src/style.py
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Cut the style references for the PixelLab calls from our own village props (start-village/props, fable-draft/props_small)."""
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
ENV = SRC.parents[1]
PROPS = ENV / "start-village" / "props"
SMALL = ENV / "fable-draft" / "props_small"
OUT = SRC / "style"


def centred(im, size):
    """The picture's opaque box, centred and standing on the last-but-one row of a size x size canvas (cropped when it is larger)."""
    im = im.crop(im.getbbox())
    if im.width > size or im.height > size:
        x = max((im.width - size) // 2, 0)
        im = im.crop((x, max(im.height - size, 0), x + min(im.width, size), im.height))
    out = Image.new("RGBA", (size, size))
    out.alpha_composite(im, ((size - im.width) // 2, min(size - im.height, size - 1 - im.height) if im.height < size else 0))
    return out


def prop(name):
    return Image.open(PROPS / f"{name}.png").convert("RGBA")


OUT.mkdir(exist_ok=True)
for size in (48, 32):
    rows = {"well": prop("well"), "bench": prop("bench_l"), "crate": prop("crate_l")}
    if size == 48:
        rows["lamp"] = prop("lamp")
        chapel = prop("chapel")
        box = chapel.getbbox()
        rows["porch"] = chapel.crop((24, 94, 72, 142))
        cottage = prop("cottage")
        rows["cottage"] = cottage.crop((60, 82, 121, 130))
    else:
        rows["lantern"] = prop("lamp").crop((0, 8, 14, 30))
        rows["sack"] = Image.open(SMALL / "p13.png").convert("RGBA")
    for name, im in rows.items():
        centred(im, size).save(OUT / f"{name}_{size}.png")
        print(name, size, im.size)
