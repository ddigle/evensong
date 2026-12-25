"""The village whose houses stand round the square (R106): the oak village's models, its oak, altar and garden where they were, everything else
drawn in till it is seen from the altar. Worlds made with the oak village keep it: another layout is another village (Village.Kind.NEAR).
Read by ground.py (what the floor is) and layout.py (what stands on it) when build.py and mesh3d.py run with --near. Places in cells."""
import math
from kit import CLOTH, HAY, LEAF, PLUM, RED

# ---- the floor (ground.py says what each is)
ROADS = [([(26.5, 38), (26.7, 34.6), (29.6, 30.6), (30.6, 26.6), (28.8, 21.6)], 24), ([(-4, 20.4), (3, 21), (8.4, 22.6), (14.4, 22.8), (20, 21.2)], 20), ([(56, 24.4), (48, 24.2), (42.4, 22.8), (36.6, 21.6), (30, 20.4)], 20),
         ([(30.4, 18.6), (32.8, 17.9), (34.3, 16.9), (34.7, 15.3)], 17), ([(23, 19.2), (20.6, 18.6), (18.9, 17.4), (18.4, 15.4)], 19), ([(18.4, 15.7), (15, 15.6), (12.4, 14.9)], 10),
         ([(21.6, 22), (19.2, 24.8), (18.2, 27.6), (17, 29.4)], 14), ([(30.4, 24.8), (32.6, 26.8), (34.4, 28)], 15)]
CLIMB = (3, 4)
YARDS = [(15.8, 29.4, 3.6, 1.4, -14), (34.6, 28.2, 3.7, 1.5, 12), (17.6, 15.5, 3.4, .9, -8), (26.4, 19.1, 9, 4.7, -10), (12.8, 21.2, 2.2, 1.1, 0), (35, 15.5, 2.1, .9, 14)]
UP = (2, 5)
SQUARE = (26.5, 19.4, 7.7, 4.15, -8)
POND = [(21.8, 33.2, 3.3, 1.7, -10), (19, 33.8, 2.4, 1.3, -20)]
RISES = [(39.6, 10.2, 11.4, 6.5, 4), (14.6, 10.5, 11.2, 6.4, -4)]
REEDS = (15, 29.5, 26, 35.6)
GROUND = ("bank_e", "bank_w", "stairs_e", "stairs_w", "reeds")        # looks.py's that are cut to this ground

# ---- what stands on it
#            model, x, y, turn, args, door (model px), chimney mouth, lights: as layout.OAK_HOUSES. The mill stays turned as there (Solids3D.SAILS_TURN)
HOUSES = {"inn": ("inn", 16.8, 13.8, -18, {}, (8, 34), (-32, -7, 74), ((-27, 24, 20, 30), (8, 38, 20, 36), (34, 24, 22, 26))),
          "smithy": ("smithy", 35.8, 25.8, 22, {}, (-28, 19), (23, -9, 70), ((-10, 22, 16, 20), (23, 4, 10, 48))),
          "mill": ("mill", 12.6, 19.8, 12, {}, (0, 22), None, ((0, 24, 30, 24),)),
          "chapel": ("chapel", 36.3, 13.7, 28, {}, (0, 47), None, ((0, 44, 30, 30), (24, 0, 18, 30))),
          "house_w": ("small", 20.6, 28.3, -24, {}, (8, 20), (-10, -5, 55), ((-8, 18, 14, 26),)),
          "house_e": ("small", 40.4, 20, 36, {}, (8, 20), (-10, -5, 55), ((-8, 18, 14, 26),)),
          "cottage": ("cottage", 15.5, 26, -28, {}, (0, 20), (16, -6, 58), ((-18, 20, 15, 24), (18, 20, 15, 24)))}
ALWAYS = ("chapel", "cottage"); WOOD = (26.5, 19.4, 19.6, 11.8); THICK = 4.1; POND_AT = (20.8, 33); ANCHOR = (21, 33); PLACES = dict(well=(21.2, 26.5), notice=(22, 18.5))

BEDS = [(21, 13.6, "daisy"), (32.4, 14.2, "cup"), (23, 28.2, "daisy"), (32.6, 24, "poppy"), (38.6, 19.6, "cup"), (8.6, 16.2, "daisy"), (9.6, 25, "poppy"), (14, 15.8, "blue"), (22, 11, "daisy"), (41.8, 11, "cup"), (43.6, 16.4, "daisy"), (37, 17.6, "poppy"), (42.6, 25.4, "blue"),
        (33.6, 31.4, "cup"), (25.2, 32.8, "poppy"), (12.6, 31.4, "daisy"), (6.6, 13.2, "cup"), (17.6, 17.6, "blue"), (39.4, 24, "cup"), (17, 23.8, "cup"), (30.4, 8.4, "daisy"), (24.6, 7.4, "blue"), (40.8, 30.2, "cup"), (19.8, 9.6, "poppy"), (32.6, 28.8, "daisy"), (24.6, 29.6, "blue"), (45.2, 20.2, "poppy")]
WHEAT = (5, 25.4)
FOLK = [("farmer", "", "cottage", [(16, 28), (13, 29), (18, 26)], (23, 22)), ("innkeeper", "inn", "inn", [(18, 16), (22, 20), (20, 18)], (24, 22)),
        ("smith", "smithy", "smithy", [(35, 29), (37, 30), (33, 28)], (29, 21)), ("miller", "mill", "mill", [(14, 21), (10, 21), (16, 22)], (30, 20))]


def village():
    from layout import OAK, Village, raise_houses, rest, turn_sails
    import ray
    v = Village(); P = v.put; raise_houses(v, HOUSES, ALWAYS); cos, sin = (lambda d: math.cos(math.radians(d))), (lambda d: math.sin(math.radians(d)) * ray.A)
    # the square
    P("stall", 18.4, 20.4, -22, "lamps1", pal=0); P("stall", 35.2, 19, 21, pal=1); P("well", 21.2, 25.4, 6); P("notice", 21.8, 17.4, -15); P("bench", 30.8, 16.6, 26); P("bench", 22.6, 23.6, -24)
    P("crates", 37.1, 20.5, 18); P("sacks", 37, 18, 10); P("basket", 20.6, 21.6, p=HAY); P("basket", 33.6, 20.4, p=RED); P("barrels", 16.6, 19, 20, "lamps1"); P("sign", 29.6, 33.4, 8); P("pots", 23.6, 14.9, 10, block=False)
    P("cat", 36.8, 21.2, 20, phases=8, fps=4, block=False)
    # the garden's edge
    P("scare", 23, 25.8, 14); v.fence(23.6, 26.9, 3, 2); v.fence(27.2, 26.8, -5, 1); P("basket", 23, 24.7, p=LEAF)
    # the inn's yard and the west house
    P("table", 20.8, 14.3, 24, "inn"); P("barrels", 13.2, 14, -10, "inn"); P("logpile", 10.6, 12.6, 22); P("chop", 9.4, 14.2, 10); v.fence(12, 9.8, -10, 3)
    P("laundry", 22.9, 28.8, 14, "house_w", key="laundry_a", half=0, phases=8, fps=8); P("laundry", 22.9 + 1.5 * cos(14), 28.8 + 1.5 * sin(14), 14, "house_w", key="laundry_b", half=1, phases=8, fps=8); P("basket", 23.6, 30.4, p=CLOTH, g="house_w")
    # the mill
    P("sacks", 14.4, 20.9, -20, "mill"); P("basket", 10.6, 21.2, p=HAY, g="mill"); P("bales", 9.2, 19.4, 12); P("hay", 7.4, 18.6)
    # the chapel's yard
    for i, (x, y, d, h) in enumerate(((39.8, 13.2, -10, 9), (41.4, 12.6, 12, 7), (40.2, 14.8, -4, 8), (42, 14.2, 16, 9))): P("grave", x, y, d, h=h)
    P("bench", 32.4, 13.4, -22); v.fence(42.6, 12, -20, 2); P("rocks", 44.4, 10.6, 0, seed=3)
    # the east house
    P("hive", 42.4, 21, 0, "house_e"); P("hive", 43.4, 21.7, 20, "house_e"); P("logpile", 42.5, 19, -24, "house_e")
    # the farm
    P("cart", 11.8, 28.4, -15); P("bales", 12, 25.2, -18); P("pumpkins", 13.4, 30.8); P("pumpkins", 11, 30.2, 60); P("trough", 16.4, 31.2, -20); P("barrow", 17.9, 25, 32); v.fence(9.4, 31.6, -8, 3)
    for i, (x, y, d, c) in enumerate(((14.4, 29, 20, 0), (15.8, 29.8, 160, 0), (17, 28.8, -40, 1), (13.4, 29.8, 200, 1))): P("hen", x, y, d, key=f"hen_{'abcd'[i]}", block=False, phases=4, fps=2, c=c)
    # the smith's yard and the pond
    P("anvil", 33.6, 28.7, 18, "smithy"); P("rack", 32.5, 24.3, -14, "smithy"); P("coal", 39.6, 26.9, 12, "smithy"); P("grind", 36, 29.7, 24, "smithy"); P("barrel_one", 39.4, 25, 0, "smithy"); P("logpile", 38.6, 29.5, -32)
    P("jetty", 25.7, 32.4, 80, flat=True, L=40); P("boat", 20.6, 33, -20, phases=8, fps=5, block=False); P("rocks", 16.4, 32.8, 0, seed=1); P("rocks", 23.2, 35.5, 20, seed=2)
    P("rocks", 32.4, 33.6, 0, seed=4); v.fence(31.4, 34.6, -12, 3); P("bench", 26.9, 30.3, 12)
    for x, y, d, g in ((27.6, 28.4, 0, ""), (32.2, 22.7, 0, ""), (32.4, 16.6, 180, ""), (17, 23.9, 0, "lamps1"), (35, 22.9, 0, "lamps1"), (23.8, 16.8, 180, "lamps1"), (8.6, 21, 180, "lamps2"), (41.4, 24.6, 0, "lamps2"), (18.7, 30.6, 0, "lamps2")): v.lamp(x, y, d, g)
    for i, (x, y, c) in enumerate(((21.4, 11.2, 1), (31.8, 11.2, 2), (6.6, 24.2, 1), (32.6, 31.6, 0), (45.4, 20.6, 1), (8, 16.8, 2), (39, 17.4, 1), (10.4, 24.2, 3), (43, 27.4, 0), (24, 10, 2))): P("bush", x, y, i * 40, v=c, seed=i, **({"bloom": PLUM} if i % 2 else {}))
    sails = turn_sails(v, HOUSES)
    for k, i, x, y in (("bank_e", 0, 40, 16), ("bank_w", 1, 14, 16)): v.look(k, "bank", x, y, i=i, at_=(x * 16, y * 16))
    for k, i, x, y in (("stairs_e", 3, 34, 17), ("stairs_w", 4, 20, 17)): v.look(k, "stairs", x, y, i=i, at_=(x * 16, y * 16))
    ox, oy = OAK; to = lambda x, y, z, z0=58: (z0, (x - ox) * 16, (y - oy) * 16 / ray.A, z)
    v.look("oaklight", "oaklight", ox, oy); v.look("garland_a", "garland", ox, oy, to=to(21.8, 17.4, 31), n=2, sag=7, seed=1); v.look("garland_b", "garland", ox, oy, to=to(35.2, 18.8, 40), n=4, sag=9, seed=2); v.look("garland_c", "garland", ox, oy, 0, "lamps1", to=to(18.8, 19.8, 38), n=4, sag=8, seed=4)
    for n, (m, x, y, d, *_) in HOUSES.items(): v.look(f"ivy_{n}", "ivy", x, y, d, "" if n in ALWAYS else n, of=m)
    v.look("reeds", "reeds", 20, 33, at_=(320, 528)); rest(v); return v, sails
