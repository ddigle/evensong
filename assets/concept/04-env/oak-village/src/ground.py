"""The village floor as one picture in which nothing repeats, and grass_macro, the same painter's seamless meadow for everywhere else.

Fields (distance to the roads, the yards, the square, the pond, the rises), bent by noise, then painted px by px. Places are in cells."""
import math
import numpy as np
from kit import DIRT, FALLS, GRASS, PINK, STON, WATER, WOOD, CLOTH, PLUM, HAY

W_, H_ = 52, 36; PW, PH = W_ * 16, H_ * 16; MACRO = 512
MAP_AT = (37, 28)       # the village's cell (0, 0) on the 128 x 96 map (Village.origin_for): its rim is painted to run into the macro there
FACE = 14               # PROVISIONAL (by eye): px a rise stands above what lies south of it


class Field:
    """noise over a picture; period: px after which it runs into itself (the macro)"""
    def __init__(s, w, h, at=(0, 0), period=0): s.w, s.h, s.period = w, h, period; s.yy, s.xx = np.mgrid[0:h, 0:w].astype(float); s.xx += at[0]; s.yy += at[1]
    def nz(s, sc, seed):
        g = np.random.default_rng(seed).random((400, 400)); n = 399
        if s.period: n = max(1, round(s.period / sc)); sc = s.period / n
        X, Y = s.xx / sc, s.yy / sc
        if not s.period: X, Y = X + 40, Y + 40
        i, j = np.floor(X).astype(int), np.floor(Y).astype(int); a, b = X - i, Y - j; a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); i0, j0, i1, j1 = i % n, j % n, (i + 1) % n, (j + 1) % n
        return (g[j0, i0] * (1 - a) + g[j0, i1] * a) * (1 - b) + (g[j1, i0] * (1 - a) + g[j1, i1] * a) * b
    def fbm(s, sc, seed): return s.nz(sc, seed) * .55 + s.nz(sc / 2, seed + 1) * .3 + s.nz(sc / 4, seed + 2) * .15


F = Field(PW, PH); nz, fbm, xx, yy = F.nz, F.fbm, F.xx, F.yy
pick = lambda pal, k: pal.rgb[np.clip(np.round(k), 0, len(pal.rgb) - 1).astype(int)]

# (points, width in px); a road climbs a rise only where it is one of CLIMB
ROADS = [([(26.5, 38), (26.7, 34.6), (30, 30.6), (31.6, 26.6), (29.2, 21.6)], 24), ([(-4, 11.6), (4, 13.8), (10, 16.8), (16, 17.8), (22, 19)], 20), ([(56, 25.4), (47, 24.8), (41, 23.2), (34, 21.4), (28, 20)], 20),
         ([(31, 18), (36, 15.2), (38.7, 13), (39.3, 10.6), (41.4, 10)], 17), ([(11.6, 17), (12.8, 13.6), (14.4, 11), (18.2, 7.1), (22.6, 5.9), (28, 5.6), (31.6, 6.8), (35.4, 9.2), (39, 10.2)], 14), ([(20, 21.4), (15.4, 25), (11, 30)], 16),
         ([(33, 21.6), (34.6, 26.6), (36.6, 31)], 17), ([(46, 24.6), (47.8, 21.4), (48.6, 18.8)], 12), ([(4.4, 14.2), (3.2, 18.4), (5.4, 23)], 12)]
CLIMB = (3, 4)
YARDS = [(11.4, 31, 4.6, 1.8, -26), (38.4, 31.4, 4.8, 1.7, 14), (12.4, 11, 5, 1.7, -16), (26.4, 19.1, 9, 4.7, -10), (35.4, 8.8, 2.8, 1.4, 14), (41.4, 11, 2.4, 1.2, 20)]
UP = (2, 4, 5)          # the yards on the rises
SQUARE = (26.5, 19.4, 7.5, 4.05, -10)
POND = [(45.4, 32, 4.2, 2.4, -22), (48.4, 30.2, 2.5, 1.8, -30)]
RISES = [(39.8, 4.6, 11.8, 6.8, 5), (9.6, 5.4, 11, 6.6, -7)]


def curve(pts):
    p = np.array(pts, float) * 16; q = []; e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    for k in range(1, len(e) - 2):
        for t in np.linspace(0, 1, 9)[:-1]: q.append(.5 * ((2 * e[k]) + (-e[k - 1] + e[k + 1]) * t + (2 * e[k - 1] - 5 * e[k] + 4 * e[k + 1] - e[k + 2]) * t * t + (-e[k - 1] + 3 * e[k] - 3 * e[k + 1] + e[k + 2]) * t ** 3))
    return np.array(q + [p[-1]])


def seg(pts):
    """distance (px) to a curve, the side of it, the way along it"""
    p = curve(pts); X = xx + (nz(30, 71) - .5) * 16; Y = yy + (nz(30, 72) - .5) * 16; best = np.full(xx.shape, 1e9); side, al, L = np.zeros(xx.shape), np.zeros(xx.shape), 0
    for a, b in zip(p[:-1], p[1:]):
        v = b - a; n = np.hypot(*v); t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1]) / n ** 2, 0, 1); dx, dy = X - a[0] - t * v[0], Y - a[1] - t * v[1]; d = np.hypot(dx, dy * 1.15); m = d < best
        best[m] = d[m]; side[m] = ((v[0] * dy - v[1] * dx) / n)[m]; al[m] = (L + t * n)[m]; L += n
    return best, side, al


def ell(cx, cy, rx, ry, rot):
    c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot)); X = xx + (nz(26, 81) - .5) * 20 - cx * 16; Y = yy + (nz(26, 82) - .5) * 20 - cy * 16
    return (np.hypot((X * c + Y * s) / (rx * 16), (-X * s + Y * c) / (ry * 16)) - 1) * min(rx, ry) * 16


def below(m, high):
    """px 1..high (by column) under a mask's south edges -> how far under"""
    out = np.zeros(m.shape, int)
    for q in range(1, int(high.max()) + 1): s = np.zeros_like(m); s[q:] = m[:-q]; out[s & ~m & (out == 0) & (q <= high)] = q
    return out


def fields():
    """what lies where, in px: dirt / road / sq / pond (negative inside), rut, inside a rise, face (px under its edge), slope (a road climbs it)"""
    rd, climb, rut = np.full(xx.shape, 1e9), np.full(xx.shape, 1e9), np.zeros(xx.shape, bool); rim = np.minimum.reduce([xx, yy, PW - 1 - xx, PH - 1 - yy])
    for i, (pts, w) in enumerate(ROADS):
        d, s, al = seg(pts); dd = d - w / 2 * 1.02 - w * .22 * nz(40, 91); rd = np.minimum(rd, dd)
        if i in CLIMB: climb = np.minimum(climb, dd)
        if w >= 17: rut |= (np.abs(np.abs(s + (nz(50, 93) - .5) * 5) - 6.5) < 1.1) & (d < w) & (nz(18, 94) > .38) & (((al // 5).astype(int) * 7) % 5 != 0)
    out = np.clip((14 - rim) / 14, 0, 1) * (nz(9, 95) * 14); each = [ell(*r) < 0 for r in RISES]; inside = each[0] | each[1]; high = np.zeros(PW, int)     # the roads run out into the grass at the rim
    for m in each:      # a rise runs out to nothing at its two ends
        c = np.flatnonzero(m.any(0)); a, b = (c[0] if c[0] > 0 else -99), (c[-1] if c[-1] < PW - 1 else PW + 99); x = np.arange(PW); high = np.maximum(high, np.round(FACE * np.clip(np.minimum(x - a, b - x) / 34, 0, 1)).astype(int))
    yd = np.minimum.reduce([np.where(inside, ell(*y), 99.) if i in UP else ell(*y) for i, y in enumerate(YARDS)])       # a yard on a rise ends at its edge
    dirt = np.minimum(rd + out, yd) + (nz(5, 31) - .5) * 5; sq = ell(*SQUARE) + (nz(9, 33) - .5) * 9; pond = np.minimum.reduce([ell(*p) for p in POND]) + (nz(7, 35) - .5) * 4
    face = below(inside, high); slope = (face > 0) & (climb < 1); return dict(high=high, dirt=dirt, road=rd, sq=sq, pond=pond, rut=rut, inside=inside, face=face, slope=slope)


def tone(f, macro):
    """how light the grass is, in steps"""
    k = 2.05 + (f.fbm(74 if not macro else 73.1, 11) - .5) * 3.2 + (f.fbm(26, 14) - .5) * 1.7; return k


def grass(f, k, rng, hs, skip=None, wrap=False, n=None):
    """the meadow: three broad tones with ragged borders, then blades and tufts, denser in patches"""
    h, w = f.h, f.w; k = np.round(np.where(hs < .12, k - .55, np.where(hs > .9, k + .7, k))); im = pick(GRASS, np.clip(k, 1, 4)).astype(int); dens = f.nz(38, 17); G = GRASS.rgb
    def blade(x, y, hh, lean, c):
        for q in range(hh):
            X, Y = int(x + lean * q / 3), int(y - q)
            if wrap: X, Y = X % w, Y % h
            if 0 <= X < w and 0 <= Y < h: im[Y, X] = G[max(0, min(6, c - (q >= hh - 1)))]
    for _ in range(n or int(w * h / 26)):
        x, y = rng.random() * w, rng.random() * h; j, i = int(y), int(x)
        if skip is not None and skip[j, i] or rng.random() > dens[j, i] ** 1.5 * 1.9: continue
        b = int(k[j, i])
        for q in range(rng.integers(1, 4)): blade(x + q * 1.6 - 1, y + rng.integers(0, 2), int(rng.integers(2, 5)), rng.integers(-1, 2), b + (2 if q % 2 else -1 if rng.random() < .45 else 1))
    # clover, seed heads, a daisy here and there: single px, never in a pattern
    for _ in range(int(w * h / 900)):
        i, j = int(rng.integers(1, w - 3)), int(rng.integers(2, h - 2))
        if skip is not None and skip[j, i]: continue
        c = rng.random()
        if c < .62: im[j, i:i + 2] = G[0]; im[j + 1, i] = G[1]
        elif c < .8: im[j, i] = CLOTH.rgb[0]; im[j, i + 1] = HAY.rgb[0]; im[j + 1, i] = G[5]
        else: im[j, i] = PLUM.rgb[0]; im[j + 1, i] = G[5]
    return im, blade


def macro():
    f = Field(MACRO, MACRO, period=MACRO); rng = np.random.default_rng(21); im, _ = grass(f, tone(f, True), rng, rng.random((MACRO, MACRO)), wrap=True); return im.astype(np.uint8)


def paint(fd, shed=(), soil=()):
    """shed: (x, y, r, ramp number) px where leaves lie; soil: the garden's cells -> RGBA array"""
    dirt, pond, inside, face, slope, sq = (fd[k] for k in ("dirt", "pond", "inside", "face", "slope", "sq")); hs = np.random.default_rng(5).random((PH, PW)); h2 = np.random.default_rng(6).random((PH, PW)); rg = np.random.default_rng(8)
    rim = np.minimum.reduce([xx, yy, PW - 1 - xx, PH - 1 - yy]); w = np.clip((rim - 14) / 60, 0, 1); far = Field(PW, PH, (MAP_AT[0] * 16, MAP_AT[1] * 16), MACRO)
    im, blade = grass(F, tone(F, False) * w + tone(far, True) * (1 - w), rg, hs, (dirt < -1) | (pond < 3)); G, D = GRASS.rgb, DIRT.rgb
    # leaves on the ground, thick under the trees
    for x, y, r, v in shed:
        for _ in range(int(r * r / 26)):
            a, q = rg.random() * 6.283, rg.random() ** .6 * r; i, j = int(x + math.cos(a) * q), int(y + math.sin(a) * q * .66)
            if 1 <= i < PW - 2 and 1 <= j < PH - 2 and pond[j, i] > 2: c = FALLS[v].rgb[int(rg.integers(0, 3))]; im[j, i] = c; im[j + (rg.random() < .4), i + 1] = c if rg.random() < .6 else FALLS[v].rgb[3]
    # earth
    kd = 2.1 + (fbm(52, 21) - .5) * 2.6 + (nz(9, 24) - .5) * 1.1; kd = np.where(hs < .05, kd + 1.1, np.where(hs > .965, kd - 1, kd)) + np.where(fd["rut"], .9, 0) + np.clip((dirt + 7) / 7, 0, 1) * .6; m = dirt < 0; im[m] = pick(DIRT, np.clip(kd, 1, 4))[m]
    for _ in range(1500):       # pebbles
        x, y = int(rg.integers(3, PW - 5)), int(rg.integers(3, PH - 4))
        if dirt[y, x] > -5: continue
        n = int(rg.integers(1, 4)); st = rg.random() < .55; c = (STON if st else DIRT).rgb; im[y, x:x + n] = c[0 if st else 1]; im[y + 1, x:x + n + 1] = c[3 if st else 5]
        if n == 3: im[y - 1, x:x + 2] = c[1 if st else 0]
    # the square: stones along its own slant, each its own shape
    c, s = math.cos(math.radians(-14)), math.sin(math.radians(-14)); U = (xx - SQUARE[0] * 16) * c + (yy - SQUARE[1] * 16) * s; V = (-(xx - SQUARE[0] * 16) * s + (yy - SQUARE[1] * 16) * c) * 1.32
    R = np.random.default_rng(44).random((90, 90, 3)); d1 = np.full(xx.shape, 1e9); d2, ox, oy, idn = d1.copy(), d1 * 0, d1 * 0, np.zeros(xx.shape, int); CW, CH = 11.5, 9.5; ju = np.floor(V / CH).astype(int)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            J = ju + b; I = np.floor((U - (J % 2) * CW / 2) / CW).astype(int) + a; q = R[J % 90, I % 90]; dx, dy = U - (I + .5 + (q[..., 0] - .5) * .5) * CW - (J % 2) * CW / 2, V - (J + .5 + (q[..., 1] - .5) * .44) * CH
            d = np.maximum(np.abs(dx) / 1.12, np.abs(dy)) * .55 + np.hypot(dx, dy) * .45; n1 = d < d1; d2 = np.where(n1, d1, np.minimum(d2, d)); d1 = np.where(n1, d, d1); idn = np.where(n1, (J % 90) * 90 + I % 90, idn); ox, oy = np.where(n1, dx, ox), np.where(n1, dy, oy)
    st = R.reshape(-1, 3)[idn]; gap = d2 - d1; near = sq + (st[..., 2] - .5) * 30 < 0; on = near & (gap > 1.5) & (dirt < -2); ear = dirt < 0
    ks = 1.55 + (st[..., 0] - .5) * 1.7 + (fbm(60, 46) - .5) * 1.6 + np.where((gap < 3.2) & (ox + oy * 1.2 < 0), -1, np.where((gap < 3.1) & (ox + oy > 0), 1.1, 0)) + np.where(hs > .95, .8, 0)
    j_ = near & ~on & ear; im[j_] = D[np.where(hs > .5, 4, 5)][j_]; im[on] = pick(PINK, np.clip(ks, 0, 4))[on]; mo = near & ~on & (nz(20, 48) > .62) & ear; im[mo] = G[np.where(hs > .6, 3, 4)][mo]
    # the grass hangs over the earth: a dark line below, blades reaching in
    im[(dirt >= 0) & (dirt < 2.2) & (hs < .75)] = G[4]; im[(dirt < 0) & (dirt > -1.5)] = D[5]; im[(dirt <= -1.5) & (dirt > -3.4) & (hs < .75)] = D[4]
    for y, x in zip(*np.where((np.abs(dirt) < 1.3) & (h2 < .20))): blade(x, y + 1, int(rg.integers(2, 6)), rg.integers(-1, 2), int(rg.integers(1, 4)))
    # water
    dp = np.clip(-pond / 26, 0, 1); kw = 2.6 + dp * 2.4 + (nz(16, 51) - .5) * 1.2; kw = np.where((np.sin(yy * 1.05 + nz(13, 52) * 9) > .93) & (nz(8, 53) > .6), kw - 1.4, kw); m = pond < 0; im[m] = pick(WATER, np.clip(kw, 1, 5))[m]
    m = (pond >= 0) & (pond < 4.6); im[m] = pick(DIRT, 3 + (pond < 1.6) * 2 + (hs > .7) * 1.)[m]; im[(pond >= 4.6) & (pond < 6) & (dirt > 0)] = G[5]; im[(pond < -1) & (pond > -2.3) & (nz(6, 55) > .42)] = WATER.rgb[0]
    # the rises: earth and stone under their south edges, worn steps where a road climbs
    high = np.maximum(fd["high"], 1)[None, :]; foot = (face > 0) & (face == high); f = (face > 0) & ~slope; kf = np.where(face <= 2, 5, 2.6 + face * .24) + (nz(6, 61) - .5) * 2.2 + np.where(np.floor(xx + nz(9, 62) * 8) % 9 == 0, 1.2, 0); im[f] = pick(DIRT, np.clip(kf, 1, 6))[f]
    rk = f & (nz(8, 63) > .56); lump = (np.floor((xx + nz(7, 65) * 6) / 7) + np.floor((yy + nz(7, 66) * 5) / 5) * 7).astype(int); im[rk] = pick(STON, np.clip(face * .24 + (lump * 37 % 11) / 9 - .3 + (hs - .5) * .9, 0, 4))[rk]; im[foot & ~slope] = G[6]
    sl = slope; im[sl] = pick(DIRT, np.where(face % 5 == 0, 5.2, np.where(face % 5 == 1, .4, 1.9 + (nz(5, 67) - .5) * 1.6)))[sl]; board = sl & (face % 5 == 2) & (nz(10, 68) > .3); im[board] = WOOD.rgb[1]
    side = sl & ((~np.roll(sl, 1, 1) & (np.roll(face, 1, 1) > 0)) | (~np.roll(sl, -1, 1) & (np.roll(face, -1, 1) > 0))); im[side] = D[6]
    for y, x in zip(*np.where((face == 1) & ~slope & (h2 < .6))):
        for q in range(int(rg.integers(1, 5))):
            if y + q < PH: im[y + q, x] = G[3 if q else 1]
    im[inside & ~np.roll(inside, -2, 0) & ~np.roll(slope, -2, 0) & ~np.roll(slope, -1, 0)] = G[0]
    sh = np.zeros_like(inside)
    for q in range(1, 8): sh |= np.roll(np.roll((face > high * .5) & ~slope, q, 0), q // 2, 1)
    sh &= (face == 0) & ~inside; im[sh] = (im[sh] * .8).astype(int)
    # out at the rim: a dithered step into the surface's own grass
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16; al = np.where((rim + .5) / 16 > np.tile(bayer, (PH // 4, PW // 4)) + .03, 255, 0)
    return np.dstack([im.clip(0, 255), al]).astype(np.uint8)
