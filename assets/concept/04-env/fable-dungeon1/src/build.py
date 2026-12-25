# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""던전 1(이단의 마른 무덤 굴) 새 화풍 그림 만들기. 입력은 우리 그림과 src/(PixelLab 결과, id는 ../prompts.md), 출력은 ../, --copy면 game/art/fable/dungeon1/로 바이트 복사.

실행: uv run -q --python 3.13 assets/concept/04-env/fable-dungeon1/src/build.py [--copy]
  tiles_dungeon1_f01.png/.json   벽·바닥 25칸(자리·모서리·문맥이 tiles_dungeon_v01.json과 같다) + 나머지 모서리 짝 15칸(아래 줄)
  tiles_dungeon1_f01_var.png     안쪽 변형 바닥 3 + 벽 윗면 2 (tiles_dungeon_v02_var.png와 같은 순서)
  tiles_ore_*, wall_crack_*      구리·철 변형 a~d(광맥 픽셀만), 벽 금 3단계(top2·face2 = 던전 2)
  heretic_shrine*, flame_*       이단 제단(선 것, 부서진 것), 불꽃 띠 5칸과 빛 마스크
  wall_torch, exit, exit2        벽 횃불, 던전마다 올라가는 출구
  floor_torch                    바닥에 놓는 횃불(R83, PixelLab 후보에서 줄만 뺌)
  decor_floor, _grave, _face     바닥 조각 12, 무덤 판석 2, 벽 앞면 조각 5(아래 줄: 벽에 금이 간 뒤)
  contact_f01.png                대조 그림 (게임에 복사하지 않는다)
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
OLD_JSON = REPO / "assets" / "concept" / "04-env" / "tiles_dungeon_v01.json"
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
    im = Image.open(SRC / "top2_raw.png").convert("RGB")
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
# and above a floor the wall's top starts at row 3 (cliff.NORTH), so the big lumps sit in rows 4-10 (their bed from row 3), or wholly from
# row 11 (a faced wall hides them whole). They differ in shape and saturation,
# not in hue alone (a lantern turns everything orange): copper = round, deep orange nuggets; iron = slanted, pale grey plates with sharp corners.
# Silver (dungeon 2) = small round white ones.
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
# Quality pass 1211 (art review #11: both variants had four lumps in the tile's middle, so a seam read as a stamped grid): four variants
# a..d with one to four lumps in different places, mostly off centre; the game also mirrors them by tile (CaveView.ore_flipped).
ORES = {
    "copper_a": (COPPER, [("n6", 1, 4), ("n4", 9, 6)], [(12, 3), (7, 10), (14, 9)]),
    "copper_b": (COPPER, [("n5", 9, 4), ("n4", 3, 6), ("n4", 11, 11)], [(2, 3), (7, 4), (6, 12)]),
    "copper_c": (COPPER, [("n6", 6, 4)], [(2, 5), (3, 9), (13, 4), (13, 10)]),
    "copper_d": (COPPER, [("n5", 1, 5), ("n4", 7, 4), ("n5", 11, 6), ("n4", 5, 11)], [(14, 3), (1, 3)]),
    "iron_a": (IRON, [("p7", 1, 4), ("p4", 10, 7)], [(11, 3), (6, 11), (14, 10)]),
    "iron_b": (IRON, [("p5", 10, 4), ("p5", 3, 5)], [(8, 9), (1, 3), (14, 11)]),
    "iron_c": (IRON, [("p7", 7, 4)], [(2, 4), (4, 9), (14, 3)]),
    "iron_d": (IRON, [("p4", 1, 5), ("p5", 6, 4), ("p4", 11, 6), ("p4", 5, 11)], [(14, 3), (2, 11)]),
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
# broken edge beside it catches the light. By dungeon 2's torches that edge became yellow dots on its grey stones and orange twigs on its dark
# tops: its own two have the same cracks with a duller, greyer edge.
CRACK_TOP = {"#1a1714": "#120b08", "#24201c": "#1f1611", "#8c7b66": "#8b6c49", "#6b5e4f": "#a5845a", "#5a5044": "#73573b"}
CRACK_FACE = {"#1a1714": "#120b08", "#24201c": "#1f1611", "#5a5044": "#c0a274", "#6b5e4f": "#5c4530", "#4a423a": "#33261c"}
CRACK_TOP2 = {"#1a1714": "#0f0909", "#24201c": "#190f0f", "#8c7b66": "#5c4d48", "#6b5e4f": "#685852", "#5a5044": "#483b38"}
CRACK_FACE2 = {"#1a1714": "#0f0a0a", "#24201c": "#1c1413", "#5a5044": "#6e605a", "#6b5e4f": "#544844", "#4a423a": "#2e2524"}


def cracks():
    for part, name, m in (("top", "top", CRACK_TOP), ("face", "face", CRACK_FACE), ("top", "top2", CRACK_TOP2), ("face", "face2", CRACK_FACE2)):
        im = Image.open(REPO / "assets" / "concept" / "04-env" / f"wall_crack_{part}_v01.png").convert("RGBA")
        m = {hexc(a): hexc(b) for a, b in m.items()}
        for y in range(im.height):
            for x in range(im.width):
                p = im.getpixel((x, y))
                im.putpixel((x, y), m[p[:3]] + (255,) if p[3] else (0, 0, 0, 0))
        save(im, f"wall_crack_{name}_f01.png")


# ---- the fixtures: the heretic shrine (standing, broken), the wall torch, the exit stairs, the flames. Canvases, footprints and bottom rows
# are the old pictures' (FixtureView), so nothing that can be walked into or hit moves.
def load(*path):
    return Image.open(SRC.joinpath(*path)).convert("RGBA")


def hard(im):
    """Alpha 0 or 255."""
    out = Image.new("RGBA", im.size)
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            if p[3] >= 128:
                out.putpixel((x, y), p[:3] + (255,))
    return out


def box(im):
    return im.getchannel("A").getbbox()


def on_row(im, size, bottom, dx=0):
    """`im` on a canvas of `size`, moved straight down (and dx aside) so its last opaque row is `bottom`."""
    out = Image.new("RGBA", size)
    out.alpha_composite(im, (dx, 0)) if box(im)[3] - 1 == bottom else out.paste(im, (dx, bottom + 1 - box(im)[3]))
    assert box(out)[3] - 1 == bottom, box(out)
    return out


def shrine():
    save(on_row(hard(load("shrine_raw", "f12.png")), (48, 48), 47), "heretic_shrine_f01.png")
    save(on_row(hard(load("shrine_raw", "broken.png")), (48, 48), 47), "heretic_shrine_broken_f01.png")


# A torch in an iron holder, seen from the front, drawn here (the generated one was 31 rows tall, the wall's face is 24, and its wrapped head
# read as a little man at 1x). It hangs in the middle of the face (rows 7-30 of the canvas) with stone under it.
TORCH = {"k": "#160d09", "q": "#3a2419", "b": "#a07f5f", "B": "#cdaf7b", "n": "#6a5342", "W": "#8a5632", "w": "#6b3f2c", "v": "#4a2b1d",
         "I": "#7a776d", "i": "#4f4d47", "m": "#34312d"}
TORCH_PIC = """
...kkkkkk...
..kqqqqqqk..
..kbBbqbqk..
..kBBbbbnk..
..kbBbnnnk..
...kbbnnk...
.kkkkkkkkkk.
.kIiiiiiimk.
.kkkkkkkkkk.
....kWwk....
....kWwk....
....kWwk....
..kkkkkkkk..
..kIiiiimk..
...kkkkkk...
....kWwk....
....kwvk....
.....kk.....
"""
TORCH_AT = (10, 10)


def wall_torch():
    out = Image.new("RGBA", (32, 32))
    for j, r in enumerate(TORCH_PIC.split()):
        for i, c in enumerate(r):
            if c != ".":
                out.putpixel((TORCH_AT[0] + i, TORCH_AT[1] + j), hexc(TORCH[c]) + (255,))
    save(out, "wall_torch_f01.png")


# R83 (dungeon1-11): the torch put down on the floor, beside the wall torch. PixelLab candidate 0 of object eaffce8d (src/floor_torch_raw.png,
# ../prompts.md): a wrapped tan head, an iron collar, a wooden pole in a round grey stone. It came 23 rows tall (with its flame 33, two
# characters): rows dropped, not scaled, so every pixel left is as drawn (a head row and five pole rows), 17 rows standing on row 21 of
# 24x24 like the lantern it replaces (FixtureView.torch_origin). The game draws flame_torch over its head (FABLE_FLOOR_FLAME_AT).
FLOOR_TORCH_ROWS = [1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 17, 18, 19, 20, 21, 23]


def floor_torch():
    src = hard(Image.open(SRC / "floor_torch_raw.png").convert("RGBA"))
    out = Image.new("RGBA", (24, 24))
    top = 21 - len(FLOOR_TORCH_ROWS) + 1
    for j, r in enumerate(FLOOR_TORCH_ROWS):
        out.paste(src.crop((0, r, 24, r + 1)), (0, top + j))
    assert box(out) == (8, top, 16, 22), box(out)
    save(out, "floor_torch_f01.png")


ARCH_WARM = {"#0e0b0d": "#150d0a", "#19100f": "#1f140f", "#2e2834": "#34271e", "#3c3542": "#47362a", "#4a4250": "#57432f", "#544c5a": "#66503d",
             "#605864": "#755d46", "#706872": "#8a7056", "#847c80": "#a3876a", "#958e8c": "#b99d7b", "#c4bcac": "#cdb894", "#d6cebc": "#e3d2ab"}
STAIR = ["#1f140f", "#2e2018", "#402e22", "#57412f", "#70563f", "#8c6e50", "#a98863", "#c7a67b", "#e2c795"]


def stairs_up(im, opening, bottom):
    """Steps going up inside the arch: each one lighter and narrower than the one below, the last in the light from outside."""
    ramp = [hexc(c) + (255,) for c in STAIR]
    x0, x1 = min(x for x, _ in opening), max(x for x, _ in opening)
    rows_of = {}
    y = bottom
    for i, h in enumerate([4, 4, 3, 3, 3, 3]):
        for k in range(h):  # k = 0 the riser's foot .. h-1 the tread's lit edge
            tone = i + (3 if k == h - 1 else 2 if k == h - 2 else 1 if k > 0 else 0)
            rows_of[y - k] = (i // 2 + (i > 4), min(tone, 8))
        y -= h
    for q in opening:
        inset, tone = rows_of.get(q[1], (3, 7))
        edge = q[0] < x0 + inset or q[0] > x1 - inset
        im.putpixel(q, ramp[1 if edge else tone])
    for q in opening:  # the arch's shadow on what is right under it
        if (q[0], q[1] - 1) not in opening:
            im.putpixel(q, ramp[2])


def opening_of(im, dark, x0, x1, y0, y1, floor_y):
    """The dark hole from its middle, then the old steps under it (rows floor_y..y1 between the jambs)."""
    seen, todo = set(), [(24, 20)]
    while todo:
        q = todo.pop()
        if q in seen or not (x0 <= q[0] <= x1 and y0 <= q[1] <= y1) or im.getpixel(q)[:3] != dark:
            continue
        seen.add(q)
        todo += [(q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)]
    return seen | {(x, y) for y in range(floor_y, y1 + 1) for x in range(x0, x1 + 1)}


def exits():
    """The way out, seen from below: each dungeon's own entrance arch (the surface's pictures) with its steps going up."""
    a = load("arch1_raw.png")
    hole = opening_of(a, hexc("#19100f"), 16, 31, 12, 37, 26)
    warm = {hexc(k): hexc(v) for k, v in ARCH_WARM.items()}
    for y in range(48):
        for x in range(48):
            p = a.getpixel((x, y))
            a.putpixel((x, y), warm[p[:3]] + (255,) if p[3] else (0, 0, 0, 0))
    stairs_up(a, hole, 37)
    save(a, "exit_f01.png")
    b = load("arch2_raw.png")
    for q in [(17, 17), (18, 18), (31, 17), (30, 18), (29, 19), (18, 17)]:  # the seal's clasps: nothing was ever chained down here
        if b.getpixel(q)[:3] == hexc("#958e8c"):
            b.putpixel(q, hexc("#5c4f48") + (255,))
    stairs_up(b, opening_of(b, hexc("#19100f"), 16, 31, 12, 38, 27), 38)
    save(b, "exit2_f01.png")


# ---- the flames: 5 frames (4 looped + an ember), drawn as characters. The lower part is the same in all four looped frames, pixel for pixel:
# the fire stands still on its bowl and only the tongues above it move.
DEMON = {"d": "#5a1010", "r": "#a3221a", "s": "#d8421c", "O": "#ff7a1a", "c": "#ff9a3a"}  # hues 0-30 (the heretics' fire)
GOLD = {"o": "#a8681f", "a": "#eda233", "y": "#ffd262", "w": "#fff3c8"}  # hues 30-60 (the faith's candles and torches)
FLAMES = {
    "flame_heretic_large_f01": (DEMON, "d", """
        ...d.... / ...r.... / ..rs..d. / d.rs..r. / r.rOs.r. / r.sOsrs. / rssOOss. / rsOOOssr
        ........ / ....d... / .d..r... / .r..sr.. / .rr.sr.d / .srsOr.r / .ssOOsrr / rsOOOssr
        .....d.. / ........ / ...d.... / .d.r..d. / .r.sr.r. / .r.Os.r. / rssOOssr / rsOOOOsr
        ..d..... / ..r..... / ..sr..d. / ..sr..r. / d.rs.rs. / r.sOrrs. / rssOOss. / rssOOOsr
        """, "rsOOOOsr / rsOccOsr / .sOccOs. / .rsOOsr. / ..rrrr..",
        "........ / ........ / ........ / ........ / ........ / ........ / ........ / ....d... / ........ / ..d..... / ....r... / ..rsr... / .rsOsr.."),
    "flame_heretic_small_f01": (DEMON, "d", """
        ..d.. / ..r.. / ..sr. / .rOr. / .sOs.
        ..... / ...d. / ..rr. / .rsr. / .sOs.
        ..d.. / ..... / ..r.. / .rsr. / .sOs.
        ..... / .d... / .rr.. / .rsr. / .sOs.
        """, "rsOsr / rOcOr / .rsr.", "..... / ..... / ..... / ...d. / ..... / ..r.. / .rsr. / .rsr."),
    "flame_torch_f01": (GOLD, "", """
        ........ / ...o.... / ...ao... / ..oao... / ..ayao.. / .oayyo.. / .oayyao.
        ........ / ........ / .....o.. / ....ao.. / ...aao.. / ..oayao. / .oayyao.
        ...o.... / ........ / ........ / ...oo... / ..oaao.. / ..ayyao. / .oayyao.
        ........ / ........ / ..o..... / ..ao.... / ..oaa... / .oayao.. / .oayyao.
        """, "oayywyao / oaywwyao / oaywwyao / .oayyao. / ..oaao..",
        "........ / ........ / ........ / ........ / ........ / ........ / ........ / ....o... / ........ / ...o.... / ..oao... / ..oao..."),
}


def grid(text):
    return [r.strip() for r in text.strip().split("/")]


def flames():
    for name, (pal, dim, tops, base, ember) in FLAMES.items():
        frames = [grid(line) + grid(base) for line in tops.strip().splitlines()] + [grid(ember)]
        w, h = len(frames[0][0]), len(frames[0])
        assert len(frames) == 5 and all(len(f) == h and all(len(r) == w for r in f) for f in frames), (name, [(len(f), {len(r) for r in f}) for f in frames])
        strip, glow = Image.new("RGBA", (w * 5, h)), Image.new("RGBA", (w * 5, h))
        for i, f in enumerate(frames):
            for y, r in enumerate(f):
                for x, c in enumerate(r):
                    if c != ".":
                        strip.putpixel((i * w + x, y), hexc(pal[c]) + (255,))
                        if c not in dim:
                            glow.putpixel((i * w + x, y), (255, 255, 255, 255))
        save(strip, name + ".png")
        if dim:
            save(glow, name + "_emissive.png")


# ---- decor (view only: world/decor_view.gd on the floor, world/cave_view.gd on the walls' faces)
# Floor: the 16 px pack's pieces (decor_raw/, ../prompts.md), quietened towards the floor's colour so nothing on the ground looks like a drop.
FLOOR_PIECES = ["f09", "f49", "f11", "f10", "f07", "f03", "f05", "f25", "f24", "f14", "f06", "f20"]  # DecorView.CAVE_* counts on this order
QUIET = 0.24


def quiet(p, k=QUIET):
    r, g, b = p[:3]
    if b > r:  # the pack's cold greys (ash): the same value, warm
        v = (r + g + b) / 3
        r, g, b = v * 1.10, v * 0.98, v * 0.86
    f = cliff.FLOOR[F_BASE]
    r, g, b = (min(v, 214) * (1 - k) + w * k for v, w in zip((r, g, b), f))
    return (round(r), round(g), round(b), 255)


def decor():
    sheet = Image.new("RGBA", (T * len(FLOOR_PIECES), T))
    for i, n in enumerate(FLOOR_PIECES):
        im = hard(load("decor_raw", n + ".png"))
        im = im.crop(box(im))
        assert im.width <= T and im.height <= T, (n, im.size)
        for y in range(im.height):
            for x in range(im.width):
                p = im.getpixel((x, y))
                if p[3]:
                    im.putpixel((x, y), quiet(p))
        sheet.paste(im, (T * i + (T - im.width) // 2, T - im.height))
    save(sheet, "decor_floor_f01.png")
    graves()


# Grave slabs let into the floor, flush with it (the player walks over them): a plain sunk border, no signs. 16x32 = the tile and the one above.
GRAVE = {"joint": "#463528", "light": "#9b8266", "dark": "#5e4b3a", "body": "#836c54", "worn": "#7a644d", "line": "#69543f"}


def graves():
    c = {k: hexc(v) + (255,) for k, v in GRAVE.items()}
    w, h, x0, y0 = 12, 23, 2, 6
    crack = {(1, 13), (2, 13), (3, 12), (4, 12), (5, 11), (6, 11), (6, 10), (7, 10), (8, 9), (9, 9), (10, 8)}
    sheet = Image.new("RGBA", (T * 2, T * 2))
    for i in range(2):
        for y in range(h):
            for x in range(w):
                k = "joint" if x in (0, w - 1) or y in (0, h - 1) else "light" if y == 1 or x == 1 else "dark" if y == h - 2 or x == w - 2 else "body"
                if k == "body" and (x in (3, w - 4) and 3 <= y <= h - 4 or y in (3, h - 4) and 3 <= x <= w - 4):
                    k = "line"
                elif k == "body" and ((x * 5 + y * 3 + i * 4) // 7) % 4 == 0:
                    k = "worn"
                if (x, y) in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
                    continue
                if i == 1 and (x, y) in crack:
                    k = "joint"
                elif i == 1 and (x, y - 1) in crack and k in ("body", "worn", "line"):
                    k = "light"
                if i == 1 and x + y > w + h - 8:  # a corner broken off: the dark under the slab, then the floor
                    if x + y > w + h - 6:
                        continue
                    k = "joint"
                sheet.putpixel((T * i + x0 + x, y0 + y), c[k])
    save(sheet, "decor_grave_f01.png")


# Faces: 16x24, the part of a wall's face over one tile. Drawn here: the generated niches are 30 px tall and cannot stand in a 24 px face.
NICHE = {"k": "#120b08", "K": "#21170f", "o": "#241811", "l": "#b3946a", "m": "#86694a", "d": "#54402d", "B": "#dcc79c", "b": "#bb9f70", "n": "#86694a",
         "x": "#3a2818", "i": "#34312d", "I": "#66635a", "e": "#1d0a08", "D": "#4a1010", "r": "#6b1817", "R": "#86201c", "h": "#a02a22"}
NICHE_TOP = "................ / ................ / ....mllllllm.... / ...mlooooooold.. / ..mlokkkkkkold.. / ..mokkkkkkkkod.. / ..lokkkkkkkkod.. / ..lokkkkkkkkod.. / "
NICHE_END = " / ..oooooooooooo.. / .mlllllllllllld. / ..dddddddddddd.. / ................ / ................ / ................ / ................ / ................"
SHELF = ".mlllllllllllld. / .mooooooooooood. / .mokkkkkkkkkkod. / .mokkkkkkkkkkod. / {} / {} / {} / .mllllllllllllm."
FACES = [
    # a skull on the ledge
    NICHE_TOP + "..mokkkkkkkkod.. / ..mokkkkkkkkod.. / ..mokknBBbkkod.. / ..lokkBBBBbkod.. / ..lokkBxBxbkod.. / ..mokkbBxBnkod.. / ..mokKKnbnKKod.. / ..mokKKnxnKKod.." + NICHE_END,
    # leg bones stacked with their ends out
    NICHE_TOP + "..mokkkkkkkkod.. / ..mokkBbkkkkod.. / ..mokknnkBbkod.. / ..lokBbkknnkod.. / ..lokbnBbkBbod.. / ..moBbkbnknnod.. / ..mobnBbkBbKod.. / ..moKKbnKbnKod.." + NICHE_END,
    # an empty one, its back wall fallen in
    NICHE_TOP + "..mokkkkkkkkod.. / ..mokkkkkkkkod.. / ..mokkkkkkkkod.. / ..lokkkkkkkkod.. / ..lokkkkkddkod.. / ..mokkkkdmmdod.. / ..mokdmdddmdod.. / ..moddmmdddKod.." + NICHE_END,
    # two burial shelves
    "................ / ................ / " + SHELF.format(".mokBBkkkkkkkod.", ".moBxBnkbkbkkod.", ".moKbnbbbbbbnod.") + " / ................ / "
    + SHELF.format(".mokkkkkkkBBkod.", ".mokkkbkbknBxod.", ".monbbbbbbbbnod.") + " / ................ / ................ / ................ / ................ / ................",
    # a torn red cloth, like the one on the shrine
    "................ / ..i..........i.. / .iIiiiiiiiiiiIi. / ..ehRrrRrrrRre.. / ..ehRrrRRrrRDe.. / ..ehRrDRRrrRDe.. / ..eRRrDrRrDRDe.. / ..eRRrDrRrDrDe.. / "
    "..ehRrDrRrDrDe.. / ..ehRrDrRRDrDe.. / ..eRRrDrhRDrDe.. / ..eRrrDrhRDrDe.. / ..eRrDDrRRDrDe.. / ..eRrDerRRDrDe.. / ..eRDe.eRrDDe... / ...ee..eRrDe.... / "
    "........eRDe.... / .........ee..... / ................ / ................ / ................ / ................ / ................ / ................",
]


# The second row: the same five once their wall has been struck (CaveView.face_cracked). A crack's black lines are lost in a niche's black hole, so
# the hole falls in: rubble in the wall's own steps (digits: cliff.ROCK), which takes a crack like the plain stones beside it. The cloth is torn down.
RUIN_NICHE = """
................ / ................ / ....5544.544.... / ...4111111114... / ..411111111114.. / ..411144431113.. / ..51144443111... / ..411333324413.. /
...54411144442.. / ...44441544431.. / ..444431444331.. / ..433221133213.. / ..31155441bn13.. / ..41544443nb54.. / ..4544443214443. / ..3443332134432. /
.34222211433321. / .55441444314544. / ..33133321.333.. / ................ / ................ / ................ / ................ / ................"""
RUIN_SHELF = """
................ / ................ / .5544543.54444.. / .41111111111113. / .41111111144413. / .41444311144443. / .54444431133332. / ..1333321bb1113. /
.35544311nb1554. / ..3355544333443. / .41113355544113. / .41444113355442. / .44444431113331. / ..3444431554413. / .42333321444443. / .41bb1112444432. /
.3nb44411333322. / .54414444314444. / ..33.3333.3333.. / ................ / ................ / ................ / ................ / ................"""
RUIN_CLOTH = """
................ / ..i..........i.. / .iIiiiiiiiiiiIi. / ..ehRre....eRe.. / ..eRrDe.....De.. / ..eRDe.......e.. / ...re........... / ...e............ /
................ / ................ / ................ / ................ / ................ / ................ / ................ / ................ /
................ / ................ / ................ / ................ / ................ / ................ / ................ / ................"""


def faces():
    ink = {k: hexc(v) for k, v in NICHE.items()} | {str(i): c for i, c in enumerate(ROCK)}
    sheet = Image.new("RGBA", (T * len(FACES), 48))
    for row, texts in enumerate((FACES, [RUIN_NICHE] * 3 + [RUIN_SHELF, RUIN_CLOTH])):
        for i, text in enumerate(texts):
            g = grid(text)
            assert len(g) == 24 and all(len(r) == T for r in g), (row, i, len(g), [(j, len(r)) for j, r in enumerate(g) if len(r) != T])
            for y, r in enumerate(g):
                for x, c in enumerate(r):
                    if c != ".":
                        sheet.putpixel((i * T + x, row * 24 + y), ink[c] + (255,))
    save(sheet, "decor_face_f01.png")


# ---- the contact sheet: everything at 3x on the floor's and the wall's colours (a picture to look at, not for the game)
def contact():
    tiles_, face = Image.open(OUT / "tiles_dungeon1_f01.png").convert("RGBA"), Image.open(OUT / "decor_face_f01.png")
    g = Image.new("RGBA", (330, 214), cliff.FLOOR[F_BASE] + (255,))
    for y in (0, 162):
        g.paste(Image.new("RGBA", (330, 30), ROCK[len(ROCK) // 2] + (255,)), (0, y))
    g.paste(Image.new("RGBA", (72, 214), TOP[2] + (255,)), (0, 0))
    g.alpha_composite(tiles_, (4, 4))
    x = 4
    for n in ORES:
        g.alpha_composite(Image.open(OUT / f"tiles_ore_{n}_f01.png"), (x, 198))
        x += 16
    for row, y, n in ((0, 3, "face"), (1, 165, "face2")):
        g.alpha_composite(face.crop((0, row * 24, face.width, row * 24 + 24)), (78, y))
        g.alpha_composite(Image.open(OUT / f"wall_crack_{n}_f01.png"), (164, y))
    g.alpha_composite(Image.open(OUT / "wall_torch_f01.png"), (214, 0))
    for n, at in (("heretic_shrine_f01", (78, 34)), ("heretic_shrine_broken_f01", (130, 34)), ("exit_f01", (184, 38)), ("exit2_f01", (236, 38)),
                  ("decor_floor_f01", (78, 92)), ("decor_grave_f01", (290, 48)), ("flame_heretic_large_f01", (78, 118)), ("flame_heretic_small_f01", (126, 122)),
                  ("flame_torch_f01", (160, 118)), ("tiles_dungeon1_f01_var", (78, 140)), ("wall_crack_top_f01", (164, 140)),
                  ("wall_crack_top2_f01", (216, 140))):
        g.alpha_composite(Image.open(OUT / f"{n}.png").convert("RGBA"), at)
    g.resize((g.width * 3, g.height * 3), Image.NEAREST).convert("RGB").save(OUT / "contact_f01.png")


if __name__ == "__main__":
    tiles()
    ores()
    cracks()
    shrine()
    wall_torch()
    floor_torch()
    exits()
    flames()
    decor()
    faces()
    contact()
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for n in NAMES:
            shutil.copyfile(OUT / n, GAME / n)
        print("copied", len(NAMES), "files to", GAME.relative_to(REPO))
