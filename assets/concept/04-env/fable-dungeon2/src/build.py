# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""던전 2(R75, 오염된 굴) 타일·입구 2·은광맥 만들기. 입력은 src/(PixelLab 결과, id는 ../prompts.md), 출력은 ../, --copy면 game/art/fable/dungeon2/로 바이트 복사.

실행: uv run -q --python 3.13 assets/concept/04-env/fable-dungeon2/src/build.py [--copy]
  tiles_dungeon2_f01.png/.json   벽·바닥 25칸. 칸 자리·모서리·문맥이 tiles_dungeon_v02.png/v01.json과 같다(build_dungeon에 파일 이름만 바꿔 넣는다)
  tiles_dungeon2_f01_var.png     안쪽 변형 바닥 3 + 벽 윗면 2 (tiles_dungeon_v02_var.png와 같은 순서)
  tiles_corrupt_f01.png/.json    오염 바닥 Wang 16칸(lower = 오염, upper = 던전 2 바닥), _overlay = 바닥을 투명하게 뺀 덧그림
  tiles_ore_silver_a~d_f01.png   은광맥 변형 넷(투명 바탕: CaveView.ore_image의 차이 계산을 그대로 통과한다)
  entrance2_open/sealed_f01.png  지상 입구 2 (48x48, 맨 아래 줄 42 = entrance_f01.png), _sealed_emissive = 봉인 빛, entrance2_debris_f01.png = 바닥 흔적
"""
import json, random, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "dungeon2"
OLD_JSON = REPO / "assets" / "concept" / "04-env" / "tiles_dungeon_v01.json"
T = 16
CLEAR = (0, 0, 0, 0)


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


def colours(*names):
    return {hexc(n) for n in names}


def table(m):
    return {hexc(a): hexc(b) for a, b in m.items()}


def load(name):
    return Image.open(SRC / name).convert("RGBA")


def save(img, name):
    img.save(OUT / name)
    print("wrote", name, img.size)


# ---- values. PixelLab's floor is as light as a courtyard: it goes down to dungeon 1's floor value (mid #6b5e4f), so light, enemies and
# the pool stand out. Rim and wall face go one step down with it; the wall top stays (already almost black).
FLOOR = table({"#a8977e": "#7a6a58", "#93826c": "#6b5e4f", "#7d6e5e": "#5c4f48", "#6b5e4f": "#4a3f3c", "#5c4f48": "#3a3030"})
WALL = table({"#7d6e5e": "#6b5e4f", "#6b5e4f": "#5c4f48", "#5c4f48": "#4a3f3c", "#4a3f3c": "#3a3030", "#3a3030": "#2e2422"})
LIGHT = colours("#a8977e", "#93826c")  # only the floor has these two
CRUST = table({"#2e2230": "#2e2230", "#3f2a44": "#43294f", "#533858": "#5e3a6b", "#6d4a70": "#7d5090"})  # a little more violet


def near(px, x, y, box):
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        X, Y = x + dx, y + dy
        if box[0] <= X < box[2] and box[1] <= Y < box[3]:
            yield X, Y


def between(px, x, y, box):
    """The light floor colour on both sides of (x, y) in its row or column, at most two pixels away (the tile's border counts as one), or None."""
    for dx, dy in ((1, 0), (0, 1)):
        found = []
        for sign in (1, -1):
            hit = None
            for k in (1, 2):
                X, Y = x + sign * k * dx, y + sign * k * dy
                if not (box[0] <= X < box[2] and box[1] <= Y < box[3]):
                    hit = "border"
                    break
                if px[X, Y][:3] in LIGHT:
                    hit = px[X, Y][:3]
                    break
            found.append(hit)
        light = [c for c in found if c and c != "border"]
        if all(found) and light:
            return light[0]
    return None


def darken(img, plain=None):
    """Floor pixels (the two light colours and the joints within two pixels of them, tile by tile) by FLOOR, the rest by WALL.
    plain: the new plain floor; PixelLab's own (generated at (32, 32)) lies pixel for pixel in the floor part of every wall and patch tile,
    so it is swapped there too and the shadow lines and rims at the walls stay."""
    out = img.copy()
    px, po = img.load(), out.load()
    old = load("ts_cave2.png").crop((32, 32, 48, 48))
    for ty in range(0, img.height, T):
        for tx in range(0, img.width, T):
            box = (tx, ty, tx + T, ty + T)
            floor = {(x, y) for y in range(ty, ty + T) for x in range(tx, tx + T) if px[x, y][:3] in LIGHT}
            for _ in range(2):
                floor |= {q for p in floor for q in near(px, *p, box) if px[q][:3] in FLOOR}
            edge = set(floor) if plain else set()
            while edge:  # the old floor's joints that run on to the wall
                edge = {q for p in edge for q in near(px, *p, box) if q not in floor and px[q][:3] == old.getpixel((q[0] - tx, q[1] - ty))[:3]}
                floor |= edge
            for y in range(ty, ty + T):
                for x in range(tx, tx + T):
                    c = px[x, y][:3]
                    if (x, y) in floor and plain and c == old.getpixel((x - tx, y - ty))[:3]:
                        po[x, y] = plain.getpixel((x - tx, y - ty))
                    elif plain and c in WALL and (rim := between(px, x, y, box)):  # an old joint's end in the light rim
                        po[x, y] = FLOOR[rim] + (255,)
                    else:
                        po[x, y] = (FLOOR if (x, y) in floor else WALL).get(c, c) + (255,)
    return out


def letters(rows, base=None):
    """A 16x16 letter grid (VAR_COL) as a tile; '.' keeps the base tile's pixel."""
    t = base.copy() if base else Image.new("RGBA", (T, T))
    for y, r in enumerate(rows):
        assert len(r) == T, (y, r)
        for x, c in enumerate(r):
            if c != ".":
                t.putpixel((x, y), hexc(VAR_COL[c]) + (255,))
    return t


def tiles():
    img = darken(load("ts_cave2.png"), letters(PLAIN))
    meta = json.loads((SRC / "ts_cave2.json").read_text(encoding="utf8"))
    old = json.loads(OLD_JSON.read_text(encoding="utf8"))

    def layout(d):
        return {t["name"]: (t["corners"], t["pattern_4x4"], t["bounding_box"]) for t in d["tileset_data"]["tiles"]}
    assert layout(meta) == layout(old), "the tile list, corners, contexts and places must equal dungeon 1's"
    save(img, "tiles_dungeon2_f01.png")
    write_json("tiles_dungeon2_f01.json", meta)
    return img


def write_json(name, meta):
    """What TilesetBuilder.read_pixellab reads (name, corners, pattern, place), nothing of the account."""
    keep = ("name", "corners", "pattern_4x4", "bounding_box")
    rows = [{k: t[k] for k in keep if k in t} for t in meta["tileset_data"]["tiles"]]
    (OUT / name).write_text(json.dumps({"tileset_data": {"tiles": rows}}, ensure_ascii=False, indent=1) + "\n", encoding="utf8", newline="\n")


# ---- the plain floor and the inner variants. The game draws the plain tile on 4 of 7 floor cells and each variant on 1 of 7
# (Config.VARIANT_WEIGHT 0.25), next to each other in any order. So whatever the plain tile shows is seen as a 16 px grid: it is packed earth
# with blots half a step lighter or darker (h, s) that run over the tile's border, and the stones are in the variants, each a different
# shape in a different corner, none touching the border. A variant still comes up some twenty times in a 15x11 room: nothing that catches the
# eye (the first set's bones and bright roots repeated like wallpaper).
VAR_COL = {"f": "#6b5e4f", "l": "#7a6a58", "h": "#716453", "s": "#65584b", "j": "#5c4f48", "d": "#4a3f3c", "D": "#3a3030", "m": "#545639",
           "r": "#4d3c4c", "t": "#241b1a", "T": "#2e2422", "k": "#19100f", "v": "#33213c"}
PLAIN = ["hfffffffffffsffh", "hffffhffffffffhh", "ffffffffffffffff", "ffffffffsfffffff", "fsffffffssffffff", "ffffffffffffffhf",
         "ffffhhffffffffff", "fffhhfffffffffff", "fffffffffffsffff", "ffffffffffffffff", "fffffffhffffffff", "sfffffffffffhfff",
         "ffffsfffffffhhff", "fffssfffffffffff", "ffffffffffffffff", "ffffffffsfffffff"]
VARIANTS = [
    ("floor", ["................", ".......jjjj.....", "...jjjjlllljj...", "..jlllhhhhhhhj..", "..jlhhhhhhhhhhj.", "..jhhhhhhhhhhfj.",
               ".jlhhhhhhhhhhd..", ".jhhhhfhhhhhfj..", ".jhhhhhhhhhfd...", ".jfhhhhhhhhfj...", "..jdfhhhhffd....", "....jjfffdj.lj..",
               "......jjj..jfd..", "................", "................", "................"]),  # a worn flagstone sunk in the earth, a piece broken off
    ("floor", ["................", "........lll.....", "......jlhhhll...", "......jhhhhhhj..", "...ll..jhhhhhj..", "..lhhl.jhhhhfj..",
               ".jhhhhl.jfffj...", ".jhhhhhj.ddj....", ".jhhhhhj...ll...", "..jhhhfj..jhhl..", "..jjffj..jhhhfj.", "....jd...jfhhfj.",
               "..........jjjd..", "................", "................", "................"]),  # three smaller stones
    ("floor", ["................", "................", "...........l....", "..........jd....", "...mm...........", "....mr..........",
               "................", ".......ll.......", "......jhhj....m.", "......jffd......", ".......dd.......", "..l.............",
               ".jd.........l...", "...........jd...", "................", "................"]),  # pebbles and mould
    ("top", ["................", "................", "...tttttttttt...", "..tttttttttttt..", "..tttttttttttt..", "..ttttTtttttkt..",
             "..tttttttttttt..", "..ttttttttttt...", "..tttttttttttt..", "..tttkttttTttt..", "..tttttttttttt..", "...ttttttttttt..",
             "...tttttttttt...", "................", "................", "................"]),  # a smooth boulder
    ("top", ["................", "................", "....v...........", "....vv..........", ".....vv.........", "......v..v......",
             "......vvv.......", "........vv......", ".........vv.....", "...........v....", "................", "................",
             "................", "................", "................", "................"]),  # a dim root
]


def variants(sheet):
    plain = {"floor": sheet.crop((32, 32, 48, 48)), "top": sheet.crop((0, 96, 16, 112))}
    out = Image.new("RGBA", (T * len(VARIANTS), T))
    for i, (base, rows) in enumerate(VARIANTS):
        out.paste(letters(rows, plain[base]), (i * T, 0))
    save(out, "tiles_dungeon2_f01_var.png")
    return out


# ---- corrupted floor patches
def corrupt():
    raw = load("ts_corrupt.png")
    old, plain = load("ts_cave2.png").crop((32, 32, 48, 48)), letters(PLAIN)
    px = raw.load()
    floor_cols = set(FLOOR)
    img, over = Image.new("RGBA", raw.size), Image.new("RGBA", raw.size)
    for ty in range(0, raw.height, T):
        for tx in range(0, raw.width, T):
            box = (tx, ty, tx + T, ty + T)
            todo = {(x, y) for y in range(ty, ty + T) for x in range(tx, tx + T) if px[x, y][:3] in floor_cols}
            floor = set()
            while todo:  # floor = connected floor colours of 8 px or more; a speck of them inside the crust belongs to the crust
                st = [todo.pop()]
                isl = set(st)
                while st:
                    for q in near(px, *st.pop(), box):
                        if q in todo:
                            todo.discard(q)
                            isl.add(q)
                            st.append(q)
                if len(isl) >= 8:
                    floor |= isl
            for y in range(ty, ty + T):
                for x in range(tx, tx + T):
                    c = px[x, y][:3]
                    same = (x, y) in floor and c == old.getpixel((x - tx, y - ty))[:3]
                    c = plain.getpixel((x - tx, y - ty))[:3] if same else FLOOR.get(c, CRUST.get(c, c))
                    img.putpixel((x, y), c + (255,))
                    if (x, y) not in floor:
                        over.putpixel((x, y), c + (255,))
    save(img, "tiles_corrupt_f01.png")
    save(over, "tiles_corrupt_f01_overlay.png")
    write_json("tiles_corrupt_f01.json", json.loads((SRC / "ts_corrupt.json").read_text(encoding="utf8")))
    return img


# ---- silver ore: the generated nuggets on their own (transparent ground), snapped to a warm silver ramp
SILVER = [hexc(h) for h in ("#19100f", "#3a3436", "#57504f", "#7a726c", "#a8a39c", "#cfccc4", "#efede6", "#ffffff")]


def silver(img):
    out = Image.new("RGBA", img.size)
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            if p[3] >= 128:
                v = sum(p[:3]) / 3
                out.putpixel((x, y), min(SILVER, key=lambda c: abs(sum(c) / 3 - v)) + (255,))
    return out


ORE_TOP, ORE_BOTTOM = 1, 11  # the rows an ore's lump may take (polish 3: as variant d's top; the bottom as before)


def ores():
    """Nuggets bedded in a lighter lump of rock (on the almost black wall top bare nuggets read as bones)."""
    old_top = Image.open(REPO / "assets" / "concept" / "04-env" / "tiles_dungeon_v02.png").convert("RGBA").crop((0, 96, 16, 112))
    # Quality pass 1211 (art review #11 for the first dungeon's ores; the silver had the same stamp: two variants, both a lump in the
    # middle): four variants, the nuggets moved off centre by (dx, dy) and some of them left out (`keep`); the game mirrors them by tile too.
    # Polish 3 (1211): a-c sat one row higher than d and their lump reached the tile's top row, so where the floor is north of the wall
    # (its rim and lip cover the wall tile's rows 0-4) they stood on the lip. They move down a row like d, and no lump reaches above
    # ORE_TOP; their lowest row stays 11 (a faced wall shows rows 0-10, as before).
    variants = (("a", "o1.png", -3, -1, None), ("b", "o3.png", 2, -1, lambda q: not (q[0] < 10 and q[1] >= 7)),
                ("c", "o2.png", -2, -1, None), ("d", "o3.png", 2, -1, lambda q: q[0] >= 10 and q[1] < 8))
    for letter, name, dx, dy, keep in variants:
        src = silver(load("ore_raw/" + name))
        # on a faced wall only the rows above the face (0-10) show: the nuggets sit high
        nug = {(x + dx, y + dy): src.getpixel((x, y))[:3] for y in range(T) for x in range(T) if src.getpixel((x, y))[3]}
        if keep:  # b: the cross of five read as a flower, the lower left nugget goes; d: only its upper right nugget
            nug = {q: c for q, c in nug.items() if keep(q)}
        nug = {q: c for q, c in nug.items() if 0 <= q[0] < T and 0 <= q[1] < T}
        metal = {q for q, c in nug.items() if sum(c) > 300}
        bed = {(x + dx, y + dy) for x, y in metal for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2) if abs(dx) + abs(dy) <= 3}
        bed = {q for q in bed if 0 <= q[0] < T and ORE_TOP <= q[1] <= ORE_BOTTOM}
        t = Image.new("RGBA", (T, T))
        for x, y in bed:
            edge = any((x + dx, y + dy) not in bed for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            lit = (x, y - 2) not in bed
            c = "#19100f" if edge else "#6b5e4f" if lit else "#4a3f3c" if (x, y + 2) in bed else "#3a3030"
            t.putpixel((x, y), hexc(c) + (255,))
        for q in metal:
            t.putpixel(q, nug[q] + (255,))
            under = (q[0], q[1] + 1)
            if under in bed and under not in metal:
                t.putpixel(under, hexc("#241b1a") + (255,))
        for y in range(T):  # CaveView.ore_image drops pixels equal to dungeon 1's wall top: such a pixel moves by one step of blue
            for x in range(T):
                p = t.getpixel((x, y))
                if p[3] and p == old_top.getpixel((x, y)):
                    t.putpixel((x, y), (p[0], p[1], p[2] + 1, 255))
        assert ORE_TOP <= t.getbbox()[1] and t.getbbox()[3] <= ORE_BOTTOM + 1, (letter, t.getbbox())
        save(t, f"tiles_ore_silver_{letter}_f01.png")


# ---- entrance 2: one arch (e17), two states. Only the gold seal of the edited picture is taken; the chains are drawn here (the edit's were
# one pixel wide and grey: at 1x nothing but the seal read).
GOLD = ["#6b481a", "#8d601f", "#c8922f", "#ecb72f", "#fef16b", "#fef9c2"]
IRON = {"k": "#19100f", "d": "#7a726c", "m": "#a8a39c", "h": "#d8d2c0", "p": "#57504f"}
# two pixels thick; each piece for the arms that fall to the right and for those that rise to the right (the light stays above)
RING = (["hhm.", "hkkm", "mkkd", ".mdd"], [".hhm", "hkkm", "mkkd", "mdd."])  # a link seen from the front
SIDE = (["hm.", "hmd", ".md"], [".hm", "hmd", "md."])  # the next one, edge on
PLATE = (["pp.", "pmp", ".pp"], [".pp", "pmp", "pp."])  # the staple in the post
# the upper left arm, (x, y) on the 48 canvas, from the post to the seal; the other three mirror it
ARM = [(PLATE, 13, 12), (RING, 15, 14), (SIDE, 17, 16), (RING, 19, 18)]
AXIS = (47, 48)  # x -> 47 - x, y -> 48 - y (the middle of the seal)
SEAL_GLOW = {"#8d601f": 110, "#c8922f": 170, "#ecb72f": 215, "#fef16b": 245, "#fef9c2": 255}
STEP = {36: "#3a3030", 37: "#2e2a26", 38: "#3a3030", 39: "#2e2a26", 40: "#19100f"}


def entrance():
    base = load("entrance_raw/e17.png")
    edit = load("entrance_sealed_edit.png")
    for y, c in STEP.items():  # the steps had holes at the threshold: a dark step fills them
        xs = [x for x in range(15, 34) if base.getpixel((x, y))[3]]
        for x in range(min(xs), max(xs) + 1):
            if not base.getpixel((x, y))[3]:
                base.putpixel((x, y), hexc(c) + (255,))
    gold = colours(*GOLD)
    disc = Image.new("RGBA", base.size)
    for y in range(14, 37):
        for x in range(13, 36):
            c, b = edit.getpixel((x, y)), base.getpixel((x, y))
            if c[3] and c[:3] in gold and sum(abs(c[i] - b[i]) for i in range(3)) > 24:
                disc.putpixel((x, y), c)

    def chains(arm):
        """The pieces in all four arms with a one pixel dark outline round them."""
        im = Image.new("RGBA", base.size)
        for piece, x0, y0 in arm:
            for mx, my in ((0, 0), (1, 0), (0, 1), (1, 1)):
                rows = piece[mx ^ my]
                w, h = len(rows[0]), len(rows)
                X = AXIS[0] - x0 - w + 1 if mx else x0
                Y = AXIS[1] - y0 - h + 1 if my else y0
                for j, r in enumerate(rows):
                    for i, c in enumerate(r):
                        if c != ".":
                            im.putpixel((X + i, Y + j), hexc(IRON[c]) + (255,))
        solid = {(x, y) for y in range(48) for x in range(48) if im.getpixel((x, y))[3]}
        for x, y in solid:
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q not in solid:
                    im.putpixel(q, hexc(IRON["k"]) + (255,))
        return im
    seal = chains(ARM)
    seal.alpha_composite(disc)
    stubs = chains(ARM[:1])  # the staples stay in the posts when it opens

    def down(im):  # opaque bottom row 42, like entrance_f01 (arch_origin)
        o = Image.new("RGBA", im.size)
        o.paste(im, (0, 1), im)
        assert o.getbbox()[3] - 1 == 42, o.getbbox()
        return o
    open_, sealed = base.copy(), base.copy()
    open_.alpha_composite(stubs)
    sealed.alpha_composite(seal)
    open_, sealed = down(open_), down(sealed)
    save(open_, "entrance2_open_f01.png")
    save(sealed, "entrance2_sealed_f01.png")
    glow = Image.new("RGBA", base.size)
    g = {hexc(k): v for k, v in SEAL_GLOW.items()}
    for y in range(48):
        for x in range(48):
            c = sealed.getpixel((x, y))
            if c[3] and c[:3] in g:
                glow.putpixel((x, y), (g[c[:3]],) * 3 + (255,))
    save(glow, "entrance2_sealed_f01_emissive.png")
    # the ground round it: entrance_debris_f01's scatter in crust violet, with mould and bone specks
    deb = Image.open(REPO / "game" / "art" / "fable" / "entrance_debris_f01.png").convert("RGBA")
    m = table({"#605864": "#5e3a6b", "#847c80": "#7d5090", "#706872": "#43294f", "#4a4250": "#2e2230", "#958e8c": "#a39c8c"})
    rng = random.Random(2)
    for y in range(deb.height):
        for x in range(deb.width):
            p = deb.getpixel((x, y))
            if p[3]:
                c = m.get(p[:3], p[:3])
                if c == hexc("#7d5090") and rng.random() < 0.35:
                    c = hexc("#6f8f3a")
                deb.putpixel((x, y), c + (p[3],))
    save(deb, "entrance2_debris_f01.png")


def contact():
    """contact_f01.png: everything at 1x (left) and 3x: the cliff set, variants, patches, silver on the wall top, the icon beside copper and
    iron, entrance 2 in both states beside entrance 1 on grass."""
    g = REPO / "game" / "art"
    grass = Image.open(g / "fable" / "tiles_grass_var_1_f01.png").convert("RGBA")
    sheet = Image.open(OUT / "tiles_dungeon2_f01.png").convert("RGBA")
    floor, top = sheet.crop((32, 32, 48, 48)), sheet.crop((0, 96, 16, 112))

    def fill(img, tile, box):
        for y in range(box[1], box[3], T):
            for x in range(box[0], box[2], T):
                img.paste(tile, (x, y))
    c = Image.new("RGBA", (272, 208), (25, 16, 15, 255))
    c.paste(sheet, (0, 0))
    c.paste(Image.open(OUT / "tiles_corrupt_f01.png"), (72, 0))
    fill(c, floor, (72, 64, 136, 128))
    c.alpha_composite(Image.open(OUT / "tiles_corrupt_f01_overlay.png"), (72, 64))
    c.paste(Image.open(OUT / "tiles_dungeon2_f01_var.png"), (144, 0))
    fill(c, top, (144, 16, 224, 64))
    for i, (x, y) in enumerate(((160, 16), (176, 32), (192, 16), (208, 32))):
        c.alpha_composite(Image.open(OUT / f"tiles_ore_silver_{'abcd'[i]}_f01.png").convert("RGBA"), (x, y))
    fill(c, floor, (144, 64, 224, 96))
    for i, n in enumerate(("ore_copper", "ore_iron", "ore_silver")):
        p = g / "fable" / "icons" / f"{n}_f01.png"
        if p.exists():
            c.alpha_composite(Image.open(p).convert("RGBA"), (152 + 20 * i, 72))
    fill(c, grass, (0, 128, 272, 208))
    # the decal where the game puts entrance_debris_f01 (FixtureView.FABLE_DEBRIS_AT: the entrance's top-left at (24, -12) in it)
    c.alpha_composite(Image.open(OUT / "entrance2_debris_f01.png"), (0, 164))
    c.alpha_composite(Image.open(OUT / "entrance2_debris_f01.png"), (88, 164))
    for i, p in enumerate((OUT / "entrance2_sealed_f01.png", OUT / "entrance2_open_f01.png", g / "fable" / "entrance_f01.png")):
        c.alpha_composite(Image.open(p).convert("RGBA"), (24 + 88 * i, 152))
    out = Image.new("RGBA", (c.width * 4, c.height * 3), (25, 16, 15, 255))
    out.paste(c, (0, 0))
    out.paste(c.resize((c.width * 3, c.height * 3), Image.NEAREST), (c.width, 0))
    save(out, "contact_f01.png")


NAMES = ["tiles_dungeon2_f01.png", "tiles_dungeon2_f01.json", "tiles_dungeon2_f01_var.png", "tiles_corrupt_f01.png", "tiles_corrupt_f01.json",
         "tiles_corrupt_f01_overlay.png", "tiles_ore_silver_a_f01.png", "tiles_ore_silver_b_f01.png", "tiles_ore_silver_c_f01.png",
         "tiles_ore_silver_d_f01.png", "entrance2_open_f01.png",
         "entrance2_sealed_f01.png", "entrance2_sealed_f01_emissive.png", "entrance2_debris_f01.png"]

if __name__ == "__main__":
    s = tiles()
    variants(s)
    corrupt()
    ores()
    entrance()
    contact()
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for n in NAMES:
            shutil.copyfile(OUT / n, GAME / n)
        print("copied", len(NAMES), "files to", GAME.relative_to(REPO))
