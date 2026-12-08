# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""재 올빼미 첫 그림(남쪽, 손으로 그림). PixelLab create_character_pro_flash의 first_frame으로 넣어 회전을 받는다(../prompts.md §1).
16차 올빼미는 흰 올빼미로 나왔다: 여기서는 몸을 재색(fable-surface ASH_RAMP)과 그을음 점, 얼굴 테만 옅게, 눈은 호박색으로 정한다.
실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/owl_first.py  → src/ash_owl_first16.png (+ base64 출력)"""
import base64, io
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
COLOURS = {
    "O": "#19100f",  # outline (the north star's and the body's)
    "d": "#4a4250", "m": "#6e6670", "l": "#958e8c",  # ash ramp
    "p": "#c4bcac",  # pale face disc
    "s": "#2e2834",  # soot speckle
    "e": "#f2a033", "b": "#7a726c", "y": "#d8a040",  # amber eyes, beak, talons
}
ROWS = [
    ".O......O.",
    ".OdO..OdO.",
    ".OmmOOmmO.",
    "OmppmmppmO",
    "OpeeppeepO",
    "OpeOppOepO",
    "OdppbbppdO",
    "OdmmppmmdO",
    "OdlsmmsldO",
    "OdmlsslmdO",
    ".OdmmmmdO.",
    "..OyOOyO..",
]


# The back (north): PixelLab's north came out a flat grey block with no feet, floating 4 px; drawn here on the south's outline.
NORTH = [
    ".O......O.",
    ".OdO..OdO.",
    ".OmmOOmmO.",
    "OmmmmmmmmO",
    "OmlmmmmlmO",
    "OdmmllmmdO",
    "OdmmmmmmdO",
    "OddmllmddO",
    "OdlsmmsldO",
    "OddmsmmddO",
    ".OdmmmmdO.",
    "..OyOOyO..",
]


def draw(rows, size=16, at=(3, 4)):
    img = Image.new("RGBA", (size, size))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in COLOURS:
                c = COLOURS[ch]
                img.putpixel((at[0] + x, at[1] + y), tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,))
    return img


def owl():
    return draw(ROWS)


def place(rows):
    """`rows` on a 32 canvas where PixelLab kept the south first frame (the 16 canvas centred: (3, 4) + 8)."""
    return draw(rows, 32, (11, 12))


if __name__ == "__main__":
    im = owl()
    im.save(SRC / "ash_owl_first16.png")
    b = io.BytesIO()
    im.save(b, "PNG")
    print(base64.b64encode(b.getvalue()).decode())
