"""The build sheet (build_f01.png, 256x432): stone walls, doors, floor pieces.

Every tile is cut out of stonework that runs on over 3 x 2 tiles (walls) or 4 x 4 (floors), the phase, so no stone ends at a tile's edge and a
wide floor does not show its tiles. Drawn here in the village's stone and wood colours (its chapel and chimneys: a light top, the front a step
darker, a darker plinth under a ledge; since the quality pass 1211 the top a step darker with shaded caps); nothing generated.
  y 0..95     wall tops: 16 masks across (N 1, E 2, S 4, W 8 = a built neighbour), 6 phases down (x % 3 + 3 * (y % 2))
  y 96..111   inner corner dots NE, NW, SE, SW
  y 112..127  the open door's top by mask (see-through between the jambs; a shut door shows the wall's top)
  y 128..151  faces 16x24: lone, left end, middle, right end, 3 phases each
  y 152..175  the door's faces: closed x 4 kinds, open x 4 kinds (see-through between the jambs)
  y 176..431  floor pieces: 16 masks across (a neighbour that carries the paving on), 16 phases down (x % 4 + 4 * (y % 4))
"""
import random
from PIL import Image
from kit import OUTL, ST, WD, rgb, save, solid

T = 16
PW, PH = 48, 32            # how far the walls' stonework runs before it repeats
FP = 4                     # the floor's, in tiles each way
N, E, S, W = 1, 2, 4, 8
FLOORS_Y = 176
SHADE = OUTL + (96,)       # the doorway's shadow on whatever lies under it
MOSS = [rgb("584d23"), rgb("6d5924")]


class Stone:
    """A torus of stonework (a colour per pixel), drawn stone by stone on its joints."""

    def __init__(self, w, h, joint):
        self.w, self.h, self.joint = w, h, joint
        self.px = [[joint] * w for _ in range(h)]
        self.is_joint = [[True] * w for _ in range(h)]

    def put(self, x, y, c):
        self.px[y % self.h][x % self.w] = c

    def at(self, x, y):
        return self.px[y % self.h][x % self.w]

    def joint_at(self, x, y):
        return self.is_joint[y % self.h][x % self.w]

    def stone(self, x0, y0, w, h, base, rng, light, dark):
        """One stone of w x h: `base`, its top and left edge lit, its bottom right corner in shade, a nick or two."""
        for y in range(h):
            for x in range(w):
                self.put(x0 + x, y0 + y, base)
                self.is_joint[(y0 + y) % self.h][(x0 + x) % self.w] = False
        for x in range(rng.randint(max(w - 4, 2), w - 1)):
            self.put(x0 + x, y0, light)
        for y in range(1, h - 1):
            if rng.random() < 0.6:
                self.put(x0, y0 + y, light)
        for x in range(w - rng.randint(2, max(w // 2, 2)), w):
            self.put(x0 + x, y0 + h - 1, dark)
        if h > 3 and rng.random() < 0.7:
            self.put(x0 + w - 1, y0 + h - 2, dark)
        if w * h > 30:
            for _ in range(rng.randint(1, 3)):
                x, y = rng.randint(1, w - 3), rng.randint(1, h - 2)
                c = rng.choice((light, dark))
                self.put(x0 + x, y0 + y, c)
                self.put(x0 + x + 1, y0 + y, c)

    def course(self, y, h, xs, rng, tones):
        """A row of stones h - 1 high (the joint under it) split at xs; tones(rng) -> base, light, dark."""
        for i, x in enumerate(xs):
            w = (xs[(i + 1) % len(xs)] - x) % self.w
            base, light, dark = tones(rng)
            self.stone(x, y, w - 1, h - 1, base, rng, light, dark)


# Quality pass 1211 (art review #3): the caps were a flat pale tan (luma ~155 on screen), brighter than the chapel and without texture at
# 1x. Now about 125 on screen: each slab its own base of three (CAPS), lit on its north and west edge (CAP_LIGHT), in shade on its south and
# east edge and in a few pits (CAP_DARK), the joints a step under that (CAP_JOINT).
CAPS = [rgb("94806a"), rgb("9b866e"), rgb("8a7764")]   # luma 131, 138, 123
CAP_LIGHT = rgb("a99278")                               # 150, between the north star's #a08973 and #c7a482
CAP_DARK = rgb("7a6754")                                # 107
CAP_JOINT = rgb("5f4f45")                               # 84
TOP = CAPS[0]
CAP_SHADE = WD[2]          # the warm line under the caps' south lip (the shadow of the overhang)
TUFT = [rgb("846b2a"), rgb("6d5924"), rgb("948134")]


def top_stones():
    """Cap slabs, big and flat, three steps each (lit north and west edge, base, shaded south and east edge and clusters), the joints darker."""
    rng = random.Random(11)
    s = Stone(PW, PH, CAP_JOINT)
    for k, (x, y, w, h) in enumerate(((0, 0, 14, 15), (15, 0, 17, 10), (33, 0, 14, 15), (15, 11, 8, 20), (24, 11, 8, 10), (0, 16, 14, 15),
                                      (24, 22, 23, 9), (33, 16, 14, 5))):
        base = CAPS[(k * 2 + k // 3) % 3]
        for yy in range(h):
            for xx in range(w):
                s.put(x + xx, y + yy, base)
                s.is_joint[(y + yy) % PH][(x + xx) % PW] = False
        for xx in range(rng.randint(w - 5, w - 1)):    # the slab's lit edge, worn away at its east end
            s.put(x + xx, y, CAP_LIGHT)
        for yy in range(1, rng.randint(h - 4, h - 1)):
            s.put(x, y + yy, CAP_LIGHT if yy % 6 else base)
        for xx in range(rng.randint(2, 4), w):         # its shaded south edge and east side
            s.put(x + xx, y + h - 1, CAP_DARK)
        for yy in range(rng.randint(1, 3), h):
            s.put(x + w - 1, y + yy, CAP_DARK)
        for _ in range(1 + w * h // 60):              # pits: a short dark nick, lit on its lower lip
            xx, yy = rng.randint(2, w - 4), rng.randint(2, h - 3)
            n = rng.randint(1, 3)
            for i in range(n):
                s.put(x + xx + i, y + yy, CAP_DARK)
            s.put(x + xx + rng.randrange(n), y + yy + 1, CAP_LIGHT)
    for x, y in ((14, 6), (14, 7), (13, 15), (14, 15), (15, 15), (32, 12), (32, 13), (31, 21), (32, 21), (40, 31), (41, 31), (23, 26)):
        s.put(x, y, rng.choice(TUFT))              # grass in the joints
    return s


# The front is a step under the floor's stones: inside a house the north wall's front stands right above the floor, and in the same stones the two
# ran into each other at 1x. Its joints and its plinth lie between the north star's darkest stones.
FRONT_JOINT = rgb("413334")
PLINTH, PLINTH_DARK = rgb("5f504e"), rgb("4a3c3c")


def face_stones():
    rng = random.Random(5)
    s = Stone(PW, 24, FRONT_JOINT)
    for y, h, xs in ((1, 4, [0, 9, 17, 28, 37]), (5, 5, [4, 14, 23, 33, 43]), (10, 4, [0, 8, 19, 29, 39])):
        s.course(y, h, xs, rng, lambda r: (ST[2], ST[3], ST[1]) if r.random() < 0.8 else (ST[3], ST[4], ST[2]))
    for x in range(PW):
        s.put(x, 14, ST[4] if x in (6, 7, 8, 21, 22, 34, 35, 36, 37) else ST[3])  # the plinth's ledge
        s.put(x, 15, FRONT_JOINT)
        s.put(x, 23, OUTL)
    for y, h, xs in ((16, 4, [3, 13, 26, 38]), (20, 4, [8, 20, 32, 45])):
        s.course(y, h, xs, rng, lambda r: (PLINTH, ST[2], PLINTH_DARK))
    for x in range(PW):
        s.put(x, 23, OUTL)
    return s


def flags(cells, rng):
    """Slabs of 2..4 x 2..4 cells that fill a cells x cells torus, no two big ones alike side by side: [(x, y, w, h)]."""
    sizes = [(3, 3), (3, 2), (2, 3), (2, 2), (4, 2), (2, 4), (4, 3), (3, 4)]
    free = [[True] * cells for _ in range(cells)]
    out = []

    def fits(x, y, w, h):
        return all(free[(y + j) % cells][(x + i) % cells] for j in range(h) for i in range(w))

    def mark(x, y, w, h, v):
        for j in range(h):
            for i in range(w):
                free[(y + j) % cells][(x + i) % cells] = v

    def fill(budget):
        if budget[0] <= 0:
            return False
        budget[0] -= 1
        at = next(((x, y) for y in range(cells) for x in range(cells) if free[y][x]), None)
        if at is None:
            return True
        order = sizes[:]
        rng.shuffle(order)
        for w, h in order:
            if fits(*at, w, h):
                mark(*at, w, h, False)
                out.append((*at, w, h))
                if fill(budget):
                    return True
                out.pop()
                mark(*at, w, h, True)
        return False

    while True:
        if fill([4000]):
            return out
        out.clear()
        free = [[True] * cells for _ in range(cells)]


def floor_stones():
    """Flagstones of 7..15 px over 64 x 64, earth and a little moss in the joints; some slabs a step darker."""
    rng = random.Random(23)
    s = Stone(FP * T, FP * T, ST[1])
    for x, y, w, h in flags(FP * 4, rng):
        base, light, dark = (ST[3], ST[4], ST[2]) if rng.random() < 0.8 else (ST[2], ST[3], ST[1])
        s.stone(x * 4, y * 4, w * 4 - 1, h * 4 - 1, base, rng, light, dark)
    for _ in range(110):
        x, y = rng.randrange(s.w), rng.randrange(s.h)
        if s.joint_at(x, y):
            s.put(x, y, rng.choice(MOSS))
    return s


def cut(stones, px, py, h=T):
    im = Image.new("RGBA", (T, h))
    for y in range(h):
        for x in range(T):
            im.putpixel((x, y), solid(stones.at(px * T + x, py * T + y)))
    return im


def top_tile(stones, mask, px, py):
    im = cut(stones, px, py)
    joint = lambda x, y: stones.joint_at(px * T + x, py * T + y)
    # the rim: the open sides' edge stones catch the light (north, west, the south lip over the face), the east side is in shade
    for i in range(T):
        if not mask & W:
            im.putpixel((1, i), solid(TOP if joint(1, i) else CAP_LIGHT))
        if not mask & E:
            im.putpixel((T - 2, i), solid(CAP_JOINT if joint(T - 3, i) else CAP_DARK))
    for i in range(T):
        if not mask & N:
            im.putpixel((i, 1), solid(TOP if joint(i, 3) else CAP_LIGHT))
        if not mask & S:
            # the south lip: its lit edge, its top, and under it 1 px of warm shade over the face (quality pass 1211)
            j = joint(i, 11)
            im.putpixel((i, T - 3), solid(CAP_LIGHT if not j else TOP))
            im.putpixel((i, T - 2), solid(CAPS[1] if not j else CAPS[0]))
            im.putpixel((i, T - 1), solid(CAP_SHADE))
    for i in range(T):
        if not mask & N:
            im.putpixel((i, 0), solid(OUTL))
        if not mask & W:
            im.putpixel((0, i), solid(OUTL))
        if not mask & E:
            im.putpixel((T - 1, i), solid(OUTL))
    return im


def floor_tile(stones, mask, px, py):
    im = cut(stones, px, py)
    # an open side ends in the slabs' own edge: a dark earth line, broken at the joints; the corners are worn off
    for i in range(T):
        for side, at, inner, c in ((N, (i, 0), (i, 1), ST[1]), (W, (0, i), (1, i), ST[1]), (E, (T - 1, i), (T - 2, i), WD[0]),
                                   (S, (i, T - 1), (i, T - 2), WD[0])):
            if not mask & side:
                im.putpixel(at, (0, 0, 0, 0) if stones.joint_at(px * T + inner[0], py * T + inner[1]) else solid(c))
    for a, b, (x, y), (dx, dy) in ((N, W, (0, 0), (1, 1)), (N, E, (T - 1, 0), (-1, 1)), (S, W, (0, T - 1), (1, -1)), (S, E, (T - 1, T - 1), (-1, -1))):
        if not mask & a and not mask & b:
            for ox, oy in ((0, 0), (1, 0), (0, 1)):
                im.putpixel((x + dx * ox, y + dy * oy), (0, 0, 0, 0))
            im.putpixel((x + dx, y + dy), solid(ST[1]))
    return im


def ends(im, left, right):
    for y in range(im.height):
        if left:
            im.putpixel((0, y), solid(OUTL))
        if right:
            im.putpixel((T - 1, y), solid(OUTL))
    return im


def face_tile(stones, left, right, phase):
    im = cut(stones, phase, 0, 24)
    if right:
        for y in range(1, 23):
            im.putpixel((T - 2, y), solid(ST[1] if y < 14 else PLINTH_DARK))
    return ends(im, left, right)


# The door: planks with two iron straps and a ring under a low stone arch, like the chapel's. L M N G D = stone from light to
# dark, O the outline, a..f = wood from dark to light, r s = the iron straps, R the ring, . = see-through, : = the doorway's shadow,
# # its deep shadow under the lintel, ; its pale shadow (all three see-through for the game: alpha under 128).
# Quality pass 1211 (art review #3: the open door read as a thin slit): the open leaf is the shut door's leaf swung in on its left hinge,
# 4 px wide with its straps and ring and its far edge higher (it stands back into the room), the jambs 1 px (the walls beside carry the
# mass) so the doorway is 8 px, dark under the lintel.
DEEP, PALE = OUTL + (120,), OUTL + (52,)
DOOR_COL = {"O": OUTL, "L": ST[5], "M": ST[4], "N": ST[3], "G": ST[2], "D": FRONT_JOINT, "a": WD[0], "b": WD[1], "c": WD[2], "d": WD[3], "e": WD[4],
            "f": WD[5], "r": ST[2], "s": ST[1], "R": ST[5]}
DOOR_CLOSED = """
DDDDDDDDDDDDDDDD
NGMLLMLLLLMLLMGN
GMLLMOOOOOOMLLMG
NMLOOabbabbOOLMN
MLOabcabccabbOLM
LLObcdbcccbcbOLL
LMObcdbcccbcbOLM
MNObcdbcdcbcbOMN
GGOrrrrrrrrrsOGG
LLObcccbccbcbOLL
LLObcdbcccbcbOLM
LMObcdbccbOObOLN
MNObcdbccORROOMN
GGObccbccbOObOGG
LLObcdbcccbcbOLL
LLObcdbcccbcbOLM
MNOrrrrrrrrrsOMN
GGObcdbcccbcbOGG
LLObcdbccdbcbOLL
LMObcdbcccbcbOLM
MNObccbcccbcbOMN
GGOaaaaaaaaaaOGG
NNLLMLLLLMLLLMNN
OOOOOOOOOOOOOOOO
"""
DOOR_OPEN = """
MO###O########OM
LO#OOO########ON
LOacdO########OL
MOacdO########ON
GOacdO########OG
LOacdO########OL
LOacrO########OM
MOardO::::::::ON
GOacdO::::::::OG
LOacdO::::::::OL
LOacdO::::::::OM
LOacRO::::::::ON
MOacdO::::::::ON
GOacdO::::::::OG
LOacdO::::::::OL
LOacrO:;;;;;;:OM
MOardO:;;;;;;:ON
GOacdO:;;;;;;:OG
LOacdO:;;;;;;:OL
LOacdO:;;;;;;:OM
MOaOO::;;;;;;:ON
GOa:::.......:OG
NO:::.........ON
OO............OO
"""


def art(text):
    rows = text.strip("\n").split("\n")
    im = Image.new("RGBA", (T, len(rows)))
    for y, row in enumerate(rows):
        assert len(row) == T, (y, row, len(row))
        for x, ch in enumerate(row):
            if ch in ":#;":
                im.putpixel((x, y), {":": SHADE, "#": DEEP, ";": PALE}[ch])
            elif ch != ".":
                im.putpixel((x, y), solid(DOOR_COL[ch]))
    return im


def open_door_top(stones, mask):
    """The open door's tile from above: the wall's end stones on both sides and between them nothing but the doorway's shadow (the stone over
    it is left out, so whoever walks through and the floor under them are seen). A shut door's top is the wall's own.
    Quality pass 1211 (the open door read as a slit): the jambs 1 px (the walls beside carry the mass), the leaf swung in on its left hinge
    shows its top edge (2 px of wood from the front back to row 8), and the doorway's floor lies in shadow."""
    im = Image.new("RGBA", (T, T))
    base = top_tile(stones, mask | S, 1, 0)
    for y in range(T):
        for x in range(T):
            if x < 1 or x > T - 2:
                im.putpixel((x, y), base.getpixel((x, y)))
            elif x in (1, T - 2):
                im.putpixel((x, y), solid(OUTL))
            elif x < 4 and y >= 8:
                im.putpixel((x, y), solid(WD[4] if x == 2 else WD[2]))
            elif x < 5 and y >= 7:
                im.putpixel((x, y), solid(OUTL))
            elif x < 7 or x == T - 3 or y > 11:
                im.putpixel((x, y), SHADE)
            else:
                im.putpixel((x, y), PALE)
    if mask & N:
        for x in range(2, T - 2):          # a wall right behind the doorway: its foot is dark
            im.putpixel((x, 0), solid(OUTL))
            im.putpixel((x, 1), SHADE)
    return im


def build():
    sheet = Image.new("RGBA", (256, 432))
    tops, floors, faces = top_stones(), floor_stones(), face_stones()
    for mask in range(16):
        for ph in range(6):
            sheet.paste(top_tile(tops, mask, ph % 3, ph // 3), (mask * T, ph * T))
        for ph in range(FP * FP):
            sheet.paste(floor_tile(floors, mask, ph % FP, ph // FP), (mask * T, FLOORS_Y + ph * T))
        sheet.paste(open_door_top(tops, mask), (mask * T, 112))
    for i, at in enumerate(((T - 1, 0), (0, 0), (T - 1, T - 1), (0, T - 1))):
        sheet.putpixel((i * T + at[0], 96 + at[1]), solid(OUTL))
    for kind, (left, right) in enumerate(((True, True), (True, False), (False, False), (False, True))):
        for ph in range(3):
            sheet.paste(face_tile(faces, left, right, ph), ((kind * 3 + ph) * T, 128))
        sheet.paste(ends(art(DOOR_CLOSED), left, right), (kind * T, 152))
        sheet.paste(ends(art(DOOR_OPEN), left, right), ((4 + kind) * T, 152))
    save(sheet, "build_f01.png")
