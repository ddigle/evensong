# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The oak village (R92): layout.json, props/*.png, decor.png for game/art/oak_village, and previews of the three altar tiers.

Village px: 16 a cell, (0, 0) the top-left of cell (0, 0). A terrain vertex sits on a cell's middle (the dual grid), as in start-village.
  uv run -q --python 3.14.6 build.py [--copy]
Groups: a piece (its cells, lamp, shade) of group g stands from altar tier GROUPS[g] on; pieces with "until" show only before their group.
"""
import json, math, random, shutil, sys
from collections import deque
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from PIL import Image
import houses, props
OUT = Path(__file__).resolve().parent.parent; ROOT = OUT.parents[3]; ART = ROOT / "game/art"; GAME = ART / "oak_village"
W, H = 52, 36
ALTAR = (25, 19)
GROUPS = {"inn": 1, "smithy": 1, "lamps1": 1, "mill": 2, "house_w": 2, "house_e": 2, "lamps2": 2}
CX, CY = 26.5, 20.5
rng = random.Random(92)

# ---- ground
V = [["g"] * W for _ in range(H)]
def oval(t, cx, cy, rx, ry, only=None):
    for j in range(H):
        for i in range(W):
            if ((i + .5 - cx) / rx) ** 2 + ((j + .5 - cy) / ry) ** 2 <= 1 and (only is None or V[j][i] in only): V[j][i] = t
def road(pts, w=2, t="d", over="g"):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
        for k in range(n + 1):
            x, y = x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n
            for a in range(w):
                for b in range(w):
                    i, j = int(x - w / 2 + a + .5), int(y - w / 2 + b + .5)
                    if 0 <= i < W and 0 <= j < H and V[j][i] in over: V[j][i] = t
oval("d", CX, CY + .3, 15.2, 9.6); oval("g", CX, CY + .3, 13.4, 7.6)
road([(CX, 26), (CX, 36)], 3); road([(0, 22), (13, 22)]); road([(40, 21), (52, 20)])
road([(11.5, 13), (13, 14.5), (17, 14.8)]); oval("d", 11.5, 14.6, 5.6, 1.9)
road([(39.5, 12), (39.5, 17)]); road([(CX, 9.4), (CX, 13)])
road([(10.6, 31.4), (13.5, 29.6), (17, 27.6)]); road([(42, 31.6), (37, 28.4)]); oval("d", 41.6, 32, 5, 1.7)
road([(5, 20), (5, 22)]); road([(47.4, 18.8), (47.4, 20.4)])
oval("d", CX, 21.2, 6.6, 4); oval("c", CX, 21.2, 5.4, 3); road([(CX, 25), (CX, 29)], 3, "d", "g")
oval("w", 45.8, 25.6, 3.4, 2.1, "g"); oval("w", 47.6, 26.4, 2.6, 1.8, "g")
OK = {frozenset(x) for x in ("g", "d", "c", "w", "dg", "cg", "cd", "gw")}
for turn in range(20):
    bad = 0
    for j in range(H - 1):
        for i in range(W - 1):
            q = [(j, i), (j, i + 1), (j + 1, i), (j + 1, i + 1)]; k = frozenset(V[a][b] for a, b in q)
            if k in OK: continue
            bad += 1
            for a, b in q:
                if "w" in k and V[a][b] in "dc": V[a][b] = "g"
                elif "w" not in k and V[a][b] == "g": V[a][b] = "d"
    if not bad: break
assert not bad
TABLE = {}
for key, (lo, up) in {"dg": "dg", "cg": "cg", "cd": "cd", "wg": "wg"}.items():
    meta = json.loads((OUT.parent / f"fable-draft/village_front/src/rb/ts_{key}.json").read_text(encoding="utf-8"))
    for t in meta["tileset_data"]["tiles"]:
        c, b = t["corners"], t["bounding_box"]
        TABLE.setdefault(tuple(lo if c[k] == "lower" else up for k in ("NW", "NE", "SW", "SE")), (key, b["x"] // 16, b["y"] // 16))
cells, drawn = [], set()
for j in range(H - 1):
    for i in range(W - 1):
        k = (V[j][i], V[j][i + 1], V[j + 1][i], V[j + 1][i + 1])
        if k == ("g",) * 4: continue
        key, ax, ay = TABLE[k]
        cells.append([i, j, key, ax, ay, int(len(set(k)) == 1 and (i * 7 + j * 3) % 2)])
        drawn |= {(i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1)}
water = {(i, j) for j in range(H) for i in range(W) if V[j][i] == "w"}

# ---- pieces
op = lambda p: Image.open(p).convert("RGBA")
def trim(im): return im.crop(im.getbbox())
PIC = {n: trim(f().img()) for n, f in props.ALL.items() if n not in ("smoke", "cat", "hen")}
for n in ("chapel", "inn", "smithy", "cottage", "small"): PIC[n] = houses.ALL[n]().img()
PIC["mill"] = houses.mill(False).img()
PIC["oak"] = op(ART / "village/props/oak.png"); PIC["stump"] = trim(op(ART / "fable/stump_f01.png")); PIC["lantern"] = trim(op(ART / "fable/stations/lantern_post_f01.png"))
def strip(frames):
    o = Image.new("RGBA", (frames[0].width * len(frames), frames[0].height))
    for k, f in enumerate(frames): o.paste(f, (k * f.width, 0))
    return o
ANIM = {"sails": (strip([houses.sails(15 * k).img() for k in range(6)]), 6, 5), "smoke": (strip([props.smoke(k).img() for k in range(6)]), 6, 6),
        "hen": (strip([Image.new("RGBA", (13, 10)).copy() if False else props.hen(k).img() for k in (0, 0, 0, 1, 1, 0, 1, 0)]), 8, 3),
        "cat": (strip([props.cat(k).img().crop((0, 0, 12, 10)) for k in (0, 0, 0, 1)]), 4, 2)}
BAND = {"chapel": 40, "inn": 38, "smithy": 34, "cottage": 30, "small": 28, "mill": 34, "oak": 20, "well": 16, "stall": 16, "stall_blue": 16, "cart": 12, "hay": 12,
        "table": 10, "laundry": 6, "board": 8, "woodpile": 12, "barrels": 12, "crates": 14, "fence3": 8, "fence2": 8, "fence_v": 40, "wall3": 10, "lantern": 6, "shrine": 8,
        "graves": 8, "trough": 8, "rack": 8, "grind": 8, "hive": 8, "bench": 8, "sapling": 6, "chop": 8, "coal": 8, "wheelbarrow": 8, "rocks_a": 6, "scarecrow": 5, "signpost": 5, "bush_a": 8, "bush_b": 7, "bush_rose": 8, "hedge": 8, "sacks": 7, "pumpkins": 7}
pieces, solid, groups, lamps, glows, shade = [], set(), {g: set() for g in GROUPS}, [], [], []
def put(n, x, y, g="", flat=False, until="", flip=False, over=0, block=True):
    """x the middle, y the feet, in cells; over: px the feet line is moved down for the sort only"""
    an = ANIM.get(n); im = an[0] if an else PIC[n]; w = im.width // an[1] if an else im.width
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT); n += "_l"; PIC[n] = im
    px, py = round(x * 16 - w / 2), round(y * 16 - im.height)
    e = {"name": n, "x": px, "y": py, "foot": im.height + over, "flat": flat}
    if g: e["group"] = g
    if until: e["until"] = until
    if an: e["frames"], e["fps"] = an[1], an[2]
    pieces.append(e); base = n.removesuffix("_l")
    if base in BAND and block and not flat and not until:
        a = im.getchannel("A").load(); hit = {}
        for lx in range(w):
            for ly in range(max(0, im.height - BAND[base]), im.height):
                if a[lx, ly] >= 128: c = ((px + lx) // 16, (py + ly) // 16); hit[c] = hit.get(c, 0) + 1
        got = {c for c, k in hit.items() if k >= 24} or {max(hit, key=hit.get)}
        got = {c for c in got if 0 <= c[0] < W and 0 <= c[1] < H}
        (groups[g] if g else solid).update(got)
    return e
def blob(cx, cy, rx, ry, g="", a=.3):
    pts = []
    for k in range(16):
        t = 2 * math.pi * k / 16; m = (1, .92, 1.03, .95)[k % 4]; pts += [round(cx + rx * m * math.cos(t)), round(cy + ry * m * math.sin(t))]
    shade.append([pts, a, g])
def house(n, x, y, g="", chim=None, win=None):
    e = put(n, x, y, g); w = PIC[n].width; blob(x * 16 + 3, y * 16 - 4, w * .5, 9, g)
    if chim: p = put("smoke", 0, 0, g); p.update(x=e["x"] + chim[0] - 6, y=e["y"] + chim[1] - 25); p["foot"] = y * 16 + 1 - p["y"]
    for gx, gy, r in win or (): glows.append([e["x"] + gx, e["y"] + gy, r, g])
def lamp(x, y, g=""):
    e = put("lantern", x, y, g); lamps.append([e["x"] + PIC["lantern"].width // 2, e["y"] + 8, g])

put("oak", CX, 18.6); blob(CX * 16 + 4, 18.2 * 16, 62, 18)
house("chapel", 39.5, 12, "", None, ((49, 93, 26), (49, 125, 34)))
house("cottage", 10.4, 31, "", (63, 6), ((23, 62, 22), (63, 62, 22)))
house("inn", 11.4, 13, "inn", (113, 8), ((26, 86, 24), (110, 86, 24), (67, 90, 30)))
house("smithy", 41.6, 31.2, "smithy", (76, 6), ((76, 80, 40), (41, 69, 18)))
house("mill", CX, 9, "mill", None, ((75, 94, 20),))
put("sails", CX, 9, "mill")["foot"] = 147
house("small", 5.2, 19.8, "house_w", (54, 14), ((47, 71, 20),)); house("small", 47.6, 18.6, "house_e", (54, 14), ((47, 71, 20),))
for g, x, y in (("inn", 11.4, 12.6), ("smithy", 41.4, 30.8), ("mill", CX, 8.6), ("house_w", 5.2, 19.4), ("house_e", 47.6, 18.2)): put("stakes", x, y, until=g)
# plaza
put("well", 34.4, 19.2); put("board", 20.4, 18); put("stall", 34.6, 24.6); put("stall_blue", 18, 21.6, "lamps1"); put("crates", 37, 24.2); put("barrels", 15.6, 21, "lamps1")
for x, f in ((22.2, 0), (30.8, 0)): put("bench", x, 27.2)
for x, y in ((21.6, 17.4), (31.6, 17.4)): put("bush_rose", x, y)
put("flowers_a", 23.4, 18.6, block=False); put("flowers_b", 29.8, 18.5, block=False); put("flowers_a", 33, 27, block=False); put("flowers_b", 20, 27.1, block=False)
# inn yard
put("table", 7.4, 15.4, "inn"); put("table", 15.8, 13.4, "inn"); put("barrels", 5.8, 12.4, "inn"); put("pots", 9.7, 13.2, "inn", block=False); put("pots", 13.2, 13.2, "inn", block=False)
put("woodpile", 4.4, 9.6); put("chop", 6.8, 9.8); put("cat", 15.7, 12.75, "inn", over=20, block=False); put("hedge", 16.8, 10.6); put("bush_b", 4, 14.6)
# mill
put("sacks", 29.4, 9.3, "mill"); put("cart", 22, 9.8, "mill"); put("hay", 31.4, 8.4); put("hay", 33, 9.3); put("fence3", 19, 6.4); put("fence3", 34, 6.4); put("rocks_a", 22.4, 6.2)
# chapel yard
for x in (36.5, 42.5): put("shrine", x, 12.6)
put("graves", 45, 10.4); put("graves", 47, 12); put("bush_rose", 35.6, 10.8); put("flowers_b", 43.8, 12.7, block=False); put("flowers_a", 35, 13, block=False); put("fence2", 45.6, 13.9); put("sapling", 34, 13.2); put("bench", 42.6, 14.8)
# east: the pond
put("dock", 45.6, 25.9, flat=True); put("reeds", 43.3, 26.6, block=False); put("reeds", 49.6, 26, block=False); put("lily", 47.8, 26.4, flat=True); put("rocks_a", 49.4, 28.6); put("rocks_b", 43, 28.3, block=False); put("reeds", 46.6, 29, block=False)
put("laundry", 44, 19.2, "house_e"); put("hive", 50.2, 18.4, "house_e"); put("flowers_a", 45.6, 17.5, "house_e", block=False); put("bush_a", 50.2, 23)
# smithy yard
put("coal", 45.8, 31, "smithy"); put("rack", 37.2, 31, "smithy"); put("grind", 38.6, 33, "smithy"); put("woodpile", 46.6, 33.4); put("chop", 35.4, 30.8); put("barrels", 45.4, 34, "smithy")
# farm
put("hay", 6.2, 30.4); put("hay", 5, 31.6); put("wheelbarrow", 14.4, 31.8); put("trough", 14.4, 33.8); put("pumpkins", 7.4, 32.4); put("fence3", 9.4, 34.8); put("fence3", 12.7, 34.8, flip=False); put("scarecrow", 19.8, 26)
for x, y in ((9.2, 33.2), (11.8, 33.6), (13, 32.8)): put("hen", x, y, block=False)
put("pots", 8.9, 31.2, block=False); put("bush_a", 14, 28.6)
# west
put("laundry", 9.4, 19.6, "house_w"); put("flowers_b", 3.2, 20.3, "house_w", block=False); put("bush_b", 2.6, 18.2); put("rocks_b", 9, 24.2, block=False); put("sapling", 7.8, 25.8); put("bush_a", 4.6, 24.6)
# the south gate
put("wall3", 21.6, 35.2); put("wall3", 18.6, 35.2); put("wall3", 31.4, 35.2); put("wall3", 34.4, 35.2); put("signpost", 29.2, 33); put("bush_a", 23.4, 32.6); put("flowers_a", 30.6, 31.2, block=False); put("flowers_b", 22, 31, block=False); put("bush_rose", 33.4, 32.4); put("sapling", 19.6, 32.4); put("cart", 34.6, 29.6, flip=True) if False else None
for x, y in ((24, 30.2), (29, 30.2), (37.4, 14.4)): lamp(x, y)
for x, y in ((14.6, 26.4), (38.4, 26.4), (14.2, 16.8)): lamp(x, y, "lamps1")
for x, y in ((11, 21.2), (42, 22.6), (23.2, 11.8)): lamp(x, y, "lamps2")

# ---- cells
altar = {(ALTAR[0] + a, ALTAR[1] + b) for a in range(3) for b in range(3)}
dock = {(45, 24), (45, 25)} & water | {(45, 23), (46, 24), (46, 25)} & water
water -= dock
taken = set(solid)
for g, cs in groups.items():
    cs -= solid; assert not cs & taken - solid, (g, cs & taken); taken |= cs
allsolid = set().union(solid, *groups.values())
assert not allsolid & (water | altar | dock), sorted(allsolid & (water | altar | dock))
SOIL = max(({(i, j) for i in range(a, a + 4) for j in range(b, b + 3)} for a in range(13, 20) for b in range(21, 25)), key=lambda q: (len({c for c in q if c not in drawn and c not in allsolid}), -abs(min(q)[1] - 24)))
near_drawn = {(i + a, j + b) for i, j in drawn for a in (-1, 0, 1) for b in (-1, 0, 1)}
soil = {c for c in SOIL if c not in drawn and c not in allsolid}; assert len(soil) >= 8, (soil, '\n'.join(''.join('#' if (i, j) in allsolid else 's' if (i, j) in SOIL else V[j][i] if (i, j) in drawn else '.' for i in range(W)) for j in range(H)))
floor = (drawn | dock | set().union(*groups.values())) - solid - water - altar - soil

# ---- trees: the wood round the clearing (real trees: PLACEABLE_TREE), clear of pieces, roads and each other
boxes = [(e["x"], e["y"], e["x"] + (PIC[e["name"]].width if e["name"] in PIC else 0), e["y"] + PIC[e["name"]].height if e["name"] in PIC else 0) for e in pieces if e["name"] in PIC and not e["flat"] and "until" not in e]
trees = []
order = [(i, j) for j in range(H) for i in range(W)]; rng.shuffle(order)
for i, j in order:
    if ((i + .5 - CX) / 24.4) ** 2 + ((j + .5 - 20) / 16.4) ** 2 < 1.0 or (i, j) in taken or (i, j) in near_drawn or (i, j) in water: continue
    if any(abs(i - a) < 3 and abs(j - b) < 2 for a, b in trees): continue
    b = (i * 16 - 26, j * 16 - 56, i * 16 + 42, j * 16 + 16)
    if any(b[0] < q[2] and b[2] > q[0] and b[1] < q[3] and b[3] > q[1] + 12 and (j + 1) * 16 > q[3] for q in boxes): continue
    if any(abs(a - (i + .5)) < 3 and 0 < j - b2 < 4 for a, b2 in ((CX, 33), (1, 21), (51, 20))): continue
    trees.append((i, j))
blockers = allsolid | water | set(trees)

# ---- walking: Movement's feet box (10x4), all raised; every open place that matters is reached from outside
FH, FT, SIDE = 5, 4, (7, 6)
apx = (ALTAR[0] * 16, ALTAR[1] * 16, ALTAR[0] * 16 + 48, ALTAR[1] * 16 + 48); mid = (apx[0] + 24, apx[1] + 24)
bands = [(apx[0] - SIDE[0], apx[1], apx[0], apx[3] - FT), (apx[2], apx[1], apx[2] + SIDE[1], apx[3] - FT)]
hitb = lambda r, q: r[0] < q[2] and q[0] < r[2] and r[1] < q[3] and q[1] < r[3]
def stand(x, y):
    b = (x - FH, y - FT, x + FH, y)
    if b[0] < 0 or b[1] < 0 or b[2] > W * 16 or b[3] > H * 16: return False
    if any((cx, cy) in blockers for cy in range(b[1] // 16, (b[3] - 1) // 16 + 1) for cx in range(b[0] // 16, (b[2] - 1) // 16 + 1)): return False
    return not hitb(b, apx) and not any(hitb(b, q) for q in bands)
start = (int(CX * 16), H * 16); assert stand(*start)
seen = {start}; q = deque([start])
while q:
    x, y = q.popleft()
    for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
        if n not in seen and FH <= n[0] <= W * 16 - FH and FT <= n[1] <= H * 16 and stand(*n): seen.add(n); q.append(n)
DOORS = {"chapel": (39.5, 12.6), "cottage": (10.2, 31.8), "inn": (11.6, 13.8), "smithy": (39.4, 31.9), "mill": (26.5, 9.7), "house_w": (4.4, 20.6), "house_e": (46.8, 19.4), "west": (.6, 22.6), "east": (51.4, 20.6), "dock": (45.7, 24.9), "well": (34.4, 20), "board": (19, 20.2)}
for n, (x, y) in DOORS.items():
    assert any((round(x * 16) + a, round(y * 16) + b) in seen for a in range(-8, 9) for b in range(-8, 9)), f"not reached: {n}"
slots = []
for ox, oy in [(-54, 8), (54, 8), (0, -26), (-36, 52), (36, 52), (-54, -30), (54, -30), (-80, 30), (80, 30)]:
    best = min(((x - mid[0] - ox) ** 2 + (y - mid[1] - oy) ** 2, x - mid[0], y - mid[1]) for x, y in seen
               if abs(x - mid[0] - ox) < 60 and abs(y - mid[1] - oy) < 60 and all(abs(x - mid[0] - a) + abs(y - mid[1] - b) >= 14 for a, b in slots))
    slots.append((best[1], best[2]))
solid_pics = [(PIC[e["name"]].getchannel("A").load(), PIC[e["name"]].size, e["x"], e["y"], e["y"] + e["foot"]) for e in pieces if e["name"] in PIC and not e["flat"] and "until" not in e]
def hidden(i, j):
    fx, fy = 16 * i + 8, 16 * j + 12; front = [s for s in solid_pics if s[4] > fy and s[2] < fx + 6 and s[2] + s[1][0] > fx - 6 and s[3] < fy]
    return sum(any(0 <= px - x < w and 0 <= py - y < h and a[px - x, py - y] >= 128 for a, (w, h), x, y, _ in front) for px in range(fx - 6, fx + 6) for py in range(fy - 24, fy)) / 288
covered = [[i, j] for i in range(-3, W + 3) for j in range(-3, H + 3) if (i, j) not in allsolid | water | altar and hidden(i, j) >= .25]

# ---- the people: spots by day (they go round them), the altar in the evening, their door at night; ways are cells, 4 ways, roads first
bad = blockers | altar | {(ALTAR[0] - 1, ALTAR[1] + k) for k in range(3)} | {(ALTAR[0] + 3, ALTAR[1] + k) for k in range(3)}
def way(a, b):
    import heapq
    h = [(0, a)]; cost = {a: 0}; prev = {}
    while h:
        d, c = heapq.heappop(h)
        if c == b: break
        for n in ((c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)):
            if not (0 <= n[0] < W and 0 <= n[1] < H) or n in bad: continue
            e = d + (1 if n in floor else 3)
            if e < cost.get(n, 1e9): cost[n] = e; prev[n] = c; heapq.heappush(h, (e, n))
    out = [b]
    while out[-1] != a: out.append(prev[out[-1]])
    return [list(c) for c in out[::-1]]
FOLK = [("farmer", "", (10, 31), [(16, 26), (12, 32), (18, 26)], (23, 23)), ("innkeeper", "inn", (11, 13), [(11, 15), (15, 14), (8, 13)], (24, 24)),
        ("smith", "smithy", (39, 31), [(42, 32), (40, 33), (44, 32)], (28, 24)), ("miller", "mill", (26, 9), [(31, 10), (21, 10), (31, 11)], (31, 21))]  # not the merchant's place (30, 23)
folk = []
for n, g, door, spots, eve in FOLK:
    for c in [door] + spots + [eve]: assert c not in bad and c not in water, (n, c, "blocked")
    for c in spots + [eve]: assert list(c) not in covered, (n, c, "behind a picture")
    folk.append({"id": n, "group": g, "door": list(door), "day": [way(a, b) for a, b in zip([door] + spots, spots + [spots[0]])], "evening": way(spots[0], eve), "home": way(eve, door)})
# their ways are village floor, so no chest is put down on one (after the ways: way() goes by the floor)
trod = {tuple(c) for f in folk for w in f["day"] + [f["evening"], f["home"]] for c in w}
assert not trod & (soil | water | allsolid | altar) and all(j < H - 1 for _, j in trod - floor), sorted(trod - floor)
floor |= trod

# ---- small ground stamps (the surface's own decor pictures) on open grass
dec = [op(ART / f"fable/decor_f01_{i}.png") if (ART / f"fable/decor_f01_{i}.png").exists() else op(OUT.parent / f"fable-surface/decor_f01_{i}.png") for i in range(1, 14)]
atlas = Image.new("RGBA", (16 * 13, 16)); [atlas.paste(d, (16 * k, 0)) for k, d in enumerate(dec)]
decor = [[16 * i, 16 * j, 16 * rng.randrange(13), 0, 16, 16] for j in range(H) for i in range(W) if (i, j) not in drawn | taken | soil | water | altar and rng.random() < .2]
anchor = (46, 26); assert anchor in water
old_water = {(c[0] - 15, c[1] - 15) for c in json.loads((ART / "village/layout.json").read_text())["water"]}
assert (anchor[0] - ALTAR[0], anchor[1] - ALTAR[1]) not in old_water and (21 - 15 + ALTAR[0], 2 - 15 + ALTAR[1]) not in water
L = {"size": [W, H], "altar": list(ALTAR), "anchor": list(anchor), "slots": slots, "solid": sorted(map(list, solid)), "water": sorted(map(list, water)), "floor": sorted(map(list, floor)),
     "soil": sorted(map(list, soil)), "trees": sorted(map(list, trees)), "covered": covered, "groups": [{"id": g, "tier": t, "cells": sorted(map(list, groups[g]))} for g, t in GROUPS.items()],
     "cells": cells, "sprites": sorted(pieces, key=lambda e: e["y"] + e["foot"]), "decor": decor, "shade": shade, "lamps": lamps, "glows": glows, "villagers": folk}
(OUT / "props").mkdir(exist_ok=True); [p.unlink() for p in (OUT / "props").glob("*.png")]
for n in sorted({e["name"] for e in pieces}): (PIC[n] if n in PIC else ANIM[n][0]).save(OUT / "props" / f"{n}.png")
atlas.save(OUT / "decor.png"); (OUT / "layout.json").write_text(json.dumps(L, separators=(",", ":")), encoding="utf-8", newline="\n")
print(f"pieces {len(pieces)} kinds {len({e['name'] for e in pieces})} solid {len(solid)} floor {len(floor)} water {len(water)} soil {len(soil)} trees {len(trees)} slots {slots}")

# ---- previews
grass = [op(OUT.parent / f"fable-surface/tiles_grass_var_{i}_f01.png") for i in (1, 2, 3, 4)]; tree = op(ART / "fable/tree_f01.png"); TB = tree.getbbox()
sheets = {k: op(ART / f"village/tiles/{k}.png") for k in ("dg", "cg", "cd", "wg")}
altars = [op(OUT.parent / "fable-structures/altar_f01.png"), op(OUT.parent / "fable-structures/altar_up_f01.png") if (OUT.parent / "fable-structures/altar_up_f01.png").exists() else op(OUT.parent / "fable-structures/altar_up2_f01.png"), op(OUT.parent / "fable-structures/altar_up2_f01.png")]
from PIL import ImageDraw
for t in range(3):
    r2 = random.Random(1); o = Image.new("RGBA", (W * 16, H * 16)); up = lambda g: not g or GROUPS[g] <= t
    for j in range(H):
        for i in range(W): o.paste(grass[0 if r2.random() < .7 else r2.randrange(4)], (i * 16, j * 16))
    for x, y, sx, sy, w, h in decor: o.alpha_composite(atlas.crop((sx, sy, sx + w, sy + h)), (x, y))
    for i, j, k, ax, ay, fl in cells:
        s = sheets[k].crop((ax * 16, ay * 16, ax * 16 + 16, ay * 16 + 16)); s = s.transpose(Image.FLIP_LEFT_RIGHT) if fl else s; o.alpha_composite(s, (i * 16 + 8, j * 16 + 8))
    for i, j in soil: o.paste(op(OUT.parent / "fable-surface/tiles_soil_var_1_f01.png"), (i * 16, j * 16))
    sh = Image.new("RGBA", o.size); d = ImageDraw.Draw(sh)
    for p, a, g in shade:
        if up(g): d.polygon(p, fill=(0x3f, 0x22, 0x1f, int(a * 255)))
    o.alpha_composite(sh)
    items = [(e["y"] + e["foot"], (PIC[e["name"]] if e["name"] in PIC else ANIM[e["name"]][0].crop((((3 if e["name"] == "sails" else 2) * (ANIM[e["name"]][0].width // e["frames"])), 0, ((3 if e["name"] == "sails" else 2) + 1) * (ANIM[e["name"]][0].width // e["frames"]), ANIM[e["name"]][0].height))), e["x"], e["y"], e["flat"]) for e in pieces if up(e.get("group", "")) and not ("until" in e and up(e["until"]))]
    ti = tree.crop(TB)
    items += [((j + 1) * 16, ti, i * 16 + 8 - ti.width // 2, (j + 1) * 16 - ti.height, False) for i, j in trees]
    al = altars[t]; ab = al.getbbox(); al = al.crop(ab); items.append((apx[3], al, mid[0] - al.width // 2, apx[3] - al.height, False))
    for foot, im, x, y, fl in sorted(items, key=lambda q: (not q[4], q[0])):
        l, u = max(0, -x), max(0, -y); c = im.crop((l, u, min(im.width, o.width - x), min(im.height, o.height - y)))
        if c.width > 0 and c.height > 0: o.alpha_composite(c, (x + l, y + u))
    if "--debug" in sys.argv:
        d = ImageDraw.Draw(o, "RGBA")
        for c in solid | set().union(*[groups[g] for g in GROUPS if up(g)]): d.rectangle((c[0] * 16, c[1] * 16, c[0] * 16 + 15, c[1] * 16 + 15), outline=(255, 0, 0, 160))
        for f in folk:
            for w in f["day"] + [f["evening"], f["home"]]: d.line([(a * 16 + 8, b * 16 + 8) for a, b in w], fill=(255, 255, 255, 160))
        for a, b in slots: d.rectangle((mid[0] + a - 5, mid[1] + b - 4, mid[0] + a + 5, mid[1] + b), fill=(0, 255, 255, 200))
    o.convert("RGB").save(OUT / f"preview_tier{t}.png")
if "--copy" in sys.argv:
    (GAME / "props").mkdir(parents=True, exist_ok=True)
    made = {p.name for p in (OUT / "props").glob("*.png")}
    for p in (GAME / "props").glob("*.png*"):
        if p.name.removesuffix(".import") not in made: p.unlink()
    for p in [OUT / "layout.json", OUT / "decor.png", *(OUT / "props").glob("*.png")]: shutil.copyfile(p, GAME / p.relative_to(OUT))
    print("copied")
