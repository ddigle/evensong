"""The fable body as a cut-out puppet (the user: "the shape changes between frames"; the way boss 2 was built, 03-pixel/fable-saint).

One head and one torso per direction (rig_parts.py), moved by whole pixels only; legs are a few fixed grids; an arm is a sleeve from the shoulder to
the hand; a tool is one shape turned about its grip, so it keeps its size and colours in every frame. poses.py says where everything is, frame by frame.
actions.py calls sheet(). Hair colours are used only by the head and outfit colours only by the tunic and the sleeves (checked), so the colour swap
(game/actors/body_colors.gd) needs no clean-up afterwards."""
import math
from PIL import Image
import rig_parts as P

RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in P.PAL.items()}
FACES = ["south", "east", "north"]
# action -> (frames played, cell, start column), game/actors/rig_data.gd FRAME_COUNTS / CELLS / FIRST_COLUMN
LAYOUT = {"walk": (6, 32, 0), "idle": (4, 32, 0), "pickaxe": (6, 64, 1), "hoe": (6, 64, 1), "sickle": (6, 64, 1), "watering": (8, 64, 1),
          "sword": (8, 64, 1), "bow": (8, 64, 1), "magic": (6, 64, 1), "throw": (7, 32, 0), "hurt": (6, 32, 0), "death": (7, 64, 0), "axe": (6, 64, 1)}
SHOULDER = {"south": {"r": (12.5, 24), "l": (19.5, 24)}, "north": {"r": (19.5, 24), "l": (12.5, 24)}, "east": {"r": (15.5, 24), "l": (17, 24)}}
SLEEVE = 1.0  # half thickness
REACH = 10.5  # an arm is never longer than this


def grid(p):
    x0, y0, rows = p
    return {(x0 + i, y0 + j): c for j, r in enumerate(rows) for i, c in enumerate(r) if c != "."}


def move(la, dx, dy):
    return {(x + dx, y + dy): c for (x, y), c in la.items()}


def ring(la):
    """The empty 4-neighbours of a layer (its outline)."""
    return {(x + i, y + j) for x, y in la for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))} - set(la)


# ---- tools: shape(u, v) -> letter. u runs from the grip along the tool, v to its right hand side when it points up.
def sword(u, v):
    if -3.2 <= u < -2 and abs(v) <= 1:
        return "9"
    if -2 <= u < 1.2 and abs(v) <= 0.75:
        return "7"
    if 1.4 <= u < 2.6 and abs(v) <= 2.6:
        return "9" if abs(v) > 0.9 else "8"
    if 2.6 <= u <= 12.6 and abs(v) <= min(1.2, (13 - u) * 0.8):
        return "1" if v < 0.15 else "2"


def pickaxe(u, v):
    top = 10.2 - v * v * 0.13
    w = 1.25 - abs(v) * 0.11
    if abs(v) <= 5.6 and abs(u - top) <= w:
        return "4" if abs(v) < 0.8 else "2" if u > top - 0.1 else "3"
    if -2.5 <= u < 10.2 and abs(v) <= 0.75:
        return "5" if u > 4 else "6"


def hoe(u, v):
    if 8.6 <= u <= 10.4 and -0.9 <= v <= 3.4:
        return "4" if v < 0.8 else "3"
    if 5.6 <= u <= 10.4 and 3.4 < v <= 5.2:
        return "2" if u > 7.2 else "1"
    if -3 <= u < 9 and abs(v) <= 0.75:
        return "5" if u > 4 else "6"


def axe(u, v):
    if 0.6 <= v <= 5.4 and abs(u - 7.8) <= 1.1 + 0.42 * v:
        return "1" if v > 4 else "2" if v > 2 else "3"
    if 6 <= u <= 9.8 and -1.6 <= v < 0.6:
        return "3" if v < -0.6 else "4"
    if -2.5 <= u < 10 and abs(v) <= 0.75:
        return "5" if u > 4 else "6"


def sickle(u, v):
    if -1.6 <= u < 2.2 and abs(v) <= 0.9:
        return "6" if u < 1.2 else "8"
    cu, cv, r = 5.6, 2.2, 3.8  # the blade: an arc round (cu, cv), its back on the far side, the tip coming round
    d = math.hypot(u - cu, v - cv)
    a = math.degrees(math.atan2(v - cv, u - cu))  # 0 = straight ahead, -180 = towards the grip
    if a > 110:
        a -= 360
    if -158 <= a <= 62:
        w = 1.25 if a < 0 else 1.25 - a / 70
        if abs(d - r) <= max(w, 0.45):
            return "1" if d > r - 0.2 else "2"


TOOLS = {"sword": sword, "pickaxe": pickaxe, "hoe": hoe, "axe": axe, "sickle": sickle}


def turned(shape, grip, angle, flip=1, fs=1.0, fv=1.0):
    """The tool with its grip at `grip` (corner coordinates), pointing `angle` degrees clockwise from up. fs < 1: foreshortened along its length,
    fv < 1: across it. flip -1: its other side."""
    a = math.radians(angle)
    ux, uy = math.sin(a), -math.cos(a)
    vx, vy = math.cos(a), math.sin(a)
    out = {}
    for y in range(int(grip[1]) - 18, int(grip[1]) + 19):
        for x in range(int(grip[0]) - 18, int(grip[0]) + 19):
            dx, dy = x + 0.5 - grip[0], y + 0.5 - grip[1]
            c = shape((dx * ux + dy * uy) / fs, flip * (dx * vx + dy * vy) / fv)
            if c:
                out[(x, y)] = c
    return out


def stroke(pts, letters, half=0.75):
    """A thin line through pts (corner coordinates); letters: one per segment."""
    out = {}
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    for y in range(int(min(ys)) - 2, int(max(ys)) + 3):
        for x in range(int(min(xs)) - 2, int(max(xs)) + 3):
            best = None
            for k in range(len(pts) - 1):
                d = seg((x + 0.5, y + 0.5), pts[k], pts[k + 1])[0]
                if d <= half and (best is None or d < best[0]):
                    best = (d, letters[min(k, len(letters) - 1)])
            if best:
                out[(x, y)] = best[1]
    return out


def seg(p, a, b):
    """(distance of p to the segment a-b, 0..1 along it)"""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = dx * dx + dy * dy
    t = 0 if n == 0 else max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / n))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy), t


def bow(grip, angle, draw, arrow, sq=1.0, fu=1.0, cant=0):
    """A bow held at `grip`, the arrow flying along `angle`; draw 0..1 pulls the string back; sq, fu < 1: foreshortened across / along the shot;
    cant: the limbs tipped that many degrees while the arrow keeps its line.
    Returns (bow layer, the string hand's place, the string's pixels)."""
    a = math.radians(angle)
    ux, uy = math.sin(a), -math.cos(a)
    vx, vy = math.cos(a + math.radians(cant)), math.sin(a + math.radians(cant))

    def at(u, v):
        return grip[0] + u * fu * ux + v * sq * vx, grip[1] + u * fu * uy + v * sq * vy
    bend = 2.4 + 1.0 * draw  # the limbs' ends come back as it is drawn
    half = 7.8 - 0.5 * draw
    limb = [at(-bend * (v / half) ** 2, v) for v in (-half, -half * 0.75, -half * 0.45, 0, half * 0.45, half * 0.75, half)]
    nock = at(-bend - 4.2 * draw, 0)
    out = stroke([limb[0], nock, limb[-1]], ["t"], 0.5)
    if arrow:
        out |= stroke([nock, at(4, 0)], ["5"], 0.5)
        out |= stroke([at(4, 0), at(5.4, 0)], ["1"], 0.9)
    out |= stroke(limb, ["7", "6", "5", "5", "6", "7"], 0.8)
    return out, nock, {p for p, c in out.items() if c == "t"}


def smear(cx, cy, rx, ry, a0, a1, w=3.4):
    """One frame's swing trail: a crescent inside the ellipse from angle a0 to a1, thickest two thirds of the way, ending short of the blade."""
    out = {}
    lo, hi = min(a0, a1), max(a0, a1)
    for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d, a = math.hypot(dx, dy), math.degrees(math.atan2(dx, -dy))
            for k in (-360, 0, 360):
                if lo <= a + k <= hi:
                    f = (a + k - a0) / (a1 - a0)  # 0 = where it began, 1 = the blade
                    deep = max(math.sin(math.pi * f ** 1.6) * w, 0.9) / min(rx, ry)
                    if 1 - deep <= d <= 1:
                        out[(x, y)] = "1" if d > 1 - deep * 0.55 and f > 0.2 else "2"
    return out


def water(x, y0, y1, n, phase=0):
    """Drops from the can's rose: three columns from y0 down to y1 (broken lines that run with `phase`), n (0..2) = the splash round their foot."""
    out = {}
    for i, cx in enumerate((x - 2, x, x + 2)):
        for y in range(y0 + (i != 1), y1 + 1):
            if (y - phase + i) % 3:
                out[(cx, y)] = "x" if (y - phase + i) % 3 == 1 else "w"
    for k in range(n):
        out |= {(x - 4 - 2 * k, y1 - k): "x", (x + 4 + 2 * k, y1 - k): "x", (x - 2 - k, y1 + 1): "w", (x + 1 + k, y1 + 1): "w", (x, y1 + 1): "x"}
    return out


def water_away(x, y, n):
    """Facing north: the water leaves the rose at (x, y), arcs up and falls on the tile in front, just over the hair. n 0..3: the first drops, the
    full stream twice (its drops run on), the last splash."""
    out = {}
    for k in range(16):
        f = (k + n % 2 * 0.5) / 12  # 0 = the rose, 1 = the ground
        if f <= [0.45, 1, 1, 0][n]:
            px, py = round(x - 8 * f), round(y + 3 * f - 20 * f * (1 - f))
            out |= {(px, py): "x", (px, py + 1): "w"} if k % 2 else {}
            out |= {(px - 1, py + 2): "w"} if k % 4 == 2 else {}
    for i, (dx, dy) in enumerate([(0, 1), (-3, 0), (3, 0), (-5, -1), (-2, 2), (2, 2)][:[0, 3, 6, 4][n]]):
        out[(x - 8 + dx, y + 2 + dy)] = "xw"[i % 2]
    return out


def lying(face, at=(0, 0), **pose):
    """The standing picture turned a quarter clockwise (the head to the right), its lowest row on the feet row."""
    c, head, torso = compose(face, pose)
    check(c, head, torso)
    return move({(38 - y, x + 10): q for (x, y), q in c.items()}, *at)


def skull(face, pose):
    """The head's grid: one per direction, the eyelids down with eyes="shut"."""
    return grid(P.SHUT.get(face, P.HEAD[face]) if pose.get("eyes") == "shut" else P.HEAD[face])


def arm(points):
    """(sleeve + hand layer, hand layer) along points (corner coordinates), the last one the hand's middle."""
    n = sum(math.dist(points[i], points[i + 1]) for i in range(len(points) - 1))
    assert n <= REACH, f"arm too long: {n:.1f} {points}"
    hx, hy = points[-1]
    hx, hy = round(hx), round(hy)
    hand = {(hx - 1, hy - 1): "M", (hx, hy - 1): "I", (hx - 1, hy): "I", (hx, hy): "O"}
    sl = {}
    for y in range(int(min(p[1] for p in points)) - 2, int(max(p[1] for p in points)) + 3):
        for x in range(int(min(p[0] for p in points)) - 2, int(max(p[0] for p in points)) + 3):
            if min(seg((x + 0.5, y + 0.5), points[i], points[i + 1])[0] for i in range(len(points) - 1)) <= SLEEVE:
                sl[(x, y)] = "R"
    for (x, y) in list(sl):
        if (x, y + 1) not in sl and (x, y - 1) in sl:
            sl[(x, y)] = "Y"
    # the hand's outline cuts the sleeve off from it
    return sl | hand, hand


def put(c, la, soft=False, outline=True):
    """Draws a layer on canvas c with its outline: the body's black outside, on the tunic a fold (soft) or black."""
    if outline:
        for p in ring(la):
            under = c.get(p)
            if not soft or under is None or under not in "RYUVXab":
                c[p] = "A"
            elif (p[0], p[1] - 1) in la or under == "R" and (p[0] + 1, p[1]) not in la:
                c[p] = "Y"
    c.update(la)


def compose(face, pose, body=True):
    """One frame: {(x, y): letter}, and the masks (head, torso) as drawn places. body False: the arms and the tool alone."""
    g = dict(t=(0, 0), h=None, legs="stand", lo=(0, 0), r=None, l=None, rz=None, lz=None, tool=None, z="mid", over=(), under=(), eyes="open")
    unknown = set(pose) - set(g)
    assert not unknown, unknown
    g.update(pose)
    tx, ty = g["t"]
    hx, hy = g["h"] if g["h"] is not None else g["t"]
    # arms
    arms, hands = {}, {}
    tool = None
    strings = set()
    r, l = g["r"], g["l"]
    if g["tool"]:
        name, at, *more = g["tool"]
        if name == "bow":
            tool, nock, strings = bow(at, *more)
            if r == "nock":
                r = (round(nock[0]), round(nock[1]))
        elif name == "can":
            (ax, ay), rows = P.CAN[more[0]]
            tool = grid((at[0] - ax, at[1] - ay, rows))
        else:
            kw = more[1] if len(more) > 1 else {}
            tool = turned(TOOLS[name], at, more[0], **kw)
    for side, hand in (("r", r), ("l", l)):
        z = g[side + "z"] or ("back" if face == "east" and side == "l" else "mid")
        if hand == "hide":
            continue
        if isinstance(hand, str):  # swinging: P.SWING_ARM's "back" or "fore"
            arms[side] = ("rest", move(grid(P.SWING_ARM[hand]), tx, ty), z)
            continue
        if hand is None or isinstance(hand, int):  # hanging; a number: that many px lower (an arm swinging in step)
            rest = P.REST_ARM[face][side]
            if rest:
                arms[side] = ("rest", move(grid(rest), tx, ty + (hand or 0)), z)
            continue
        sx, sy = SHOULDER[face][side]
        # a list is a path of its own (an arm that crosses behind the body: only its end shows)
        la, h = arm(hand if isinstance(hand, list) else [(sx + tx, sy + ty), hand])
        arms[side] = ("arm", la, z)
        hands[side] = (h, z)
    c = {}

    def draw(level):
        for side in ("l", "r"):
            if side in arms and arms[side][2] == level:
                kind, la, _ = arms[side]
                if kind == "rest":
                    c.update(la)
                else:
                    put(c, la, soft=True)
        if tool and g["z"] == level:
            put(c, {p: q for p, q in tool.items() if p not in strings}, outline=True)
            for p in strings:
                if p not in tool or tool[p] == "t":
                    c[p] = "t"
            for side in hands:
                c.update(hands[side][0] if hands[side][1] != "back" or level == "back" else {})

    for la in g["under"]:
        c.update(la)
    draw("back")
    legs = move(grid(P.LEGS[face][g["legs"]]), *g["lo"]) if g["legs"] else {}
    c.update(legs)
    torso = move(grid(P.TORSO[face]), tx, ty)
    if body:
        c.update(torso)
    draw("mid")
    top = move(skull(face, pose), hx, hy)
    if body:
        c.update(top)
    draw("front")
    for la in g["over"]:
        c.update(la)
    return c, top, torso


def cover(face, pose):
    """The places of the arms, the tool and their outline in a pose, drawn with no body under them (measure.py: what may hide the head and the torso).
    A part that lies behind the body counts only where it is drawn in front of it."""
    front = {k: v for k, v in pose.items() if k not in ("under", "legs")} | {"legs": None}
    for side in ("r", "l"):
        if front.get(side + "z") == "back" or face == "east" and side == "l" and front.get("lz") is None:
            front[side] = "hide"
    if front.get("z") == "back" and "tool" in front:
        if front.get("r") == "nock":
            front["r"] = "hide"
        del front["tool"]
    return set(compose(face, front, body=False)[0])


def check(c, head, torso):
    """Hair colours only where the head is, outfit colours anywhere but there."""
    for p, q in c.items():
        assert q not in P.HAIR or head.get(p) == q, (p, q)


def to_cell(c, cell):
    im = Image.new("RGBA", (cell, cell))
    o = (cell - 32) // 2
    for (x, y), q in c.items():
        X, Y = x + o, y + o
        if 0 <= X < cell and 0 <= Y < cell:
            im.putpixel((X, Y), RGB[q] + (255,))
        else:
            raise AssertionError(f"outside the {cell} cell: {(x, y)} {q}")
    return im


def sheet(anim, poses, start=None):
    """The animation's sheet. poses: {face: [frames]}; a frame is a pose (compose) or a finished {(x, y): letter}. start: {face: pose} of the
    start column (walk frame 0) when it is more than the plain body standing (a costume's cape)."""
    n, cell, first = LAYOUT[anim]
    s = Image.new("RGBA", (cell * (n + first), cell * 3))
    for row, face in enumerate(FACES):
        frames = poses[face]
        assert len(frames) == n, (anim, face, len(frames))
        for i, f in enumerate([(start or {}).get(face, {})] * first + frames):
            if "px" in f:
                c = f["px"]
            else:
                c, head, torso = compose(face, f)
                check(c, head, torso)
            s.alpha_composite(to_cell(c, cell), (i * cell, row * cell))
    return s


GLOW = {"a": (249, 237, 213), "H": (251, 225, 121), "h": (246, 197, 103), "c": (216, 169, 67)}  # the halo's golds


def glow(x, y, r, turn=0):
    """A small light with its middle on the corner (x, y): ivory inside, gold outside, four short rays (turn: diagonal ones)."""
    out = {}
    for j in range(int(y - r) - 3, int(y + r) + 4):
        for i in range(int(x - r) - 3, int(x + r) + 4):
            dx, dy = i + 0.5 - x, j + 0.5 - y
            d = math.hypot(dx, dy)
            if d <= r:
                out[(i, j)] = "a" if d <= r * 0.55 else "H" if d <= r * 0.85 else "h"
            elif d <= r + 2.2 and (abs(abs(dx) - abs(dy)) < 0.1 if turn else min(abs(dx), abs(dy)) < 0.6) and r >= 2:
                out[(i, j)] = "c"
    return out


def light_sheet(anim, poses, lights):
    """The light in the cleric's hands as a sheet of its own (same cells as the body's), drawn unshaded over it. It never touches the head or the torso:
    a pixel there is an error, so the body under it looks the same with and without the light."""
    n, cell, first = LAYOUT[anim]
    s = Image.new("RGBA", (cell * (n + first), cell * 3))
    o = (cell - 32) // 2
    for row, face in enumerate(FACES):
        for i, spots in enumerate(lights[face]):
            _, head, torso = compose(face, poses[face][i])
            for spot in spots:
                for (x, y), q in glow(*spot).items():
                    assert (x, y) not in head and (x, y) not in torso, (face, i, (x, y))
                    s.putpixel(((i + first) * cell + x + o, row * cell + y + o), GLOW[q] + (255,))
    return s
