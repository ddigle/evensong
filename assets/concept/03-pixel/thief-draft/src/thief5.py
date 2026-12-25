# 시프 시안 5차 (사람: "검을 역방향으로 드는거를 취소하고 정방향으로 들고, 모션 자연스럽게 다시 구성해줘"). 생성 0회, thief.py와 같은 조각 인형.
# 바탕은 팔라딘의 칼질(12-24에 고친 것): 칼이 모든 장에 보이고, 한 장에 크게 긋고, 멈춘 자리에서 돌아온다. 거기에 두 손이 물린다.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief5.py [--copy]
#   휘두르기 셋: a 이어 베기 / b 베고 찌르기 / c 가위 베기. 멘 모습과 단검은 3차(thief3.py) 그대로
#   ../body_d05_twin_<휘두르기>_<칼>.png (12장)  ../thief_d05_twin_<휘두르기>_<칼>.gif  ../contact_d05.png
#   --copy  묶음 셋(SETS)을 game/art/fable/draft/로 (--test-look=thief-<a|b|c>가 읽는다)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Fifth drafts for the thief: the usual grip, and a swing in which each hand goes round one closed path."""
import math, shutil, sys
from PIL import Image
import thief3 as D
import thief4 as V
from thief import gif, rig, ring, turned, OUT, GAME, GRASS, cell_of

# One cut = lift, cocked, blow, hold, two frames of coming back while the other hand lifts. 24 ticks = 0.4 s as before, so the attack rate stays.
TICKS = [3, 5, 3, 5, 4, 4] * 2
MS = [round(t * 1000 / 60, -1) for t in TICKS]
rig.LAYOUT["twin12"] = (12, 64, 1)
BLOW = (2, 8)
WRIST = 50  # the blade never leaves the forearm's line by more degrees than this
F, K = "front", "back"
g = dict


def held(b):
    """The blade in the fist, with a brass guard between hand and steel (without it the steel read as a longer arm)."""
    def shape(u, v):
        q = D.KIND[b](D.STEEL[b])(u, v)
        return q if q in ("1", "2") else "8" if 1 <= u < D.FOOT and abs(v) <= (0.7 if b == "b" else 1.5) else None
    return shape


def flat(p):
    return (32 - p[0], p[1])


def other(h):
    """The same hand of the other side (south and north)."""
    return dict(h, p=[flat(q) for q in h["p"]], a=-h["a"])


def H(x, y, a, z=F, fs=1.0, via=None):
    """A hand: where, the blade's angle (clockwise from up), before or behind the body, the blade's foreshortening, a point the arm comes from."""
    return dict(p=([via] if via else []) + [(x, y)], a=a, z=z, fs=fs)


def point(b, h, fl):
    x, y = h["p"][-1]
    return D.tip(b, (x, y), h["a"], fl) if h["fs"] == 1 else (x + math.sin(math.radians(h["a"])) * 7 * h["fs"], y - math.cos(math.radians(h["a"])) * 7 * h["fs"])


def forearm(face, side, h, t):
    sx, sy = rig.SHOULDER[face][side]
    pts = h["p"] if len(h["p"]) > 1 else [(sx + t[0], sy + t[1])] + h["p"]
    (x0, y0), (x1, y1) = pts[-2:]
    return math.degrees(math.atan2(x1 - x0, y0 - y1))


def pose(face, b, body, r, l, fx=()):
    """fx: ("cut", whose point, middle, height / width, degrees back from the point, width, rim) | ("stab", whose, length, width, rim); under everything."""
    body = dict(body)
    at = body.pop("at", (0, 0))
    p = dict(body, under=[], over=[])
    layers = []
    ends = {}
    for side, h, fl in (("r", r, 1), ("l", l, -1)):
        x, y = h["p"][-1]
        sx, sy = rig.SHOULDER[face][side]
        root = [(sx + body.get("t", (0, 0))[0], sy + body.get("t", (0, 0))[1])] if h["z"] == F or face == "east" else []  # behind the body only its end shows
        p[side] = root + h["p"] if len(h["p"]) > 1 else (x, y)
        if h["z"] == K:
            p[side + "z"] = K
        h = dict(h)
        while True:  # a blade that would reach into the ground points a little towards the viewer instead
            steel = turned(held(b), (x, y), h["a"], flip=fl, fs=h["fs"])
            if max(q[1] for q in steel) + at[1] <= V.GROUND:
                break
            h["fs"] -= 0.05
        assert h["fs"] >= 0.55, f"{face} {side} {h}: too low for its blade"
        lay = {q: "A" for q in ring(steel) if q[1] + at[1] <= V.GROUND} | steel
        layers.append((h["z"], lay | {(x - 1, y - 1): "M", (x, y - 1): "I", (x - 1, y): "I", (x, y): "O"}))
        ends[side] = point(b, h, fl)
    for kind, who, *more in fx:
        ex, ey = ends[who]
        if kind == "cut":
            (cx, cy), tall, sweep, w, rim = more
            rx = math.hypot(ex - cx, (ey - cy) / tall) + 0.5
            a1 = math.degrees(math.atan2(ex - cx, -(ey - cy) / tall))
            p["under"].append(V.moon(cx, cy, rx, rx * tall, a1 - sweep, a1, w, rim))
        else:
            n, w, rim = more
            a = math.radians({"r": r, "l": l}[who]["a"])
            p["under"].append(V.dart((ex - math.sin(a) * n, ey + math.cos(a) * n), (ex + math.sin(a) * 7, ey - math.cos(a) * 7), w, rim))
    for z, lay in layers:
        p["under" if z == K else "over"].append(lay)
    c, head, torso = rig.compose(face, p)
    rig.check(c, head, torso)
    return {"px": rig.move(c, *at)}


# ---- a: one closed path per hand, twelve places: its own cut (0..5), then the way back while the other hand cuts (6..11).
# The other hand goes round the same path half a round later, so nothing jumps between two cuts.
# The idle arm stays bent, at the hip or (south) up on guard, never stretched out: a straight arm with a straight blade on its end reads as a scarecrow.
RS = [H(7, 21, -48, via=(9, 24)), H(7, 18, -14, via=(8, 22)), H(21, 28, 112), H(22, 27, 98), H(20, 27, 106), H(17, 28, 135),
      H(14, 28, 168, fs=0.8), H(9, 26, 236), H(8, 22, -34, via=(8, 26)), H(8, 22, -30, via=(8, 26)), H(8, 22, -34, via=(8, 25)), H(8, 22, -42, via=(9, 25))]
RN = [H(26, 22, 78), H(26, 19, 36, via=(25, 23)), H(8, 16, -52, K, via=(12, 21)), H(7, 17, -70, K, via=(12, 21)), H(8, 18, -68, K, via=(13, 22)),
      H(12, 20, -46, K, via=(15, 22)), H(18, 20, 0, K, via=(18, 23)), H(23, 21, 48, K, via=(20, 23)), H(25, 26, 132), H(25, 27, 138), H(25, 26, 128), H(25, 24, 108)]
RE = [H(10, 22, -65), H(9, 18, -58, via=(11, 22)), H(27, 26, 106), H(27, 27, 116), H(25, 28, 122), H(21, 28, 138),
      H(17, 28, 160, fs=0.85), H(14, 28, 192, fs=0.85), H(13, 27, 222), H(13, 27, 227), H(12, 26, 238), H(11, 24, 264)]
BODY = {
    "south": [g(h=(-1, 0)), g(t=(-1, 0), h=(-2, 0), legs="wide"), g(t=(2, 1), h=(3, 1), legs="wide"), g(t=(2, 1), h=(3, 1), legs="wide"),
              g(t=(1, 1), h=(2, 1), legs="wide"), g(h=(1, 0))],
    "north": [g(h=(1, 0)), g(t=(1, 0), h=(2, 0), legs="wide"), g(t=(-2, -1), h=(-3, -1), legs="wide"), g(t=(-2, -1), h=(-3, -1), legs="wide"),
              g(t=(-1, 0), h=(-2, 0), legs="wide"), g(h=(-1, 0))],
    "east": [g(), g(t=(-1, 0), h=(-2, 0), legs="wide"), g(t=(3, 1), h=(4, 1), at=(1, 0), legs="step_a"), g(t=(3, 1), h=(4, 1), at=(1, 0), legs="step_a"),
             g(t=(2, 1), h=(3, 1), at=(1, 0), legs="step_a"), g(t=(1, 0), h=(1, 0))],
}
ARC = {"south": ((15.5, 21), 0.8, -190, 6), "north": ((15.5, 20), 0.9, -160, 6), "east": ((17, 23), 0.95, 165, 6)}


def lean(b):
    """The body in the other hand's cut (south and north)."""
    return {k: (-v[0], v[1]) if k in ("t", "h", "at") else v for k, v in b.items()}


def far(h):
    """East: the left hand, one px further on and one up, always behind the body."""
    return dict(h, p=[(x + 1, y - 1) for x, y in h["p"]], z=K)


def trail(face, who):
    mid, tall, sweep, w = ARC[face]
    if who == "l" and face != "east":
        mid, sweep = flat(mid), -sweep
    return [("cut", who, mid, tall, sweep, w, False)], [("cut", who, mid, tall, sweep * 0.55, 4, True)]


def swing_a(face, second=None):
    """second: another path for the other hand (b: its stab), told as the right hand's."""
    path = {"south": RS, "north": RN, "east": RE}[face]
    out = []
    for i in range(12):
        l = (second or path)[(i + 6) % 12]
        body = BODY[face][i % 6]
        if i >= 6:
            body = lean(body) if face != "east" else g(body, legs="step_b") if body.get("legs") == "step_a" else body
        who = "r" if i < 6 else "l"
        fx = trail(face, who)[i % 6 - 2] if i % 6 in (2, 3) else ()
        if second and i in (8, 9):
            fx = [("stab", "l", 9 if i == 8 else 3, 4, i == 9)]
        out.append(g(body=body, r=path[i], l=far(l) if face == "east" else other(l), fx=fx))
    return out


# ---- b: the right hand cuts, the left goes straight in after it: drawn back to the hip with the point already at the target, then the arm at full length
STAB = {
    "south": [H(8, 25, 222), H(8, 23, 190, via=(8, 20), fs=0.8), H(18, 28, 158), H(18, 28, 158), H(17, 28, 155), H(16, 28, 160, fs=0.9)],
    "north": [H(25, 24, 60), H(25, 23, 14, via=(25, 26)), H(18, 12, -4, K, via=(18, 19)), H(18, 12, -4, K, via=(18, 19)), H(18, 14, -2, K, via=(18, 20)), H(18, 17, 0, K, via=(18, 21))],
    "east": [H(12, 27, 160, via=(10, 24), fs=0.8), H(12, 25, 92, via=(9, 25)), H(28, 25, 90), H(28, 25, 90), H(26, 26, 98), H(22, 28, 125)],
}
REST = {"south": RS[:10] + [H(7, 23, -62), H(7, 25, 256)], "north": RN, "east": RE[:11] + [H(11, 27, 214)]}


def swing_b(face):
    return swing_a(face, STAB[face] + REST[face][6:])


# ---- c: both hands at once: together across the front into an X, coiled there, then thrown open
CS = [H(7, 21, -48, via=(9, 24)), H(7, 18, -14, via=(8, 22)), H(19, 28, 122), H(20, 28, 116), H(20, 27, 110), H(20, 27, 100),
      H(20, 26, 92), H(20, 25, 80), H(6, 26, 244), H(6, 26, 248), H(6, 25, 258), H(6, 23, 284)]
CN = [H(26, 22, 78), H(26, 19, 36, via=(25, 23)), H(9, 16, -42, K, via=(13, 21)), H(8, 17, -54, K, via=(13, 21)), H(9, 18, -56, K, via=(13, 22)), H(10, 19, -60, K, via=(14, 22)),
      H(10, 20, -66, K, via=(14, 22)), H(11, 20, -72, K, via=(15, 22)), H(27, 21, 64), H(27, 21, 60), H(27, 22, 66), H(26, 22, 72)]
CR = [H(10, 22, -65), H(9, 18, -58, via=(11, 22)), H(26, 27, 114), H(26, 28, 120), H(25, 28, 120), H(24, 27, 112),
      H(23, 26, 104), H(22, 26, 98), H(9, 26, 254), H(9, 25, 262), H(9, 24, 272), H(10, 23, 284)]
CL = [H(12, 20, -52), H(12, 16, -34, via=(13, 21)), H(26, 23, 84), H(27, 24, 92), H(26, 24, 90), H(25, 24, 84),
      H(24, 24, 80), H(23, 24, 78), H(25, 19, 58), H(25, 19, 50), H(22, 17, 28), H(17, 16, -8)]
CB = {
    "south": [g(), g(t=(0, -1), h=(0, -1), legs="wide"), g(t=(0, 1), h=(0, 3), legs="wide"), g(t=(0, 1), h=(0, 3), legs="wide"), g(t=(0, 1), h=(0, 2), legs="wide"), g(t=(0, 1), h=(0, 2)),
              g(t=(0, 1), h=(0, 2)), g(t=(0, 1), h=(0, 3), legs="wide"), g(t=(0, -1), h=(0, -2), legs="wide"), g(t=(0, -1), h=(0, -2), legs="wide"), g(t=(0, 0), h=(0, -1), legs="wide"), g()],
    "east": [g(), g(t=(-1, 0), h=(-2, 0), legs="wide"), g(t=(3, 1), h=(5, 2), at=(1, 0), legs="step_a"), g(t=(3, 1), h=(5, 2), at=(1, 0), legs="step_a"), g(t=(2, 1), h=(4, 2), at=(1, 0), legs="step_a"),
             g(t=(2, 1), h=(3, 2), at=(1, 0), legs="step_a"), g(t=(1, 1), h=(3, 2), at=(1, 0), legs="step_a"), g(t=(1, 1), h=(2, 2), at=(1, 0), legs="step_a"),
             g(t=(1, 0), h=(0, -1), at=(1, 0), legs="wide"), g(t=(1, 0), h=(0, -1), at=(1, 0), legs="wide"), g(t=(0, 0), h=(0, 0), legs="wide"), g()],
}
CB["north"] = [g(b, t=(b.get("t", (0, 0))[0], -b.get("t", (0, 0))[1]), h=(b.get("h", (0, 0))[0], -b.get("h", (0, 0))[1])) for b in CB["south"]]
OPEN = {"south": ((16, 22), 0.75, 140, 5), "north": ((16, 21), 0.85, 130, 5), "east": ((17, 23), 0.8, 130, 5)}


def swing_c(face):
    path = {"south": CS, "north": CN, "east": CR}[face]
    out = []
    for i in range(12):
        l = far(CL[i]) if face == "east" else other(path[i])
        fx = []
        if i in (2, 3):
            fx = trail(face, "r")[i - 2] + (trail(face, "l")[i - 2] if face != "east" else [])
        elif i in (8, 9):
            mid, tall, sweep, w = OPEN[face]
            k, w, rim = (1, w, False) if i == 8 else (0.55, 4, True)
            fx = [("cut", "r", mid, tall, sweep * k, w, rim)]
            fx += [("cut", "l", flat(mid), tall, -sweep * k, w, rim)] if face != "east" else []
        out.append(g(body=CB[face][i], r=path[i], l=l, fx=fx))
    return out


SWINGS = {"a": swing_a, "b": swing_b, "c": swing_c}
SETS = {"a": ("a", "a", "a"), "b": ("a", "a", "b"), "c": ("a", "a", "c")}  # shown in the game: worn, blade, swing


def measure():
    """The usual grip (blade along the forearm) in every frame, and how far a hand and its blade go from frame to frame outside the blow."""
    for w, make in SWINGS.items():
        for face in rig.FACES:
            ps = make(face)
            off, step, turn = [], [], []
            for i, p in enumerate(ps):
                q = ps[(i + 1) % 12]
                for side in "rl":
                    off.append((round(abs((p[side]["a"] - forearm(face, side, p[side], p["body"].get("t", (0, 0))) + 180) % 360 - 180)), i, side))
                    if (i + 1) % 6 != 2:
                        step.append((round(math.dist(p[side]["p"][-1], q[side]["p"][-1]), 1), i, side))
                        turn.append((round(abs((p[side]["a"] - q[side]["a"] + 180) % 360 - 180)), i, side))
            print(f"{w} {face:5} off the forearm {max(off)}  hand moves {max(step)}  blade turns {max(turn)}")
            assert max(off)[0] <= WRIST, (w, face, [o for o in off if o[0] > WRIST])


def twin(swing, b):
    return f"body_d05_twin_{swing}_{b}.png"


def contact(b="a"):
    s = Image.new("RGBA", (13 * 60, 3 * len(SWINGS) * 48), GRASS)
    for y, (w, r) in enumerate((w, r) for w in SWINGS for r in range(3)):
        im = Image.open(OUT / twin(w, b))
        for x in range(13):
            s.alpha_composite(cell_of(im, 64, r, x).crop((2, 9, 62, 57)), (x * 60, y * 48))
    s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(OUT / "contact_d05.png")


def main():
    measure()
    for w, make in SWINGS.items():
        for b in D.KIND:
            rig.sheet("twin12", {face: [pose(face, b, **p) for p in make(face)] for face in rig.FACES}).save(OUT / twin(w, b))
            im = Image.open(OUT / twin(w, b))
            gif(f"thief_d05_twin_{w}_{b}.gif", [V.square(im, i + 1) for i in range(12)], MS)
    old = Image.open(OUT / V.twin("a", "a"))
    gif("thief_d05_before.gif", [V.square(old, i + 1) for i in range(8)], V.MS)
    contact()
    if "--copy" in sys.argv:
        for n, (k, b, w) in SETS.items():
            shutil.copyfile(OUT / D.sig(k, b), GAME / f"sig_thief_blades_d03_{n}.png")
            shutil.copyfile(OUT / twin(w, b), GAME / f"body_d05_twin_{n}.png")
            print("copied set", n)


if __name__ == "__main__":
    main()
