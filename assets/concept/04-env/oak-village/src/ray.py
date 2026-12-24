"""Ray caster for pixel solids (R93): shapes at any turn, one sample a pixel, every colour a slot of one palette.

World: X right, Y toward the viewer, Z up, in px. Ground point (X, Y) -> screen (X, A*Y); height Z -> b*Z up and k*Z sideways.
A solid (S) is baked once (bake) into a grid of views: k from -KMAX to KMAX by column, b from BMID+BSPAN down to BMID-BSPAN by row.
"""
import math
import numpy as np
from kit import OUT, WOOD

A, BMID, KMAX, BSPAN = .62, .92, .2375, .144     # PROVISIONAL (by eye in the prototype): ground flattening, height scale, the views' reach; the engine uses the same
LIT = np.array([-.45, .5, .74]); LIT /= np.linalg.norm(LIT)     # what a face's tone goes by
SUN = np.array([-.62, -.2, .76]); SUN /= np.linalg.norm(SUN)    # what throws the shadows
CORNERS = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)


def Rz(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.]])
def Rx(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[1., 0, 0], [0, c, -s], [0, s, c]])
def Ry(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[c, 0, s], [0, 1., 0], [-s, 0, c]])


def plain(fa, p, h): return np.zeros(p.shape[0])


class S:
    """A solid: add(kind, centre, half sizes, ramp, base step, material, turn). A material maps (face axis, local point, half sizes) to
    ramp steps to add (+ darker). Parts of one group `g` get no dark line between them."""

    def __init__(s, d=0): s.o = []; s.R = Rz(d); s.T = np.zeros(3); s.part = ""; s.stands = []; s.free = s.bare = False

    def add(s, kind, c, h, pal, base=1.4, mat=plain, R=None, glow=False, g=None, nc=None):
        turn = s.R @ (np.eye(3) if R is None else R); mid = s.R @ np.array(c, float) + s.T; h = np.array(h, float)
        s.o.append(dict(k=kind, c=mid, h=h, R=turn, pal=pal, base=base, mat=mat, glow=glow, g=g if g is not None else len(s.o), part=s.part,
                        q=mid + (CORNERS * h) @ turn.T, nc=None if nc is None else (s.R @ np.array(nc[0], float) + s.T, np.array(nc[1], float), nc[2])))
        return s

    def block(s, c, h):
        """ground nobody walks on though nothing stands there (under a shed's roof)"""
        s.stands.append(dict(k="box", c=s.R @ np.array(c, float) + s.T, h=np.array(h, float), R=s.R)); return s

    def box(s, c, h, pal, **k): return s.add("box", c, h, pal, **k)
    def cyl(s, c, r, hz, pal, **k): return s.add("cyl", c, (r, r, hz), pal, **k)
    def cone(s, c, r, hz, pal, **k): return s.add("cone", c, (r, r, hz), pal, **k)
    def ball(s, c, h, pal, **k): return s.add("ball", c, h, pal, **k)

    def _span(s, kind, a, b, half, pal, k):
        a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); z = (b - a) / L
        x = np.cross([0, 0, 1.] if abs(z[2]) < .9 else [0, 1., 0], z); x /= np.linalg.norm(x)
        return s.add(kind, (a + b) / 2, (half, half, L / 2), pal, R=np.stack([x, np.cross(z, x), z], 1), **k)

    def beam(s, a, b, w, pal=WOOD, **k): return s._span("box", a, b, w / 2, pal, k)
    def rod(s, a, b, r, pal=WOOD, **k): return s._span("cyl", a, b, r, pal, k)


def _hit(o, P, d, tmin=1e-3, shade=True):
    """-> ray parameter (inf: missed), and with shade the face axis, the normal (world), the local point"""
    p = (P - o["c"]) @ o["R"]; v = d @ o["R"]; h = o["h"]; n = P.shape[0]; kind = o["k"]
    if kind == "box":
        v = np.where(np.abs(v) < 1e-9, 1e-9, v); t1 = (-h - p) / v; t2 = (h - p) / v; lo = np.minimum(t1, t2)
        t = lo.max(1); t = np.where((t <= np.maximum(t1, t2).min(1)) & (t > tmin), t, np.inf)
        if not shade: return t
        a = lo.argmax(1); nl = np.zeros((n, 3)); nl[np.arange(n), a] = -np.sign(v[a])
    elif kind == "ball":
        q = p / h; w = v / h; aa = w @ w; bb = q @ w; dd = bb * bb - aa * ((q * q).sum(1) - 1)
        t = np.where(dd > 0, (-bb - np.sqrt(np.maximum(dd, 0))) / aa, np.inf); t = np.where(t > tmin, t, np.inf)
        if not shade: return t
        nl = (p + np.where(np.isfinite(t), t, 0)[:, None] * v) / (h * h); nl /= np.maximum(np.linalg.norm(nl, axis=1, keepdims=True), 1e-9); a = np.zeros(n, int)
    else:
        r, hz = h[0], h[2]; k = 0. if kind == "cyl" else r / (2 * hz); zz = hz - p[:, 2]
        aa = v[0] ** 2 + v[1] ** 2 - (k * v[2]) ** 2; aa = aa if abs(aa) > 1e-9 else 1e-9
        bb = p[:, 0] * v[0] + p[:, 1] * v[1] + k * k * zz * v[2]; cc = p[:, 0] ** 2 + p[:, 1] ** 2 - ((k * zz) ** 2 if k else r * r)
        dd = bb * bb - aa * cc; ts = np.where(dd >= 0, (-bb - np.sqrt(np.maximum(dd, 0))) / aa, np.inf)
        with np.errstate(invalid="ignore"): ts = np.where((np.abs(p[:, 2] + ts * v[2]) <= hz) & (ts > tmin), ts, np.inf)
        sg = -1. if v[2] > 0 else 1.; tc = (sg * hz - p[:, 2]) / (v[2] if abs(v[2]) > 1e-9 else -1e-9); q = p + tc[:, None] * v
        tc = np.where((q[:, 0] ** 2 + q[:, 1] ** 2 <= r * r) & (tc > tmin) & (kind == "cyl" or sg < 0), tc, np.inf); t = np.minimum(ts, tc)
        if not shade: return t
        q = p + np.where(np.isfinite(t), t, 0)[:, None] * v; nl = np.stack([q[:, 0] / r, q[:, 1] / r, np.full(n, k)], 1)
        nl /= np.maximum(np.linalg.norm(nl, axis=1, keepdims=True), 1e-6); cap = tc < ts; nl[cap] = [0, 0, sg]; a = np.where(cap, 2, 0)
    return t, a, nl @ o["R"].T, p + np.where(np.isfinite(t), t, 0)[:, None] * v


def _sunny(o): return o["q"][:, 0] - SUN[0] / SUN[2] * o["q"][:, 2], o["q"][:, 1] - SUN[1] / SUN[2] * o["q"][:, 2]


def _dark(s, Q):
    """whether something of s stands between the points and the sun"""
    u = Q[:, 0] - SUN[0] / SUN[2] * Q[:, 2]; v = Q[:, 1] - SUN[1] / SUN[2] * Q[:, 2]; dark = np.zeros(len(Q), bool)
    for o in s.o:
        if o["glow"]: continue
        x, y = _sunny(o); m = np.flatnonzero((u >= x.min()) & (u <= x.max()) & (v >= y.min()) & (v <= y.max()) & ~dark)
        if m.size: dark[m] = np.isfinite(_hit(o, Q[m], SUN, shade=False))
    return dark


def bounds(s, views, pad=2):
    """the frame that holds s in every view: x0, y0, x1, y1 round the foot point"""
    q = np.concatenate([o["q"] for o in s.o]); lo, hi = np.full(2, 1e9), np.full(2, -1e9)
    for k, b in views:
        m = np.stack([q[:, 0] + k * q[:, 2], A * q[:, 1] - b * q[:, 2]], 1); lo = np.minimum(lo, m.min(0)); hi = np.maximum(hi, m.max(0))
    return (*(np.floor(lo).astype(int) - pad), *(np.ceil(hi).astype(int) + pad))


def _sh(a, dy, dx, f):
    b = np.full_like(a, f); h, w = a.shape
    b[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)] = a[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)]
    return b


def _near(m, how=np.logical_or): return how(how(_sh(m, 0, 1, False), _sh(m, 0, -1, False)), how(_sh(m, 1, 0, False), _sh(m, -1, 0, False)))


def view(s, k, b, box, part=None):
    """the solid seen with lean k and rise b -> palette slots, box's size; part: only the px of the parts so named (what hides them cuts them)"""
    x0, y0, x1, y1 = box; w, h = x1 - x0, y1 - y0; D = np.array([k * A, -b, -A]); D /= np.linalg.norm(D)
    yy, xx = np.mgrid[0:h, 0:w]; P = np.stack([xx + x0 + .5, (yy + y0 + .5) / A, np.zeros((h, w))], 2) - D * 900.
    best = np.full((h, w), np.inf); idx = np.full((h, w), -1); fa = np.zeros((h, w), int); N = np.zeros((h, w, 3)); L = np.zeros((h, w, 3))
    for i, o in enumerate(s.o):
        q = o["q"]; sx = q[:, 0] + k * q[:, 2]; sy = A * q[:, 1] - b * q[:, 2]
        a0, a1 = max(0, int(sx.min()) - x0 - 2), min(w, int(sx.max()) - x0 + 3); b0, b1 = max(0, int(sy.min()) - y0 - 2), min(h, int(sy.max()) - y0 + 3)
        if a0 >= a1 or b0 >= b1: continue
        sl = (slice(b0, b1), slice(a0, a1)); t, a, nl, lp = _hit(o, P[sl].reshape(-1, 3), D); shp = (b1 - b0, a1 - a0); m = t.reshape(shp) < best[sl]
        if not m.any(): continue
        f = m.ravel(); best[sl][m] = t[f]; idx[sl][m] = i; fa[sl][m] = a[f]; N[sl][m] = nl[f]; L[sl][m] = lp[f]
    on = idx >= 0; Q = P + np.where(on, best, 0)[..., None] * D; on &= s.free | (Q[..., 2] > -.01); idx[~on] = -1
    dark = np.zeros((h, w)); dark[on] = _dark(s, Q[on] + N[on] * .35); im = np.zeros((h, w), np.uint8)
    for i in np.unique(idx[on]):
        o = s.o[i]; m = idx == i; r = o["mat"](fa[m], L[m], o["h"]); lm = N[m] @ LIT
        if o["nc"] is not None:      # leaves: lit as one round mass, darker toward its middle
            c, rad, mix = o["nc"]; v = (Q[m] - c) / rad; ln = np.linalg.norm(v, axis=1, keepdims=True)
            lm = np.clip((v / np.maximum(ln, 1e-6) * mix + N[m] * (1 - mix)) @ LIT, -1, 1) - np.clip(.95 - ln[:, 0], 0, 1) * 1.1
        lv = o["base"] + r if o["glow"] else o["base"] + r + (.62 - lm) * 2.1 + dark[m] * .95
        pal = o["pal"].glow if o["glow"] else o["pal"].slot; im[m] = pal[np.clip(np.round(lv), 0, len(pal) - 1).astype(int)]
    G = np.array([o["g"] for o in s.o] + [-1])[idx]; Z = np.where(on, best, 1e9); last = np.array([o["pal"].slot[-1] for o in s.o] + [0])[idx]
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):   # a dark line on what lies well behind its neighbour
        m = on & (_sh(idx, dy, dx, -1) >= 0) & (_sh(G, dy, dx, -1) != G) & (Z - _sh(Z, dy, dx, 1e9) > 2.2); im[m] = last[m]
    F = fa + 3 * (N[..., 1] > 0)
    e = on & np.array([o["k"] == "box" and not o["glow"] for o in s.o] + [False])[idx] & (_sh(idx, -1, 0, -1) == idx) & (_sh(F, -1, 0, -1) != F) & (np.abs(N[..., 2]) < .3)
    im[e] = np.array([o["pal"].slot[0] for o in s.o] + [0])[idx][e]     # the lit upper edge of a front face
    off = ~on; own = on
    if part is not None: own = np.array([o["part"] == part for o in s.o] + [False])[idx]; im[~own] = 0
    if s.bare: return im
    im[off & _near(own)] = OUT; full = on | _near(on)
    im[~full & _near(full, np.logical_and) & _near(im > 0)] = OUT       # a gap of one px between outlines would blink from view to view
    return im


def shadow(s, pad=2):
    """the sun's shadow of s on the ground -> mask (0/255), foot point"""
    x = np.concatenate([_sunny(o)[0] for o in s.o]); y = np.concatenate([_sunny(o)[1] for o in s.o]) * A
    x0, y0, x1, y1 = int(math.floor(x.min())) - pad, int(math.floor(y.min())) - pad, int(math.ceil(x.max())) + pad, int(math.ceil(y.max())) + pad
    yy, xx = np.mgrid[y0:y1, x0:x1]; Q = np.stack([(xx + .5).ravel(), ((yy + .5) / A).ravel(), np.zeros(xx.size)], 1)
    im = _dark(s, Q).reshape(xx.shape).astype(np.uint8) * 255; ys, xs = np.nonzero(im)
    if not len(ys): return np.zeros((1, 1), np.uint8), (0, 0)
    t, l = ys.min(), xs.min(); return im[t:ys.max() + 1, l:xs.max() + 1], (int(-x0 - l), int(-y0 - t))


def footprint(s, z=(3., 5.), part=None):
    """which ground px round the foot point s stands on (near the ground: at heights z) -> mask, foot point"""
    x0, y0, x1, y1 = bounds(s, ((0, 0),)); yy, xx = np.mgrid[y0:y1, x0:x1]; out = np.zeros(xx.size, bool)
    for h_ in z:
        Q = np.stack([(xx + .5).ravel(), ((yy + .5) / A).ravel(), np.full(xx.size, h_)], 1)
        for o in [o for o in s.o + s.stands if part is None or o.get("part", "") == part]:
            p = (Q - o["c"]) @ o["R"]; h = o["h"]; r2 = p[:, 0] ** 2 + p[:, 1] ** 2; up = np.abs(p[:, 2]) <= h[2]
            out |= (np.abs(p) <= h).all(1) if o["k"] == "box" else ((p / h) ** 2).sum(1) <= 1 if o["k"] == "ball" else up & (r2 <= h[0] ** 2) if o["k"] == "cyl" else up & (r2 <= (h[0] * (h[2] - p[:, 2]) / (2 * h[2])) ** 2)
    return out.reshape(xx.shape), (-x0, -y0)


def grid(nk, nb): return ([(-KMAX + 2 * KMAX * i / (nk - 1)) if nk > 1 else 0. for i in range(nk)], [(BMID + BSPAN - 2 * BSPAN * j / (nb - 1)) if nb > 1 else BMID for j in range(nb)])
EXTREMES = [(k, b) for k in (-KMAX, 0, KMAX) for b in (BMID - BSPAN, BMID, BMID + BSPAN)]


class at:
    """with at(s, x, y, z, turn): ... places what follows within s"""
    def __init__(q, s, x=0, y=0, z=0, d=0, R=None): q.s, q.a = s, (np.array([x, y, z], float), Rz(d) if R is None else R)
    def __enter__(q): q.o = q.s.R.copy(), q.s.T.copy(); q.s.T = q.o[1] + q.o[0] @ q.a[0]; q.s.R = q.o[0] @ q.a[1]; return q.s
    def __exit__(q, *a): q.s.R, q.s.T = q.o
