# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""The oak village (R92, R93) of solids: layout.json, jetty.png, pictures/, ground.png, grass_macro.png for
game/art/oak_village, and a day preview of each altar tier. Models: houses.py, things.py, nature.py; places: layout.py; floor: ground.py.

  uv run -q --python 3.14.6 --with pillow --with numpy build.py [--copy] [--debug] [--table] [--near]
--near: the village whose houses stand round the square (near.py), into ../near-village and game/art/near_village.
Village px: 16 a cell, (0, 0) the top-left of cell (0, 0). What each field means: game/world/village.gd and prompts.md.
"""
import heapq, json, math, random, shutil, sys
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image
import which
import bake, ground, layout, plants, ray, things
from layout import ALTAR, FOLK, GROUPS, OAK, SLOTS, SOIL

OAK_DIR = Path(__file__).resolve().parent.parent; ROOT = OAK_DIR.parents[3]; OUT = OAK_DIR.parent / "near-village" if which.NEAR else OAK_DIR; ART = ROOT / "game/art"; GAME = ART / ("near_village" if which.NEAR else "oak_village"); MADE = ("layout.json", "palette.png", "ground.png", "grass_macro.png")
W, H = layout.SIZE; PW, PH = W * 16, H * 16
FINE_PX = 4             # PROVISIONAL (a quarter): px of a 4 x 4 sub-cell a footprint must cover for it to block
WATER_SHARE, FLOOR_SHARE = .3, .5      # PROVISIONAL: share of a cell that makes it water / the village's floor
SORT_SLACK = 5          # PROVISIONAL: px of ground at a turned thing's ends where a walker may be drawn on the wrong side of it
LOG = []


def note(ok, why): LOG.append(why) if not ok else None


def stamp(mask, foot, x, y, into):
    h, w = mask.shape; l, t = x - foot[0], y - foot[1]; a, b = max(0, -l), max(0, -t); c, d = min(w, PW - l), min(h, PH - t)
    if a < c and b < d: into[t + b:t + d, l + a:l + c] |= mask[b:d, a:c]


def sort_line(mask, foot):
    """px to add to the foot's y so that a walker before the thing is drawn over it and one behind it under it -> (px, how far off it stays)"""
    ys = np.arange(mask.shape[0]) - foot[1]; tops, ends = [], []; cols = np.flatnonzero(mask.any(0))
    if len(cols) > 24: cols = cols[6:-6]        # past the outermost px a walker overlaps the picture by a sliver only
    for c in cols:
        q = mask[:, max(0, c - 5):c + 6].any(1)
        if q.any(): r = ys[q]; tops.append(r[0]); ends.append(r[-1] + 5)
    if not tops: return 0, 0
    lo, hi = max(tops), min(ends); return int(round((lo + hi) / 2)), max(0, lo - hi)


def subcells(mask):
    """a px mask of the village -> (H*4, W*4) sub-cells that block"""
    return mask.reshape(H * 4, 4, W * 4, 4).sum((1, 3)) >= FINE_PX


cells_of = lambda sub: {(int(i), int(j)) for j, i in zip(*np.nonzero(sub.reshape(H, 4, W, 4).any((1, 3))))}
bits = lambda sub, c: int(sum(1 << (r * 4 + q) for r in range(4) for q in range(4) if sub[c[1] * 4 + r, c[0] * 4 + q]))


def main():
    v, sails = layout.village(); fd = ground.fields(); foots = {k: ray.footprint(bake.build(sp), (1.,) if k == "jetty" else (3., 5.), sp["part"]) for k, sp in v.specs.items()}
    # ---- what blocks: footprints, the rises' faces, the pond
    base = np.zeros((PH, PW), bool); by = {g: base.copy() for g in GROUPS}; lie = base.copy()
    for e in v.pieces:
        m, foot = foots[e["solid"]]; line, off = sort_line(m, foot)
        if e["sort"] is None: e["sort"] = line; note(off <= SORT_SLACK, f"sort of {e['solid']}: {off} px between its front and back lines")
        if e.pop("block"): stamp(m, foot, e["x"], e["y"], by[e["group"]] if "group" in e else base)
        elif e["sort"] <= -40: stamp(m, foot, e["x"], e["y"], lie)
    for e in v.pieces:
        if e["solid"] == "smithy_fire": e["sort"] = next(q["sort"] for q in v.pieces if q["solid"] == "smithy") + 1
    mill = next(q for q in v.pieces if q["solid"] == "mill"); sails["sort"] = mill["y"] + mill["sort"] + 1 - sails["y"]
    face = (fd["face"] > 1) & ~fd["slope"]; low = subcells(base); fsub = subcells(face); things_px = base.copy(); solid_sub = low | fsub; gsub = {g: subcells(m) for g, m in by.items()}
    share = lambda m: {(int(i), int(j)): float(q) for (j, i), q in np.ndenumerate(m.reshape(H, 16, W, 16).mean((1, 3)))}
    wet, deck = share(fd["pond"] < 0), share(lie); dock = {c for c in deck if deck[c] >= .4 and wet[c] > 0}; water = {c for c in wet if wet[c] >= WATER_SHARE} - dock
    altar = {(ALTAR[0] + a, ALTAR[1] + b) for a in range(3) for b in range(3)}; soil = set(SOIL); solid = cells_of(solid_sub); groups = {g: cells_of(q) for g, q in gsub.items()}
    for g, cs in groups.items(): note(not cs & solid, f"plot {g} shares cells with what always stands: {sorted(cs & solid)}"); [note(not cs & o, f"plots {g} and {k} share {sorted(cs & o)}") for k, o in groups.items() if k < g]
    every = set().union(solid, *groups.values())
    for n, cs in (("water", water), ("altar", altar), ("dock", dock), ("garden", soil)): note(not every & cs, f"{n} under something: {sorted(every & cs)}")
    solid -= water | altar; paved = share((fd["dirt"] < 0) & (fd["pond"] >= 0)); drawn = {c for c in paved if paved[c] >= FLOOR_SHARE}
    note(not drawn & soil, f"road in the garden {sorted(drawn & soil)}"); note(len(soil) >= 8 and all(math.dist((i + a, j + b), (ALTAR[0] + 1.5, ALTAR[1] + 1.5)) <= 7 for i, j in soil for a in (0, 1) for b in (0, 1)), "garden out of the light")
    floor = (drawn | dock | set().union(*groups.values())) - solid - water - altar - soil; fine = {}
    for c in solid: b = bits(solid_sub, c); fine.update({} if b == 65535 else {f"{c[0]},{c[1]}": b})
    for g, cs in groups.items(): fine.update({f"{c[0]},{c[1]}": bits(gsub[g], c) for c in cs if bits(gsub[g], c) != 65535})
    psub = subcells(fd["pond"] < -1); fine.update({f"{c[0]},{c[1]}": bits(psub, c) for c in water if bits(psub, c) != 65535})

    # ---- the wood round the clearing: real trees, one a cell, clear of roads, things and each other
    rng = random.Random(4); trees = []; order = [(i, j) for j in range(H) for i in range(W)]; rng.shuffle(order); houses = [(e["x"] / 16, e["y"] / 16) for e in v.pieces if e["solid"] in layout.HOUSES]
    open_ = lambda i, j: fd["dirt"][max(0, j * 16 - 46):j * 16 + 24, max(0, i * 16 - 6):i * 16 + 22].min() > 1 and fd["pond"][max(0, j * 16 - 24):j * 16 + 18, max(0, i * 16 - 12):i * 16 + 28].min() > 2
    for i, j in order:
        x, y = i + .5, j + 1; yy_ = y - (1.6 if y > 20 else 0)
        if ((x - layout.WOOD[0]) / layout.WOOD[2]) ** 2 + ((yy_ - layout.WOOD[1]) / layout.WOOD[3]) ** 2 < 1 or (i, j) in every | water | soil or not open_(i, j) or fd["face"][j * 16:j * 16 + 16, i * 16:i * 16 + 16].any(): continue
        if any(abs(i - a) + 1.4 * abs(j - b) < layout.THICK for a, b in trees) or any(abs(x - a) < 5 and -1 < y - b < 5.4 for a, b in houses): continue
        if any(abs(x * 16 - e["x"]) < (20 if e["solid"].startswith(("rocks", "bush")) else 32) and -6 < y * 16 - e["y"] < (60 if e["solid"].startswith(("rocks", "bush", "fence")) else 88) for e in v.pieces): continue
        trees.append((i, j))
    tree_cells = set(trees)

    kinds = [solid, water, altar, soil, floor, tree_cells]; note(sum(map(len, kinds)) == len(set().union(*kinds)), "a cell is two things")

    # ---- walking: Movement's feet box (10 x 4) over the sub-cells, with nothing raised and with all
    apx = (ALTAR[0] * 16, ALTAR[1] * 16, ALTAR[0] * 16 + 48, ALTAR[1] * 16 + 48); mid = (apx[0] + 24, apx[1] + 24)
    def walk(up):
        b = solid_sub.copy()
        for g in up: b |= gsub[g]
        wall = np.repeat(np.repeat(b, 4, 0), 4, 1)
        for i, j in water | tree_cells: wall[j * 16:j * 16 + 16, i * 16:i * 16 + 16] = True
        wall[apx[1]:apx[3], apx[0]:apx[2]] = True; wall[apx[1]:apx[3] - 4, apx[0] - 7:apx[0]] = True; wall[apx[1]:apx[3] - 4, apx[2]:apx[2] + 6] = True      # and the bands at its sides
        c = np.pad(wall.astype(int).cumsum(0).cumsum(1), ((1, 0), (1, 0))); ok = np.zeros((PH + 1, PW + 1), bool); ys, xs = np.mgrid[4:PH + 1, 5:PW - 4]
        ok[4:, 5:PW - 4] = c[ys, xs + 5] - c[ys - 4, xs + 5] - c[ys, xs - 5] + c[ys - 4, xs - 5] == 0
        start = (PH, 26 * 16 + 8); assert ok[start], "the south road is shut"; seen = np.zeros_like(ok); seen[start] = True; q = deque([start])
        while q:
            y, x = q.popleft()
            for n in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= n[0] <= PH and 0 <= n[1] <= PW and ok[n] and not seen[n]: seen[n] = True; q.append(n)
        return seen, ok
    seen, ok = walk(GROUPS); bare, _ = walk(())
    places = dict(v.places); places.update(west=(.5, places_y(fd, 0)), east=(W - .5, places_y(fd, W - 1)), south=(26.5, H - .1), dock=max(((i + .5, j + .6) for i, j in dock), default=(0, 0)), **layout.PLACES, garden=(26, 26.6)); spots = {}
    for n, (x, y) in places.items():
        px, py = round(x * 16), round(y * 16)
        for s_, w in ((seen, "all up"), (bare, "none up")): note(s_[max(0, py - 8):py + 9, max(0, px - 8):px + 9].any(), f"not reached with {w}: {n} at {x:.1f},{y:.1f}")
        near = [(math.hypot(b * 16 + 12 - py, a * 16 + 8 - px), a, b) for a in range(int(x) - 2, int(x) + 3) for b in range(int(y) - 2, int(y) + 3) if 0 <= a < W and 0 <= b < H and (a, b) not in every | water | altar | tree_cells and seen[b * 16 + 12, a * 16 + 8]]
        note(near, f"no open cell by {n}"); spots[n] = list(min(near)[1:]) if near else [int(x), int(y)]
    shut = ok & ~seen; shut[:, :6] = shut[:, -6:] = False; n_shut = sum(1 for i, j in {(int(x) // 16, int(y - 1) // 16) for y, x in zip(*np.nonzero(shut))} if shut[j * 16 + 12, min(PW, i * 16 + 8)])
    slots = []; both = seen & bare; ys, xs = np.nonzero(both[mid[1] - 70:mid[1] + 90, mid[0] - 130:mid[0] + 131]); ys, xs = ys - 70, xs - 130
    for a, b in SLOTS:
        d = (xs - a) ** 2 + (ys - b) ** 2 + sum(1e6 * (np.abs(xs - p) + np.abs(ys - q) < 14) for p, q in slots); k = int(np.argmin(d)); slots.append([int(xs[k]), int(ys[k])]); note(d[k] < 400, f"spawn slot {a},{b} moved to {slots[-1]}")

    # ---- pictures: what a figure hides behind, doors and the altar kept free
    baked = bake.bake(v.specs); info = {k: b[0] for k, b in baked.items()}; altar_sort = apx[3]
    def frame(k, kk=0., b=ray.BMID, ph=0): i, im, _ = baked[k]; c = round((kk + ray.KMAX) / (2 * ray.KMAX) * (i["nk"] - 1)) if i["nk"] > 1 else 0; r = round((ray.BMID + ray.BSPAN - b) / (2 * ray.BSPAN) * (i["nb"] - 1)) if i["nb"] > 1 else 0; r += ph * i["nb"]; return im[r * i["h"]:(r + 1) * i["h"], c * i["w"]:(c + 1) * i["w"]]
    def cover(x0, y0, x1, y1, line, group_ok=lambda e: True, views=((0, ray.BMID),), skip=()):
        """the greatest share of a box that one view's pieces with a sort line below `line` cover, and by what"""
        worst = (0, "")
        for kk, b in views:
            hit = np.zeros((y1 - y0, x1 - x0), bool); who = []
            for e in v.pieces + [dict(solid=f"tree_{(i * 7 + j * 13) % 10}", x=i * 16 + 8, y=j * 16 + 16, sort=0) for i, j in trees]:
                i = info[e["solid"]]; l, t = e["x"] - i["ox"], e["y"] - i["oy"]
                if e["solid"] in skip or e["sort"] < -30 or e["y"] + e["sort"] <= line or "until" in e or not group_ok(e) or l >= x1 or t >= y1 or l + i["w"] <= x0 or t + i["h"] <= y0: continue
                f = frame(e["solid"], kk, b) > 0; a0, a1, b0, b1 = max(x0, l), min(x1, l + i["w"]), max(y0, t), min(y1, t + i["h"]); q = f[b0 - t:b1 - t, a0 - l:a1 - l]
                if q.any(): hit[b0 - y0:b1 - y0, a0 - x0:a1 - x0] |= q; who.append(e["solid"])
            worst = max(worst, (float(hit.mean()), ",".join(who)))
        return worst
    if "--fast" not in sys.argv:
        covered = [[i, j] for i in range(-3, W + 3) for j in range(-3, H + 3) if (i, j) not in every | water | altar and cover(16 * i + 2, 16 * j - 12, 16 * i + 14, 16 * j + 12, 16 * j + 12)[0] >= .25]
        for n, (m, x, y, d, _, door, _, _) in layout.HOUSES.items():
            e = next(q for q in v.pieces if q["solid"] == n); px, py = map(round, layout.ground(x, y, d, door)); c, who = cover(px - 6, py - 18, px + 6, py, e["y"] + e["sort"], views=((-.12, .92), (0, .92), (.12, .92)), skip=(n, "smithy_fire", "tower" if n == "chapel" else "")); note(c < .12, f"door {n} covered {c:.2f} by {who}")
        c, who = cover(apx[0], apx[3] - 62, apx[2], apx[3], altar_sort, views=((-.1, .9), (0, .92), (.1, .94))); note(c == 0, f"the altar covered {c:.2f} by {who}")
    else: covered = []
    for e in v.pieces:      # nothing floats or stands in the middle of a road
        m, foot = foots[e["solid"]]; q = np.zeros((PH, PW), bool); stamp(m, foot, e["x"], e["y"], q); n = e["solid"]
        if n not in ("jetty", "boat"): note(not (q & (fd["pond"] < 1)).any(), f"{n} on water at {e['x'] / 16:.1f},{e['y'] / 16:.1f}")
        if n.split("_")[0] not in ("jetty", "boat", "hen", "cat", "stakes") and e["solid"] not in ("smithy_fire", "tower") and n not in layout.HOUSES: note(not (q & (fd["road"] < -6) & (fd["sq"] > 10)).any(), f"{n} in the road at {e['x'] / 16:.1f},{e['y'] / 16:.1f}")
        if n not in ("jetty", "boat"): note(not (q & face).any() or n.startswith("bush"), f"{n} in a bank at {e['x'] / 16:.1f},{e['y'] / 16:.1f}")

    if which.NEAR:      # the 3D view's camera (view3d.gd: PITCH_DEG, FOV, 480 x 270) on someone who stands before the altar: every house is in it
        for n, (m, x, y, d, *_) in layout.HOUSES.items():
            r, t = math.radians(38.3), math.tan(math.radians(13)); Y, Z = (y * 16 - mid[1] - 44) / ray.A, 40; off = 135 / t; deep = off - Y * math.cos(r) - Z * math.sin(r) + 14 * math.sin(r); sx, sy = (x * 16 - mid[0]) / deep / t * 135, (Y * math.sin(r) - (Z - 14) * math.cos(r)) / deep / t * 135
            print(f"  {n}: {sx:.0f}, {sy:.0f} of 240, 135"); note(abs(sx) < 225 and -125 < sy < 120, f"{n} is out of sight from the altar")

    # ---- the people's ways: cells, 4 ways, roads first
    bad = every | water | altar | tree_cells | soil | {(ALTAR[0] - 1, ALTAR[1] + k) for k in range(3)} | {(ALTAR[0] + 3, ALTAR[1] + k) for k in range(3)}
    def way(a, b):
        h, cost, prev = [(0, a)], {a: 0}, {}
        while h:
            d, c = heapq.heappop(h)
            if c == b: break
            for n in ((c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)):
                if 0 <= n[0] < W and 0 <= n[1] < H and n not in bad and d + (1 if n in floor else 3) < cost.get(n, 1e9): cost[n] = d + (1 if n in floor else 3); prev[n] = c; heapq.heappush(h, (cost[n], n))
        if b not in cost: note(False, f"no way {a} -> {b}"); return [list(a)]
        out = [b]
        while out[-1] != a: out.append(prev[out[-1]])
        return [list(c) for c in out[::-1]]
    seller = (ALTAR[0] + 5, ALTAR[1] + 4); hid = {tuple(c) for c in covered}      # nobody stands where the merchant does (Config.MERCHANT_OFFSET) or behind a picture
    snap = lambda c: min(((a, b) for a in range(W) for b in range(H) if (a, b) not in bad | hid and math.dist((a, b), seller) >= 2 and seen[b * 16 + 12, a * 16 + 8]), key=lambda q: math.dist(q, c)); folk = []
    for n, g, home, days, eve in FOLK:
        door = tuple(spots[home]); days = [snap(c) for c in days]; eve = snap(eve)
        folk.append({"id": n, "group": g, "door": list(door), "day": [way(a, b) for a, b in zip([door] + days, days + [days[0]])], "evening": way(days[0], eve), "home": way(eve, door)})
    trod = {tuple(c) for f in folk for w in f["day"] + [f["evening"], f["home"]] for c in w}      # their ways are village floor, so no chest is put down on one
    note(not trod & (soil | tree_cells) and all(j < H - 1 for _, j in trod - floor), f"ways where they may not go {sorted(trod & (soil | tree_cells))}"); floor |= trod

    # ---- the floor and the plants
    shed = [(i * 16 + 8, j * 16 + 6, 34, bake.nature.TREES[(i * 7 + j * 13) % 10][0]) for i, j in trees] + [(OAK[0] * 16, OAK[1] * 16 + 4, 74, 0), (OAK[0] * 16, OAK[1] * 16 + 4, 60, 2)]
    floor_im = ground.paint(fd, shed, doors=[(x * 16, y * 16) for x, y in v.places.values()], altar=mid); clear = np.pad(things_px | np.any(list(by.values()), 0) | face, 0)
    def free(x, y): x, y = int(x), int(y); return 8 < x < PW - 8 and 14 < y < PH - 2 and fd["dirt"][y, x] > 2 and fd["pond"][y, x] > 1 and not fd["face"][y, x] and not clear[max(0, y - 3):y + 4, max(0, x - 7):x + 8].any() and (x // 16, y // 16) not in soil
    pics = [{"name": n, "x": x, "y": y, "sway": plants.PLANTS[n][2]} for n, x, y in layout.plants(free)]
    others = [json.loads((ART / d / "layout.json").read_text()) for d in (("village", "oak_village") if which.NEAR else ("village",))]; here = lambda c, q: (c[0] - q["altar"][0] + ALTAR[0], c[1] - q["altar"][1] + ALTAR[1]); old = {here(c, q) for q in others for c in q["water"]}
    anchor = min((c for c in water if wet[c] > .99 and c not in old), key=lambda c: abs(c[0] - layout.ANCHOR[0]) + abs(c[1] - layout.ANCHOR[1]))
    for q in others: note(here(q["anchor"], q) not in water, "another village's anchor is water here too")
    flat = lambda q: [round(q[0]), round(q[1] * ray.A), round(q[2], 1)]
    L = {"size": [W, H], "altar": list(ALTAR), "anchor": list(anchor), "slots": slots, "solid": sorted(map(list, solid)), "water": sorted(map(list, water)), "floor": sorted(map(list, floor)), "soil": sorted(map(list, soil)), "trees": sorted(map(list, trees)), "covered": covered,
         "groups": [{"id": g, "tier": t, "cells": sorted(map(list, groups[g]))} for g, t in GROUPS.items()], "fine": dict(sorted(fine.items())), "places": spots, "solids": info, "pieces": sorted(v.pieces, key=lambda e: e["y"] + e["sort"]), "pictures": sorted(pics, key=lambda e: e["y"]), "sails": sails,
         "altars": {str(t): {"base": f"altar_{t}", "flame": "flame", "flames": [flat(q) for q in things.LAMPS], "candles": [flat(q) for q in things.CANDLES.get(t, [])]} for t in range(3)}, "lamps": v.lamps, "glows": v.glows, "smoke": v.smoke, "villagers": folk}
    for k, sp in v.looks.items(): L["solids"][k] = dict(w=1, h=1, ox=0, oy=0, nk=1, nb=1, sx=0, sy=0, phases=1, fps=0, top=0, sway=0.)      # no flat picture of them
    L["pieces"] = sorted(v.seen, key=lambda e: e["y"]) + L["pieces"]
    if "--table" in sys.argv: bake.table(baked)
    print(f"pieces {len(v.pieces)} solid {len(solid)} fine {len(fine)} floor {len(floor)} water {len(water)} dock {sorted(dock)} trees {len(trees)} plants {len(pics)} shut-in cells {n_shut} anchor {anchor}\nplaces {spots}\nslots {slots}")
    for w in LOG: print("  !", w)
    made = Path(bake.CACHE) / "out"; shutil.rmtree(made, ignore_errors=True); bake.save(baked, made); (made / "pictures").mkdir()
    for n in sorted({p["name"] for p in pics}): plants.make(n).save(made / "pictures" / f"{n}.png")
    Image.fromarray(floor_im).save(made / "ground.png", optimize=True); Image.fromarray(ground.macro()).save(made / "grass_macro.png", optimize=True); (made / "layout.json").write_text(json.dumps(L, separators=(",", ":")), encoding="utf-8", newline="\n"); OUT.mkdir(exist_ok=True)
    print(f"{sum(f.stat().st_size for f in made.rglob('*') if f.is_file()) / 1e6:.1f} MB")
    import film; Image.fromarray(film.Village(made).frame("jetty", 0, film.BMID)[0]).save(made / "jetty.png")  # what of the water lies under the dock
    film.previews(made, OUT, "--debug" in sys.argv)
    if which.NEAR: name_own(L, v); (made / "layout.json").write_text(json.dumps(L, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.copyfile(made / "layout.json", OUT / "layout.json")
    if LOG and "--copy" in sys.argv: sys.exit("not copied: mend the lines marked !")
    if "--copy" in sys.argv:  # not the atlases and their shadows: the game draws the solids from mesh3d.py's meshes
        if which.NEAR: shutil.rmtree(made / "pictures"); (made / "grass_macro.png").unlink()       # the oak village's
        GAME.mkdir(exist_ok=True)
        for d in ("pictures", "props"):
            for p in (GAME / d).glob("*"):
                if not (made / d / p.name.removesuffix(".import")).exists(): p.unlink()
            if (GAME / d).is_dir() and not any((GAME / d).iterdir()): (GAME / d).rmdir()
        for p in made.rglob("*"):
            if p.is_file() and p.parent.name not in ("solids", "shadows") and p.name != "palette.png": t = GAME / p.relative_to(made); t.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(p, t)
        print("copied")


def name_own(L, v):
    """near.py's layout in the game's names: a model that stands turned as the oak village's of that name does is that one, the rest are near/..., and
    only these are described and meshed (mesh3d.py --near)"""
    oak = layout.oak_village()[0]; base = json.loads((ART / "oak_village/layout.json").read_text()); named = {}
    for k, sp in {**v.specs, **v.looks}.items():
        same = (oak.specs.get(k) or oak.looks.get(k)) == sp and k in base["solids"] and k not in layout.near.GROUND; named[k] = k if same else which.PRE + k
    for e in L["pieces"] + [L["sails"]]: e["solid"] = named[e["solid"]]
    missing = {p["name"] for p in L["pictures"]} - {p["name"] for p in base["pictures"]}; assert not missing, missing
    L["solids"] = {named[k]: i for k, i in L["solids"].items() if named[k] != k}; del L["altars"]


def places_y(fd, i):
    """the row where a road leaves at column i"""
    c = fd["road"][:, i * 16 + 8]; return float(np.argmin(c)) / 16


if __name__ == "__main__": main()
