# 정면 마을 재현 배치표 생성기. 입력은 이 폴더의 rb/(remove_background 결과와 tileset 이미지·메타데이터, id는 ../../prompts.md §6)와
# cut2/(cutout.py + spec*.json으로 오린 조각). 실행: uv run --python 3.14.6 compose.py <임시 폴더> --export ..
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Rebuild village_front_v01 from tiles + cut-outs in Python, diff it against the reference,
and write the game assets (palette-snapped tiles, masked sprites, layout json) for Godot.

usage: compose.py <out_dir> [--export <game_art_dir>]
"""
import json, sys
from collections import Counter
from pathlib import Path
from PIL import Image, ImageChops

SCR = Path(__file__).parent
REF = SCR.parents[1] / "village_front_v01.png"
OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
EXPORT = Path(sys.argv[sys.argv.index("--export") + 1]) if "--export" in sys.argv else None

R = Image.open(REF).convert("RGB"); RW, RH = R.size
PAL = [c for c, _ in Counter(R.getdata()).most_common()]
GW, GH = 480, 272  # 30 x 17 tiles
COLS, ROWS = GW // 16 + 2, GH // 16 + 1
GX0 = -2  # ground origin: vertex i sits at x=16i-2, so the two stream columns land on x=302 and 318

# name: (file, x0, y0). Every cut-out kept its crop size, so its origin is the crop box origin.
SPRITES = {
    "oak": ("rb/oak.png", 0, 0), "cottage": ("rb/cottage.png", 330, 34),
    "chapel": ("cut2/chapel.png", 184, 0), "altar": ("rb/altar.png", 246, 124),
    "well": ("rb/well.png", 140, 154), "lamp": ("rb/lamp.png", 2, 150),
    "bridge": ("rb/bridge.png", 282, 160), "bench_l": ("rb/bench_l.png", 50, 170),
    "crate_l": ("rb/crate_l.png", 96, 170), "bench_t": ("rb/bench_t.png", 124, 136),
    "wood_chapel": ("rb/wood_chapel.png", 158, 96), "wood_bottom": ("rb/wood_bottom.png", 246, 188),
    "wood_top": ("rb/wood_top.png", 252, 0), "crates_r": ("cut2/crates_r.png", 326, 186),
    "house_back_r": ("cut2/house_back_r.png", 332, 0), "house_back_c": ("cut2/house_back_c.png", 154, 0),
    "house_tl": ("cut2/house_tl.png", 10, 0), "fence_l": ("cut2/fence_l.png", 168, 46),
    "fence_m": ("cut2/fence_m.png", 268, 48), "fence_r": ("cut2/fence_r.png", 332, 46),
    "wall_l": ("cut2/wall_l.png", 0, 226), "wall_r": ("cut2/wall_r.png", 224, 222),
    "roof_br": ("cut2/roof_br.png", 396, 180), "wood_tree": ("cut2/wood_tree.png", 110, 114),
    "wood_top2": ("cut2/wood_top2.png", 326, 0), "tree_edge": ("cut2/tree_edge.png", 0, 10), "bush_r": ("cut2/bush_r.png", 434, 0),
}
for extra in sys.argv[2:]:
    if extra.startswith("--sprite="):  # --sprite=name:file:x:y overrides/adds
        n, f, x, y = extra[9:].split(":"); SPRITES[n] = (f, int(x), int(y))

def masked(name):
    f, x0, y0 = SPRITES[name]
    im = Image.open(SCR / f).convert("RGBA"); w, h = im.size
    out = Image.new("RGBA", (w, h)); src = im.load(); dst = out.load(); bad = 0
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 128 and 0 <= x0 + x < RW and 0 <= y0 + y < RH:
                ref = R.getpixel((x0 + x, y0 + y))
                bad += src[x, y][:3] != ref
                dst[x, y] = ref + (255,)
    bb = out.getbbox()
    return out, bb, bad

sprites = {}
cover = Image.new("L", (RW, RH), 0)
for n in SPRITES:
    im, bb, bad = masked(n)
    sprites[n] = (im, bb)
    cover.paste(255, (SPRITES[n][1], SPRITES[n][2]), im.getchannel("A"))
    if bad:
        print(f"  {n}: {bad} opaque px differed from reference (replaced with reference)")

# ---- terrain vertex map (hand-authored from the reference; one char per 16px vertex)
def _terrain():
    T = [["g"] * COLS for _ in range(ROWS)]
    def put(t, j, i0, i1):
        for i in range(i0, i1 + 1): T[j][i] = t
    for j in range(ROWS): put("w", j, 19, 20)          # stream x 302-318
    put("d", 2, 22, 28)                                # strip under the back house
    put("d", 9, 14, 15)                                # church door path
    put("d", 10, 14, 17); put("d", 10, 26, 26)         # plaza widens east; house door approach
    put("d", 11, 14, 17); put("d", 11, 22, 28)         # plaza, right road
    put("d", 12, 0, 11); put("d", 12, 14, 17)          # left road, plaza
    put("c", 13, 0, 7); put("d", 13, 8, 15)            # cobble fades into dirt on its right
    put("c", 14, 0, 12); put("d", 14, 13, 14)
    for j in (15, 16, 17): put("c", j, 0, 11); put("d", j, 12, 13)
    return "/".join("".join(r) for r in T)
TERRAIN = _terrain()
if (SCR / "terrain.txt").exists(): TERRAIN = (SCR / "terrain.txt").read_text()
V = [list(r) for r in TERRAIN.replace("/", " ").split()]
assert len(V) == ROWS and all(len(r) == COLS for r in V), [len(r) for r in V]
PAIRS = {frozenset("dg"): "dg", frozenset("cg"): "cg", frozenset("cd"): "cd", frozenset("gw"): "wg"}
for j in range(ROWS - 1):
    for i in range(COLS - 1):
        cs = frozenset({V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1]})
        assert len(cs) == 1 or cs in PAIRS, f"illegal cell {i},{j}: {set(cs)}"
cv = cover.load()
(OUT / "terrain.txt").write_text("\n".join("".join(r) for r in V))
print("\n".join(f"{j:2d} {''.join(r)}" for j, r in enumerate(V)))

# ---- tilesets, snapped to the reference palette
def nearest(c):
    return min(PAL, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)
cache = {}
# after snapping: lift the tiles' grass one step to the reference's main olive, give cobble dirt grout
REMAP = {(233, 158, 77): (174, 115, 68), (215, 128, 78): (145, 92, 62), (109, 89, 36): (148, 129, 52), (88, 77, 35): (109, 89, 36), (72, 59, 25): (88, 77, 35),
         (132, 107, 42): (182, 152, 62), (191, 116, 96): (174, 115, 68), (164, 98, 88): (115, 68, 48)}
if "--no-remap" in sys.argv: REMAP = {}
def snap(im):
    im = im.convert("RGBA"); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3]:
                k = c[:3]
                if k not in cache: cache[k] = nearest(k)
                px[x, y] = REMAP.get(cache[k], cache[k]) + (255,)
    return im
LOWER_UPPER = {"dg": ("d", "g"), "cg": ("c", "g"), "cd": ("c", "d"), "wg": ("w", "g")}
TILES, TABLE = {}, {}
for key in LOWER_UPPER:
    img = snap(Image.open(SCR / f"rb/ts_{key}.png"))
    TILES[key] = img
    meta = json.loads((SCR / f"rb/ts_{key}.json").read_text(encoding="utf-8"))
    lo, up = LOWER_UPPER[key]
    for t in meta["tileset_data"]["tiles"]:
        c = t["corners"]; bb = t["bounding_box"]
        corners = tuple(lo if c[k] == "lower" else up for k in ("NW", "NE", "SW", "SE"))
        TABLE.setdefault(corners, (key, bb["x"] // 16, bb["y"] // 16))
    if EXPORT:
        (EXPORT / "tiles").mkdir(parents=True, exist_ok=True); img.save(EXPORT / "tiles" / f"{key}.png")

ground = Image.new("RGB", (GW, GH))
cells = []
for j in range(ROWS - 1):
    for i in range(COLS - 1):
        corners = (V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1])
        key, ax, ay = TABLE[corners]
        flip = len(set(corners)) == 1 and (i * 7 + j * 3) % 2 == 1
        tile = TILES[key].crop((ax * 16, ay * 16, ax * 16 + 16, ay * 16 + 16))
        if flip: tile = tile.transpose(Image.FLIP_LEFT_RIGHT)
        ground.paste(tile.convert("RGB"), (i * 16 + GX0, j * 16))
        cells.append([i, j, key, ax, ay, int(flip)])

# ---- composite
import math
def dilate(m, r):
    W_, H_ = len(m[0]), len(m)
    out = [[False] * W_ for _ in range(H_)]
    for y in range(H_):
        for x in range(W_):
            if m[y][x]:
                for yy in range(max(0, y - r), min(H_, y + r + 1)):
                    for xx in range(max(0, x - r), min(W_, x + r + 1)):
                        out[yy][xx] = True
    return out
def terrain_at(x, y):
    i, j = (x - GX0) // 16, y // 16
    return {V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1]}
LIGHT = {(251, 225, 121), (246, 197, 103), (233, 158, 77), (216, 169, 67), (182, 152, 62)}
BASE = {(148, 129, 52), (132, 107, 42), (109, 89, 36), (88, 77, 35), (72, 59, 25), (50, 46, 29), (182, 152, 62),
        (174, 115, 68), (145, 92, 62), (115, 68, 48), (243, 174, 148), (212, 143, 129), (164, 98, 88),
        (93, 123, 130), (127, 150, 156), (65, 78, 94), (50, 47, 57), (25, 16, 15), (63, 34, 31), (88, 46, 38), (0, 0, 0)}
DARKS = {(25, 16, 15), (63, 34, 31), (88, 46, 38), (115, 68, 48), (72, 59, 25), (50, 46, 29)}
rp = R.load()
COBBLE = {(243, 174, 148), (212, 143, 129)}
# shade decals (engine: black Polygon2D with alpha): church shadow, canopy shade, the wall gap
SHADE = [([(268, 64), (292, 80), (324, 98), (324, 136), (268, 136)], 0.25),
         ([(98, 104), (184, 104), (184, 150), (150, 164), (98, 160)], 0.25),
         ([(213, 232), (247, 232), (247, 256), (213, 256)], 0.3)]
if "--church=none" in sys.argv: SHADE = SHADE[1:]
if "--church=rect" in sys.argv: SHADE[0] = ([(268, 78), (324, 78), (324, 134), (268, 134)], 0.25)
# sunlit corner: light colours near the top-left, as a lighting decal
seed = [[(x < 80 or y < 28) and rp[x, y] in LIGHT and not cv[x, y] for x in range(RW)] for y in range(RH)]
glow_m = dilate(seed, 2)
glow = Image.new("RGBA", (RW, RH)); gp = glow.load()
for y in range(RH):
    for x in range(RW):
        if glow_m[y][x]: gp[x, y] = rp[x, y] + (255,)
# decor stamps: flowers, pebbles, leaves on grass and dirt
dseed = [[False] * RW for _ in range(RH)]
for y in range(RH):
    for x in range(RW):
        if not cv[x, y] and not glow_m[y][x] and (rp[x, y] not in BASE or (rp[x, y] in COBBLE and "c" not in terrain_at(x, y))) and "w" not in terrain_at(x, y):
            dseed[y][x] = True
near = dilate(dseed, 1)
dm = [[dseed[y][x] or (near[y][x] and rp[x, y] in DARKS and not cv[x, y] and not glow_m[y][x]) for x in range(RW)] for y in range(RH)]
grp = dilate(dm, 2); lab = [[0] * RW for _ in range(RH)]; stamps = []
for y in range(RH):
    for x in range(RW):
        if grp[y][x] and not lab[y][x]:
            n = len(stamps) + 1; st = [(x, y)]; lab[y][x] = n; pts = []
            while st:
                a, b = st.pop(); pts.append((a, b))
                for da in (-1, 0, 1):
                    for db in (-1, 0, 1):
                        c, d_ = a + da, b + db
                        if 0 <= c < RW and 0 <= d_ < RH and grp[d_][c] and not lab[d_][c]:
                            lab[d_][c] = n; st.append((c, d_))
            px_ = [(a, b) for a, b in pts if dm[b][a]]
            if len(px_) >= 3:
                xs = [a for a, _ in px_]; ys = [b for _, b in px_]
                x0, y0 = min(xs), min(ys)
                im = Image.new("RGBA", (max(xs) - x0 + 1, max(ys) - y0 + 1)); ip = im.load()
                for a, b in px_: ip[a - x0, b - y0] = rp[a, b] + (255,)
                stamps.append((im, x0, y0))
print(f"glow px {sum(map(sum, glow_m))}, decor stamps {len(stamps)} ({sum(sum(map(sum, dm)) for _ in [0])} px)")

VDIR = SCR.parents[1] / "villager_v02"
VILL = [("south", 222, 167), ("south", 187, 187), ("south", 396, 193), ("south", 433, 177)]
vill = []
for d_, fx, fy in VILL:
    im = Image.open(VDIR / f"{d_}.png").convert("RGBA"); bb = im.getbbox()
    vill.append((im, fx - (bb[0] + bb[2]) // 2, fy - bb[3], fy))

SH_DX, SH_DY, SH_A = [float(v) for v in (SCR / "shadow.txt").read_text().split()] if (SCR / "shadow.txt").exists() else (0, 0, 0)
CASTERS = {"chapel", "cottage", "house_back_r", "house_back_c", "house_tl", "well", "altar"}
def render(dx, dy, a):
    base = ground.copy().convert("RGBA")
    base.alpha_composite(glow)
    for im, x0, y0 in stamps: base.alpha_composite(im, (x0, y0))
    from PIL import ImageDraw
    for poly, alpha in SHADE:
        m = Image.new("L", (GW, GH), 0); ImageDraw.Draw(m).polygon(poly, fill=255)
        base = Image.composite(Image.blend(base, Image.new("RGBA", (GW, GH), (0, 0, 0, 255)), alpha), base, m)
    if a > 0:
        sh = Image.new("L", (GW, GH), 0)
        for n in SPRITES:
            if n in CASTERS:
                sh.paste(255, (SPRITES[n][1] + int(dx), SPRITES[n][2] + int(dy)), sprites[n][0].getchannel("A"))
        for im, x0, y0, _ in vill:
            sh.paste(255, (x0 + 2, y0 + 1), im.getchannel("A"))
        dark = Image.new("RGBA", (GW, GH), (0, 0, 0, 255))
        base = Image.composite(Image.blend(base, dark, a), base, sh)
    layers = [(SPRITES[n][2] + sprites[n][1][3], sprites[n][0], SPRITES[n][1], SPRITES[n][2]) for n in SPRITES]
    layers += [(fy, im, x0, y0) for im, x0, y0, fy in vill]
    for _, im, x0, y0 in sorted(layers, key=lambda t: t[0]):
        base.alpha_composite(im, (x0, y0))
    return base
def score(img):
    d = ImageChops.difference(img.convert("RGB").crop((0, 0, RW, RH)), R).convert("L")
    return sum(v > 15 for v in d.getdata()) / (RW * RH)
if "--search" in sys.argv:
    best = min(((score(render(dx, dy, a)), dx, dy, a) for dx in (0, 8, 12, 16, 20) for dy in (0, 4, 8) for a in (0.0, 0.3, 0.4)))
    print("best shadow", best); SH_DX, SH_DY, SH_A = best[1:]
comp = render(SH_DX, SH_DY, SH_A)
order = sorted(SPRITES, key=lambda n: SPRITES[n][2] + sprites[n][1][3])
comp = comp.convert("RGB")
comp.save(OUT / "compose.png")
crop = comp.crop((0, 0, RW, RH))
diff = ImageChops.difference(crop, R).convert("L")
heat = diff.point(lambda v: 255 if v > 40 else (120 if v > 15 else 0))
side = Image.new("RGB", (RW * 2 + 4, RH * 2), (255, 0, 255))
side.paste(R, (0, 0)); side.paste(crop, (RW + 4, 0))
side.paste(Image.merge("RGB", (heat, Image.new("L", (RW, RH)), Image.new("L", (RW, RH)))), (0, RH))
side.paste(cover.convert("RGB"), (RW + 4, RH))
side.resize((side.width * 2, side.height * 2), Image.NEAREST).save(OUT / "side.png")
d = list(diff.getdata()); cvd = list(cover.getdata())
off = sum(v > 15 for v in d) / len(d)
uncov = [v for v, m in zip(d, cvd) if not m]
tile_px = [v for k, v in enumerate(d) if not cvd[k] and not glow_m[k // RW][k % RW] and not dm[k // RW][k % RW]]
print(f"tile-rendered ground: {len(tile_px) / len(d):.1%} of frame, off there {sum(v > 15 for v in tile_px) / len(tile_px):.1%}")
for a_ in sys.argv:
    if a_.startswith("--box="):
        bx = [int(t) for t in a_[6:].split(",")]
        db = ImageChops.difference(crop.crop(bx), R.crop(bx)).convert("L")
        print(f"box {bx}: off {sum(v > 15 for v in db.getdata()) / (db.width * db.height):.1%}, mean diff {sum(db.getdata()) / (db.width * db.height):.1f}")
print(f"pixels off (>15): {off:.1%}; uncovered area {len(uncov) / len(d):.1%}, off there {sum(v > 15 for v in uncov) / max(1, len(uncov)):.1%}")

if EXPORT:
    (EXPORT / "props").mkdir(parents=True, exist_ok=True)
    layout = {"ground_x": GX0, "cells": cells, "sprites": [], "decor": [], "villagers": [], "shade": [[[c for pt in poly for c in pt], a] for poly, a in SHADE]}
    for n in order:
        im, bb = sprites[n]
        im.save(EXPORT / "props" / f"{n}.png")
        layout["sprites"].append({"name": n, "x": SPRITES[n][1], "y": SPRITES[n][2], "foot": bb[3]})
    glow.crop(glow.getbbox()).save(EXPORT / "glow.png"); layout["glow"] = list(glow.getbbox()[:2])
    # shelf-pack the decor stamps into one atlas
    AW, x, y, rowh = 128, 0, 0, 0; place = []
    for im, x0, y0 in sorted(stamps, key=lambda t: -t[0].height):
        if x + im.width > AW: x, y, rowh = 0, y + rowh, 0
        place.append((im, x0, y0, x, y)); x += im.width; rowh = max(rowh, im.height)
    atlas = Image.new("RGBA", (AW, y + rowh))
    for im, x0, y0, ax, ay in place:
        atlas.paste(im, (ax, ay)); layout["decor"].append([x0, y0, ax, ay, im.width, im.height])
    atlas.save(EXPORT / "decor.png")
    for (d_, fx, fy), (im, x0, y0, _) in zip(VILL, vill):
        layout["villagers"].append({"dir": d_, "x": x0, "y": y0, "foot": fy})
    (EXPORT / "layout.json").write_text(json.dumps(layout, separators=(",", ":")))
    print("exported", EXPORT)
