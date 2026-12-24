# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""HD-2D trial: the oak village's solids (assets/concept/04-env/oak-village/src, read only) as real meshes with pixel textures.

  uv run -q --python 3.14.6 --with pillow --with numpy tools/bake3d.py

Every primitive of ray.S (box, cylinder, cone, ball) becomes polygons; its material function is sampled at one texel a px of the model, picked
from the same palette ramps, WITHOUT the light the 2D baker paints in (the engine's sun does that). A crown's tufts become cards facing the
camera, lit by the normal of the round mass they sit on.

Out: data/models.bin (vertices), data/scene.json (what is where), art/atlas.png, data/height.bin.
Space: model X right, Y toward the viewer, Z up (px) -> Godot (X, Z, Y) / 16. Village px (x, y) -> ground (x, y / A): the game's oblique ground
is a real one seen from asin(A) = 38 degrees above.
"""
import json, math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent.parent; ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets/concept/04-env/oak-village/src")); sys.dont_write_bytecode = True
import bake, ground, kit, layout, ray, things  # noqa: E402

A = ray.A; GAME = ROOT / "game/art/oak_village"; U = 1 / 16; PITCH = math.asin(A)
CAM = np.array([0, math.cos(PITCH), math.sin(PITCH)])       # toward the camera (model space)
UPC = np.array([0, -math.sin(PITCH), math.cos(PITCH)])
LIFT = -.15             # ramp steps the texture is lighter than a face straight in the 2D light: the engine's light only darkens
RISE = 1.3              # a px of the painted bank -> px of real height
ATLAS_W = 2048


class Atlas:
    def __init__(s): s.p, s.seen = [], {}
    def add(s, a):
        k = (a.shape, a.tobytes())
        if k not in s.seen: s.seen[k] = len(s.p); s.p.append(a)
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


def grid(n, half): return -half + (np.arange(n) + .5) * 2 * half / n


def add_box(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]
    for a in range(3):
        u, v = [k for k in range(3) if k != a]
        if v != 2 and a != 2: u, v = v, u
        for sg in (-1, 1):
            n = R[:, a] * sg
            if n[2] < -.8: continue
            nu, nv = max(1, round(2 * h[u])), max(1, round(2 * h[v])); gu, gv = np.meshgrid(grid(nu, h[u]), grid(nv, h[v])); p = np.zeros((nu * nv, 3)); p[:, u], p[:, v], p[:, a] = gu.ravel(), gv.ravel(), sg * h[a]
            t = AT.add(paint(o, np.full(len(p), a), p, (nv, nu))); q = np.zeros((4, 3)); q[:, u] = np.array([-1, 1, 1, -1]) * h[u]; q[:, v] = np.array([-1, -1, 1, 1]) * h[v]; q[:, a] = sg * h[a]
            M.face(c + q @ R.T, n, [(0, 0), (nu, 0), (nu, nv), (0, nv)], t, float(o["glow"]), sway)


def add_round(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]; r, hz = h[0], h[2]; cone = o["k"] == "cone"; n = 6 if r < 1.6 else 8 if r < 5 else 14; rad = lambda z: r * (hz - z) / (2 * hz) if cone else r
    nu, nv = max(4, round(2 * math.pi * r)), max(1, round(2 * hz)); gu, gv = np.meshgrid((np.arange(nu) + .5) / nu * 2 * math.pi - math.pi, grid(nv, hz)); q = np.array([rad(z) for z in gv.ravel()])
    p = np.stack([np.cos(gu.ravel()) * q, np.sin(gu.ravel()) * q, gv.ravel()], 1); t = AT.add(paint(o, np.zeros(len(p), int), p, (nv, nu))); k = r / (2 * hz) if cone else 0.
    for i in range(n):
        a, b = (2 * math.pi * j / n - math.pi for j in (i, i + 1)); P, N, UV = [], [], []
        for th, z in ((a, -hz), (b, -hz), (b, hz), (a, hz)):
            w = rad(z); P.append((math.cos(th) * w, math.sin(th) * w, z)); m = np.array([math.cos(th), math.sin(th), k]); N.append(m / np.linalg.norm(m)); UV.append(((th + math.pi) / 2 / math.pi * nu, (z + hz) / (2 * hz) * nv))
        if cone: P[2] = P[3] = (0, 0, hz); P, N, UV = P[:3], N[:3], UV[:3]
        N = np.array(N) @ R.T
        M.face(c + np.array(P) @ R.T, N, UV, t, float(o["glow"]), sway)
    for sg in ((-1,) if cone else (-1, 1)):
        nn = R[:, 2] * sg
        if nn[2] < -.8: continue
        m = max(1, round(2 * r)); gu, gv = np.meshgrid(grid(m, r), grid(m, r)); p = np.stack([gu.ravel(), gv.ravel(), np.full(m * m, sg * hz)], 1); t = AT.add(paint(o, np.full(len(p), 2), p, (m, m)))
        ring = [(math.cos(2 * math.pi * j / n) * r, math.sin(2 * math.pi * j / n) * r, sg * hz) for j in range(n)]; M.face(c + np.array(ring) @ R.T, nn, [((x + r) / (2 * r) * m, (y + r) / (2 * r) * m) for x, y, _ in ring], t, float(o["glow"]), sway)


def mass(o, P):
    """a leaf's light: the normal of the round mass, and how deep it lies in it"""
    c, rad, mix = o["nc"]; v = (np.asarray(P) - c) / rad; ln = np.linalg.norm(v, axis=-1, keepdims=True); return v / np.maximum(ln, 1e-6), float(np.clip(.95 - ln.mean(), 0, 1))


def add_ball(M, o, sway):
    h, R, c = o["h"], o["R"], o["c"]; big = max(h); n, m = (6, 4) if big < 2.6 else (8, 5) if big < 7 else (12, 8)
    nu, nv = max(4, round(2 * math.pi * max(h[0], h[1]))), max(2, round(math.pi * max(h[2], h.mean()))); gu, gv = np.meshgrid((np.arange(nu) + .5) / nu * 2 * math.pi - math.pi, (np.arange(nv) + .5) / nv * math.pi - math.pi / 2)
    d = np.stack([np.cos(gv.ravel()) * np.cos(gu.ravel()), np.cos(gv.ravel()) * np.sin(gu.ravel()), np.sin(gv.ravel())], 1); core = o["nc"] is not None; t = AT.add(paint(o, np.zeros(len(d), int), d * h, (nv, nu), 1.2 if core else 0.))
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


def card(M, im, x, y, z, w, h, sway, lift=0., tint=1.):
    """an upright picture with its foot on (x, y, z), as tall as it looks straight on"""
    tex = AT.add(im); H = h / math.cos(PITCH); P = [(x - w / 2, y, z + H + lift), (x + w / 2, y, z + H + lift), (x + w / 2, y, z + lift), (x - w / 2, y, z + lift)]; b = len(M.pos); iw, ih = im.shape[1], im.shape[0]
    for q in range(4): M.pos.append(np.array(P[q])[[0, 2, 1]] * U); M.nrm.append(np.array([0, .94, .34])); M.uv.append([(0, 0), (iw, 0), (iw, ih), (0, ih)][q]); M.patch.append(tex); M.ex.append((sway * (H * U if q < 2 else 0), 0.)); M.tint.append(tint)
    M.idx += [b, b + 1, b + 2, b, b + 2, b + 3]


def main():
    v, sails = layout.village(); L = json.loads((GAME / "layout.json").read_text()); fd = ground.fields(); PH, PW = fd["face"].shape; rng = random.Random(9)
    # ---- real heights: the banks and the pond's bed (px of height a px of the village)
    high = np.maximum(fd["high"], 1)[None, :].astype(float); t = np.clip(fd["face"] / high, 0, 1); T = np.where(fd["face"] > 0, 1 - np.clip((t - .08) / .8, 0, 1), np.where(fd["inside"], 1., 0.)) * fd["high"][None, :] * RISE
    ramp = (fd["dirt"] < 6) & (np.abs(np.arange(PH)[:, None] - 0) >= 0); K = np.ones(31) / 31; smooth = T.copy()
    for _ in range(2): smooth = np.apply_along_axis(lambda q: np.convolve(np.pad(q, 15, "edge"), K, "valid"), 0, smooth)
    near = np.zeros_like(fd["slope"])
    for q in range(-26, 27): near |= np.roll(fd["slope"], q, 0)
    w = near.astype(float); k2 = np.ones(13) / 13
    for ax in (0, 1): w = np.apply_along_axis(lambda q: np.convolve(np.pad(q, 6, "edge"), k2, "valid"), ax, w)
    T = T * (1 - w) + smooth * w; pond = np.clip(-fd["pond"] / 7, 0, 1) * 7.; T = T - pond
    step = 4; HM = np.zeros((PH // step + 1, PW // step + 1), np.float32)
    for j in range(HM.shape[0]):
        for i in range(HM.shape[1]): HM[j, i] = T[min(PH - 1, j * step), min(PW - 1, i * step)]
    def hat(x, y): x = min(max(x / step, 0), HM.shape[1] - 1.001); y = min(max(y / step, 0), HM.shape[0] - 1.001); i, j = int(x), int(y); a, b = x - i, y - j; return float((HM[j, i] * (1 - a) + HM[j, i + 1] * a) * (1 - b) + (HM[j + 1, i] * (1 - a) + HM[j + 1, i + 1] * a) * b)
    # ---- the solids
    meshes, inst = {}, []; skip = {"tower"}
    for e in v.pieces:
        k = e["solid"]
        if "until" in e or k in skip: continue
        if k not in meshes:
            s = bake.build(v.specs[k]); part = v.specs[k]["part"]
            if part and k != "chapel": s.o = [o for o in s.o if o["part"] == part]
            meshes[k] = mesh(s, .02 if k in ("oak",) or k.startswith("bush") else 0.)
        flat = k in ("jetty", "boat"); inst.append([k, e["x"], e["y"], (0. if flat else hat(e["x"], e["y"])), 0])
    for i in range(10): meshes[f"tree_{i}"] = mesh(bake.build(v.specs[f"tree_{i}"]), .03)
    meshes["altar"] = mesh(bake.build(v.specs["altar_2"])); ax, ay = L["altar"][0] * 16 + 24, L["altar"][1] * 16 + 48; inst.append(["altar", ax, ay, hat(ax, ay), 0])
    meshes["sails"] = mesh(bake.build(v.specs["sails"])); meshes["flame"] = mesh(bake.build(v.specs["flame"]))
    for i, j in L["trees"]: x, y = i * 16 + 8, j * 16 + 16; inst.append([f"tree_{(i * 7 + j * 13) % 10}", x, y, hat(x, y), 0])
    # the wood beyond the village's edge (the game has the generated map there), thicker away from the roads
    taken = [(i, j) for i, j in L["trees"]]; n0 = len(inst)
    for _ in range(4000):
        i, j = rng.randint(-26, 78), rng.randint(-34, 48)
        if -1 <= i <= 52 and -1 <= j <= 36 or any(abs(i - a) + 1.3 * abs(j - b) < 3.4 for a, b in taken): continue
        if (i < 2 and abs(j - 11.5) < 3) or (i > 50 and abs(j - 25.4) < 3) or (j > 34 and abs(i - 26.5) < 3.4) or rng.random() < .25: continue
        taken.append((i, j)); x, y = i * 16 + rng.randint(3, 13), j * 16 + 16; inst.append([f"tree_{rng.randint(0, 9)}", x, y, max(0., hat(x, y)), 1])
    # the garden's bed
    g = ray.S(0)
    for r_ in range(3): g.box((0, -15 + r_ * 16, 1.), (39, 6.4, 1.6), kit.BARK, base=.6, mat=kit.m_straw)
    meshes["bed"] = mesh(g); inst.append(["bed", 26.5 * 16, 25 * 16, 0., 0])
    # a block of wall, one cell of the game (to see what building looks like)
    g = ray.S(0); g.box((0, 0, 11), (8, 8 / A, 11), kit.STON, base=1.1, mat=kit.m_stone()); meshes["wall"] = mesh(g)
    # ---- plants: the layout's, and more grass where the meadow is open
    P = Mesh(); pics = {f.stem: np.array(Image.open(f).convert("RGBA")) for f in (GAME / "pictures").glob("*.png")}; pics = {k: np.where(p[..., 3:] > 0, p, 0) for k, p in pics.items()}
    for p in L["pictures"]: im = pics[p["name"]]; card(P, im, p["x"], p["y"] / A, hat(p["x"], p["y"]), im.shape[1], im.shape[0], .10 * p["sway"], tint=1.4 if p["name"].startswith("grass") else 1.1)
    for r_ in range(3):
        for c in range(11): im = pics["leaves" if (r_ + c) % 3 == 0 else "grass_a"]; card(P, im, 24.5 * 16 - 4 + c * 7.2, 25 * 16 / A - 15 + r_ * 16, 2.4, im.shape[1] * .7, im.shape[0] * .7, .08)
    blocked = {tuple(c) for c in L["solid"]} | {tuple(c) for c in L["water"]}; n = 0
    while n < 700:
        x, y = rng.uniform(4, PW - 5), rng.uniform(4, PH - 3)
        if fd["dirt"][int(y), int(x)] < 3 or fd["pond"][int(y), int(x)] < 6 or fd["face"][int(y), int(x)] or (int(x) // 16, int(y) // 16) in blocked: continue
        im = pics[rng.choice(["grass_a", "grass_b", "grass_b"])]; f = rng.uniform(.6, 1.); card(P, im, x, y / A, hat(x, y), im.shape[1] * f, im.shape[0] * f, .10, tint=1.5); n += 1
    meshes["plants"] = P; inst.append(["plants", 0, 0, 0., 0])
    # ---- out
    im = AT.pack(); Image.fromarray(im).save(HERE / "art/atlas.png", optimize=True); W, H = AT.size; blob, info = bytearray(), {}
    for k, M in meshes.items():
        off = np.array([AT.at[q] for q in M.patch], float); uv = (np.array(M.uv, float) + off) / (W, H); n = len(M.pos)
        info[k] = dict(at=len(blob), verts=n, tris=len(M.idx) // 3)
        for a, d in ((M.pos, np.float32), (M.nrm, np.float32), (uv, np.float32), (M.ex, np.float32), (M.tint, np.float32), (M.idx, np.int32)): blob += np.asarray(a, d).tobytes()
    (HERE / "data/models.bin").write_bytes(blob); (HERE / "data/height.bin").write_bytes(HM.tobytes())
    hub = layout.HUB; d = layout.HOUSES["mill"][3]
    sc = dict(A=A, size=[PW, PH], step=step, hm=[HM.shape[1], HM.shape[0]], map_at=[ground.MAP_AT[0] * 16, ground.MAP_AT[1] * 16], meshes=info, inst=inst, sails=dict(x=sails["x"], y=sails["y"], z=sails["z"] + hat(*[35.2 * 16, 6.9 * 16]), turn=d),
              flames=[[ax + q[0], ay + q[1] * A, q[2]] for q in things.LAMPS + things.CANDLES[2]], altar=[ax, ay], lamps=[[q[0], q[1], q[2] + hat(q[0], q[1]), q[3]] for q in L["lamps"]], glows=[[q[0], q[1], q[2] + hat(q[0], q[1]), q[3]] for q in L["glows"]],
              smoke=[[q[0], q[1], q[2] + hat(q[0], q[1] + 20)] for q in L["smoke"]], solid=L["solid"], water=L["water"], fine=L["fine"], groups=[c for q in L["groups"] for c in q["cells"]], trees=L["trees"], altar_cells=L["altar"], villagers=L["villagers"], places=L["places"])
    (HERE / "data/scene.json").write_text(json.dumps(sc, separators=(",", ":")), encoding="utf-8", newline="\n")
    use = {}; [use.__setitem__(q[0], use.get(q[0], 0) + 1) for q in inst]; tot = sum(info[k]["tris"] * n for k, n in use.items())
    print("atlas", im.shape, "patches", len(AT.p), "meshes", len(meshes), "instances", len(inst), "outer trees", len(inst) - n0, "tris drawn", tot, "bin MB", round(len(blob) / 1e6, 1))
    print(sorted(((info[k]["tris"], k, use.get(k, 0)) for k in info), reverse=True)[:14])


if __name__ == "__main__": main()
