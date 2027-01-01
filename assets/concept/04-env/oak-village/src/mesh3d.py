# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""HD-2D (R96): the solids of this folder as real meshes with pixel textures, for game/view3d.

  uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/oak-village/src/mesh3d.py

Every primitive of ray.S (box, cylinder, cone, ball) becomes polygons; its material function is sampled at one texel a px of the model, picked
from the same palette ramps, WITHOUT the light bake.py paints in (the engine's sun does that). A crown's tufts become cards facing the camera,
lit by the normal of the round mass they sit on.

With --near: near.png, near.bin, near.json of the village round the square (near.py), only what the oak village has not.
Out: game/art/hd2d/solids.png (textures), solids.bin (gzip: the vertices, then the village's heights), solids.json (what is where in it).
The keys are layout.json's "solids" (SolidArt), so the game finds a mesh by the name it finds a picture by.
Space: model X right, Y toward the viewer, Z up (px) -> Godot (X, Z, Y) / 16. World px (x, y) -> ground (x, y / A) / 16: the game's oblique
ground is a real one seen from asin(A) = 38 degrees above.
"""
import gzip, json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[4]
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
import which  # noqa: E402
import bake, ground, kit, layout, ray  # noqa: E402

A = ray.A; NAME = "near" if which.NEAR else "solids"; GAME = ROOT / "game/art" / ("near_village" if which.NEAR else "oak_village"); OUT = ROOT / "game/art/hd2d"; U = 1 / 16; PITCH = math.asin(A)
CAM = np.array([0, math.cos(PITCH), math.sin(PITCH)])       # toward the camera (model space)
UPC = np.array([0, -math.sin(PITCH), math.cos(PITCH)])
FINE = 4                # dots to a px in the fine atlas
LIFT = -.15             # ramp steps the texture is lighter than a face straight in the 2D light: the engine's light only darkens
ATLAS_W = 2048; STEP = 4


class Atlas:
    def __init__(s): s.p, s.seen, s.fine, s.dots, s.plain = [], {}, {}, {}, set()
    def add(s, a, fine=None):
        """fine: what it is in the atlas FINE times as fine (hd2d-dungeon's bake), if that is not this one with its steps cut"""
        k = (a.shape, a.tobytes(), None if fine is None else fine.tobytes())
        if k not in s.seen:
            s.seen[k] = len(s.p); s.p.append(a)
            if fine is not None: s.fine[s.seen[k]] = fine
        return s.seen[k]
    def pack(s):
        """shelves; each patch with its rim repeated by a px"""
        order = sorted(range(len(s.p)), key=lambda i: (-s.p[i].shape[0], -s.p[i].shape[1])); x = y = row = 0; at = {}
        for i in order:
            h, w = s.p[i].shape[:2]; h += 2; w += 2; assert w <= ATLAS_W
            if x + w > ATLAS_W: y += row; x = row = 0
            at[i] = (x + 1, y + 1); x += w; row = max(row, h)
        H = y + row; H = 1 << math.ceil(math.log2(H)); im = np.zeros((H, ATLAS_W, 4), np.uint8)
        for i, (x, y) in at.items(): q = s.p[i]; im[y - 1:y + q.shape[0] + 1, x - 1:x + q.shape[1] + 1] = np.pad(q, ((1, 1), (1, 1), (0, 0)), "edge")
        s.at, s.size = at, (ATLAS_W, H); return im


AT = Atlas()


def paint(o, fa, p, shape, extra=0., mask=None):
    lv = o["base"] + np.broadcast_to(np.asarray(o["mat"](fa, p, o["h"]), float), (len(p),)) + extra + (0 if o["glow"] else LIFT)
    c = o["pal"].rgb[np.clip(np.round(lv), 0, len(o["pal"].rgb) - 1).astype(int)]; a = np.full(len(p), 255) if mask is None else mask * 255
    return np.dstack([c.reshape(*shape, 3), a.reshape(shape)]).astype(np.uint8)


class Mesh:
    def __init__(s): s.pos, s.nrm, s.uv, s.patch, s.ex, s.tint, s.idx = [], [], [], [], [], [], []
    def face(s, P, N, UV, patch, glow=0., sway=0., tint=1.):
        """a convex fan; UV in texels of its patch; wound for Godot (clockwise seen from outside)"""
        b = len(s.pos); P = np.asarray(P, float); N = np.broadcast_to(np.asarray(N, float), P.shape); m = P[:, [0, 2, 1]]; n = N.mean(0)[[0, 2, 1]]
        for q in range(len(P)): s.pos.append(m[q] * U); s.nrm.append(N[q][[0, 2, 1]]); s.uv.append(UV[q]); s.patch.append(patch); s.ex.append((sway * max(P[q][2], 0) * U, glow)); s.tint.append(tint)
        for q in range(1, len(P) - 1):
            c = np.cross(m[q] - m[0], m[q + 1] - m[0]); s.idx += [b, b + q + 1, b + q] if c @ n > 0 else [b, b + q, b + q + 1]


def close(o, t, shape, at, extra=0.):
    """t, the number of a face's patch; at(n): the face's axis and points, n times as close. A material that has a picture of its own in dots (mat.dots, a function of the
    same px, asked FINE times as close) leaves that in AT.dots, unless a face that has none has the same patch (AT.plain)"""
    dots = getattr(o["mat"], "dots", None)
    if dots is None: AT.plain.add(t)
    elif t not in AT.dots: AT.dots[t] = paint({**o, "mat": dots}, *at(FINE), (shape[0] * FINE, shape[1] * FINE), extra)
    return t


def drawn(o, axis, sign, p, shape, points):
    """a box's side: its picture, and its own in fine dots if the box has a "fine": a function (the box, axis, sign, the dots' places in the model, shape) -> rgba.
    "only": there is nothing of it in the other picture. None: there is nothing in either"""
    a = paint(o, np.full(len(p), axis), p, shape)
    if "fine" not in o: return close(o, AT.add(a), shape, lambda n: (np.full(len(p) * n * n, axis), points(n)))
    if o.get("only"): a[..., 3] = 0
    b = o["fine"](o, axis, sign, points(FINE) @ o["R"].T + o["c"], (shape[0] * FINE, shape[1] * FINE)); return AT.add(a, b) if a[..., 3].any() or b[..., 3].any() else None


def whole(o, a):
    """a round one's picture; "only": there is nothing of it but in fine dots"""
    if not o.get("only"): return AT.add(a)
    b = a.copy(); b[..., 3] = 0; return AT.add(b, a.repeat(FINE, 0).repeat(FINE, 1))


def grid(n, half): return -half + (np.arange(n) + .5) * 2 * half / n


UNDER = -.8      # a face that looks further down than this is left out; -2 for a model that the game turns over


def add_box(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]
    for a in range(3):
        u, v = [k for k in range(3) if k != a]
        if v != 2 and a != 2: u, v = v, u
        for sg in (-1, 1):
            n = R[:, a] * sg
            if n[2] < UNDER: continue
            nu, nv = max(1, round(2 * h[u])), max(1, round(2 * h[v]))

            def points(k):
                gu, gv = np.meshgrid(grid(nu * k, h[u]), grid(nv * k, h[v])); p = np.zeros((nu * nv * k * k, 3)); p[:, u], p[:, v], p[:, a] = gu.ravel(), gv.ravel(), sg * h[a]; return p
            t = drawn(o, a, sg, points(1), (nv, nu), points)
            if t is None: continue
            q = np.zeros((4, 3)); q[:, u] = np.array([-1, 1, 1, -1]) * h[u]; q[:, v] = np.array([-1, -1, 1, 1]) * h[v]; q[:, a] = sg * h[a]
            M.face(c + q @ R.T, n, [(0, 0), (nu, 0), (nu, nv), (0, nv)], t, float(o["glow"]), sway)


def add_round(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]; r, hz = h[0], h[2]; cone = o["k"] == "cone"; n = 6 if r < 1.6 else 8 if r < 5 else 14; rad = lambda z: r * (hz - z) / (2 * hz) if cone else r
    nu, nv = max(4, round(2 * math.pi * r)), max(1, round(2 * hz)); k = r / (2 * hz) if cone else 0.
    def at(n): gu, gv = np.meshgrid((np.arange(nu * n) + .5) / (nu * n) * 2 * math.pi - math.pi, grid(nv * n, hz)); q = np.array([rad(z) for z in gv.ravel()]); return np.zeros(gu.size, int), np.stack([np.cos(gu.ravel()) * q, np.sin(gu.ravel()) * q, gv.ravel()], 1)
    t = close(o, whole(o, paint(o, *at(1), (nv, nu))), (nv, nu), at)
    for i in range(n):
        a, b = (2 * math.pi * j / n - math.pi for j in (i, i + 1)); P, N, UV = [], [], []
        for th, z in ((a, -hz), (b, -hz), (b, hz), (a, hz)):
            w = rad(z); P.append((math.cos(th) * w, math.sin(th) * w, z)); m = np.array([math.cos(th), math.sin(th), k]); N.append(m / np.linalg.norm(m)); UV.append(((th + math.pi) / 2 / math.pi * nu, (z + hz) / (2 * hz) * nv))
        if cone: P[2] = P[3] = (0, 0, hz); P, N, UV = P[:3], N[:3], UV[:3]
        N = np.array(N) @ R.T
        M.face(c + np.array(P) @ R.T, N, UV, t, float(o["glow"]), sway)
    for sg in ((-1,) if cone else (-1, 1)):
        nn = R[:, 2] * sg
        if nn[2] < UNDER: continue
        m = max(1, round(2 * r))
        def end(n): gu, gv = np.meshgrid(grid(m * n, r), grid(m * n, r)); return np.full(gu.size, 2), np.stack([gu.ravel(), gv.ravel(), np.full(gu.size, sg * hz)], 1)
        t = close(o, whole(o, paint(o, *end(1), (m, m))), (m, m), end)
        ring = [(math.cos(2 * math.pi * j / n) * r, math.sin(2 * math.pi * j / n) * r, sg * hz) for j in range(n)]; M.face(c + np.array(ring) @ R.T, nn, [((x + r) / (2 * r) * m, (y + r) / (2 * r) * m) for x, y, _ in ring], t, float(o["glow"]), sway)


def mass(o, P):
    """a leaf's light: the normal of the round mass, and how deep it lies in it"""
    c, rad, mix = o["nc"]; v = (np.asarray(P) - c) / rad; ln = np.linalg.norm(v, axis=-1, keepdims=True); return v / np.maximum(ln, 1e-6), float(np.clip(.95 - ln.mean(), 0, 1))


def add_ball(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]; big = max(h); n, m = (6, 4) if big < 2.6 else (8, 5) if big < 7 else (12, 8)
    nu, nv = max(4, round(2 * math.pi * max(h[0], h[1]))), max(2, round(math.pi * max(h[2], h.mean()))); core = o["nc"] is not None
    def at(k):
        gu, gv = np.meshgrid((np.arange(nu * k) + .5) / (nu * k) * 2 * math.pi - math.pi, (np.arange(nv * k) + .5) / (nv * k) * math.pi - math.pi / 2)
        return np.zeros(gu.size, int), np.stack([np.cos(gv.ravel()) * np.cos(gu.ravel()), np.cos(gv.ravel()) * np.sin(gu.ravel()), np.sin(gv.ravel())], 1) * h
    t = close(o, AT.add(paint(o, *at(1), (nv, nu), 1.2 if core else 0.)), (nv, nu), at, 1.2 if core else 0.)
    for j in range(m):
        for i in range(n):
            P, N, UV = [], [], []
            for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                th, ph = 2 * math.pi * a / n - math.pi, math.pi * b / m - math.pi / 2; e = np.array([math.cos(ph) * math.cos(th), math.cos(ph) * math.sin(th), math.sin(ph)]); P.append(e * h); q = e / h; N.append(q / np.linalg.norm(q)); UV.append(((th + math.pi) / 2 / math.pi * nu, (ph + math.pi / 2) / math.pi * nv))
            if j == 0: P, N, UV = [P[0], P[2], P[3]], [N[0], N[2], N[3]], [UV[0], UV[2], UV[3]]
            if j == m - 1: P, N, UV = P[:3], N[:3], UV[:3]
            P = c + np.array(P) @ R.T; N = np.array(N) @ R.T
            if N.mean(0)[2] < -.75: continue
            M.face(P, N, UV, t, float(o["glow"]), sway, .8 if core else 1.)


def add_tuft(M, o, sway, k):
    """a tuft of leaves: a card with a ragged round picture"""
    h, c = o["h"], o["c"]; w, t_ = h[0] * 1.24, h[0] * 1.08; nu, nv = max(4, round(2 * w)), max(4, round(2 * t_)); gu, gv = np.meshgrid(grid(nu, w), grid(nv, t_)); x, y = gu.ravel(), gv.ravel(); e = (x / w) ** 2 + (y / t_) ** 2
    rag = kit.hsh(np.floor(x / 2.2 + 90).astype(int), np.floor(y / 1.8 + 90).astype(int), np.full(len(x), k)); on = e < .52 + rag * .5
    dep = np.sqrt(np.clip(1 - e, 0, 1)) * h[0]; p = np.stack([x, dep, y], 1); tex = AT.add(paint(o, np.zeros(len(p), int), p, (nv, nu), np.clip(-y / t_, -1, 1) * .75 + e * .35 - .25, on))
    m = c + CAM * h[0] * .4; X = np.array([1., 0, 0]); P = np.array([m - X * w - UPC * t_, m + X * w - UPC * t_, m + X * w + UPC * t_, m - X * w + UPC * t_]); N, deep = mass(o, P); N = N * .8 + CAM * .35; N /= np.linalg.norm(N, axis=1, keepdims=True); b = len(M.pos)
    for q in range(4): M.pos.append(P[q][[0, 2, 1]] * U); M.nrm.append(N[q][[0, 2, 1]]); M.uv.append([(0, 0), (nu, 0), (nu, nv), (0, nv)][q]); M.patch.append(tex); M.ex.append((sway * max(P[q][2], 0) * U, 0.)); M.tint.append(1 - deep * .45)
    M.idx += [b, b + 2, b + 1, b, b + 3, b + 2]


def mesh(s, sway=0.):
    M = Mesh()
    for k, o in enumerate(s.o):
        if o["k"] == "box": add_box(M, o, sway)
        elif o["k"] in ("cyl", "cone"): add_round(M, o, sway)
        elif o["nc"] is not None and max(o["h"]) < o["nc"][1][0] * .7: add_tuft(M, o, sway, k)
        else: add_ball(M, o, sway)
    return M


def heights():
    """the village's real ground: its banks and the pond's bed, px of height at every 4th px"""
    fd = ground.fields(); PH, PW = fd["face"].shape; T = ground.lift(fd)
    ys, xs = np.minimum(np.arange(PH // STEP + 1) * STEP, PH - 1), np.minimum(np.arange(PW // STEP + 1) * STEP, PW - 1); return T[np.ix_(ys, xs)].astype(np.float32), (PW, PH)


def main():
    v, sails = layout.village(); L = json.loads((GAME / "layout.json").read_text()); HM, size = heights(); meshes = {}
    for name in L["solids"]:
        k = name.removeprefix(which.PRE)
        if k == "tower": continue  # the pictures need it apart for the sort; the chapel's mesh has it
        spec = v.specs.get(k) or v.looks[k]; s = bake.build(spec)
        if spec["part"] and k != "chapel": s.o = [o for o in s.o if o["part"] == spec["part"]]
        meshes[name] = mesh(s, .02 if k == "oak" or k.startswith("bush") else .03 if k.startswith("tree_") or k == "reeds" else 0.)
    im = AT.pack(); OUT.mkdir(exist_ok=True); Image.fromarray(im).save(OUT / f"{NAME}.png", optimize=True); W, H = AT.size; blob, info = bytearray(), {}
    for k, M in meshes.items():
        off = np.array([AT.at[q] for q in M.patch], float); uv = (np.array(M.uv, float) + off) / (W, H); n = len(M.pos)
        info[k] = dict(at=len(blob), verts=n, tris=len(M.idx) // 3)
        for a, d in ((M.pos, np.float32), (M.nrm, np.float32), (uv, np.float32), (M.ex, np.float32), (M.tint, np.float32), (M.idx, np.int32)): blob += np.asarray(a, d).tobytes()
    at = len(blob); blob += HM.tobytes(); (OUT / f"{NAME}.bin").write_bytes(gzip.compress(bytes(blob), 9, mtime=0))
    out = dict(a=A, bytes=len(blob), meshes=info, heights=dict(at=at, w=HM.shape[1], h=HM.shape[0], step=STEP, size=list(size)))
    (OUT / f"{NAME}.json").write_text(json.dumps(out, separators=(",", ":")), encoding="utf-8", newline="\n")
    print("atlas", im.shape, "patches", len(AT.p), "meshes", len(meshes), "raw MB", round(len(blob) / 1e6, 1), "gz MB", round((OUT / f"{NAME}.bin").stat().st_size / 1e6, 1))


if __name__ == "__main__": main()
