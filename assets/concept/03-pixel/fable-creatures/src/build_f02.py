# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""새 화풍 생물 여섯 f02: 서 있는 그림 하나를 조각으로 나눠 움직이는 시트(장마다 모양이 바뀐다는 지적, 보스 2의 방식).
입력: parts_f02.py(손그림 조각). 본이 된 PixelLab 회전 그림은 src/f02/(id는 ../prompts.md).
출력: ../<종류>_f02_rotations.png, _walk.png, _run.png, _idle.png(희귀 셋은 + _glow). 대조·미리보기는 preview_f02.py. --copy면 game/art/fable/로 바이트 복사.
실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/build_f02.py [--copy]

배치는 f01과 같다: 회전 한 줄 네 칸(남·동·북·서, 서 = 동 반전), 걷기 세 줄(남·동·북) 6장. 달리기(달아날 때)와 서서 하는 짓(_idle)은 걷기와
같은 배치다. _idle의 0장은 서기, 1장은 숨, 2~5장은 종류마다 다르다(토끼 냄새 맡기, 사슴 풀 뜯기(북쪽은 둘러보기), 여우 꼬리 흔들기, 수사슴 발 구르기, 올빼미 깜박임).
칸 맨 아랫줄이 땅, 칸 가운데(W / 2)가 몸의 가운데. 몸·머리·꼬리·뿔·등불은 정수 px로만 옮기고 다리(올빼미는 날개와 발)만 장마다 다르다.
_glow는 희귀 셋만: 빛나는 픽셀(parts_f02.GLOW)과 그 둘레의 옅은 빛(HALO, 알파 세 단계). 뷰가 몸 위에 unshaded로 한 번 더 그린다.
"""
import math, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
import parts_f02 as P  # noqa: E402

OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
FACES = ["south", "east", "north"]
KINDS = ["hare", "deer", "fawn", "lamp_fox", "silver_stag", "ash_owl"]
CELLS = {"hare": (24, 16), "deer": (32, 28), "fawn": (32, 28), "lamp_fox": (40, 24), "silver_stag": (32, 36), "ash_owl": (24, 20)}
FRAMES = 6
# the soft light round the glowing pixels: (reach in px, alpha) per step and its colour
HALO = {"lamp_fox": ("#ffc94d", ((1.5, 96), (2.9, 52), (4.3, 22))), "silver_stag": ("#ffe08a", ((1.5, 62), (2.9, 26))),
        "ash_owl": ("#f2a033", ((1.5, 46),))}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


# ---- layers: dict (x, y) -> colour letter, in cell coordinates
def move(layer, dx, dy):
    return {(x + dx, y + dy): c for (x, y), c in layer.items()}


def flip(layer, w):
    return {(w - 1 - x, y): c for (x, y), c in layer.items()}


def line(a, b):
    (x0, y0), (x1, y1) = a, b
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    return [(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)) for i in range(n + 1)]


def limb(points, fill, shade, hoof, thick=0, hooves=1, side=1):
    """A leg along `points` (hip, joint, hoof), 1 px of `fill`; the first `thick` px have `shade` on `side`, the last `hooves` px are `hoof`."""
    path = []
    for a, b in zip(points, points[1:]):
        path += [p for p in line(a, b) if p not in path]
    out = {}
    for i, (x, y) in enumerate(path):
        if i < thick:
            out[(x + side, y)] = shade
    for i, p in enumerate(path):
        out[p] = hoof if i >= len(path) - hooves else fill
    return out


def edge(layer, ground):
    """The outline round a leg (4 neighbours), never under the ground row."""
    return {q: "O" for x, y in layer for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)) if q not in layer and q[1] <= ground}


class Pic:
    """One cell being put together, back to front."""

    def __init__(self, kind):
        self.w, self.h = CELLS[kind]
        self.ground = self.h - 1
        self.px = {}

    def add(self, *layers):
        for la in layers:
            self.px.update(la)

    def leg(self, layer, below=None, flat=False, sole=True):
        """A leg with its outline (`flat`: none, the far legs are one dark colour); with `below` the outline is drawn only from that row down
        and on empty px (the leg grows out of the body). Without `sole` nothing is drawn under the hoof: the dark hoof is the leg's end in the
        air as it is on the ground (an outline under a raised hoof hid a px of the lift)."""
        if flat:
            self.px.update(layer)
            return
        low = self.ground if sole else max(y for _, y in layer)
        for p, c in edge(layer, low).items():
            if below is None or p[1] >= below or p not in self.px:
                self.px[p] = c
        self.px.update(layer)


# ---- gaits. step(t): where a hoof is in its cycle, t in 0..1: the first half it stands and slides back under the body, then it swings
def step(t, stride, lift):
    t %= 1.0
    if t < 0.5:
        return stride * (1 - 4 * t), 0.0
    s = (t - 0.5) * 2
    return stride * (2 * s - 1), lift * math.sin(math.pi * s)


def rnd(v):
    return math.floor(v + 0.5)


def place(piece, at, part, by, hy, ty, pose, bx=0):
    """A piece where it goes: its own place, the part's whole-px shift of the frame and the idle pose's. `bx`: the body rolls sideways under
    the head, the tail and the lamp (the walk from the front and behind)."""
    dx, dy = pose.get(part, (0, 0))
    return move(piece, at[0] + dx + (bx if part == "body" else 0), at[1] + dy + {"body": by, "head": by + hy, "tail": by + ty, "lamp": by + ty}[part])


def quad_east(kind, f, spec, anim):
    """A four-legged one seen from the side. spec: body / head / tail pieces and places, the hips, the legs' colours, the gait."""
    p = Pic(kind)
    g = p.ground
    by = hy = ty = bx = 0
    feet = [(x, 0) for x in spec["rest"]]
    pose = spec["idle"][f] if anim == "idle" else {}
    if anim == "walk":
        by, hy, ty = spec["bob"][f], spec["nod"][f], spec["wag"][f]
        feet = []
        for leg, off in enumerate(spec["phase"]):
            dx, up = step(f / 6 + off, spec["stride"], spec["lift"])
            feet.append((spec["rest"][leg] + rnd(dx), rnd(up)))
    elif anim == "run":
        by, hy, ty = spec["run"][f][0], spec["run"][f][1], spec["run"][f][2]
        feet = [(spec["hips"][leg][0] + dx, up) for leg, (dx, up) in enumerate(spec["run"][f][3])]
    for leg, (dx, up) in pose.get("feet", {}).items():
        feet[leg] = (feet[leg][0] + dx, up)
    near_hind, near_fore, far_hind, far_fore = 0, 1, 2, 3

    def make(leg):
        hx, hy0 = spec["hips"][leg]
        fx, up = feet[leg]
        hip = (hx + bx, hy0 + by)
        foot = (fx, g - up)
        fill, shade = spec["near"] if leg < 2 else spec["far"]
        hind = leg in (near_hind, far_hind)
        mid = (rnd((hip[0] + foot[0]) / 2) + (spec["hock"] if hind else (spec["knee"] if up else 0)), rnd((hip[1] + foot[1]) / 2))
        return limb([hip, mid, foot], fill, shade, spec["hoof"] if leg < 2 else fill, spec["thick"] if leg < 2 else spec.get("far_thick", 0),
                    spec["hooves"], 1 if hind else -1)

    for leg in (far_hind, far_fore):
        p.leg(make(leg), flat=True)
    for piece, at, part in pose.get("pieces", spec["pieces"]):
        p.add(place(piece, at, part, by, hy, ty, pose))
    for leg in (near_hind, near_fore):
        p.leg(make(leg), below=spec["belly"] + by, flat=spec.get("flat", False))
    return p.px


def quad_front(kind, f, spec, anim):
    """A four-legged one seen from the front or the back: the two near legs (the fore ones seen from the front, the hind ones from behind)
    step in turn (WALK_F) and the body rolls onto the one that stands, the far pair shows darker between and behind them."""
    p = Pic(kind)
    g = p.ground
    bx = by = hy = ty = 0
    spread = [0, 0, 0, 0]
    pose = spec["idle"][f] if anim == "idle" else {}
    feet = [pose.get("feet", {}).get(leg, 0) for leg in range(4)]
    if anim == "walk":
        bx, by, hy = spec.get("roll", ROLL)[f], DIP[f], NOD_F[f]
        ty = spec["wag"][f]
        near, far = spec["walk"]
        feet = [near[f], near[(f + 3) % 6], far[(f + 4) % 6], far[(f + 1) % 6]]
    elif anim == "run":
        by, hy, ty, feet, wide = spec["run"][f]
        spread = [wide, wide, 0, 0]
    legs = []
    for leg in range(4):
        hx, hy0 = spec["hips"][leg]
        fill, shade = spec["near"] if leg < 2 else spec["far"]
        hx += bx if leg < 2 and feet[leg] else 0  # a raised leg hangs from the rolling body, the one that stands stays where it stands
        hip = (hx, hy0 + by)
        foot = (hx + spread[leg] * (-1 if leg % 2 == 0 else 1), max(g - feet[leg] - (spec["back"] if leg >= 2 else 0), hip[1] + 1))
        legs.append(limb([hip, foot], fill, shade, spec["hoof"], 99 if spec["wide"] and leg < 2 else 0, spec["hooves"], 1 if leg % 2 == 0 else -1))
        if spec["wide"] and spec["hooves"] and leg < 2:  # a two px leg has a two px hoof
            for (x, y), c in list(legs[-1].items()):
                if c == spec["hoof"]:
                    legs[-1][(x + (1 if leg % 2 == 0 else -1), y)] = c
    for leg in (2, 3):
        if feet[leg - 2] < max(feet[leg] + 1, 2):  # a far leg stands behind the near one: it shows only under a raised near hoof, two px wide
            continue
        outer = -1 if leg == 2 else 1
        p.leg(legs[leg] | ({(x + outer, y): c for (x, y), c in legs[leg].items()} if spec["hooves"] else {}), flat=True)
    pieces = pose.get("pieces", spec["pieces"])
    for piece, at, part, _ in [x for x in pieces if x[3]]:
        p.add(place(piece, at, part, by, hy, ty, pose, bx))
    for leg in (0, 1):
        p.leg(legs[leg], flat=spec.get("flat", False), sole=False)
    for piece, at, part, _ in [x for x in pieces if not x[3]]:
        p.add(place(piece, at, part, by, hy, ty, pose, bx))
    for leg in (0, 1):  # the legs grow out of the body: their fill over its lowest outline
        p.add({q: c for q, c in legs[leg].items() if q[1] >= spec["belly"] + by})
    for piece, at, part, _ in pose.get("pieces", []):  # a lowered head is in front of them
        if part == "head":
            p.add(place(piece, at, part, by, hy, ty, pose))
    return p.px


# ---- the six
FLAT = [0] * 6
BOB = [0, 1, 0, 0, 1, 0]
NOD = [0, 0, 1, 1, 0, 0]
# the walk from the front and behind (the near left leg lands on frame 0, the right one on 3): the body rolls a px onto the leg that stands,
# dips as a hoof lands, and the head follows a frame later; it keeps its column (the fox from behind does not roll: its tail would come off)
ROLL = [0, -1, -1, 0, 1, 1]
DIP = [1, 0, 0, 1, 0, 0]
NOD_F = [0, 1, 0, 0, 1, 0]
# px off the ground of a near hoof over the six frames (three standing, three in the air) and of a far one, by the view: towards us it lands
# low and lifts behind, away from us it lands high and lifts from the lowest row
WALK_F = {"stag": {"south": ([0, 0, 0, 3, 4, 2], [0, 0, 0, 1, 2, 1]), "north": ([0, 0, 0, 2, 4, 3], [0, 0, 0, 1, 2, 1])},
          "deer": {"south": ([0, 0, 0, 3, 3, 2], [0, 0, 0, 1, 2, 1]), "north": ([0, 0, 0, 2, 3, 3], [0, 0, 0, 1, 2, 1])},
          "fawn": {"south": ([0, 0, 0, 2, 3, 1], [0, 0, 0, 1, 1, 0]), "north": ([0, 0, 0, 1, 3, 2], [0, 0, 0, 1, 1, 0])},
          "fox": {"south": ([0, 0, 0, 2, 2, 1], [0, 0, 0, 1, 1, 0]), "north": ([0, 0, 0, 2, 2, 1], [0, 0, 0, 1, 1, 0])}}


def graze(half, down):
    """The deer's idle from the front and the side: stand, breathe, the head half way down, down, chewing (1 px), half way up."""
    return [{}, {"head": (0, 1)}, {"pieces": half}, {"pieces": down}, {"pieces": down, "head": (0, -1)}, {"pieces": half, "head": (0, 1)}]


def stag(face, f, anim):
    top = CELLS["silver_stag"][1] - 31
    if face == "east":
        x = 4
        return quad_east("silver_stag", f, {
            "pieces": [(P.STAG_E_BODY, (x, top + 17), "body"), (P.STAG_E_HEAD, (x + 7, top), "head")],
            "hips": [(x + 6, top + 23), (x + 15, top + 23), (x + 8, top + 23), (x + 13, top + 23)], "rest": [x + 6, x + 15, x + 9, x + 12],
            "near": ("w", "s"), "far": ("D", "D"), "far_thick": 3, "hoof": "k", "thick": 3, "hooves": 1, "hock": -1, "knee": 1, "belly": top + 24,
            "stride": 4, "lift": 2, "phase": (0.0, 1 / 3, 0.5, 5 / 6), "bob": BOB, "nod": NOD, "wag": FLAT, "run": RUN_E["big"],
            "idle": [{}, {"head": (0, 1)}, {"feet": {1: (1, 1)}}, {"feet": {1: (2, 3)}}, {"feet": {1: (3, 1)}, "head": (0, 1)},
                     {"feet": {1: (1, 0)}, "head": (0, 1)}]}, anim)
    x = 7
    s = face == "south"
    body, head = (P.STAG_S_BODY, P.STAG_S_HEAD) if s else (P.STAG_N_BODY, P.STAG_N_HEAD)
    return quad_front("silver_stag", f, {
        "pieces": [(body, (x, top + 16), "body", False), (head, (x, top), "head", False)],
        "hips": [(x + 5, top + 23), (x + 12, top + 23), (x + 7, top + 23), (x + 10, top + 23)],
        "near": ("w", "s"), "far": ("D", "D"), "hoof": "k", "hooves": 1, "wide": True, "belly": top + 24,
        "back": 3 if s else 2, "walk": WALK_F["stag"][face], "wag": FLAT, "run": RUN_F["big"][face],
        "idle": [{}, {"head": (0, 1)}, {"feet": {0: 2}}, {"feet": {0: 4}}, {"feet": {0: 2}, "head": (0, 1)}, {"head": (0, 1)}]}, anim)


def deer(face, f, anim):
    top = CELLS["deer"][1] - 23
    if face == "east":
        x = 5
        return quad_east("deer", f, {
            "pieces": [(P.DEER_E_BODY, (x, top + 9), "body"), (P.DEER_E_HEAD, (x + 12, top), "head")],
            "hips": [(x + 4, top + 16), (x + 13, top + 16), (x + 6, top + 16), (x + 11, top + 16)], "rest": [x + 4, x + 13, x + 7, x + 11],
            "near": ("m", "b"), "far": ("u", "u"), "far_thick": 3, "hoof": "k", "thick": 3, "hooves": 1, "hock": -1, "knee": 1, "belly": top + 17,
            "stride": 4, "lift": 2, "phase": (0.0, 1 / 3, 0.5, 5 / 6), "bob": BOB, "nod": NOD, "wag": FLAT, "run": RUN_E["big"],
            "idle": graze([(P.DEER_E_LOW, (x, top + 9), "body"), (P.DEER_E_HEAD, (x + 14, top + 4), "head")],
                          [(P.DEER_E_LOW, (x, top + 9), "body"), (P.DEER_E_GRAZE, (x + 13, top + 10), "head")])}, anim)
    x = 9
    s = face == "south"
    body, head = (P.DEER_S_BODY, P.DEER_S_HEAD) if s else (P.DEER_N_BODY, P.DEER_N_HEAD)
    top = CELLS["deer"][1] - 22
    return quad_front("deer", f, {
        "pieces": [(body, (x, top + 8 if not s else top + 9), "body", False), (head, (x, top), "head", False)],
        "hips": [(x + 4, top + 15), (x + 9, top + 15), (x + 5, top + 15), (x + 8, top + 15)],
        "near": ("m", "b"), "far": ("u", "u"), "hoof": "k", "hooves": 1, "wide": False, "belly": top + 17,
        "back": 3 if s else 2, "walk": WALK_F["deer"][face], "wag": FLAT, "run": RUN_F["big"][face],
        "idle": graze([(P.DEER_F_HUMP, (x, top + 7), "body", False), (body, (x, top + 9), "body", False), (head, (x, top + 4), "head", False)],
                      [(body, (x, top + 9), "body", False), (P.DEER_F_HUMP, (x, top + 5), "body", False),
                       (P.DEER_S_DOWN, (x, top + 11), "head", False)]) if s else
                [{}, {"head": (0, 1)}] + [{"pieces": [(body, (x, top + 8), "body", False), (look, (x + at, top), "head", False)]} for look, at in
                                          ((P.DEER_N_FLICK, 0), (P.DEER_N_TURN, 3), (P.DEER_N_TURN_EAR, 3), (P.DEER_N_FLICK, 0))]}, anim)


def fawn(face, f, anim):
    top = CELLS["fawn"][1] - 14
    if face == "east":
        x = 8
        body, head = (P.FAWN_E_BODY, (x, top + 4), "body"), (P.FAWN_E_HEAD, (x + 8, top), "head")
        low = (P.FAWN_E_LOW, (x, top + 4), "body")
        return quad_east("fawn", f, {
            "pieces": [body, head],
            "hips": [(x + 3, top + 9), (x + 9, top + 9), (x + 5, top + 9), (x + 7, top + 9)], "rest": [x + 3, x + 9, x + 5, x + 7],
            "near": ("m", "b"), "far": ("u", "u"), "far_thick": 0, "hoof": "k", "thick": 1, "hooves": 1, "hock": -1, "knee": 1, "belly": top + 10,
            "stride": 2.6, "lift": 2, "phase": (0.0, 1 / 3, 0.5, 5 / 6), "bob": BOB, "nod": NOD, "wag": FLAT, "run": RUN_E["fawn"],
            "idle": graze([low, (P.FAWN_E_HEAD, (x + 10, top + 3), "head")], [low, (P.FAWN_E_GRAZE, (x + 8, top + 4), "head")])}, anim)
    x = 9
    s = face == "south"
    body, head = (P.FAWN_S_BODY, P.FAWN_S_HEAD) if s else (P.FAWN_N_BODY, P.FAWN_N_HEAD)
    at = (x, top + 8 if s else top + 6)
    return quad_front("fawn", f, {
        "pieces": [(body, at, "body", False), (head, (x, top), "head", False)],
        "hips": [(x + 4, top + 9), (x + 9, top + 9), (x + 5, top + 9), (x + 8, top + 9)],
        "near": ("m", "b"), "far": ("u", "u"), "hoof": "k", "hooves": 1, "wide": False, "belly": top + 11,
        "back": 2 if s else 1, "walk": WALK_F["fawn"][face], "wag": FLAT, "run": RUN_F["fawn"][face],
        "idle": graze([(body, at, "body", False), (head, (x, top + 2), "head", False)], [(P.FAWN_S_GRAZE, (x, top + 3), "head", False)]) if s else
                [{}, {"head": (0, 1)}] + [{"pieces": [(body, at, "body", False), (look, (x + dx, top + dy), "head", False)]} for look, dx, dy in
                                          ((head, 0, 1), (P.FAWN_N_TURN, 3, 0), (P.FAWN_N_TURN, 3, 1), (head, 0, 1))]}, anim)


def fox(face, f, anim):
    top = CELLS["lamp_fox"][1] - 20
    if face == "east":
        x = 3
        return quad_east("lamp_fox", f, {
            "pieces": [(P.FOX_E_TAIL, (x + 2, top + 6), "tail"), (P.FOX_LAMP, (x, top), "lamp"), (P.FOX_E_BODY, (x + 9, top + 11), "body"),
                       (P.FOX_E_HEAD, (x + 16, top + 4), "head")],
            "hips": [(x + 12, top + 16), (x + 21, top + 16), (x + 14, top + 16), (x + 18, top + 16)], "rest": [x + 12, x + 21, x + 14, x + 18],
            "near": ("k", "k"), "far": ("O", "O"), "hoof": "k", "thick": 9, "flat": True, "hooves": 1, "hock": 0, "knee": 0, "belly": top + 17,
            "stride": 3, "lift": 1, "phase": (0.0, 0.5, 0.5, 0.0), "bob": BOB, "nod": FLAT, "wag": [0, 0, 1, 1, 0, 0], "run": RUN_E["fox"],
            "idle": [{}, {"head": (0, 1)}, {"lamp": (1, 0)}, {"tail": (1, 0), "lamp": (2, 0)}, {"lamp": (1, 0), "head": (0, 1)}, {"lamp": (-1, 0)}]}, anim)
    x = 15  # from the front and behind: the body on the middle column, the tail and the lamp beside it
    if face == "south":
        return quad_front("lamp_fox", f, {
            "pieces": [(P.FOX_S_TAIL, (x + 8, top + 6), "tail", True), (P.FOX_LAMP, (x + 9, top), "lamp", True),
                       (P.FOX_S_BODY, (x, top + 12), "body", False), (P.FOX_S_HEAD, (x, top + 4), "head", False)],
            "hips": [(x + 2, top + 16), (x + 7, top + 16), (x + 3, top + 16), (x + 6, top + 16)],
            "near": ("k", "k"), "far": ("O", "O"), "hoof": "k", "hooves": 0, "wide": True, "flat": True, "belly": top + 17,
            "back": 1, "walk": WALK_F["fox"][face], "wag": NOD_F, "run": RUN_F["fox"][face],
            "idle": [{}, {"head": (0, 1)}, {"lamp": (1, 0)}, {"tail": (1, 0), "lamp": (2, 0)}, {"lamp": (1, 0), "head": (0, 1)}, {"lamp": (-1, 0)}]}, anim)
    return quad_front("lamp_fox", f, {
        "pieces": [(P.FOX_N_BODY, (x, top + 11), "body", False), (P.FOX_N_HEAD, (x, top + 4), "head", False),
                   (P.FOX_N_TAIL, (x - 7, top + 6), "tail", False), (P.FOX_LAMP, (x - 9, top), "lamp", False)],
        "hips": [(x + 2, top + 16), (x + 7, top + 16), (x + 3, top + 16), (x + 6, top + 16)],
        "near": ("k", "k"), "far": ("O", "O"), "hoof": "k", "hooves": 0, "wide": True, "flat": True, "belly": top + 18,
        "roll": FLAT, "back": 1, "walk": WALK_F["fox"][face], "wag": NOD_F, "run": RUN_F["fox"][face],
            "idle": [{}, {"head": (0, 1)}, {"lamp": (1, 0)}, {"tail": (1, 0), "lamp": (2, 0)}, {"lamp": (1, 0), "head": (0, 1)}, {"lamp": (-1, 0)}]}, anim)


# the running gaits (a bound: gathered, off the hind legs, stretched in the air, down on the fore legs). east: body dy, head nod, tail dy and
# the four hooves (dx from the hip, px off the ground): near hind, near fore, far hind, far fore
RUN_E = {
    "big": [(1, 1, 0, [(2, 0), (-1, 0), (4, 0), (-3, 1)]), (0, 0, 0, [(-2, 0), (2, 3), (0, 0), (3, 4)]), (-2, 0, 0, [(-5, 2), (5, 4), (-4, 1), (6, 4)]),
            (-2, 1, 0, [(-5, 5), (6, 2), (-4, 4), (5, 3)]), (0, 1, 0, [(-3, 5), (4, 0), (-2, 5), (2, 0)]), (1, 0, 0, [(2, 2), (0, 0), (4, 3), (-2, 0)])],
    "fawn": [(1, 1, 0, [(1, 0), (-1, 0), (1, 1), (-1, 1)]), (0, 0, 0, [(-2, 0), (1, 2), (-2, 1), (2, 4)]), (-3, 0, 0, [(-3, 3), (3, 4), (-3, 5), (4, 6)]),
             (-3, 1, 0, [(-3, 5), (4, 3), (-3, 6), (4, 5)]), (0, 1, 0, [(-2, 3), (2, 0), (-2, 4), (2, 1)]), (1, 0, 0, [(1, 1), (0, 0), (1, 2), (-1, 1)])],
    "fox": [(1, 1, 0, [(1, 0), (-1, 0), (2, 0), (-2, 0)]), (0, 0, 0, [(-2, 0), (2, 1), (-1, 0), (3, 2)]), (-1, 0, 1, [(-4, 1), (4, 2), (-3, 1), (5, 2)]),
            (-1, 0, 1, [(-4, 2), (4, 1), (-3, 2), (5, 1)]), (0, 0, 0, [(-2, 2), (2, 0), (-1, 2), (3, 0)]), (1, 0, 0, [(1, 1), (0, 0), (2, 1), (-1, 0)])],
}
# front and back: body dy, head nod, tail dy, the four hooves' px off the ground (near left, near right, far left, far right) and how far the
# near ones spread. From the front the fore legs fold, reach and land; from behind the hind ones push, trail and fold under.
# The loop wrap (2026-12-11): the last frame was frame 0 again (only hidden legs differed), so the run stood still for two frames.
# The big ones' last frame sinks halfway (south and north) and keeps the legs in. Where the body has no px between (the fox, 0 and 1;
# the big ones from the side) the head dips 1 px more in frame 0 (sunk 2 px the fox's chest sat on the ground row without an outline).
RUN_F = {
    "big": {"south": [(2, 0, 0, [0, 0, 0, 0], 1), (0, 0, 0, [4, 4, 0, 0], 0), (-2, 0, 0, [5, 5, 1, 1], 0), (-2, 1, 0, [3, 2, 5, 5], 0),
                      (0, 1, 0, [0, 0, 5, 5], 0), (1, 0, 0, [0, 0, 3, 3], 0)],
            "north": [(2, 0, 0, [0, 0, 2, 2], 1), (0, 0, 0, [0, 0, 4, 4], 0), (-2, 0, 0, [1, 2, 5, 5], 0), (-2, 1, 0, [5, 5, 2, 2], 0),
                      (0, 1, 0, [4, 4, 0, 0], 0), (1, 0, 0, [1, 1, 0, 0], 0)]},
    "fawn": {"south": [(1, 0, 0, [0, 0, 0, 0], 1), (0, 0, 0, [3, 3, 0, 0], 0), (-3, 0, 0, [5, 5, 3, 3], 0), (-3, 1, 0, [4, 3, 5, 5], 0),
                       (0, 1, 0, [0, 0, 3, 3], 0), (1, 1, 0, [0, 0, 2, 2], 0)],
             "north": [(1, 0, 0, [0, 0, 1, 1], 1), (0, 0, 0, [0, 0, 3, 3], 0), (-3, 0, 0, [3, 4, 5, 5], 0), (-3, 1, 0, [5, 5, 3, 3], 0),
                       (0, 1, 0, [3, 3, 0, 0], 0), (1, 1, 0, [1, 1, 0, 0], 0)]},
    "fox": {"south": [(1, 1, 0, [0, 0, 0, 0], 1), (0, 0, 0, [3, 3, 0, 0], 0), (-2, 0, 1, [3, 3, 1, 1], 0), (-2, 1, 1, [2, 1, 2, 2], 0),
                      (0, 0, 0, [0, 0, 2, 2], 0), (1, 0, 0, [0, 0, 1, 1], 0)],
            "north": [(1, 1, 0, [0, 0, 1, 1], 1), (0, 0, 0, [0, 0, 2, 2], 0), (-2, 0, 1, [1, 2, 2, 2], 0), (-2, 1, 1, [3, 3, 1, 1], 0),
                      (0, 0, 0, [3, 3, 0, 0], 0), (1, 0, 0, [1, 1, 0, 0], 1)]},
}


def hare(face, f, anim):
    """It hops, walking and running: off the hind feet, through the air, down on the fore feet."""
    p = Pic("hare")
    g = p.ground
    # body dy, head dy, ears laid back (run), hind foot (dx, up), fore foot (dx, up)
    hop = {"stand": [(0, 0, (0, 0), (0, 0))] * 6,
           "walk": [(0, 0, (0, 0), (0, 0)), (0, -1, (0, 0), (1, 1)), (-1, 0, (-2, 0), (2, 2)), (-2, 0, (-3, 2), (3, 2)), (-1, 1, (-2, 2), (2, 0)),
                    (0, 1, (1, 1), (0, 0))],
           "run": [(0, 0, (1, 0), (-1, 0)), (-1, -1, (-2, 0), (2, 2)), (-2, 0, (-4, 1), (4, 3)), (-2, 0, (-4, 3), (4, 2)), (-1, 1, (-2, 3), (2, 0)),
                   (0, 1, (2, 1), (-1, 0))],
           "idle": [(0, 0, (0, 0), (0, 0)), (0, 1, (0, 0), (0, 0)), (0, -1, (0, 0), (0, 0)), (0, -1, (0, 0), (1, 1)), (0, 0, (0, 0), (1, 1)),
                    (0, 1, (0, 0), (1, 0))]}[anim][f]
    by, hy, hind, fore = hop
    if face == "east":
        x, top = 4, p.h - 14
        for far in (1, 0):
            c, o = ("u", "u") if far else ("t", "b")
            hx = x + 5 + hind[0] + far * 2
            hy0 = g - hind[1]
            foot = {(hx - 1, hy0): c, (hx, hy0): c, (hx + 1, hy0): c}
            shank = limb([(x + 4 + far * 2, top + 11 + by), (hx - 1, hy0)], c, c, c)
            p.leg({**shank, **foot})
            fx, fy = x + 11 + fore[0] + far, g - fore[1]
            p.leg(limb([(x + 11 + far, top + 11 + by), (fx, fy)], o, o, "l" if not far else c))
            if far:
                continue
        body_over = move(P.HARE_E_BODY, x + 1, top + 5 + by)
        feet = dict(p.px)
        p.add(move(P.HARE_TAIL, x - 1, top + 7 + by), body_over)
        for q, c in feet.items():  # the haunch and the fore leg grow out of the body
            if q[1] >= top + 12 + by:
                p.px[q] = c
        p.add(move(P.HARE_E_HEAD, x + 8, top + by + hy))
        return p.px
    x, top = 7, p.h - 14
    s = face == "south"
    body, head = (P.HARE_S_BODY, P.HARE_S_HEAD) if s else (P.HARE_N_BODY, P.HARE_N_HEAD)
    near, far = (fore, hind) if s else (hind, fore)
    for lx in ((x, x + 9) if s else (x + 2, x + 7)):  # the far feet
        p.leg({(lx, g - min(far[1], 2)): "u", (lx, g - min(far[1], 2) - 1): "u"})
    p.add(move(body, x - 1, top + (9 if s else 8) + by), move(head, x, top + by + hy))
    for lx in (x + 2, x + 6):
        y = min(g - near[1], top + 14 + by)
        p.leg({(lx, y): "l", (lx + 1, y): "l"}, below=top + 13 + by)
    return p.px


def owl(face, f, anim):
    """It hops on two feet (walk) and flies low, the wings beating (run)."""
    p = Pic("ash_owl")
    g = p.ground
    top = p.h - 14
    by = {"stand": FLAT, "idle": FLAT, "walk": [0, 1, -1, -2, -1, 1], "run": [-3, -4, -4, -3, -2, -2]}[anim][f]
    feet = 0 if by >= 0 else -by
    x = 6
    body = {"south": P.OWL_S_BODY, "north": P.OWL_N_BODY, "east": P.OWL_E_BODY}[face]
    if face == "north":
        body = {**body, **P.OWL_N_EMBERS}
    if anim == "idle" and f in (1, 4, 5):  # breathing in: the head sinks a px into the shoulders
        body = {(q[0], q[1] + (1 if q[1] < 7 else 0)): body[q] for q in sorted(body, key=lambda q: -q[1])}
    if anim == "idle" and f in (2, 5) and face != "north":  # the eyes shut
        body = {q: SHUT.get(c, c) if 4 <= q[1] <= 7 else c for q, c in body.items()}
    fx = (x + 3, x + 7) if face != "east" else (x + 5, x + 6)
    for q in fx:
        p.leg({(q, g - feet): "a", (q + 1, g - feet): "a"})
    if face == "east":
        p.add(move(P.OWL_E_TAIL, x - 3, top + 8 + by))
    p.add(move(body, x, top + by))
    if anim == "run":
        pose = [0, 0, 1, 2, 2, 1][f]
        if face == "east":
            w = WING_E[pose]
            p.add(move(w[0], x + w[1], top + w[2] + by))
        else:
            w = WING_F[pose]
            wide = max(q[0] for q in w[0]) + 1
            p.add(move(w[0], x + 1 - wide + w[1], top + w[2] + by), move(flip(w[0], wide), x + 11 - w[1], top + w[2] + by))
    else:
        out = 1 if (anim == "walk" and f in (2, 3)) or (anim == "idle" and f in (3, 4)) else 0
        if face == "east":
            p.add(move(P.OWL_E_WING, x - out, top + 6 + by - out))
        else:
            p.add(move(P.OWL_S_WING, x - out, top + 7 + by), move(flip(P.OWL_S_WING, 2), x + 10 + out, top + 7 + by))
    return p.px


SHUT = {"Y": "m", "y": "d"}


# the flying owl's wings: up, level, down (the left one; piece, dx, dy from the shoulder)
WING_F = [(P.grid("""
OO.....
OdOO...
OnddO..
.OnddO.
.OnnddO
..OOndO
....OOO
"""), 1, 2), (P.grid("""
.OOOOOO
OdddddO
OnnnddO
.OOOnnO
....OO.
"""), 1, 7), (P.grid("""
...OOO
..OddO
.OdddO
.OnddO
OnndO.
OnnO..
.OO...
"""), 1, 7)]
WING_E = [(P.grid("""
.OO.....
OnOO....
OndOO...
.OnddO..
.OnddddO
..OnddmO
...OOOO.
"""), 0, 1), (P.grid("""
.OOOOOO.
OnddddmO
OnnddddO
.OOnnnO.
...OOO..
"""), -1, 6), (P.grid("""
..OOOO.
.OdddmO
.OddddO
OndddO.
OnddO..
OnnO...
.OO....
"""), 0, 7)]

DRAW = {"hare": hare, "deer": deer, "fawn": fawn, "lamp_fox": fox, "silver_stag": stag, "ash_owl": owl}


# ---- pixels
def picture(kind, px):
    w, h = CELLS[kind]
    im = Image.new("RGBA", (w, h))
    for (x, y), c in px.items():
        if not (0 <= x < w and 0 <= y < h):
            raise SystemExit(f"{kind}: ({x}, {y}) is outside the {w}x{h} cell")
        im.putpixel((x, y), rgb(P.PAL[P.COAT.get(kind, kind)][c]) + (255,))
    return im


def glow(kind, px):
    """The glowing pixels in their own colours and the soft light round them (it lies on the body too, never on the glowing pixels)."""
    w, h = CELLS[kind]
    im = Image.new("RGBA", (w, h))
    lit = {p: c for p, c in px.items() if c in P.GLOW[kind]}
    colour, steps = HALO[kind]
    for y in range(h):
        for x in range(w):
            if (x, y) in lit:
                im.putpixel((x, y), rgb(P.PAL[kind][lit[(x, y)]]) + (255,))
                continue
            d = min((math.hypot(x - a, y - b) for a, b in lit), default=99)
            for reach, alpha in steps:
                if d <= reach:
                    im.putpixel((x, y), rgb(colour) + (alpha,))
                    break
    return im


def sheets(kind):
    w, h = CELLS[kind]
    out = {}
    stands = [DRAW[kind](face, 0, "stand") for face in FACES]
    for make, suffix in ((picture, ""),) + (((glow, "_glow"),) if kind in P.GLOW else ()):
        rot = Image.new("RGBA", (w * 4, h))
        for i, px in enumerate(stands):
            rot.paste(make(kind, px), (i * w, 0))
        rot.paste(make(kind, stands[1]).transpose(Image.FLIP_LEFT_RIGHT), (3 * w, 0))
        out["rotations" + suffix] = rot
        for anim in ("walk", "run", "idle"):
            im = Image.new("RGBA", (w * FRAMES, h * 3))
            for r, face in enumerate(FACES):
                for f in range(FRAMES):
                    im.paste(make(kind, DRAW[kind](face, f, anim)), (f * w, r * h))
            out[anim + suffix] = im
    return out


def main():
    names = []
    for kind in KINDS:
        for name, im in sheets(kind).items():
            fn = f"{kind}_f02_{name}.png"
            im.save(OUT / fn)
            names.append(fn)
    print("wrote", len(names), "sheets, cells", CELLS)
    if "--copy" in sys.argv:
        for fn in names:
            shutil.copyfile(OUT / fn, GAME / fn)
        print("copied to", GAME.relative_to(REPO))


if __name__ == "__main__":
    main()
