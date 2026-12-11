# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Start village (game-concept §14 2-2c, ● R68): the front-village scene as a stamp for the surface map.

Input: ../village_ext_v01.png (village_front_v01 at (0, 80) of a 554x400 canvas, cut buildings completed with PixelLab, prompts.md),
the dev scene's pieces in ../../fable-draft/village_front (props, layout.json, tiles, rb/ts_*.json corner metadata), and the surface's
tree stump ../../fable-surface/stump_f01.png (drawn for tree_edge).
Output (this folder's parent): layout.json + props/*.png + tiles/*.png + decor.png; --copy also byte-copies them to game/art/village/.

Coordinates: canvas px = scene px + (32, 80) (village_ext_v01 is padded 32 px on the left here). The scene's terrain vertices sit at
scene (16i - 2, 16j) (fable-draft compose.py), so canvas vertex (i', j') is at (16i' - 2, 16j') with i' = i + 2, j' = j + 5. In the game a vertex is a world cell (its centre is the tile corner of the
dual grid), so village px = canvas px + (10, 8), measured from the top-left corner of the village's cell (0, 0).

  uv run -q --python 3.14.6 assets/concept/04-env/start-village/src/build.py [--copy] [--debug=<png>]
"""
import colorsys
import json, math, shutil, sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

SRC = Path(__file__).parent
OUT = SRC.parent
DRAFT = OUT.parent / "fable-draft" / "village_front"
GAME = OUT.parents[3] / "game" / "art" / "village"
DX, DY = 32, 80  # the scene's top-left on the canvas: the picture is padded 32 px on the left (two columns where the road ends)
_ext = Image.open(OUT / "village_ext_v01.png").convert("RGBA")
EXT = Image.new("RGBA", (_ext.width + DX, _ext.height), _ext.getpixel((0, 0)))
EXT.paste(_ext, (DX, 0))
CW, CH = EXT.size  # 586 x 400
SCENE = (DX, DY, DX + 458, DY + 256)
SHIFT = (10, 8)  # canvas px -> village px
COLS, ROWS = 37, 26  # vertices = village cells (x 16i - 2 up to 574, y 16j up to 400)
ALTAR = (15, 15)  # top-left cell of the 3x3 altar: on the plaza in front of the chapel door (● R68)

old = json.loads((DRAFT / "layout.json").read_text(encoding="utf-8"))

# ---- terrain vertex map: the dev scene's (compose.py _terrain) moved down 5 rows, the stream ending in ponds above and below
def scene_terrain():
    rows, cols = 18, 32
    T = [["g"] * cols for _ in range(rows)]
    def put(t, j, i0, i1):
        for i in range(i0, i1 + 1): T[j][i] = t
    for j in range(rows): put("w", j, 19, 20)
    put("d", 2, 22, 28); put("d", 9, 14, 15); put("d", 10, 14, 17); put("d", 10, 26, 26)
    put("d", 11, 14, 17); put("d", 11, 22, 28); put("d", 12, 0, 11); put("d", 12, 14, 17)
    put("c", 13, 0, 7); put("d", 13, 8, 15); put("c", 14, 0, 12); put("d", 14, 13, 14)
    for j in (15, 16, 17): put("c", j, 0, 11); put("d", j, 12, 13)
    return T

V = [["g"] * COLS for _ in range(ROWS)]
for j, row in enumerate(scene_terrain()):
    for i, t in enumerate(row):
        V[j + 5][i + 2] = t
for j in range(2, 5): V[j][21] = V[j][22] = "w"           # the stream comes from a pond above the back houses
for j in (1, 2):
    for i in range(20, 24): V[j][i] = "w"
for i in range(COLS):                                      # the cobble below the wall ends in a dirt strip, then grass
    if V[22][i] in "cd": V[23][i] = "d"
for j in range(23, 25):                                    # the stream runs on under the wall into a pond below
    for i in range(20, 24): V[j][i] = "w"
for j in range(ROWS):                                      # the left road and the cobble end in dirt, then grass
    if V[j][2] in "cd": V[j][1] = "d"
# the garden (2-2c, the person's choice): the dirt road in front of the well, inside the altar's light, becomes grass where the
# start soil lies and fields can be tilled; where it meets the cobble a dirt edge joins them (a tile holds two ground kinds only)
GARDEN = {(i, j) for j in range(17, 21) for i in range(9, 17)
          if not (ALTAR[0] <= i < ALTAR[0] + 3 and ALTAR[1] <= j < ALTAR[1] + 3)}
for i, j in GARDEN:
    V[j][i] = "g"
for j in range(ROWS):
    for i in range(COLS):
        if V[j][i] == "c" and any((i + a, j + b) in GARDEN for a in (-1, 0, 1) for b in (-1, 0, 1)):
            V[j][i] = "d"
PAIRS = {frozenset("dg"), frozenset("cg"), frozenset("cd"), frozenset("gw")}
for j in range(ROWS - 1):
    for i in range(COLS - 1):
        cs = frozenset({V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1]})
        assert len(cs) == 1 or cs in PAIRS, f"illegal tile {i},{j}: {set(cs)}"

# ---- Wang table from the dev scene's tilesets (corner metadata of the PixelLab sets, rb/ts_*.json)
LOWER_UPPER = {"dg": ("d", "g"), "cg": ("c", "g"), "cd": ("c", "d"), "wg": ("w", "g")}
TABLE = {}
for key, (lo, up) in LOWER_UPPER.items():
    meta = json.loads((DRAFT / "src" / "rb" / f"ts_{key}.json").read_text(encoding="utf-8"))
    for t in meta["tileset_data"]["tiles"]:
        c, bb = t["corners"], t["bounding_box"]
        corners = tuple(lo if c[k] == "lower" else up for k in ("NW", "NE", "SW", "SE"))
        TABLE.setdefault(corners, (key, bb["x"] // 16, bb["y"] // 16))

# ---- art review 2026-12-11 (1): a long straight border repeated one 16 px edge tile, a regular zigzag. Each set's atlas gets two more
# 4x4 blocks below the PixelLab one (VillageView picks a block per cell by a hash of the cell, view only). Polish 3: in them the four
# straight edge tiles (LLUU, UULL top/bottom, ULUL, LULU left/right) get other edge shapes (polish 2 moved the band by 2 px across, which
# kept every tooth where it was): EDGE_VARIANTS[0] lays the tile's own band along the edge the other way round (its teeth stand where the
# gaps were), EDGE_VARIANTS[1] lays the band of its sibling across the diagonal (EDGE_SIBLING: the same two grounds drawn by PixelLab with
# other teeth, transposed, so its light still falls from the upper left). Lines 0, 1, 14 and 15 along the edge (EDGE_KEEP) and the two lines
# next to the pure tiles stay the tile's own, so a variant joins any neighbour as before, and the laid band is moved across by a ramp
# (whole px) that meets the kept lines' split at both ends. The pure parts are refilled from the set's pure tiles at the same pixel (the
# PixelLab sets cut the edge tiles from them, so the texture stays put); the band is every pixel that is not its side's pure tile. The
# other tiles are the same in every block. Pure black (2 px of the stream edge) becomes the ground outline.
GROUND_OUTLINE = (0x3F, 0x22, 0x1F)  # brief §0 soft brown outline; the review's choice for the ground (#19100f is the figures')
STRAIGHT = ("LLUU", "UULL", "ULUL", "LULU")
EDGE_SIBLING = {"LLUU": "LULU", "LULU": "LLUU", "UULL": "ULUL", "ULUL": "UULL"}
EDGE_VARIANTS = ["mirror", "sibling"]
EDGE_KEEP = (0, 1, 14, 15)


def edge_px(kind):
    """(along, across) -> pixel of a straight edge tile of `kind` (corners NW NE SW SE): across is y for a top/bottom border."""
    return (lambda a, b: (a, b)) if kind in ("LLUU", "UULL") else (lambda a, b: (b, a))


def edge_split(tile, kind, lower, upper):
    """The split per line across the edge (most pixels equal to the near pure tile before it, the far one after) and each pixel's side
    ('n' near, 'f' far, None the band) by (along, across); near is the top / left side's pure tile."""
    t, px = tile.load(), edge_px(kind)
    near, far = (lower, upper) if kind[0] == "L" else (upper, lower)
    split, side = [], {}
    for a in range(16):
        s = max(range(17), key=lambda s: sum(t[px(a, b)] == near[px(a, b)] for b in range(s))
                + sum(t[px(a, b)] == far[px(a, b)] for b in range(s, 16)))
        split.append(s)
        for b in range(16):
            p = px(a, b)
            side[(a, b)] = "n" if b < s and t[p] == near[p] else "f" if b >= s and t[p] == far[p] else None
    return split, side


def edge_variant(cut, kind, how):
    """Straight edge tile `kind` of a set (`cut(name)` its tiles) with the band of `how` (EDGE_VARIANTS) laid in."""
    lower, upper = cut("LLLL").load(), cut("UUUU").load()
    near, far = (lower, upper) if kind[0] == "L" else (upper, lower)
    tile, skind = cut(kind), EDGE_SIBLING[kind] if how == "sibling" else kind
    src = cut(skind)
    split = edge_split(tile, kind, lower, upper)[0]
    ssplit, sside = edge_split(src, skind, lower, upper)
    line = (lambda a: 15 - a) if how == "mirror" else (lambda a: a)
    d0, d1 = split[1] - ssplit[line(2)], split[14] - ssplit[line(13)]  # the ramp across: meets line 1's split and line 14's
    t, s, px, spx = tile.load(), src.load(), edge_px(kind), edge_px(skind)
    out = Image.new("RGBA", (16, 16))
    o = out.load()
    for a in range(16):
        shift = round(d0 + (d1 - d0) * (a - 2) / 11)
        for b in range(16):
            p = px(a, b)
            if a in EDGE_KEEP or b in (0, 15):
                o[p] = t[p]
                continue
            sa, sb = line(a), min(15, max(0, b - shift))
            k = sside[(sa, sb)]
            o[p] = near[p] if k == "n" else far[p] if k == "f" else s[spx(sa, sb)]
    return out


def ground_sheet(key):
    """A set's PixelLab sheet (pure black made the ground outline) and each tile's top-left by its corners ('LLUU' ...)."""
    sheet = Image.open(DRAFT / "tiles" / f"{key}.png").convert("RGBA")
    sheet.putdata([GROUND_OUTLINE + (255,) if c == (0, 0, 0, 255) else c for c in sheet.get_flattened_data()])
    meta = json.loads((DRAFT / "src" / "rb" / f"ts_{key}.json").read_text(encoding="utf-8"))
    at = {}
    for t in meta["tileset_data"]["tiles"]:
        c, bb = t["corners"], t["bounding_box"]
        at["".join("L" if c[k] == "lower" else "U" for k in ("NW", "NE", "SW", "SE"))] = (bb["x"], bb["y"])
    return sheet, at


def ground_atlas(key):
    sheet, at = ground_sheet(key)
    def cut(name):
        x, y = at[name]
        return sheet.crop((x, y, x + 16, y + 16))
    atlas = Image.new("RGBA", (sheet.width, sheet.height * (1 + len(EDGE_VARIANTS))))
    for n in range(1 + len(EDGE_VARIANTS)):
        atlas.paste(sheet, (0, sheet.height * n))
    for n, how in enumerate(EDGE_VARIANTS, 1):
        for kind in STRAIGHT:
            atlas.paste(edge_variant(cut, kind, how), (at[kind][0], at[kind][1] + sheet.height * n))
    return atlas

cells, drawn = [], set()
for j in range(ROWS - 1):
    for i in range(COLS - 1):
        corners = (V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1])
        if corners == ("g",) * 4:
            continue  # the surface's own grass (GroundView) shows there, so a tilled cell is never hidden
        key, ax, ay = TABLE[corners]
        flip = len(set(corners)) == 1 and (i * 7 + j * 3) % 2 == 1
        cells.append([i, j, key, ax, ay, int(flip)])
        drawn.update({(i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1)})

# ---- sprites: the dev scene's pieces, the cut ones completed from the extended picture
def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]

def ground(p, hue0=15):
    """Grass, dirt, bush or leaf: a strong olive-to-brown hue from `hue0` degrees (a roof, a wall, stone and outline are not;
    hue0 35 leaves out dirt and an orange roof too)."""
    h, sat, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return hue0 / 360 <= h <= 95 / 360 and sat >= 0.38 and v >= 0.12

def edge_of(colour, dark):
    """The flood's wall: dark outline, or (colour: True or the lowest grass hue) anything that is not ground (a piece whose
    roof has no closed outline)."""
    if colour:
        hue0 = 15 if colour is True else colour
        return lambda p: not ground(p, hue0)
    return lambda p: lum(p) < dark

def grow(name, box, dark=70, colour=False):
    """The dev scene piece `name` plus what the extended picture adds to it outside the scene rectangle inside `box`
    (canvas px): flood-fill from the box border through pixels that are not dark outline, keep what is enclosed and
    8-connected to the old piece's pixels on the scene border."""
    o = next(s for s in old["sprites"] if s["name"] == name)
    piece = Image.open(DRAFT / "props" / f"{name}.png").convert("RGBA")
    ox, oy = o["x"] + DX, o["y"] + DY
    x0, y0, x1, y1 = box
    x0, y0, x1, y1 = min(x0, ox), min(y0, oy), max(x1, ox + piece.width), max(y1, oy + piece.height)
    w, h = x1 - x0, y1 - y0
    out = Image.new("RGBA", (w, h)); out.paste(piece, (ox - x0, oy - y0))
    src = EXT.load(); op = out.load()
    def outside(cx, cy):
        return not (SCENE[0] <= cx < SCENE[2] and SCENE[1] <= cy < SCENE[3])
    stop = edge_of(colour, dark)
    wall = [[stop(src[x0 + x, y0 + y]) for x in range(w)] for y in range(h)]
    cleared = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            q.append((x, y))
    seen = set()
    while q:
        x, y = q.popleft()
        if (x, y) in seen or not (0 <= x < w and 0 <= y < h):
            continue
        seen.add((x, y))
        if wall[y][x] or op[x, y][3] or not outside(x0 + x, y0 + y):
            continue
        cleared[y][x] = True
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    new = [[outside(x0 + x, y0 + y) and not cleared[y][x] and not op[x, y][3] for x in range(w)] for y in range(h)]
    # keep the new pixels 8-connected to the old piece
    keep = [[False] * w for _ in range(h)]
    q = deque((x, y) for y in range(h) for x in range(w) if op[x, y][3])
    while q:
        x, y = q.popleft()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and new[ny][nx] and not keep[ny][nx]:
                    keep[ny][nx] = True; q.append((nx, ny))
    added = 0
    for y in range(h):
        for x in range(w):
            if keep[y][x]:
                op[x, y] = src[x0 + x, y0 + y][:3] + (255,); added += 1
    bb = out.getbbox()
    out = out.crop(bb)
    return out, x0 + bb[0], y0 + bb[1], added

def fresh(box, dark=70, erase=(), colour=False):
    """A piece wholly inside the extended part: flood from the box border through non-outline pixels, keep the largest
    8-connected rest. `erase`: canvas rects cleared first (a neighbour touching the piece)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    src = EXT.load()
    stop = edge_of(colour, dark)
    wall = [[stop(src[x0 + x, y0 + y]) for x in range(w)] for y in range(h)]
    cleared = [[any(a <= x0 + x < c and b <= y0 + y < d for a, b, c, d in erase) for x in range(w)] for y in range(h)]
    q = deque([(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)])
    done = set()
    while q:
        x, y = q.popleft()
        if not (0 <= x < w and 0 <= y < h) or (cleared[y][x] and (x, y) in done) or wall[y][x] and not cleared[y][x]:
            continue
        cleared[y][x] = True; done.add((x, y))
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    lab = [[0] * w for _ in range(h)]; comps = []
    for y in range(h):
        for x in range(w):
            if not cleared[y][x] and not lab[y][x]:
                n = len(comps) + 1; st = [(x, y)]; lab[y][x] = n; pts = []
                while st:
                    a, b = st.pop(); pts.append((a, b))
                    for da in (-1, 0, 1):
                        for db in (-1, 0, 1):
                            c, d = a + da, b + db
                            if 0 <= c < w and 0 <= d < h and not cleared[d][c] and not lab[d][c]:
                                lab[d][c] = n; st.append((c, d))
                comps.append(pts)
    pts = max(comps, key=len)
    out = Image.new("RGBA", (w, h)); op = out.load()
    for a, b in pts:
        op[a, b] = src[x0 + a, y0 + b][:3] + (255,)
    bb = out.getbbox()
    return out.crop(bb), x0 + bb[0], y0 + bb[1]

# house_tl stays cut (behind the oak); the candle table's place is the altar's (● R68); the completion drew no walls under the
# roof_br roof (twice), so that roof goes and the whole house the second try drew beside it comes in (house_br)
DROP = {"house_tl", "altar", "roof_br"}
GROW = {  # piece: box (picture px, before the 32 px padding) of what the extended picture adds, and whether to cut by colour
    "house_back_c": ((140, 0, 236, 112), True),  # the roofs above the scene have no closed outline: keep what is not grass
    "house_back_r": ((322, 6, 520, 170), True),
    "wood_top2": ((318, 56, 364, 104), False),
    "cottage": ((326, 110, 548, 256), 35),  # its right wing: the orange roof is not grass
    "wall_r": ((216, 296, 430, 360), False),
}
GROW = {n: ((b[0] + DX, b[1], b[2] + DX, b[3]), c) for n, (b, c) in GROW.items()}
FLAT = {"bridge"}  # drawn under the characters (they walk on it)
sprites = {}
for s in old["sprites"]:
    n = s["name"]
    if n in DROP:
        continue
    if n in GROW:
        im, x, y, added = grow(n, GROW[n][0], colour=GROW[n][1])
        print(f"  {n}: +{added} px from the extended picture")
    else:
        im = Image.open(DRAFT / "props" / f"{n}.png").convert("RGBA"); x, y = s["x"] + DX, s["y"] + DY
    sprites[n] = (im, x, y)
FRESH = {  # pieces wholly in the extended part: box and erased neighbours (picture px), cut by colour (the round bush the completion
    # added beside the back house is left to the grass: it has no outline and the colour of the grass)
    "house_br": ((466, 266, 554, 356), ((440, 240, 513, 285), (535, 240, 554, 285))),  # not the loose wall above its roof
}
for n, (box, erase) in FRESH.items():
    im, x, y = fresh((box[0] + DX, box[1], box[2] + DX, box[3]), erase=[(a + DX, b, c + DX, d) for a, b, c, d in erase],
                     colour=True)
    sprites[n] = (im, x, y)

# ---- footprints (blocked cells): the cells holding at least COVER opaque pixels of the piece's base band (its lowest BAND rows)
BAND = {"chapel": 48, "cottage": 52, "house_back_r": 44, "house_back_c": 36, "house_br": 40, "oak": 22, "well": 20,
        "lamp": 6, "bench_l": 10, "bench_t": 10, "crate_l": 12, "crates_r": 20, "wood_chapel": 18, "wood_tree": 14,
        "wood_bottom": 18, "wood_top": 16, "wood_top2": 12, "fence_l": 8, "fence_m": 8, "fence_r": 8, "wall_l": 16,
        "wall_r": 16, "tree_edge": 10, "bush_r": 14}
COVER = 20
# a building's base is its wall's bottom in each column (a barrel or a post below it does not lower it); other pieces use their
# lowest row (an overhanging crown does not block)
BY_COLUMN = {"chapel", "cottage", "house_back_r", "house_back_c", "house_br"}
def cell_of(cx, cy):
    """Canvas px -> village cell (vertex) whose 16px square holds it."""
    return ((cx + 2 + 8) // 16, (cy + 8) // 16)
solid, foot_of = set(), {}
for n, (im, x, y) in sprites.items():
    bb = im.getbbox(); foot = bb[3]; foot_of[n] = foot
    if n in FLAT or n not in BAND:
        continue
    a = im.getchannel("A").load(); hits = {}
    for lx in range(im.width):
        col = [ly for ly in range(im.height) if a[lx, ly] >= 128]
        if not col:
            continue
        base = col[-1] + 1 if n in BY_COLUMN else foot
        for ly in range(max(0, base - BAND[n]), base):
            if a[lx, ly] >= 128:
                c = cell_of(x + lx, y + ly); hits[c] = hits.get(c, 0) + 1
    got = {c for c, k in hits.items() if k >= COVER} or {max(hits, key=hits.get)}
    solid |= {c for c in got if 0 <= c[0] < COLS and 0 <= c[1] < ROWS}
bridge = sprites["bridge"]
bridge_cells = set()
for j in range(ROWS):
    for i in range(COLS):
        cx, cy = 16 * i - 2, 16 * j
        lx, ly = cx - bridge[1], cy - bridge[2]
        if 0 <= lx < bridge[0].width and 0 <= ly < bridge[0].height and bridge[0].getchannel("A").getpixel((lx, ly)) >= 128:
            bridge_cells.add((i, j))
water = {(i, j) for j in range(ROWS) for i in range(COLS) if V[j][i] == "w"} - bridge_cells - solid
altar = {(ALTAR[0] + dx, ALTAR[1] + dy) for dx in range(3) for dy in range(3)}
clash = (solid | water) & altar
assert not clash, f"altar on blocked cells {sorted(clash)}"
floor = (drawn | bridge_cells) - solid - water - altar
anchor = (21, 2)  # a pond cell: always water
assert anchor in water
# the start soil: the garden's cells no village tile touches (all 8 neighbours grass), wholly inside the altar's light at the start
# (Config.SAFE_RADIUS_TILES 7, Farming.in_light: every corner within the radius), on no piece
SAFE_RADIUS = 7 * 16
acx, acy = ALTAR[0] * 16 + 24, ALTAR[1] * 16 + 24
def lit(i, j):
    return all((16 * i + a - acx) ** 2 + (16 * j + b - acy) ** 2 <= SAFE_RADIUS ** 2 for a in (0, 16) for b in (0, 16))
soil = {(i, j) for i, j in GARDEN if j >= 18 and lit(i, j) and (i, j) not in solid  # one plot below the well
        and all(V[j + b][i + a] == "g" for a in (-1, 0, 1) for b in (-1, 0, 1))}
assert len(soil) >= 6 and not soil & (drawn | solid | water | altar), sorted(soil)
print("soil", sorted(soil))

# ---- spawn slots while the altar stands on its village spot: Config.SPAWN_SLOTS (copied) moved to the nearest place where the
# feet box (10x4, Movement.feet_box) is on no blocked cell, off the altar and its side bands (Movement.side_bands, ALTAR_SIDE_CLEARANCE)
SPAWN_SLOTS = [(-54, 8), (54, 8), (0, -26), (-36, 52), (36, 52), (-54, -30), (54, -30), (-80, 30), (80, 30)]
FEET_HALF, FEET_H, SIDE = 5, 4, (7, 6)
apx = (ALTAR[0] * 16, ALTAR[1] * 16, ALTAR[0] * 16 + 48, ALTAR[1] * 16 + 48)  # village px
centre = (apx[0] + 24, apx[1] + 24)
bands = [(apx[0] - SIDE[0], apx[1], apx[0], apx[3] - FEET_H), (apx[2], apx[1], apx[2] + SIDE[1], apx[3] - FEET_H)]
def hit(r, q):
    return r[0] < q[2] and q[0] < r[2] and r[1] < q[3] and q[1] < r[3]
def standable(fx, fy):
    box = (fx - FEET_HALF, fy - FEET_H, fx + FEET_HALF, fy)
    if box[0] < 0 or box[1] < 0 or box[2] > COLS * 16 or box[3] > ROWS * 16:
        return False
    for cy in range(box[1] // 16, (box[3] - 1) // 16 + 1):
        for cx in range(box[0] // 16, (box[2] - 1) // 16 + 1):
            if (cx, cy) in solid or (cx, cy) in water:
                return False
    return not hit(box, apx) and not any(hit(box, b) for b in bands)
# where a player can walk out of the village from (Movement's rule: 1 px steps between standable feet places, from its edge)
VW, VH = COLS * 16, ROWS * 16
q = deque()
for fx in range(FEET_HALF, VW - FEET_HALF + 1):
    for fy in range(FEET_H, VH + 1):
        if (fx in (FEET_HALF, VW - FEET_HALF) or fy in (FEET_H, VH)) and standable(fx, fy):
            q.append((fx, fy))
seen = {(fx, fy) for fx, fy in q}
while q:
    fx, fy = q.popleft()
    for nx, ny in ((fx + 1, fy), (fx - 1, fy), (fx, fy + 1), (fx, fy - 1)):
        if (nx, ny) not in seen and FEET_HALF <= nx <= VW - FEET_HALF and FEET_H <= ny <= VH and standable(nx, ny):
            seen.add((nx, ny)); q.append((nx, ny))
slots = []
for ox, oy in SPAWN_SLOTS:
    best = None
    for r in range(0, 80, 2):
        for dx in range(-r, r + 1, 2):
            for dy in range(-r, r + 1, 2):
                if max(abs(dx), abs(dy)) != r:
                    continue
                fx, fy = centre[0] + ox + dx, centre[1] + oy + dy
                if (fx, fy) in seen and all(abs(fx - centre[0] - a) + abs(fy - centre[1] - b) >= 14 for a, b in slots):
                    d = dx * dx + dy * dy
                    if best is None or d < best[0]:
                        best = (d, fx - centre[0], fy - centre[1])
        if best:
            break
    assert best, f"no place for slot {(ox, oy)}"
    slots.append((best[1], best[2]))
print("slots", slots)

# ---- the open cells where a standing figure (a 12x24 box, its feet where the game puts them: 4 px above the cell's bottom) is at least a
# quarter behind the pieces drawn in front of it: the merchant takes one only when he finds no other (Merchant.target). Up to 3 cells outside
# too (a crown or a roof may reach over the edge)
FIGURE, HIDDEN = (12, 24), 0.25
standing = [(im.getchannel("A").load(), im.size, x + SHIFT[0], y + SHIFT[1], y + SHIFT[1] + foot_of[n])
            for n, (im, x, y) in sprites.items() if n not in FLAT]
def hidden_share(i, j):
    fx, fy = 16 * i + 8, 16 * j + 12
    front = [s for s in standing if s[4] > fy]
    over = sum(any(0 <= px - x < w and 0 <= py - y < h and a[px - x, py - y] >= 128 for a, (w, h), x, y, _ in front)
               for px in range(fx - FIGURE[0] // 2, fx + FIGURE[0] // 2) for py in range(fy - FIGURE[1], fy))
    return over / (FIGURE[0] * FIGURE[1])
covered = [[i, j] for i in range(-3, COLS + 3) for j in range(-3, ROWS + 3)
           if (i, j) not in solid | water | altar and hidden_share(i, j) >= HIDDEN]
print("covered", len(covered))

# ---- decor, villagers, shade from the dev scene (moved down), without the sunlight decal (baked daylight)
decor = [[d[0] + DX + SHIFT[0], d[1] + DY + SHIFT[1]] + d[2:] for d in old["decor"]]
def on_garden(x0, y0, x1, y1):
    """A village px rect over a garden cell (decor and villagers keep off the soil and the cells to till)."""
    return any(16 * i < x1 and x0 < 16 * i + 16 and 16 * j < y1 and y0 < 16 * j + 16 for i, j in GARDEN)
decor = [d for d in decor if not on_garden(d[0], d[1], d[0] + d[4], d[1] + d[5])]
# playtest start-5: the paint left in the scene where the villager stood whose place is the altar's now (half a figure and pink paving
# beside it, the villager is dropped below) and an orange smear beside it: atlas rects in decor.png. Art review 2026-12-11 (12): the
# orange letter-like scribble on the west cobble (village px 43, 301)
STALE_DECOR = {(0, 266, 29, 20), (67, 203, 36, 31), (71, 266, 32, 18)}
assert STALE_DECOR <= {tuple(d[2:6]) for d in decor}, "stale decor not found"
decor = [d for d in decor if tuple(d[2:6]) not in STALE_DECOR]

# ---- polish 3 (art review 2026-12-11 (1)'s rest): a few meadow tufts on straight grass edges, so a long border is broken here and there.
# A cell gets one when edge_hash(cell) // BLOCKS is a multiple of TUFT_EVERY (the hash VillageView.edge_block takes the cell's block
# from, by % BLOCKS), at a spot along the edge from the same hash, and it stands on the edge of the block the game draws there: its two
# bottom rows on the grass, its blades over the border line (a top or side border), or its foot on the line (a bottom border). The tufts
# are drawn here in the surface grass's colours (TUFT_COLOURS, fable-surface tiles_grass) with a 1 px rim on their tops and sides: the
# set's edge colour where the rim lies over the other ground (TUFT_RIM), the grass's darkest over grass, so each placed tuft is its own
# stamp in decor.png (strips under the dev scene's atlas). None on the garden, under the tier-2 altar's picture, or under a piece.
BLOCKS = 1 + len(EDGE_VARIANTS)
TUFT_EVERY = 4  # by eye: about one straight grass edge in four
TUFT_COLOURS = {"D": (0x6D, 0x59, 0x24), "G": (0x94, 0x81, 0x34), "L": (0xB6, 0x98, 0x3E), "Y": (0xD8, 0xA9, 0x43)}
GRASS_DARK = (0x58, 0x4D, 0x23)
TUFT_RIM = {"dg": (0x58, 0x2E, 0x26), "cg": (0x73, 0x44, 0x30), "wg": GROUND_OUTLINE}
TUFTS = [["..Y..",
          ".YL.Y",
          ".LGLL",
          "LGDGL",
          "DGDGD"],
         [".Y...Y.",
          ".L.Y.L.",
          ".GLL.G.",
          "LGGLGGL",
          "DGDGDGD"],
         ["Y..Y",
          "L.YL",
          "GLLG",
          "DGGD"]]
GRASS_SET = ("dg", "cg", "wg")  # the sets whose upper ground is the grass
ALTAR_ART = (16 * ALTAR[0] - 4, 16 * ALTAR[1] - 30, 16 * ALTAR[0] + 52, 16 * ALTAR[1] + 57)  # the tier-2 picture (fable-structures), village px


def edge_hash(i, j):
    """VillageView.edge_block's hash of village cell (i, j), before % blocks."""
    h = ((i * 73856093) ^ (j * 19349663)) & 0x7FFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
    return h ^ (h >> 16)


ATLAS = {key: ground_atlas(key) for key in LOWER_UPPER}
GRASS_PX = set(TUFT_COLOURS.values()) | {GRASS_DARK}  # the grass tile's colours
pieces_alpha = [(im.getchannel("A").load(), im.size, x + SHIFT[0], y + SHIFT[1]) for n, (im, x, y) in sprites.items()]
tufts = []  # [village x, y, stamp]
for i, j, key, ax, ay, flip in cells:
    sheet, at = ground_sheet(key)
    kind = next(k for k, (x, y) in at.items() if (x // 16, y // 16) == (ax, ay))
    h = edge_hash(i, j)
    if key not in GRASS_SET or kind not in STRAIGHT or (h // BLOCKS) % TUFT_EVERY:
        continue
    block = h % BLOCKS
    tile = ATLAS[key].crop((ax * 16, (ay + 4 * block) * 16, ax * 16 + 16, (ay + 4 * block) * 16 + 16))
    lower = sheet.crop((at["LLLL"][0], at["LLLL"][1], at["LLLL"][0] + 16, at["LLLL"][1] + 16)).load()
    upper = sheet.crop((at["UUUU"][0], at["UUUU"][1], at["UUUU"][0] + 16, at["UUUU"][1] + 16)).load()
    split = edge_split(tile, kind, lower, upper)[0]
    rows = TUFTS[(h // BLOCKS // TUFT_EVERY) % len(TUFTS)]
    w, ht = len(rows[0]), len(rows)
    a0 = 3 + (h // BLOCKS // TUFT_EVERY // len(TUFTS)) % (16 - w - 5)  # along: off the kept seam lines
    if kind == "LLUU":    # grass below the border: its blades over the line
        tx, ty = a0, max(split[a0:a0 + w]) + 2 - ht
    elif kind == "UULL":  # grass above: its foot on the line
        tx, ty = a0, min(split[a0:a0 + w]) - ht + 1
    else:                 # a side border: astride the line at its foot
        tx, ty = split[min(15, a0 + ht - 1)] - w // 2 - (1 if kind == "ULUL" else 0), a0
    stamp = Image.new("RGBA", (w + 2, ht + 1))  # a rim column each side and a rim row above
    sp, tp = stamp.load(), tile.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                sp[x + 1, y + 1] = TUFT_COLOURS[ch] + (255,)
    for y in range(ht + 1):
        for x in range(w + 2):
            if sp[x, y][3] or not any(0 <= x + dx < w + 2 and 0 <= y + dy < ht + 1 and sp[x + dx, y + dy][:3] in TUFT_COLOURS.values()
                                      and sp[x + dx, y + dy][3] for dx, dy in ((-1, 0), (1, 0), (0, 1))):
                continue
            gx, gy = tx + x - 1, ty + y - 1
            on_grass = not (0 <= gx < 16 and 0 <= gy < 16) or tp[gx, gy][:3] in GRASS_PX
            sp[x, y] = (GRASS_DARK if on_grass else TUFT_RIM[key]) + (255,)
    box = stamp.getbbox()
    stamp = stamp.crop(box)
    vx, vy = 16 * i + 8 + tx - 1 + box[0], 16 * j + 8 + ty - 1 + box[1]
    vx1, vy1 = vx + stamp.width, vy + stamp.height
    under = any(0 <= px - x < pw and 0 <= py - y < ph and a[px - x, py - y] >= 128 for a, (pw, ph), x, y in pieces_alpha
                for px in range(vx, vx1) for py in range(vy, vy1))
    by_altar = vx < ALTAR_ART[2] and ALTAR_ART[0] < vx1 and vy < ALTAR_ART[3] and ALTAR_ART[1] < vy1
    if not under and not by_altar and not on_garden(vx, vy, vx1, vy1):
        tufts.append([vx, vy, stamp])
draft_decor = Image.open(DRAFT / "decor.png").convert("RGBA")
TUFT_ROW = draft_decor.height  # the tufts' strips in decor.png: under the dev scene's atlas, one stamp after another
TUFT_STRIP = max(t[2].height for t in tufts) + 1
place, sx, sy = [], 0, TUFT_ROW
for vx, vy, stamp in tufts:
    if sx + stamp.width > draft_decor.width:
        sx, sy = 0, sy + TUFT_STRIP
    place.append((sx, sy))
    sx += stamp.width + 1
decor_img = Image.new("RGBA", (draft_decor.width, sy + TUFT_STRIP))
decor_img.paste(draft_decor, (0, 0))
for (vx, vy, stamp), (sx, sy) in zip(tufts, place):
    decor_img.paste(stamp, (sx, sy))
    decor.append([vx, vy, sx, sy, stamp.width, stamp.height])
print(f"tufts {len(tufts)}")
villagers = [dict(v, x=v["x"] + DX + SHIFT[0], y=v["y"] + DY + SHIFT[1], foot=v["foot"] + DY + SHIFT[1]) for v in old["villagers"]]
villagers = [v for v in villagers if not (ALTAR[0] * 16 - 8 <= v["x"] + 8 <= ALTAR[0] * 16 + 56)]  # not inside the altar
villagers = [v for v in villagers if not on_garden(v["x"] + 4, v["foot"] - 4, v["x"] + 28, v["foot"])]
shade = [[[c + (DX + SHIFT[0] if k % 2 == 0 else DY + SHIFT[1]) for k, c in enumerate(poly)], a] for poly, a in old["shade"]]
# playtest night-14: the wall gap's shade is a flat dark rectangle with hard sides (village px)
WALL_GAP_SHADE = [255, 320, 289, 320, 289, 344, 255, 344]
assert any(poly == WALL_GAP_SHADE for poly, a in shade), "wall gap shade not found"
shade = [[poly, a] for poly, a in shade if poly != WALL_GAP_SHADE]
# art review 2026-12-11 (2): the oak's shade was a rectangle with hard sides across the grass; it becomes a canopy-shaped blob in the same
# box (an ellipse with a lumpy rim, fixed numbers), and every shade is warm at SHADE_ALPHA with a dithered edge (VillageView.shade_image:
# the colour #3f221f is the view's)
OAK_SHADE = [140, 192, 226, 192, 226, 238, 192, 252, 140, 248]
OAK_LUMPS = [1.0, 0.9, 1.04, 0.94, 1.0, 0.88, 1.03, 0.96, 1.0, 0.92, 1.05, 0.95, 0.98, 0.9, 1.04, 0.94]
SHADE_ALPHA = 0.3  # PROVISIONAL: by eye, warm shade a little stronger than the black 0.25 it replaces
assert any(poly == OAK_SHADE for poly, a in shade), "oak shade not found"
def canopy(cx, cy, rx, ry, lumps):
    pts = []
    for k, m in enumerate(lumps):
        t = 2 * math.pi * k / len(lumps)
        pts += [round(cx + rx * m * math.cos(t)), round(cy + ry * m * math.sin(t))]
    return pts
shade = [[canopy(183, 222, 43, 29, OAK_LUMPS) if poly == OAK_SHADE else poly, SHADE_ALPHA] for poly, a in shade]

layout = {
    "size": [COLS, ROWS], "altar": list(ALTAR), "anchor": list(anchor), "slots": [list(s) for s in slots],
    "solid": sorted(map(list, solid)), "water": sorted(map(list, water)), "floor": sorted(map(list, floor)),
    "soil": sorted(map(list, soil)), "covered": covered,
    "cells": cells,
    "sprites": [{"name": n, "x": x + SHIFT[0], "y": y + SHIFT[1], "foot": foot_of[n], "flat": n in FLAT}
                for n, (im, x, y) in sorted(sprites.items(), key=lambda t: t[1][2] + foot_of[t[0]])],
    "decor": decor, "villagers": villagers, "shade": shade,
}
# ---- playtest night-14: tree_edge was a rectangle cut from the scene's left edge (half a tree, hard sides). It keeps its cells, its feet line
# and the cells it hides (all measured above from that cut: the generated world and the merchant's spots stay as they were) and is drawn as
# the surface's tree stump, bottom on the cut's trunk foot, inside the cut's opaque pixels (so it hides no more than the cut did)
cut, tx, ty = sprites["tree_edge"]
stump = Image.open(OUT.parent / "fable-surface" / "stump_f01.png").convert("RGBA")
stump = stump.crop(stump.getbbox())
TRUNK_FOOT = 46  # the cut's lowest trunk row (the rows under it hold two stray pixels)
drawn = Image.new("RGBA", cut.size)
drawn.paste(stump, (1, TRUNK_FOOT + 1 - stump.height))
inside = cut.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
lost = sum(1 for a, b in zip(drawn.getchannel("A").getdata(), inside.getdata()) if a >= 128 and not b)
drawn.putalpha(ImageChops.multiply(drawn.getchannel("A"), inside))
assert drawn.getbbox()[3] <= foot_of["tree_edge"] and lost <= 12, (drawn.getbbox(), lost)
sprites["tree_edge"] = (drawn, tx, ty)
print(f"tree_edge drawn as the stump ({lost} px outside the cut left out)")
(OUT / "props").mkdir(exist_ok=True)
for stale in (OUT / "props").glob("*.png"):
    stale.unlink()
for n, (im, x, y) in sprites.items():
    im.save(OUT / "props" / f"{n}.png")
(OUT / "tiles").mkdir(exist_ok=True)
for key in LOWER_UPPER:
    ATLAS[key].save(OUT / "tiles" / f"{key}.png")
decor_img.save(OUT / "decor.png")
(OUT / "layout.json").write_text(json.dumps(layout, separators=(",", ":")), encoding="utf-8", newline="\n")
print(f"cells {len(cells)}, sprites {len(sprites)}, solid {len(solid)}, water {len(water)}, floor {len(floor)}, villagers {len(villagers)}")
print("\n".join(f"{j:2d} " + "".join("A" if (i, j) in altar else "#" if (i, j) in solid else "~" if (i, j) in water else "s" if (i, j) in soil else "+" if (i, j) in floor else V[j][i].replace("g", ".") for i in range(COLS)) for j in range(ROWS)))

for a in sys.argv:
    if a.startswith("--debug="):  # the village as the game will draw it (ground cells over grass, pieces by feet, blocked cells red)
        dbg = Image.new("RGBA", EXT.size, (124, 118, 52, 255))  # plain grass: only the pieces show
        ts = {k: Image.open(OUT / "tiles" / f"{k}.png").convert("RGBA") for k in LOWER_UPPER}
        for i, j, key, ax, ay, fl in cells:
            t = ts[key].crop((ax * 16, ay * 16, ax * 16 + 16, ay * 16 + 16))
            if fl: t = t.transpose(Image.FLIP_LEFT_RIGHT)
            dbg.paste(t, (16 * i - 2, 16 * j), t)
        for n, (im, x, y) in sorted(sprites.items(), key=lambda t: (t[0] not in FLAT, t[1][2] + foot_of[t[0]])):
            dbg.paste(im, (x, y), im)
        ov = Image.new("RGBA", dbg.size); d = ImageDraw.Draw(ov)
        for (i, j) in solid:
            d.rectangle((16 * i - 10, 16 * j - 8, 16 * i + 5, 16 * j + 7), outline=(255, 0, 0, 200))
        for (i, j) in water:
            d.rectangle((16 * i - 10, 16 * j - 8, 16 * i + 5, 16 * j + 7), outline=(0, 120, 255, 160))
        for sx, sy in slots:  # village px -> canvas px
            fx, fy = centre[0] + sx - SHIFT[0], centre[1] + sy - SHIFT[1]
            d.rectangle((fx - 5, fy - 4, fx + 5, fy), fill=(0, 255, 255, 220))
        for (i, j) in altar:
            d.rectangle((16 * i - 10, 16 * j - 8, 16 * i + 5, 16 * j + 7), fill=(255, 255, 0, 90))
        Image.alpha_composite(dbg, ov).save(a[8:])

if "--copy" in sys.argv:
    made = {p.name for p in (OUT / "props").glob("*.png")}
    for stale in (GAME / "props").glob("*.png*"):
        if stale.name.removesuffix(".import") not in made:  # a piece no longer made goes, with its .import; the others keep theirs
            stale.unlink()
    for p in [OUT / "layout.json", OUT / "decor.png"] + sorted((OUT / "props").glob("*.png")) + sorted((OUT / "tiles").glob("*.png")):
        dst = GAME / p.relative_to(OUT)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(p, dst)
    print("copied to", GAME)
