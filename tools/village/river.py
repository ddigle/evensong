#!/usr/bin/env python3
"""Makes the river village's layout, game/art/river_village/layout.json (world/village.gd Kind.RIVER), from its plan, plan.json beside this.

    python3 tools/village/river.py                 the plan here -> the layout
    python3 tools/village/river.py NEW/plan.json   takes over what is needed of a newer plan first

Only the standard library. The plan is in tiles, its origin the altar's middle; a village cell is (i + 29, j + 21). Its "props" are the free shapes of
small things that stand on open cells (carts, tubs, the feet of trees and the notches these leave no room in, the dock's end; boxes x0, z0, x1, z1): they are not in a newer plan but kept here, and shut the 4 px sub-cells they cover half
of (layout "fine"); such a cell is no way of the villagers, no place and no spot. It stops with a line of what is wrong when the plan
breaks a rule of the game's; what the plan cannot say (names, ways, the cell that tells the village) is made here. Also writes
game/tests/fixtures/river_heights.json, the plan's own height of every cell, which tests/test_river_village.gd holds against VillageLand.

Worlds hold the village's cells: once people play in worlds made with it, another set of cells is another Kind (tests/test_oak_village.gd, KEPT)."""
import heapq
import json
import math
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"
OUT = GAME / "art/river_village/layout.json"
HEIGHTS = GAME / "tests/fixtures/river_heights.json"
OTHERS = ("village", "oak_village", "near_village")      # the kinds that are told by a water cell already
KEEP = ("map", "levels_y", "terrace_edges", "ramps", "flank", "stream", "ground", "ground_legend", "height", "blocked", "starts", "villagers", "places", "garden")
SOLID = ("id", "level", "cells", "walk")
# the plots in the order they are raised in (the talk and the notes go by these names), their tier, the plan's things that come with each
PLOTS = {"inn": (1, ("inn", "inn_wing", "barrel_inn", "crates_inn", "cart_market", "table_inn", "barrel_table", "tub_table", "baskets_e", "baskets_w")), "smithy": (1, ("smithy", "forge", "barrel_smith")), "lamps1": (1, ("lamp_3", "lamp_4", "lamp_5")),
         "mill": (2, ("windmill", "sacks_mill")), "house_w": (2, ("house_w",)), "house_e": (2, ("house_e",)), "lamps2": (2, ("lamp_6", "lamp_7", "lamp_8"))}
PLACES = {"windmill": "mill", "farmhouse": "cottage", "west_road": "west", "east_road": "east", "south_road": "south"}      # the game's names for the plan's
FOLK = {"farmer": ("", "farmhouse"), "innkeeper": ("inn", "inn"), "smith": ("smithy", "smithy"), "miller": ("mill", "windmill")}
WAY = {"=": 1, "o": 1, "b": 1, "/": 1, ".": 3}      # PROVISIONAL: what a step costs a villager, so that they keep to the ways
FEET = 4      # px a standing figure's feet lie below its tile's middle (Config.ARRIVAL_FEET_INSET_PX from the lower edge)
STEPS = 6      # the points between two of a stream's
FINE = 4      # sub-cells along a cell's side (WorldData.FINE)
# How high the tall things stand over their ground (tiles, measured on the village's models), and how far they reach over their cells to the sides: who stands
# behind one is hidden (layout "covered", Village.covered). The lamps are too thin to hide anybody; the trees are not in it.
HIGH = {"chapel": 5.4, "farmhouse": 4.5, "inn": 4.2, "inn_wing": 4.2, "smithy": 4.4, "forge": 3.7, "windmill": 5.7, "house_w": 4.5, "house_e": 4.2, "stall_w": 2.0, "stall_e": 2.0,
        "notice": 1.8, "well": 2.0, "hay": 1.8, "gate": 4.3, "sign": 2.2}
WIDE = {"sign": .7}
OPEN = {"gate": 2.9}      # between its posts one sees through, up to this high
TILT = 27.6      # degrees: MapCam.LAND's
FIGURE = 1.4      # a figure's height, and .9 its width; hidden: a quarter of its height and more
GREEN = 30      # PROVISIONAL: the fewest cells of the green (the five stations and two chests, with room to walk between: tests/test_river_village.gd puts all seven down)


def need(ok, what):
    if not ok:
        sys.exit("river.py: " + what)


def page(d):
    """JSON with a line for each key, and for each row of a grid"""
    row = lambda v: ",\n".join(json.dumps(r, separators=(",", ":")) for r in v)
    one = lambda v: "[" + row(v) + "]" if isinstance(v, list) and v and isinstance(v[0], (str, dict)) or isinstance(v, list) and len(v) > 40 and isinstance(v[0], list) and len(v[0]) > 2 else json.dumps(v, separators=(",", ":"))
    return "{" + ",\n".join(json.dumps(k) + ":" + one(v) for k, v in d.items()) + "}\n"


def take(path):
    """what is needed of a newer plan"""
    p = json.loads(pathlib.Path(path).read_text())
    q = {k: p[k] for k in KEEP}
    q["solids"] = [{k: s[k] for k in SOLID if k in s} for s in p["solids"] if s["cells"] or s.get("walk")]
    old = json.loads((HERE / "plan.json").read_text())
    q["props"], q["decks"] = p.get("props") or old["props"], p.get("decks") or old["decks"]      # written here: the plan does not have them
    q["map"]["green"] = p["map"].get("green") or old["map"]["green"]
    (HERE / "plan.json").write_text(page(q))


def curve(points):
    """a Catmull-Rom line through the points (x, z, half width)"""
    first, last = [2 * a - b for a, b in zip(points[0], points[1])], [2 * a - b for a, b in zip(points[-1], points[-2])]
    q, out = [first, *points, last], []
    for i in range(1, len(q) - 2):
        for n in range(STEPS):
            t = n / STEPS
            out.append([.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(q[i - 1], q[i], q[i + 1], q[i + 2])])
    return [[round(v, 5) for v in p] for p in [*out, points[-1]]]


def land(p, altar):
    """what VillageLand works the heights out from: tiles, the origin `middle` in village cells"""
    s = p["stream"]
    edges = [[*e["x"], e["z"]] for e in p["terrace_edges"]] + [[*r["x"], r["z"][0]] for r in p["ramps"]]
    fall = sum(s["falls"][0]["x"]) / 2      # the upper water lies behind the edge it falls over, the lower one before it
    split = [z for a, b, z in edges if a <= fall < b]
    need(len(split) == 1, "the first fall is over no edge")
    need(len(s["pools"]) == 3 and [q["up"] for q in s["pools"]] == [True, False, False], "the pools are not a spring, a fall's and a pond: VillageLand knows no others")
    return {"middle": altar, "up": p["levels_y"]["hill"], "back": p["map"]["hill_back"], "edges": sorted(edges), "ramps": [[*r["x"], *r["z"]] for r in p["ramps"]], "flank": p["flank"], "split": split[0],
            "upper": curve(s["upper"]), "lower": curve(s["lower"]), "pools": [[*q["c"], *q["r"]] for q in s["pools"]],
            "water": [p["levels_y"]["water_low"], p["levels_y"]["water_high"]], "decks": [[*d["at"], *d["half"], d["top"], d["fall"]] for d in p["decks"]]}


def way(cost, a, b):
    """the cheapest 4-connected cells from a to b, always the same ones"""
    far, came, heap = {a: 0}, {}, [(0, a)]
    while heap:
        d, c = heapq.heappop(heap)
        if c == b:
            out = [c]
            while c != a:
                c = came[c]
                out.append(c)
            return out[::-1]
        if d > far[c]:
            continue
        for s in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + s[0], c[1] + s[1])
            if n in cost and d + cost[n] < far.get(n, math.inf):
                far[n], came[n] = d + cost[n], c
                heapq.heappush(heap, (far[n], n))
    sys.exit(f"river.py: no way from {a} to {b}")


def subcells(boxes, altar):
    """the sub-cells of village cells that the boxes cover by half or more: cell -> bits (row * FINE + column)"""
    out, n = {}, 8      # n * n points to a sub-cell
    lo = lambda k: math.floor(min(b[k] for b in boxes) + .5)
    hi = lambda k: math.floor(max(b[k] for b in boxes) + .5)
    for j in range(lo(1), hi(3) + 1):
        for i in range(lo(0), hi(2) + 1):
            mask = 0
            for bit in range(FINE * FINE):
                x, z = i - .5 + bit % FINE / FINE, j - .5 + bit // FINE / FINE
                points = [(x + (a + .5) / FINE / n, z + (b + .5) / FINE / n) for a in range(n) for b in range(n)]
                if 2 * sum(any(x0 <= px < x1 and z0 <= pz < z1 for x0, z0, x1, z1 in boxes) for px, pz in points) >= n * n:
                    mask |= 1 << bit
            if mask:
                out[(i + altar[0], j + altar[1])] = mask
    return out


def walked(start, shut, w, h):
    """the cells reached from `start` by the sides, over the map's edge too: the land goes on there"""
    seen, more = {start}, [start]
    while more:
        x, y = more.pop()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n not in seen and n not in shut and -1 <= n[0] <= w and -1 <= n[1] <= h:
                seen.add(n)
                more.append(n)
    return seen


def together(cells):
    """the most of `cells` that touch by their sides: the building itself, without what stands about it"""
    left, best = set(cells), []
    while left:
        part, more = [], [left.pop()]
        while more:
            x, y = more.pop()
            part.append((x, y))
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n in left:
                    left.remove(n)
                    more.append(n)
        best = max(best, part, key=len)
    return best


def hidden(p, cell):
    """the cells where a tall thing stands before whoever stands there, as the camera looks (from the south, TILT over the ground); what comes with a
    later tier counts from the start, so that nobody has to move when it does"""
    w, h = p["map"]["size"]
    ground = lambda c: p["height"][c[1]][c[0]]
    out, things = set(), {s["id"]: s for s in p["solids"]}
    for i, high in HIGH.items():
        cells = together([cell(c) for c in things[i]["cells"]]) if i not in OPEN else [cell(c) for c in things[i]["cells"]]
        west, east = min(x for x, _y in cells) - .5 - WIDE.get(i, 0), max(x for x, _y in cells) + .5 + WIDE.get(i, 0)
        back, middle = min(y for _x, y in cells), sum(y for _x, y in cells) / len(cells)
        top = max(ground(c) for c in cells) + high
        for y in range(back):
            for x in range(w):
                seen_from = ground((x, y)) + (middle - y - FEET / 16) * math.tan(math.radians(TILT))      # what is lower than this of him is seen past the top
                post = i not in OPEN or any(cx - .5 < x + .45 and x - .45 < cx + .5 for cx, _y in cells)
                low = 0 if post else ground((x, int(middle))) + OPEN[i]
                if west < x + .45 and x - .45 < east and min(top, seen_from + FIGURE) - max(low, seen_from) >= FIGURE / 4:
                    out.add((x, y))
    return out


def make(p):
    w, h = p["map"]["size"]
    mi, mj = p["map"]["altar_cell"]
    cell = lambda c: (c[0] + mi, c[1] + mj)
    every = [(x, y) for y in range(h) for x in range(w)]
    ground = {(x, y): p["ground"][y][x] for x, y in every}
    shut = [{c for c in every if p["blocked"][str(level)][c[1]][c[0]] == "#"} for level in (0, 1, 2)]
    need(set(ground.values()) <= set(p["ground_legend"]), "a kind of ground the legend has not")
    top = (mi - 1, mj - 1)      # the altar's first cell
    altar = {(top[0] + x, top[1] + y) for x in range(3) for y in range(3)}
    need(altar <= shut[0], "the altar is not where it was")
    garden = {cell(c) for c in p["garden"]}
    need(len(garden) == 10 and not garden & shut[2], "the garden is not ten free cells")

    # the small things on open cells: they come with their tier like the plan's own, and a cell they fill is shut whole
    things = {s["id"]: s for s in p["solids"]}
    fine = {}
    for s in p["props"]:
        need(s["id"] not in things, f"{s['id']} is there twice")
        part = {c: m for c, m in subcells(s["boxes"], (mi, mj)).items() if c not in shut[s["level"]]}
        need(not part.keys() & (fine.keys() | shut[2] | garden), f"{s['id']} stands on what another thing shuts")
        fine |= {c: m for c, m in part.items() if m != (1 << FINE * FINE) - 1}
        things[s["id"]] = {"level": s["level"], "cells": [(x - mi, y - mj) for x, y in part]}
        for level in range(s["level"], 3):
            shut[level] |= part.keys()

    # the plots: what each tier shuts, by the things that come with it
    late = {i for i, s in things.items() if s["level"] > 0}
    named = [i for _t, ids in PLOTS.values() for i in ids]
    need(late == set(named) and len(named) == len(set(named)), f"things without a plot, or plots without a thing: {late ^ set(named)}")
    groups = []
    for name, (tier, ids) in PLOTS.items():
        need(all(things[i]["level"] == tier for i in ids), f"{name}: not all of tier {tier}")
        groups.append({"id": name, "tier": tier, "cells": sorted({cell(c) for i in ids for c in things[i]["cells"]} - shut[0])})
    for tier in (1, 2):
        own = [c for g in groups if g["tier"] == tier for c in g["cells"]]
        need(shut[tier - 1] <= shut[tier] and sorted(own) == sorted(shut[tier] - shut[tier - 1]), f"tier {tier}'s plots are not what it shuts")

    # another village is told by a water cell at its place round the altar: here a stone lies there
    told, wet_there = {}, set()
    for name in OTHERS:
        o = json.loads((GAME / "art" / name / "layout.json").read_text())
        shift = lambda c, o=o: (c[0] - o["altar"][0] + top[0], c[1] - o["altar"][1] + top[1])
        told[shift(o["anchor"])] = name
        wet_there |= {shift(c) for c in o["water"]}
    water = {c for c in every if ground[c] == "~"}
    need(water <= shut[0], "water one walks on")
    stones = sorted(water & set(told))
    water -= set(stones)
    x, y = cell([round(v) for v in p["stream"]["pools"][2]["c"]])
    anchor = min(water - wet_there, key=lambda c: ((c[0] - x) ** 2 + (c[1] - y) ** 2, c))
    need((anchor[0] - x) ** 2 + (anchor[1] - y) ** 2 < 9, "no cell of the pond's middle to tell the village by")

    solid = shut[0] - water - altar
    store = {cell(c) for c in p["map"]["store"]}      # trodden grass by the market: open ground, for a chest
    need(not store & (shut[2] | garden), "the store yard is not free")
    free = set(every) - shut[0] - garden - store      # the rest is village floor but for the green (below): nobody builds on the slopes, nor in the way

    for level, closed in enumerate(shut):
        cut = sorted((free | garden | store) - closed - walked(cell(p["starts"][0]), closed, w, h))
        need(not cut, f"level {level}: nobody gets to the open cells {cut}")

    # the people: roads first, off everything that stands at any tier, off the garden and the cells beside the altar (Villagers.away_entry)
    beside = {(x + d, y) for x, y in altar for d in (-1, 1)}
    cost = {c: WAY[ground[c]] for c in free - shut[2] - beside if ground[c] in WAY}
    near = lambda c: c if c not in fine else min(cost.keys() - shut[2], key=lambda q: ((q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2, cost[q], q))      # a spot under a prop's rim: the open cell beside it
    villagers = []
    for v in p["villagers"]:
        group, house = FOLK[v["id"]]
        need(v["level"] == (PLOTS[group][0] if group else 0) and v["door"] == p["places"][house], f"{v['id']}: another house or tier")
        door, evening, spots = cell(v["door"]), cell(v["evening"]), [near(cell(c)) for c in v["work"]]
        need({door, evening, *spots} <= cost.keys(), f"{v['id']}: a spot nobody can stand on")
        round_ = [way(cost, a, b) for a, b in zip(spots, spots[1:] + spots[:1])]
        villagers.append({"id": v["id"], "group": group, "door": door, "day": [way(cost, door, spots[0]), *round_], "evening": way(cost, spots[0], evening), "home": way(cost, evening, door)})
    need([v["id"] for v in villagers] == list(FOLK), "the four people in their order")

    need(len(p["starts"]) == 9 and all(cell(c) in free - shut[2] for c in p["starts"]), "not nine free places to start on")
    places = {PLACES.get(k, k): near(cell(c)) for k, c in p["places"].items()}
    need(all(c in set(every) - shut[0] for c in places.values()), "a place is shut")

    # the green: lawn south of the plaza left open like the store yard, to put stations and chests on (a chest must stand in the village or the light, and a
    # station takes its materials from the chests beside it; the yard holds one of each at most). Of the plan's boxes (x0, z0, x1, z1) only the low lawn where
    # nothing ever stands, a cell off the water, the planks, the terrace and the ramps (the ground slopes there), off every way of the people's and a cell off
    # their places and the starts. It stays nearer the altar than creatures come up at any tier (12 tiles: Creatures.spawn_ok), which the lawn over the
    # stream does not: that one is left shut.
    trod = {c for v in villagers for leg in (*v["day"], v["evening"], v["home"]) for c in leg}
    kept = set(places.values()) | {cell(c) for c in p["starts"]}
    about = lambda c: {(c[0] + i, c[1] + j) for i in (-1, 0, 1) for j in (-1, 0, 1)}
    green = {c for x0, z0, x1, z1 in p["map"]["green"] for c in (cell((x, z)) for x in range(x0, x1 + 1) for z in range(z0, z1 + 1))
             if c in free - shut[2] - fine.keys() - trod and ground[c] == "." and p["height"][c[1]][c[0]] == p["levels_y"]["low"]
             and not about(c) & kept and all(ground.get(n, ".") in ".=os" for n in about(c))}
    need(len(green) >= GREEN, f"the green has only {len(green)} cells to build on")
    free -= green
    layout = {"size": [w, h], "altar": top, "anchor": anchor, "gate": places["south"], "slots": [[16 * i, 16 * j + FEET] for i, j in p["starts"]], "solid": sorted(solid), "fine": {f"{x},{y}": m for (x, y), m in sorted(fine.items())}, "water": sorted(water),
              "covered": sorted(hidden(p, cell) - shut[0]), "floor": sorted(free), "soil": sorted(garden), "groups": groups, "places": places, "villagers": villagers, "land": land(p, [mi, mj])}
    print(f"solid {len(solid)}, {len(fine)} cells in part, grass {len(store)} and green {len(green)} (stones for the other villages' water: {stones}), water {len(water)}, floor {len(free)}, soil {len(garden)}, anchor {anchor}; " + ", ".join(f"{g['id']} {len(g['cells'])}" for g in groups))
    return layout


if __name__ == "__main__":
    if len(sys.argv) > 1:
        take(sys.argv[1])
    plan = json.loads((HERE / "plan.json").read_text())
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(page(make(plan)))
    HEIGHTS.write_text(page({"height": plan["height"]}))
