"""Where everything of the village stands (● R92, R93): cells, 52 x 36, (0, 0) the top-left. Turns in degrees; nothing but the altar and the
garden stands square to the grid. Every number here was placed by eye against ground.py's roads and checked by build.py."""
import math
import random
import numpy as np
from bake import spec
from kit import CLOTH, HAY, LEAF, PLUM, RED
from things import LAMP_AT
from belfry import TURN
from houses import HUB
from ground import ROADS, curve
import ray
import which

SIZE = (52, 36); ALTAR = (25, 18); SOIL = [(i, j) for i in range(24, 29) for j in (24, 25)]; OAK = (26.7, 14.9)
GROUPS = {"inn": 1, "smithy": 1, "lamps1": 1, "mill": 2, "house_w": 2, "house_e": 2, "lamps2": 2}
# PROVISIONAL: px the top may jump between neighbouring views (sideways, up); finer = smoother and larger atlases
B = dict(step=1.5, rise=3)          # buildings; the oak and the trees move in coarser steps, their leaves hide it
C = dict(step=2, rise=4)          # the chapel: twice, nave and tower
T = dict(step=2.4, rise=5, sway=1.)
#            model, x, y, turn, args of the drawing, door (model px), chimney mouth, lights (x, y, z, radius)
OAK_HOUSES = {"inn": ("inn", 11.4, 9, -17, {}, (8, 34), (-32, -7, 74), ((-27, 24, 20, 30), (8, 38, 20, 36), (34, 24, 22, 26))),
          "smithy": ("smithy", 38.6, 28.6, 13, {}, (-28, 19), (23, -9, 70), ((-10, 22, 16, 20), (23, 4, 10, 48))),
          "mill": ("mill", 35.2, 6.9, 12, {}, (0, 22), None, ((0, 24, 30, 24),)),
          "chapel": ("chapel", 43.6, 7.2, 26, {}, (0, 47), None, ((0, 44, 30, 30), (24, 0, 18, 30))),
          "house_w": ("small", 6.6, 21.4, -31, {}, (8, 20), (-10, -5, 55), ((-8, 18, 14, 26),)),
          "house_e": ("small", 49, 16.2, 33, {}, (8, 20), (-10, -5, 55), ((-8, 18, 14, 26),)),
          "cottage": ("cottage", 9.6, 28.6, -25, {}, (0, 20), (16, -6, 58), ((-18, 20, 15, 24), (18, 20, 15, 24)))}
ALWAYS = ("chapel", "cottage")


def ground(x, y, d, p):
    """a model's point -> village px of the ground under it"""
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return x * 16 + p[0] * c - p[1] * s, y * 16 + (p[0] * s + p[1] * c) * ray.A


class Village:
    def __init__(v): v.specs, v.pieces, v.lamps, v.glows, v.smoke, v.places, v.names = {}, [], [], [], [], {}, {}; v.looks, v.seen = {}, []

    def look(v, key, model, x, y, d=0, g="", **k):
        """R105: only looked at (looks.py): it blocks nothing and the checks of build.py do not see it"""
        v.looks[key] = spec(model, d, k); v.seen.append(dict(solid=key, x=round(x * 16), y=round(y * 16), sort=-40, **({"group": g} if g else {})))

    def put(v, /, model, x, y, d=0, g="", until="", key="", sort=None, block=True, flat=False, **k):
        """k: spec's own fields, the rest go to the drawing"""
        own = {q: k.pop(q) for q in ("phases", "fps", "sway", "step", "rise", "part", "views", "like") if q in k}; sp = spec(model, d, k, **own); base = key or model
        for n in range(1, 99):      # one atlas a look
            name = base if n == 1 else f"{base}_{n}"
            if name not in v.specs or v.specs[name] == sp: break
        v.specs[name] = sp; e = dict(solid=name, x=round(x * 16), y=round(y * 16), sort=-40 if flat else sort, block=block and not flat and not until)
        if g: e["group"] = g
        if until: e["until"] = until
        v.pieces.append(e); return e

    def lamp(v, x, y, d=0, g=""): v.put("lamp", x, y, d, g); px, py = ground(x, y, d, LAMP_AT); v.lamps.append([round(px), round(py), LAMP_AT[2], 64, g])

    def fence(v, x, y, d, n, gap=(), g=""):
        """n spans from (x, y) on, turning a little as it goes"""
        for i in range(n):
            t = d + (i * 7 % 5 - 2) * 2; c, s = math.cos(math.radians(t)), math.sin(math.radians(t)) * ray.A
            if i not in gap: v.put("fence", x + c / 2, y + s / 2, round(t / 3) * 3, g, n=1 if i == n - 1 or i + 1 in gap else -1, broken=int(i % 4 == 2))
            x += c; y += s


def raise_houses(v, houses, always):
    """the houses with their stakes, doors, smoke, windows, the smith's fire and the chapel's tower"""
    P = v.put
    P("oak", *OAK, sway=.5, step=3, rise=7)
    for n, (m, x, y, d, k, door, mouth, lights) in houses.items():
        g = "" if n in always else n; P(m, x, y, d, g, key=n, **k, **(dict(part="nave", **C) if n == "chapel" else B)); px, py = ground(x, y, d, door); v.places[n] = (px / 16, py / 16)
        if g: w, h = {"inn": (44, 20), "smithy": (36, 16), "mill": (18, 18)}.get(n, (19, 14)); P("stakes", x, y, d, until=g, flat=True, key=f"stakes_{n}", W=w, DD=h)
        if mouth: px, py = ground(x, y, d, mouth); v.smoke.append([round(px), round(py), mouth[2], g])
        v.glows += [[*map(round, ground(x, y, d, q)), q[2], q[3], g] for q in lights]
    m, x, y, d = houses["smithy"][:4]; P("fire", x, y, d, "smithy", part="fire", phases=5, fps=7, like="smithy", block=False, key="smithy_fire")
    m, x, y, d = houses["chapel"][:4]; P("chapel", x, y, d, part="tower", like="chapel", key="tower")


def turn_sails(v, houses):
    m, x, y, d = houses["mill"][:4]; px, py = ground(x, y, d, HUB); v.specs["sails"] = spec("sails", d, phases=24, views=(1, 1), fps=6); return dict(solid="sails", frames=24, x=round(px), y=round(py), z=HUB[2], fps=6, group="mill")


def rest(v):
    """what every world has, village or not"""
    for i in range(10): v.specs[f"tree_{i}"] = spec("tree", args={"n": i}, **T)
    v.specs["stump"] = spec("stump"); v.specs["flame"] = spec("flame", phases=6, fps=8, views=(1, 1))
    for t in range(3): v.specs[f"altar_{t}"] = spec("altar", args={"tier": t}, step=1.5, rise=3)


def oak_village():
    v = Village(); P = v.put; raise_houses(v, OAK_HOUSES, ALWAYS); HOUSES = OAK_HOUSES
    # the square
    P("stall", 18.2, 21, -22, "lamps1", pal=0); P("stall", 35, 18, 21, pal=1); P("well", 21.4, 27.2, 6); P("notice", 20.6, 16, -15); P("bench", 31.6, 14.6, 26); P("bench", 21, 23.9, -24); P("bench", 45, 28.1, 12)
    P("crates", 37.4, 18.6, 18); P("sacks", 36.6, 16.9, 10); P("basket", 20.4, 22.2, p=HAY); P("basket", 33.4, 19.5, p=RED); P("barrels", 15.6, 21.4, 20, "lamps1"); P("sign", 29.7, 33.1, 8); P("pots", 23.6, 14.9, 10, block=False)
    P("cat", 36.6, 20.4, 20, phases=8, fps=4, block=False)
    # the garden's edge
    P("scare", 22.6, 25.4, 14); v.fence(23.6, 26.9, 3, 2); v.fence(27.4, 26.8, -5, 1); P("basket", 23, 24.6, p=LEAF)
    # the inn's yard
    P("table", 17.4, 13.8, 24, "inn"); P("barrels", 7.6, 11, -10, "inn"); P("logpile", 4.6, 7.4, 22); P("chop", 4.4, 10, 10); P("table", 18.4, 11.4, -32, "inn")
    v.fence(16.4, 4.6, -14, 3)
    # the mill
    P("sacks", 38, 8, -20, "mill"); P("bales", 31.8, 4, 12); P("hay", 28.9, 4.6); v.fence(25.4, 3.2, 14, 3); P("basket", 37, 8.7, p=HAY, g="mill")
    # the chapel's yard
    for i, (x, y, d, h) in enumerate(((47.3, 7, -10, 9), (48.8, 6.5, 12, 7), (47.7, 8.6, -4, 8), (49.2, 7.8, 16, 9))): P("grave", x, y, d, h=h)
    P("bench", 39.6, 15.8, -22); v.fence(45.4, 13.4, -20, 2); P("rocks", 47.2, 14, 0, seed=3)
    # the east house
    P("hive", 45, 19.6, 0, "house_e"); P("hive", 46.1, 20.4, 20, "house_e"); P("logpile", 50.6, 20.4, -24, "house_e")
    # the west house
    P("laundry", 9.9, 23.3, 14, "house_w", key="laundry_a", half=0, phases=8, fps=8); P("laundry", 9.9 + 1.5 * math.cos(math.radians(14)), 23.3 + 1.5 * math.sin(math.radians(14)) * ray.A, 14, "house_w", key="laundry_b", half=1, phases=8, fps=8); P("basket", 8.6, 24.4, p=CLOTH, g="house_w")
    # the farm
    P("cart", 16.2, 31, -15); P("bales", 4.8, 31.6, -18); P("pumpkins", 9.4, 33.6); P("pumpkins", 12.4, 34.4, 60); P("trough", 13.4, 32.6, -20); P("barrow", 15.6, 28.2, 32); v.fence(5.4, 34.6, -8, 3); v.fence(9.4, 35.3, 6, 3, gap=(1,))
    for i, (x, y, d, c) in enumerate(((8, 31.9, 20, 0), (10.2, 32.3, 160, 0), (11.6, 31.5, -40, 1), (6.9, 32.9, 200, 1))): P("hen", x, y, d, key=f"hen_{'abcd'[i]}", block=False, phases=4, fps=2, c=c)
    # the smith's yard and the pond
    P("anvil", 36.8, 32.2, 18, "smithy"); P("rack", 33.4, 29.4, -14, "smithy"); P("coal", 42.4, 29.6, 12, "smithy"); P("grind", 34.6, 32.6, 24, "smithy"); P("barrel_one", 42.6, 27.9, 0, "smithy"); P("logpile", 39.4, 34.2, -32)
    P("jetty", 41.7, 32.2, -80, flat=True, L=40); P("boat", 46.2, 31.8, -20, phases=8, fps=5, block=False); P("rocks", 43.2, 35, 0, seed=1); P("rocks", 49.6, 34.3, 20, seed=2)
    P("rocks", 22, 33.8, 0, seed=4); v.fence(19.4, 35.2, 10, 2); v.fence(31, 35.4, -12, 3)
    for x, y, d, g in ((23.4, 30.4, 0, ""), (28.8, 29.4, 0, ""), (36.9, 13.5, 180, ""), (13.4, 26, 0, "lamps1"), (37.6, 24.9, 0, "lamps1"), (15, 15.4, 180, "lamps1"), (7.6, 17.2, 180, "lamps2"), (44.4, 26.2, 0, "lamps2"), (21.6, 9.6, 0, "lamps2")): v.lamp(x, y, d, g)
    for i, (x, y, c) in enumerate(((20.8, 13, 1), (33, 11.8, 2), (2.8, 26.4, 1), (20.6, 31.6, 0), (51, 23.2, 1), (2, 16.4, 2), (40.6, 19.8, 1), (16.4, 25.6, 3), (2.4, 22.6, 0), (43.6, 17.6, 2))): P("bush", x, y, i * 40, v=c, seed=i, **({"bloom": PLUM} if i % 2 else {}))
    sails = turn_sails(v, HOUSES)
    # R105, for the 3D view: rock on the rises, steps up them, lights and flags from the oak, leaves on the walls, cattails
    v.look("bank_e", "bank", 40, 15, i=0, at_=(640, 240)); v.look("bank_w", "bank", 9, 16, i=1, at_=(144, 256)); v.look("stairs_e", "stairs", 40, 15, i=3, at_=(640, 240)); v.look("stairs_w", "stairs", 16, 14, i=4, at_=(256, 224))
    ox, oy = OAK; to = lambda x, y, z, z0=58: (z0, (x - ox) * 16, (y - oy) * 16 / ray.A, z)
    v.look("oaklight", "oaklight", ox, oy); v.look("garland_a", "garland", ox, oy, to=to(20.6, 16, 31), n=2, sag=7, seed=1); v.look("garland_b", "garland", ox, oy, to=to(35, 17.8, 40), n=4, sag=9, seed=2); v.look("garland_c", "garland", ox, oy, 0, "lamps1", to=to(18.6, 20.4, 38), n=4, sag=8, seed=4)
    for n, (m, x, y, d, *_) in HOUSES.items(): v.look(f"ivy_{n}", "ivy", x, y, d, "" if n in ALWAYS else n, of=m)
    v.look("reeds", "reeds", 46, 29, at_=(736, 464))
    v.looks.update({f"belfry_{i}": spec("belfry", TURN, {"stage": i}) for i in range(5)}, belfry_bell=spec("belfry_bell", TURN))       # R126: the game puts them up
    rest(v); return v, sails


# beds of plants: (x, y, what), 14 clumps each; WHEAT rows behind the oak
BEDS = [(20, 12.6, "daisy"), (34.4, 12.8, "cup"), (17.6, 27.6, "daisy"), (31.8, 29.4, "poppy"), (39.6, 21, "cup"), (8, 18.6, "daisy"), (2.8, 29, "poppy"), (14, 6.2, "blue"), (22.2, 11.2, "daisy"), (40, 10, "cup"), (49.6, 14, "daisy"), (42.6, 16, "poppy"), (41.6, 19.6, "daisy"), (48.6, 23, "blue"),
        (34.6, 34.6, "cup"), (25.4, 32, "poppy"), (18.4, 32.8, "daisy"), (3.2, 12.4, "cup"), (13.6, 19.4, "blue"), (42, 21.6, "cup"), (12.6, 24.6, "cup"), (28.8, 6, "daisy"), (21.4, 5.4, "blue"), (50.4, 27.6, "cup"), (6, 16, "poppy"), (29.6, 26.4, "daisy"), (24.2, 28.6, "blue"), (45.4, 22.4, "poppy")]
WHEAT = (21.8, 3.6); POND_AT = (45.8, 31.7)


def plants(free):
    """-> [(picture, x px, y px)]; free(x px, y px): open grass"""
    rng = random.Random(12); out = []
    for x, y, k in BEDS:
        for _ in range(15): a, q = rng.random() * 6.28, rng.random() ** .6; out.append((rng.choice([k, k, k + "_big", "grass_a", "grass_b"]), x + math.cos(a) * q * 1.9, y + math.sin(a) * q * .9))
    out += [("wheat", WHEAT[0] + k % 7 * .72 + k // 7 * .35, WHEAT[1] + k // 7 * .72) for k in range(28)]
    out += [("grass_a", POND_AT[0] + math.cos(k / 34 * 6.28) * 5.3 - math.sin(k / 34 * 6.28) * .9, POND_AT[1] + math.sin(k / 34 * 6.28) * 3.2 - math.cos(k / 34 * 6.28) * 1.6) for k in range(34)]
    out += [(rng.choice(["grass_a", "grass_b", "grass_b", "cap", "leaves"]), rng.uniform(1, SIZE[0] - 1), rng.uniform(1, SIZE[1] - .4)) for _ in range(150)]
    # R105: at the houses' feet, in drifts along the roads, under the trees' edge
    for k, (n, (m, x, y, d, _, door, *_)) in enumerate(HOUSES.items()):
        w, dd = {"inn": (44, 27), "smithy": (40, 24), "mill": (17, 25), "chapel": (22, 46), "cottage": (30, 25)}.get(m, (20, 23)); kinds = ("poppy", "cup", "daisy", "blue")
        for q in range(12): u = rng.uniform(-w, w); u += 0 if abs(u - door[0]) > 13 else 26 if u > door[0] else -26; px, py = ground(x, y, d, (u, dd + rng.uniform(-2, 5))); out.append((rng.choice([kinds[k % 4], kinds[k % 4], kinds[(k + 1) % 4], "grass_a", "grass_b"]), px / 16, py / 16))
    for k, (pts, w) in enumerate(ROADS):
        c = curve(pts) / 16
        for a, b in zip(c[2:-2:3], c[3:-1:3]):
            v = (b - a) / max(1e-6, float(np.hypot(*(b - a)))); side = rng.choice((-1, 1)); kind = ("cup", "daisy", "blue", "poppy", "daisy")[(k + int(a[0] / 7)) % 5]
            if rng.random() < .62:
                for _ in range(5): o = side * (w / 32 + .45 + rng.random() * .8); t = rng.uniform(-.8, .8); out.append((rng.choice([kind, kind, "grass_a", "grass_b", "grass_b"]), a[0] - v[1] * o + v[0] * t, a[1] + v[0] * o * .8 + v[1] * t))
    return [(n, round(x * 16), round(y * 16)) for n, x, y in out if free(x * 16, y * 16)]


# the people (R92): door cell from their house, spots by day, the evening's by the altar; ways are found by build.py
FOLK = [("farmer", "", "cottage", [(19, 29), (13, 30), (17, 24)], (23, 22)), ("innkeeper", "inn", "inn", [(12, 12), (16, 12), (9, 12)], (24, 22)),
        ("smith", "smithy", "smithy", [(36, 33), (38, 32), (35, 30)], (29, 21)), ("miller", "mill", "mill", [(33, 9), (37, 10), (34, 11)], (30, 20))]
WOOD = (26.5, 18.6, 23, 14.6)     # the clearing: no trees in this ellipse; and how far apart they stand
THICK = 3.3
PLACES = dict(well=(21.4, 28.3), notice=(20.9, 17.1)); ANCHOR = (46, 32)        # where the water cell that tells the village is looked for
SLOTS = [(-54, 8), (54, 8), (0, -34), (-36, 44), (36, 44), (-54, -26), (54, -26), (-80, 24), (80, 24)]
HOUSES = OAK_HOUSES; village = oak_village
if which.NEAR:
    import near  # noqa: E402
    from near import ALWAYS, ANCHOR, BEDS, FOLK, HOUSES, PLACES, POND_AT, THICK, WHEAT, WOOD  # noqa: E402, F811
    village = near.village
