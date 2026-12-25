# 시프 시안 4차: 휘두르기만 다시 (사람: "단검 공격모션은 여전히 어색한데? 다른 게임에서 레퍼런스 따와보자"). 생성 0회, thief.py와 같은 조각 인형.
# 다른 게임에서는 자세와 시간의 짜임만 읽었다(무엇을 보고 무엇을 가져왔는지는 ../prompts.md). 그 게임의 그림은 저장소에 없고 어디에도 넣지 않았다.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief4.py [--copy]
#   휘두르기 셋: a 굵은 초승달 / b 뛰어들어 돌기 / c 주먹처럼 지르기. 멘 모습과 단검은 3차(thief3.py) 그대로
#   ../body_d04_twin_<휘두르기>_<칼>.png  ../thief_d04_twin_<휘두르기>_<칼>.gif  ../contact_d04.png
#   --copy  묶음 셋(SETS)을 game/art/fable/draft/로 (--test-look=thief-<a|b|c>가 읽는다)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Fourth drafts for the thief: the swing only, after other games' dagger attacks."""
import math, shutil, sys
from PIL import Image
import thief as T
import thief3 as D
from thief import rig, ring, turned, OUT, GAME, GRASS, cell_of

GROUND = D.GROUND
# One cut = wind-up, blow, hold, back. Together 0.4 s as before, so the attack rate stays; only the shares differ (the third drafts: 100 each)
MS = [100, 50, 100, 150] * 2


def held(b):
    """The blade in the fist: steel and a dark collar. The brass and the pommel are left out (beside the hand they read as a longer arm)."""
    def shape(u, v):
        q = D.KIND[b](D.STEEL[b])(u, v)
        return q if q in ("1", "2") else "7" if 1 <= u < D.FOOT and abs(v) <= 0.7 else None
    return shape


def moon(cx, cy, rx, ry, a0, a1, w, rim=False):
    """The cut as one shape: a crescent along the ellipse from a0 to a1 (degrees clockwise from up), w px at its thickest, both ends pointed.
    rim: what is left of it a moment later, its outer edge in pieces."""
    out = {}
    for y in range(int(cy - ry) - 2, min(int(cy + ry) + 3, GROUND + 1)):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d, a = math.hypot(dx, dy), math.degrees(math.atan2(dx, -dy))
            for k in (-360, 0, 360):
                s = (a + k - a0) / (a1 - a0)  # 0 = where it began, 1 = the blade
                if 0 <= s <= 1:
                    deep = math.sin(math.pi * s ** 1.3) * w * math.hypot(dx, dy) / max(math.hypot(dx * rx, dy * ry), 1)
                    if rim:
                        if 1 - max(deep * 0.3, 1 / min(rx, ry)) <= d <= 1 and s > 0.3 and int(s * 11) % 4 != 1:
                            out[(x, y)] = "2" if s < 0.7 else "1"
                    elif 1 - max(deep, 0.9 / min(rx, ry)) <= d <= 1:
                        out[(x, y)] = "1" if d > 1 - deep * 0.72 else "2"
    return out


def dart(p0, p1, w, rim=False):
    """A straight thrust as one shape: a spindle from p0 to p1, thickest near p1."""
    out = {}
    n = math.dist(p0, p1)
    for y in range(int(min(p0[1], p1[1]) - w) - 1, min(int(max(p0[1], p1[1]) + w) + 2, GROUND + 1)):
        for x in range(int(min(p0[0], p1[0]) - w) - 1, int(max(p0[0], p1[0]) + w) + 2):
            d, s = rig.seg((x + 0.5, y + 0.5), p0, p1)
            half = max(w / 2 * math.sin(math.pi * s ** 1.6), 0.5)
            if 0 < s < 1 and d <= half:
                if not rim:
                    out[(x, y)] = "1" if d <= half * 0.6 or s > 0.7 else "2"
                elif d <= 0.5 and int(s * n) % 5 < 3:
                    out[(x, y)] = "2"
    return out


def pose(face, b, r=None, l=None, fx=(), at=(0, 0), view=None, **k):
    """r, l: (hand, blade angle or None = not drawn, "front" | "back"), None = the arm out of sight. fx: (layer, "front" | "back").
    at: the whole figure moved. view: the body seen from another side (a turn)."""
    p = dict(k, under=[], over=[])
    layers = []
    for side, h in (("r", r), ("l", l)):
        if h is None:
            p[side] = "hide"
            continue
        hand, angle, z = h
        p[side] = hand
        if z == "back":
            p[side + "z"] = "back"
        if angle is None:
            continue
        x, y = hand[-1] if isinstance(hand, list) else hand
        lay = turned(held(b), (x, y), angle, flip=1 if side == "r" else -1)
        lay = {q: c for q, c in ({q: "A" for q in ring(lay)} | lay).items() if q[1] + at[1] <= GROUND}
        layers.append((z, lay | {(x - 1, y - 1): "M", (x, y - 1): "I", (x - 1, y): "I", (x, y): "O"}))
    for z, lay in layers:
        p["under" if z == "back" else "over"].append(lay)
    c, head, torso = rig.compose(view or face, p)
    rig.check(c, head, torso)
    c = rig.move(c, *at)
    for lay, z in fx:
        c = lay | c if z == "back" else c | lay
    return {"px": c}


def mirror(q):
    """The other hand's cut, south and north: the arms, the lean and the crescents changed over (the face and the light stay)."""
    m = lambda h: None if h is None else (T._m(h[0]), None if h[1] is None else -h[1], h[2])
    out = dict(q, r=m(q.get("l")), l=m(q.get("r")))
    for key in ("t", "h", "at"):
        if key in q:
            out[key] = (-q[key][0], q[key][1])
    out["legs"] = {"step_l": "step_r", "step_r": "step_l"}.get(q.get("legs"), q.get("legs", "stand"))
    out["fx"] = [({(31 - x, y): c for (x, y), c in la.items()}, z) for la, z in q.get("fx", ())]
    return out


def both(ps):
    return ps + [mirror(p) for p in ps]


g = dict
F, K = "front", "back"
# a: one thick crescent in front of the body says the cut; in the blow itself no blade is drawn. The idle hand is out of sight.
AS = both([
    g(t=(-1, 0), h=(-2, 0), legs="wide", r=((7, 18), 212, F), l=((20, 26), None, F)),
    g(t=(2, 2), h=(3, 2), legs="wide", r=((23, 28), None, F), fx=[(moon(16, 22, 16, 12.5, 292, 96, 7.5), F)]),
    g(t=(2, 2), h=(3, 2), legs="wide", r=((24, 26), 165, F), fx=[(moon(16, 22, 16, 12.5, 275, 112, 5, True), F)]),
    g(t=(1, 1), h=(1, 1), legs="wide", r=((22, 26), 178, F), l=((23, 24), None, F)),
])
AN = both([
    g(t=(1, 0), h=(2, 0), legs="wide", r=((25, 18), 148, F)),
    g(t=(-2, -1), h=(-3, -1), legs="wide", r=([(12, 21), (6, 18)], None, K), fx=[(moon(15, 20, 16, 14.5, 84, -78, 8), K)]),
    g(t=(-2, -1), h=(-3, -1), legs="wide", r=([(12, 21), (6, 18)], 8, K), fx=[(moon(15, 20, 16, 14.5, 70, -45, 5, True), K)]),
    g(t=(-1, 0), h=(-1, 0), legs="wide", r=([(12, 23), (7, 21)], -5, K)),
])
AE = [
    g(t=(-1, 0), h=(-2, 0), legs="wide", r=((8, 18), 205, K), l=((21, 25), None, K)),
    g(t=(3, 1), h=(4, 1), at=(1, 0), legs="step_a", r=((27, 26), None, F), fx=[(moon(20, 23, 17, 12, -25, 150, 8), F)]),
    g(t=(3, 1), h=(4, 1), at=(1, 0), legs="step_a", r=((27, 25), 165, F), fx=[(moon(20, 23, 17, 12, 0, 140, 5, True), F)]),
    g(t=(1, 1), h=(2, 1), legs="step_a", r=((23, 26), 180, F)),
    g(t=(-1, 1), h=(0, 1), legs="wide", r=((13, 26), None, F), l=((8, 24), 190, K)),
    g(t=(3, 0), h=(4, 0), at=(1, 0), legs="step_b", l=((28, 20), None, K), fx=[(moon(20, 22, 17, 12, 150, -15, 8), F)]),
    g(t=(3, 0), h=(4, 0), at=(1, 0), legs="step_b", l=((28, 19), 132, F), fx=[(moon(20, 22, 17, 12, 130, 0, 5, True), F)]),
    g(t=(1, 0), h=(2, 0), legs="step_b", r=((12, 24), None, F), l=((25, 21), 150, F)),
]
# b: the whole body: up on the toes with both blades high, down into a low lunge with both, then a turn on the spot with the arms out
BS = [
    g(t=(0, -1), h=(0, -1), at=(0, -1), legs="stand", r=((7, 18), 215, F), l=((25, 18), 145, F)),
    g(t=(0, 2), h=(0, 4), legs="wide", r=((13, 30), None, F), l=((19, 30), None, F),
      fx=[(moon(12, 22, 12, 12, 330, 182, 6.5), F), (moon(20, 22, 12, 12, 30, 178, 6.5), F)]),
    g(t=(0, 2), h=(0, 4), legs="wide", r=((9, 29), 312, F), l=((23, 29), 48, F),
      fx=[(moon(12, 22, 12, 12, 290, 200, 4, True), F), (moon(20, 22, 12, 12, 70, 160, 4, True), F)]),
    g(t=(0, 2), h=(0, 3), legs="wide", r=((8, 28), 325, F), l=((24, 28), 35, F)),
    g(t=(0, 1), h=(0, 1), legs="wide", view="north", r=((22, 28), 78, F), l=((10, 28), 282, F)),
    g(t=(0, -1), h=(0, -1), at=(0, -3), legs="step_l", r=((6, 24), None, F), l=((26, 24), None, F),
      fx=[(moon(16, 23, 19, 7, 285, 75, 5), F), (moon(16, 23, 19, 7, -70, 70, 3), K)]),
    g(t=(0, -1), h=(0, -1), at=(0, -2), legs="step_l", r=((6, 24), 205, F), l=((26, 24), 155, F), fx=[(moon(16, 23, 19, 7, 260, 95, 4, True), F)]),
    g(t=(0, 1), h=(0, 1), legs="wide", r=((8, 26), 195, F), l=((24, 26), 165, F)),
]
BN = [
    g(t=(0, 1), h=(0, 1), legs="wide", r=((24, 28), 40, F), l=((8, 28), -40, F)),
    g(t=(0, -1), h=(0, -2), at=(0, -1), legs="stand", r=([(19, 20), (22, 14)], None, K), l=([(13, 20), (10, 14)], None, K),
      fx=[(moon(20, 19, 12, 14, 130, -2, 6.5), K), (moon(12, 19, 12, 14, 230, 362, 6.5), K)]),
    g(t=(0, -1), h=(0, -2), at=(0, -1), legs="stand", r=([(19, 20), (24, 14)], -28, K), l=([(13, 20), (8, 14)], 28, K),
      fx=[(moon(20, 19, 12, 14, 100, 30, 4, True), K), (moon(12, 19, 12, 14, 260, 330, 4, True), K)]),
    g(t=(0, 0), h=(0, 0), legs="wide", r=([(20, 22), (25, 18)], -15, K), l=([(12, 22), (7, 18)], 15, K)),
    g(t=(0, 1), h=(0, 1), legs="wide", view="south", r=((10, 28), 282, F), l=((22, 28), 78, F)),
    g(t=(0, -1), h=(0, -1), at=(0, -3), legs="step_l", r=((26, 24), None, F), l=((6, 24), None, F),
      fx=[(moon(16, 22, 19, 7, 285, 435, 5), K), (moon(16, 23, 19, 7, 250, 110, 3), F)]),
    g(t=(0, -1), h=(0, -1), at=(0, -2), legs="step_l", r=((26, 24), 25, F), l=((6, 24), -25, F), fx=[(moon(16, 22, 19, 7, 290, 430, 4, True), K)]),
    g(t=(0, 1), h=(0, 1), legs="wide", r=((25, 27), 35, F), l=((7, 27), -35, F)),
]
BE = [
    g(t=(-1, -1), h=(-2, -1), at=(-1, -1), legs="stand", r=((9, 18), 205, F), l=((22, 17), 150, F)),
    g(t=(3, 2), h=(6, 4), at=(2, 0), legs="step_a", r=((25, 29), None, F), l=((27, 27), None, K), fx=[(moon(21, 22, 17, 12.5, -30, 160, 8), F)]),
    g(t=(3, 2), h=(6, 4), at=(2, 0), legs="step_a", r=((27, 28), 40, F), l=((26, 24), None, K), fx=[(moon(21, 22, 17, 12.5, 0, 140, 5, True), F)]),
    g(t=(2, 2), h=(4, 3), at=(2, 0), legs="step_a", r=((24, 29), 45, F)),
    g(t=(0, 1), h=(0, 1), at=(2, 0), legs="wide", view="north", r=((22, 28), 78, F), l=((10, 28), 282, F)),
    g(t=(0, -1), h=(1, -1), at=(3, -3), legs="step_b", r=((7, 24), None, F), l=((26, 22), None, K),
      fx=[(moon(19, 22, 19, 7, 285, 75, 5), F), (moon(19, 22, 19, 7, -70, 70, 3), K)]),
    g(t=(0, -1), h=(1, -1), at=(3, -2), legs="step_b", r=((7, 24), 200, F), l=((27, 22), 160, F), fx=[(moon(19, 22, 19, 7, 220, 85, 4, True), F)]),
    g(t=(0, 1), h=(1, 1), at=(1, 0), legs="wide", r=((8, 26), 185, F), l=((26, 25), 165, F)),
]
# c: a boxer's jab and cross: the fist goes straight at the target and stays there, the blade stands across it
CS = both([
    g(t=(-1, 0), h=(-1, 0), legs="wide", r=((8, 22), 200, F), l=((20, 25), None, F)),
    g(t=(1, 2), h=(1, 3), legs="step_l", r=((15, 31), None, F), fx=[(dart((14, 22), (16, 35.5), 7), F)]),
    g(t=(1, 2), h=(1, 3), legs="step_l", r=((15, 31), 262, F), fx=[(dart((15, 28), (16, 35), 7, True), F)]),
    g(t=(0, 1), h=(0, 1), legs="wide", r=((13, 29), 262, F), l=((23, 23), None, F)),
])
CN = both([
    g(t=(1, 0), h=(1, 0), legs="wide", r=((25, 22), 145, F)),
    g(t=(-1, -1), h=(-2, -1), legs="step_l", r=([(18, 18), (18, 10)], None, K), fx=[(dart((18, 20), (18, 0), 7), K)]),
    g(t=(-1, -1), h=(-2, -1), legs="step_l", r=([(18, 18), (18, 9)], 78, K), fx=[(dart((18, 10), (18, 0), 7, True), K)]),
    g(t=(0, 0), h=(0, 0), legs="wide", r=([(20, 22), (21, 13)], 78, K)),
])
CE = [
    g(t=(-1, 0), h=(-1, 0), legs="wide", r=((8, 23), 195, K), l=((21, 23), None, K)),
    g(t=(3, 0), h=(4, 1), at=(1, 0), legs="step_a", r=((28, 24), None, F), fx=[(dart((15, 24), (40, 24), 7), F)]),
    g(t=(3, 0), h=(4, 1), at=(1, 0), legs="step_a", r=((28, 24), 175, F), fx=[(dart((26, 24), (41, 24), 7, True), F)]),
    g(t=(2, 0), h=(2, 0), at=(1, 0), legs="step_a", r=((25, 25), 180, F)),
    g(t=(0, 0), h=(1, 0), legs="wide", r=((18, 26), None, F), l=((9, 23), 190, K)),
    g(t=(4, 0), h=(5, 1), at=(2, 0), legs="step_b", l=((30, 23), None, F), fx=[(dart((17, 23), (42, 23), 7), F)]),
    g(t=(4, 0), h=(5, 1), at=(2, 0), legs="step_b", l=((30, 23), 168, F), fx=[(dart((28, 23), (43, 23), 7, True), F)]),
    g(t=(1, 0), h=(2, 0), at=(1, 0), legs="step_b", r=((12, 25), None, F), l=((26, 24), 178, F)),
]
SWINGS = {"a": {"south": AS, "east": AE, "north": AN}, "b": {"south": BS, "east": BE, "north": BN}, "c": {"south": CS, "east": CE, "north": CN}}
SETS = {"a": ("a", "a", "a"), "b": ("a", "a", "b"), "c": ("a", "a", "c")}  # shown in the game: worn, blade, swing


def measure():
    """The blade stands across the forearm in every frame it is drawn in (reverse grip; along it = the usual grip), and how the frames differ."""
    for w, faces in SWINGS.items():
        for face, ps in faces.items():
            angles, wide, lean = [], [], []
            for p in ps:
                seen = p.get("view") or face
                for side in "rl":
                    if p.get(side) and p[side][1] is not None:
                        angles.append(D.bent(seen, g(p, **{side: p[side][0], side + "a": p[side][1]}), side))
                bare = pose(face, "a", **dict(p, fx=()))["px"]
                wide.append(max(x for x, _ in bare) - min(x for x, _ in bare) + 1)
                lean.append(tuple(a + b for a, b in zip(p.get("h", (0, 0)), p.get("at", (0, 0)))))
            print(f"{w} {face:5} off the forearm {min(angles):.0f}+  width {wide}  head moved {lean}")
            assert min(angles) >= 50, (w, face, [round(x) for x in angles])


def twin(swing, b):
    return f"body_d04_twin_{swing}_{b}.png"


def square(im, col):
    """South, east / north, west in one picture, 5x."""
    out = Image.new("RGBA", (2 * 58, 2 * 46), GRASS)
    for i, (r, west) in enumerate(((0, 0), (1, 0), (2, 0), (1, 1))):
        c = cell_of(im, 64, r, col)
        c = c.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if west else c
        out.alpha_composite(c.crop((3, 10, 61, 56)), (i % 2 * 58, i // 2 * 46))
    return out.resize((out.width * 5, out.height * 5), Image.NEAREST)


def contact(b="a"):
    s = Image.new("RGBA", (9 * 60, 9 * 50), GRASS)
    for y, (w, r) in enumerate((w, r) for w in SWINGS for r in range(3)):
        im = Image.open(OUT / twin(w, b))
        for x in range(9):
            s.alpha_composite(cell_of(im, 64, r, x).crop((2, 8, 62, 58)), (x * 60, y * 50))
    s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(OUT / "contact_d04.png")


def main():
    measure()
    for w, faces in SWINGS.items():
        for b in D.KIND:
            rig.sheet("twin", {face: [pose(face, b, **p) for p in ps] for face, ps in faces.items()}).save(OUT / twin(w, b))
            im = Image.open(OUT / twin(w, b))
            T.gif(f"thief_d04_twin_{w}_{b}.gif", [square(im, i + 1) for i in range(8)], MS)
    old = Image.open(OUT / D.twin("a", "a"))
    T.gif("thief_d04_before.gif", [square(old, i + 1) for i in range(8)], 100)
    contact()
    if "--copy" in sys.argv:
        for n, (k, b, w) in SETS.items():
            shutil.copyfile(OUT / D.sig(k, b), GAME / f"sig_thief_blades_d03_{n}.png")
            shutil.copyfile(OUT / twin(w, b), GAME / f"body_d04_twin_{n}.png")
            print("copied set", n)


if __name__ == "__main__":
    main()
