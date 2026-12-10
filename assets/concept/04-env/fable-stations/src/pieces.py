"""The build sheet (build_f01.png, 256x288): stone walls, doors, floor pieces.

Every tile is cut out of stonework that runs on over 3 x 2 tiles (the phase), so a long wall or a wide floor repeats every 48 px across and
32 px down and no stone ends at a tile's edge. Drawn here in the village's stone and wood colours (its chapel and chimneys: a light top, the
front a step darker, a darker plinth under a ledge); nothing generated.
  y 0..95     wall tops: 16 masks across (N 1, E 2, S 4, W 8 = a built neighbour), 6 phases down (x % 3 + 3 * (y % 2))
  y 96..191   floor pieces: 16 masks across (a neighbour that carries the paving on), 6 phases down
  y 192..207  inner corner dots NE, NW, SE, SW
  y 208..223  the closed door's top by mask, y 224..239 the open door's (see-through between the jambs)
  y 240..263  faces 16x24: lone, left end, middle, right end, 3 phases each
  y 264..287  the door's faces: closed x 4 kinds, open x 4 kinds (see-through between the jambs)
"""
import random
from PIL import Image
from kit import OUTL, ST, WD, rgb, save, solid

T = 16
PW, PH = 48, 32
N, E, S, W = 1, 2, 4, 8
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


TOP = rgb("b6987b")        # the cap stones' flat: between the north star's two lightest stones
TOPS = [TOP, rgb("bd9e7f"), rgb("ad9077"), TOP, rgb("bd9e7f"), TOP, rgb("ad9077"), TOP]  # slab by slab
TUFT = [rgb("846b2a"), rgb("6d5924"), rgb("948134")]


def top_stones():
    """Cap slabs, big and flat (joints a shade darker, no lit edges), so the top reads as a top and not as more of the front."""
    rng = random.Random(11)
    s = Stone(PW, PH, ST[4])
    for k, (x, y, w, h) in enumerate(((0, 0, 14, 15), (15, 0, 17, 10), (33, 0, 14, 15), (15, 11, 8, 20), (24, 11, 8, 10), (0, 16, 14, 15),
                                      (24, 22, 23, 9), (33, 16, 14, 5))):
        for yy in range(h):
            for xx in range(w):
                s.put(x + xx, y + yy, TOPS[k])
                s.is_joint[(y + yy) % PH][(x + xx) % PW] = False
        for xx in range(rng.randint(3, w - 2)):    # the slab's lit edge, worn away part of the way
            s.put(x + xx, y, ST[5])
        for yy in range(1, rng.randint(3, h)):
            s.put(x, y + yy, ST[5] if yy % 5 else TOPS[k])
        for _ in range(1 + w * h // 90):
            xx, yy = rng.randint(2, w - 4), rng.randint(2, h - 2)
            for i in range(rng.randint(2, 3)):
                s.put(x + xx + i, y + yy, ST[4])
    for x, y in ((14, 6), (14, 7), (13, 15), (14, 15), (15, 15), (32, 12), (32, 13), (31, 21), (32, 21), (40, 31), (41, 31), (23, 26)):
        s.put(x, y, rng.choice(TUFT))              # grass in the joints
    return s


def face_stones():
    rng = random.Random(5)
    s = Stone(PW, 24, ST[1])
    for y, h, xs in ((1, 4, [0, 9, 17, 28, 37]), (5, 5, [4, 14, 23, 33, 43]), (10, 4, [0, 8, 19, 29, 39])):
        s.course(y, h, xs, rng, lambda r: (ST[3], ST[4], ST[2]) if r.random() < 0.8 else (ST[4], ST[5], ST[3]))
    for x in range(PW):
        s.put(x, 14, ST[5] if x in (6, 7, 8, 21, 22, 34, 35, 36, 37) else ST[4])  # the plinth's ledge
        s.put(x, 15, ST[1])
        s.put(x, 23, OUTL)
    for y, h, xs in ((16, 4, [3, 13, 26, 38]), (20, 4, [8, 20, 32, 45])):
        s.course(y, h, xs, rng, lambda r: (ST[2], ST[3], ST[1]))
    for x in range(PW):
        s.put(x, 23, OUTL)
    return s


def floor_stones():
    """Flagstones: a hand-set pattern of big and small slabs over 48 x 32, earth and a little moss in the joints."""
    rng = random.Random(23)
    s = Stone(PW, PH, ST[1])
    for x, y, w, h in ((0, 0, 13, 9), (14, 0, 9, 6), (24, 0, 12, 10), (37, 0, 10, 7), (14, 7, 9, 11), (0, 10, 7, 8), (8, 10, 5, 8), (24, 11, 7, 8),
                       (32, 11, 4, 8), (37, 8, 10, 10), (0, 19, 11, 12), (12, 19, 11, 6), (12, 26, 11, 5), (24, 20, 12, 11), (37, 19, 10, 6),
                       (37, 26, 10, 5)):
        base, light, dark = (ST[3], ST[4], ST[2]) if rng.random() < 0.75 else (ST[2], ST[3], ST[1])
        s.stone(x, y, w, h, base, rng, light, dark)
    for _ in range(40):
        x, y = rng.randrange(PW), rng.randrange(PH)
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
            im.putpixel((1, i), solid(TOP if joint(1, i) else ST[5]))
        if not mask & E:
            im.putpixel((T - 2, i), solid(ST[3] if joint(T - 3, i) else ST[4]))
    for i in range(T):
        if not mask & N:
            im.putpixel((i, 1), solid(TOP if joint(i, 3) else ST[5]))
        if not mask & S:
            j = joint(i, 11)
            im.putpixel((i, T - 3), solid(ST[4]))
            for y in (T - 2, T - 1):
                im.putpixel((i, y), solid(ST[4] if j else ST[5]))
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
            im.putpixel((T - 2, y), solid(ST[2] if y < 14 else ST[1]))
    return ends(im, left, right)


# The door: planks with two iron straps and a ring in a gap of the wall under a timber beam, like the cottage's. L M N G D = stone from light to
# dark, O the outline, a..f = wood from dark to light, r s = the iron straps, R the ring, . = see-through, : = the doorway's shadow.
DOOR_COL = {"O": OUTL, "L": ST[5], "M": ST[4], "N": ST[3], "G": ST[2], "D": ST[1], "a": WD[0], "b": WD[1], "c": WD[2], "d": WD[3], "e": WD[4],
            "f": WD[5], "r": ST[2], "s": ST[1], "R": ST[5]}
DOOR_CLOSED = """
DDOeeeeeeeeeeODD
MMOdddeddddedOMM
LLOcccccdccccOLN
MNOaaaaaaaaaaOMN
GGObabbabbabbOGG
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
MMO::::::::::OMM
LLOa:::::::::OLN
LLOdca:::::..OLL
MNOdcb:::::..OMN
GGOdcb::::...OGG
LLOdcb::::...OLL
LMOdcb::::...OLM
MNOdcb::::...OMN
GGOdsb::::...OGG
LLOdcb::::...OLL
LLOdcb::::...OLM
LMOdcb::::...OLN
MNOdcb::::...OMN
GGOdcb::::...OGG
LLOdcb::::...OLL
LLOdcb::::...OLM
MNOdsb::::...OMN
GGOdcb::::...OGG
LLOdcb::::...OLL
LMOdcb::::...OLM
MNOdcb:::....OMN
GGOaab::.....OGG
NNOOO::......ONN
OOO..........OOO
"""


def art(text):
    rows = text.strip("\n").split("\n")
    im = Image.new("RGBA", (T, len(rows)))
    for y, row in enumerate(rows):
        assert len(row) == T, (y, row, len(row))
        for x, ch in enumerate(row):
            if ch == ":":
                im.putpixel((x, y), SHADE)
            elif ch != ".":
                im.putpixel((x, y), solid(DOOR_COL[ch]))
    return im


def door_top(stones, is_open, mask):
    """The door's tile from above: the wall's end stones on both sides (2 px), the timber head between them, or nothing but the doorway's
    shadow and the folded leaf's top edge when it stands open."""
    base = top_tile(stones, mask | S, 1, 0)
    im = Image.new("RGBA", (T, T))
    head = "edddcdddddcddddc"      # one broad timber, its grain running with the wall
    for y in range(T):
        for x in range(T):
            if x < 2 or x > T - 3:
                im.putpixel((x, y), base.getpixel((x, y)))
            elif x in (2, T - 3):
                im.putpixel((x, y), solid(OUTL))
            elif not is_open:
                c = head[y]
                if c == "c" and (x + y) % 5 == 0:
                    c = "d"
                im.putpixel((x, y), solid(DOOR_COL["c" if x == T - 4 else c]))
            elif x < 7:
                im.putpixel((x, y), SHADE)
    if not mask & N:
        for x in range(T):
            if not (is_open and 2 < x < T - 3):
                im.putpixel((x, 0), solid(OUTL))
    elif is_open:
        for x in range(3, T - 3):          # a wall right behind the doorway: its foot is dark
            im.putpixel((x, 0), solid(OUTL))
            im.putpixel((x, 1), SHADE)
    return im


def build():
    sheet = Image.new("RGBA", (256, 288))
    tops, floors, faces = top_stones(), floor_stones(), face_stones()
    for mask in range(16):
        for ph in range(6):
            sheet.paste(top_tile(tops, mask, ph % 3, ph // 3), (mask * T, ph * T))
            sheet.paste(floor_tile(floors, mask, ph % 3, ph // 3), (mask * T, 96 + ph * T))
        sheet.paste(door_top(tops, False, mask), (mask * T, 208))
        sheet.paste(door_top(tops, True, mask), (mask * T, 224))
    for i, at in enumerate(((T - 1, 0), (0, 0), (T - 1, T - 1), (0, T - 1))):
        sheet.putpixel((i * T + at[0], 192 + at[1]), solid(OUTL))
    for kind, (left, right) in enumerate(((True, True), (True, False), (False, False), (False, True))):
        for ph in range(3):
            sheet.paste(face_tile(faces, left, right, ph), ((kind * 3 + ph) * T, 240))
        sheet.paste(ends(art(DOOR_CLOSED), left, right), (kind * T, 264))
        sheet.paste(ends(art(DOOR_OPEN), left, right), ((4 + kind) * T, 264))
    save(sheet, "build_f01.png")
