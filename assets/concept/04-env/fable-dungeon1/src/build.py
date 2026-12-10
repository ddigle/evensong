# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""던전 1(이단의 마른 무덤 굴) 새 화풍 그림 만들기. 입력은 우리 그림과 src/(PixelLab 결과, id는 ../prompts.md), 출력은 ../, --copy면 game/art/fable/dungeon1/로 바이트 복사.

실행: uv run -q --python 3.13 assets/concept/04-env/fable-dungeon1/src/build.py [--copy]
  tiles_dungeon1_f01.png/.json   벽·바닥 25칸(자리·모서리·문맥이 tiles_dungeon_v01.json과 같다) + 나머지 모서리 짝 15칸(아래 줄)
  tiles_dungeon1_f01_var.png     안쪽 변형 바닥 3 + 벽 윗면 2 (tiles_dungeon_v02_var.png와 같은 순서)
"""
import json, shutil, sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import cliff
from cliff import F_BASE, ROCK, T, TOP, hexc

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "dungeon1"
ENV = OUT.parent
OLD_JSON = REPO / "game" / "art" / "tiles" / "tiles_dungeon_v01.json"
NAMES = []


def save(img, name):
    img.save(OUT / name)
    NAMES.append(name)
    print("wrote", name, img.size)


# ---- the textures (index pictures, 16 px periodic)
def rows(text):
    """16 rows of 16 characters."""
    r = text.split()
    assert len(r) == T and all(len(q) == T for q in r), [len(q) for q in r]
    return r


STEP = {".": 0, "+": 1, "-": -1, "#": 3, "=": -2}  # steps of cliff.FLOOR: '+' / '-' half a step, '#' / '=' a pebble's light and shade


def earth(text):
    return [[F_BASE + STEP[c] for c in r] for r in rows(text)]


# soft trodden earth: broad patches half a step apart. Nothing the eye can count.
EARTH = """
......++++......
....++++++++....
......++++......
............--..
..........------
-...........----
................
...--...........
.------.........
...----.....++..
..........++++++
...........++++.
................
.....-..........
....----........
................
"""
# the variants: other patches (so the base never makes a lattice), with a few pebbles, a half-buried flat stone, a dry crack
PEBBLES = """
................
..--............
.-----......+...
...--......==...
................
.....+++........
....++++++......
......+++...+#..
...........-==..
..+#............
..==....--......
......------....
........--......
............#...
...........==...
................
"""
SLAB = """
................
...........--...
..........----..
...------...--..
..-++++++-......
..-+++++++......
..-++++++++-....
..--+++++++=....
....=-+++-=.....
......===.......
................
....++..........
..++++++...--...
....++++..----..
...........--...
................
"""
CRACKS = """
................
.....--.........
...------.......
....--...=......
........=.......
.......-........
....-==.........
...=............
...-.......++...
..=......+++++..
..........+++...
.......-........
........=-......
..........=.....
................
................
"""


def top_base():
    """Dungeon 2's boulders (fable-dungeon2 tiles_dungeon2_f01 at (0, 96)) as steps of cliff.TOP, its violet roots gone."""
    im = Image.open(ENV / "fable-dungeon2" / "tiles_dungeon2_f01.png").convert("RGB").crop((0, 96, 16, 112))
    steps = {hexc("#19100f"): 1, hexc("#241b1a"): 2, hexc("#2e2422"): 3}
    return [[steps.get(im.getpixel((x, y)), 2) for x in range(T)] for y in range(T)]


# the rock's two variants (steps of cliff.TOP over the base): a smooth boulder, small chips
SMOOTH = """
................
................
................
.....222222.....
...2222222222...
...222322222221.
..2223322222221.
..2222222222221.
..2222222222211.
...222222222211.
....2222222211..
......211111....
................
................
................
................
"""
CHIPS = """
................
................
................
.........33.....
........3221....
.........211....
................
....33..........
...32221........
...22211........
....111.........
................
..........3.....
.........321....
..........1.....
................
"""


def tops():
    out = []
    for text in (SMOOTH, CHIPS):
        r = rows(text)
        b = top_base()
        out.append([[b[y][x] if r[y][x] == "." else int(r[y][x]) for x in range(T)] for y in range(T)])
    return out


# ---- tiles
LETTER = {"lower": "F", "upper": "W", "transition": "f"}
CODE = {"F": 0, "W": 1, "f": 2}
NAME = {v: k for k, v in LETTER.items()}
CORNERS = ("NW", "NE", "SW", "SE")


def tiles():
    meta = json.loads(OLD_JSON.read_text(encoding="utf8"))["tileset_data"]["tiles"]
    keep = ("name", "corners", "pattern_4x4", "bounding_box")
    table = [{k: t[k] for k in keep} for t in meta]
    floor, top = earth(EARTH), top_base()
    have = {"".join(LETTER[t["corners"][k]] for k in CORNERS) for t in table}
    extra = [k for k in cliff.KEYS if k not in have]
    h = max(t["bounding_box"]["y"] for t in table) + T
    sheet = Image.new("RGBA", (64, h + T * ((len(extra) + 3) // 4)))
    for t in table:
        b = t["bounding_box"]
        sheet.paste(cliff.cell("".join(LETTER[t["corners"][k]] for k in CORNERS), floor, top), (b["x"], b["y"]))
    for i, key in enumerate(extra):  # the corner keys the old set lacks (mined walls make them): in rows of their own
        x, y = (i % 4) * T, h + (i // 4) * T
        sheet.paste(cliff.cell(key, floor, top), (x, y))
        any4 = [255] * 4
        table.append({"name": f"t2_{key}", "corners": {k: NAME[c] for k, c in zip(CORNERS, key)},
                      "pattern_4x4": {"row_0": any4, "row_1": [255, CODE[key[0]], CODE[key[1]], 255],
                                      "row_2": [255, CODE[key[2]], CODE[key[3]], 255], "row_3": any4},
                      "bounding_box": {"x": x, "y": y, "width": T, "height": T}})
    save(sheet, "tiles_dungeon1_f01.png")
    (OUT / "tiles_dungeon1_f01.json").write_text(json.dumps({"tileset_data": {"tiles": table}}, ensure_ascii=False, indent=1) + "\n",
                                                 encoding="utf8", newline="\n")
    NAMES.append("tiles_dungeon1_f01.json")
    print("keys", len(have), "+", len(extra))
    var = Image.new("RGBA", (T * 5, T))
    for i, text in enumerate((PEBBLES, SLAB, CRACKS)):
        var.paste(cliff.cell("FFFF", earth(text), top), (i * T, 0))
    for i, t in enumerate(tops()):
        var.paste(cliff.cell("WWWW", floor, t), ((3 + i) * T, 0))
    save(var, "tiles_dungeon1_f01_var.png")


# ---- copper and iron in the rock. The game draws the ore over the wall's top; on a faced wall only rows 0-10 show (CaveView._update_overlays),
# and above a floor the wall's top starts at row 3 (cliff.NORTH), so the big lumps sit in rows 4-10. They differ in shape and value, not in hue alone (a lantern turns everything orange): copper = round, deep
# orange nuggets; iron = slanted, pale grey plates with sharp corners. Silver (dungeon 2) = small round white ones.
COPPER = {"k": "#2a1209", "d": "#7c3614", "m": "#b9531c", "l": "#e07a2c", "h": "#ffc476"}
IRON = {"k": "#17110f", "d": "#4d4642", "m": "#7d756e", "l": "#a9a198", "h": "#dcd6ca"}
LUMPS = {
    "n6": [".kkk..", "klllkk", "klhlmk", "klmmdk", ".kmddk", "..kkk."],
    "n5": ["..kk.", ".klmk", "klhmk", "kmmdk", ".kkk."],
    "n4": [".kk.", "khmk", "kmdk", ".kk."],
    "p7": ["...kkkk", "..khllk", ".khlmk.", "khlmdk.", "klmdk..", "kkkk..."],
    "p5": ["..kkk", ".khlk", ".klmk", "khmdk", "klmk.", "kkk.."],
    "p4": [".kkk", "khmk", "kmk.", "kk.."],
}
ORES = {
    "copper_a": (COPPER, [("n6", 2, 4), ("n5", 9, 5), ("n4", 5, 11), ("n4", 11, 11)], [(8, 4), (14, 4), (9, 12), (2, 11)]),
    "copper_b": (COPPER, [("n5", 2, 5), ("n6", 8, 4), ("n4", 3, 11), ("n5", 9, 11)], [(6, 4), (14, 9), (1, 4), (7, 14)]),
    "iron_a": (IRON, [("p7", 1, 4), ("p5", 9, 5), ("p4", 4, 11), ("p4", 10, 12)], [(9, 4), (14, 5), (1, 11), (8, 12)]),
    "iron_b": (IRON, [("p5", 2, 5), ("p7", 8, 4), ("p4", 3, 12), ("p4", 9, 11)], [(7, 5), (13, 9), (1, 10), (14, 12)]),
}


def ores():
    for name, (pal, lumps, flecks) in ORES.items():
        t = Image.new("RGBA", (T, T))
        solid = {}
        for stamp, x0, y0 in lumps:
            for j, r in enumerate(LUMPS[stamp]):
                for i, c in enumerate(r):
                    if c != ".":
                        solid[(x0 + i, y0 + j)] = hexc(pal[c])
        assert all(0 <= x < T and 0 <= y < T for x, y in solid), name
        bed = {(x + dx, y + dy) for x, y in solid for dx in (-1, 0, 1) for dy in (-1, 0, 1)} - set(solid)
        for x, y in bed:  # the broken rock it sits in: lit from above
            if 0 <= x < T and 0 <= y < T:
                t.putpixel((x, y), (TOP[4] if (x, y + 1) in solid else TOP[1] if (x, y - 1) in solid else TOP[3]) + (255,))
        for q, c in solid.items():
            t.putpixel(q, c + (255,))
        for q in flecks:
            if q not in solid:
                t.putpixel(q, hexc(pal["m"]) + (255,))
        save(t, f"tiles_ore_{name}_f01.png")


# cracks: the old strips' shapes (wall_crack_top_v01, wall_crack_face_v01, 3 stages). On this darker rock a dark line alone is lost: the
# broken edge beside it catches the light.
CRACK_TOP = {"#1a1714": "#120b08", "#24201c": "#1f1611", "#8c7b66": "#8b6c49", "#6b5e4f": "#a5845a", "#5a5044": "#73573b"}
CRACK_FACE = {"#1a1714": "#120b08", "#24201c": "#1f1611", "#5a5044": "#c0a274", "#6b5e4f": "#5c4530", "#4a423a": "#33261c"}


def cracks():
    for part, m in (("top", CRACK_TOP), ("face", CRACK_FACE)):
        im = Image.open(REPO / "game" / "art" / "tiles" / f"wall_crack_{part}_v01.png").convert("RGBA")
        m = {hexc(a): hexc(b) for a, b in m.items()}
        for y in range(im.height):
            for x in range(im.width):
                p = im.getpixel((x, y))
                im.putpixel((x, y), m[p[:3]] + (255,) if p[3] else (0, 0, 0, 0))
        save(im, f"wall_crack_{part}_f01.png")


if __name__ == "__main__":
    tiles()
    ores()
    cracks()
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for n in NAMES:
            shutil.copyfile(OUT / n, GAME / n)
        print("copied", len(NAMES), "files to", GAME.relative_to(REPO))
