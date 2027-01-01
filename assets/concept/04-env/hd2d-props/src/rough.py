"""Stone, earth, roots, bone and cloth in dots, four to a px, for the look whose picture is of whole dots (oak-village/src/mesh3d.py skin). Each is what a material of
ways.py paints closer than a px: the same arguments (fa: the face's axis; p: its points in px; h: the body's half size), ramp steps back, minus is lighter.
A dot is .25; everything is noise over the body itself, so it runs on round its edges."""
import numpy as np
from kit import angle, fl, hsh


def soft(p, size, k):
    """0..1, smooth, a lump every `size` px (one number or three)"""
    q = p / np.asarray(size, float) + 64; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f); out = 0.
    for c in range(8):
        on = np.array([c & 1, c >> 1 & 1, c >> 2]); w = np.where(on, f, 1 - f).prod(1); j = i + on; out = out + w * hsh(j[:, 0], j[:, 1], j[:, 2], k)
    return out


def flakes(p, size, k):
    """the body broken into lumps about `size` px apart: each point's lump (0..1, its own number), where it is in it (px, from its middle), how near the next lump is (px)"""
    q = p / np.asarray(size, float) + 64; i = np.floor(q).astype(int); best = np.full(len(p), 9.); next_ = best.copy(); who = np.zeros(len(p)); at = np.zeros_like(q)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                j = i + (x, y, z); m = j + np.stack([hsh(j[:, 0], j[:, 1], j[:, 2], k + n) for n in (1, 2, 3)], 1) * .8 + .1; v = q - m; d = np.sqrt((v * v).sum(1)); near = d < best
                next_ = np.where(near, best, np.minimum(next_, d)); best = np.where(near, d, best); who = np.where(near, hsh(j[:, 0], j[:, 1], j[:, 2], k), who); at = np.where(near[:, None], v, at)
    return who, at * np.asarray(size, float), (next_ - best) * np.mean(size)


def sheet(fa, p, h):
    """along a face, down from its top, its half width and half height (ways.uv)"""
    return np.where(fa == 0, p[:, 1], p[:, 0]), np.where(fa == 2, h[1] - p[:, 1], h[2] - p[:, 2]), np.where(fa == 0, h[1], h[0]), np.where(fa == 2, h[1], h[2])


def cut(k, rim):
    """a cut stone: clouds, the strokes of the chisel aslant, its upper edge rubbed bright, the others worn round, a corner off here and there, a crack in every third"""
    def f(fa, p, h):
        u, d, hu, hv = sheet(fa, p, h); q = p + 17 * k; r = (soft(q, 3.4, 5) * .65 + soft(q, 1.1, 6) * .35 - .5) * 3
        a, b = u * .8 + d * .6, d * .8 - u * .6; i, j = fl(a / 1.75 + 90), fl(b / .25 + 200); stroke = lambda j: hsh(i, j, fa, k) < .09; r = np.where(stroke(j), r + 1, np.where(stroke(j - 1), r - .8, r))
        e = soft(q, .9, 7); side = hu - np.abs(u); foot = 2 * hv - d
        r = np.where(side < .15 + .5 * e, r + .6 * rim, r); r = np.where(foot < .2 + .6 * e, r + 1.3 * rim, r); r = np.where(d < .2 + .6 * e, -1.5, r)
        r = np.where(side + np.minimum(d, foot) < 1.9 * hsh(fa, u > 0, d > hv, k), r + 2, r)
        if k % 3 == 0:
            x = (k % 2 - .5) * hu * .6 + np.sin(d * 1.1 + k) * .5 + (soft(q, .7, 9) - .5) * .9; c = (fa == 1) & (d < hv * 1.4); r = np.where(c & (np.abs(u - x) < .17), r + 3, np.where(c & (np.abs(u - x - .3) < .14), r - .9, r))
        return r
    return f


def rock(k, top=.6, cracks=0.):
    """rough rock: a few broken planes, the bigger the body the bigger, each lit from above and here and there dark where the next begins under it, grit, a pale upper edge and
    a dark foot; cracks: how much of it is split"""
    def f(fa, p, h):
        u, d, hu, hv = sheet(fa, p, h); q = p + 23 * k; big = float(np.clip(np.min(h) * 1.25, 2.6, 5.4)); who, at, edge = flakes(q, (big, big, big * .8), 11); at = at / big; broken = soft(q, 1.5, 15)
        r = (who - .5) * 2 + np.where(fa == 2, at[:, 0] - at[:, 1], -at[:, 2] * 1.2 + at[:, 0] * .5) * 1.4 + (soft(q, 1.3, 16) - .5) * .9
        r = np.where((edge < .24) & (broken > .5), r + 1.4, np.where((edge < .5) & (broken > .4) & (at[:, 2] > 0) & (fa != 2), r - .8, r)); g = hsh(fl(u / .5 + 300), fl(d / .25 + 300), fa, k); r = np.where(g < .03, r + 1, np.where(g > .98, r - 1, r))
        e = soft(q, 1, 7); r = np.where(fa == 2, r - top, np.where(d < .3 + .8 * e, r * .5 - .9, np.where(2 * hv - d < .3 + 1.1 * e, r + 1.5, r)))
        if cracks:
            _, at, edge = flakes(q, 4.6, 31); split = soft(q, 2.6, 13) < cracks * .7; r = np.where(split & (edge < .34), 6, np.where(split & (edge < .62), r - .8, r))
        return r
    return f


def earth(k):
    """earth: clods, pebbles lit from above with their shade under them, threads of root"""
    def f(fa, p, h):
        q = p + 29 * k; r = (soft(q, 2.6, 3) * .6 + soft(q, .8, 4) * .4 - .5) * 3.2; who, at, _ = flakes(q, 1.9, 17); d = np.sqrt((at * at).sum(1)); size = .25 + .6 * np.maximum(who - .45, 0)
        r = np.where(who > .45, np.where(d < size, np.where(at[:, 2] - at[:, 0] * .4 > .05, -1.9, -.6), np.where((d < size + .3) & (at[:, 2] < 0), r + 1.1, r)), r)
        return np.where(np.abs(soft(q, (3, 3, 5), 8) - .5) < .012, r + 1.4, r)
    return f


def dark(fa, p, h):
    """a wall of the way in: black but for the courses nearest its mouth"""
    y = h[1] - p[:, 1]; row = fl(p[:, 2] / 2.6 + 60); u = y + (row % 2) * 2.1; n = hsh(fl(u / 4.2 + 9), row, 3); joint = (p[:, 2] / 2.6 % 1 < .1) | (u / 4.2 % 1 < .06); g = soft(p, 1.1, 5)
    return np.where(fa == 1, 9, np.clip(y * .8 - .8 + (g - .5) * 1.6, 0, 9) + (n < .4) * .8 + joint * 2.)


def step(k):
    """a step down: black under the edge of the one above, slabs worn hollow behind, their edge bright"""
    def f(fa, p, h):
        d = h[1] - p[:, 1] - (k > 0) * 1.8; u = p[:, 0] + 40 + k * 3; q = p + 31 * k; r = (soft(q, 2.4, 3) * .6 + soft(q, .8, 4) * .4 - .5) * 2.4; w = 6.2; joint = np.abs(u % w - .15 + (soft(q, .8, 6) - .5) * .5) < .16
        r = r + (hsh(fl(u / w), k) - .5) * .8; r = np.where(joint, r + 1.7, r); e = soft(q, .9, 7)
        return np.where(fa == 2, np.where((d < 1 + .7 * e) & (k > 0), 9, np.where(d < 1.6 + e * .8, r - 1.1, r)), np.where(h[2] - p[:, 2] < .2 + .4 * e, -1.2, r + 1.5))
    return f


def cloth(k):
    """cloth: threads down it, a fold or two, worn thin and stained in places"""
    def f(fa, p, h):
        run = p[:, 1] - p[:, 2]; r = (hsh(fl(p[:, 0] / .25 + 160), fl(run / 2.5 + 40), k) < .3) * .8; s = soft(np.stack([p[:, 0], run * .35, run * 0], 1) + 7 * k, 1.5, 3); r = r + (s - .5) * 2.2
        return np.where(soft(p + 13 * k, 1.7, 9) > .8, r + 1, np.where(hsh(fl(p[:, 0] / .25 + 160), fl(run / .5 + 160), k + 1) > .965, r - 1, r))
    return f


def old_bone(k):
    """a skull's bone: brighter to the crown, pits, a seam over it"""
    def f(fa, p, h):
        r = np.clip(-p[:, 2] / h[2] * 1.5, -1.2, 1.3) + (soft(p + 5 * k, .7, 4) - .5) * 1.2; seam = np.abs(p[:, 0] * .8 + p[:, 1] * .3 + np.sin(p[:, 2] * 3.3) * .28 + .7) < .13
        return np.where(seam & (p[:, 2] > 0), r + 1.3, np.where(hsh(fl(p[:, 0] / .25 + 99), fl(p[:, 1] / .25 + 99), fl(p[:, 2] / .25 + 99), k) < .03, r + 1.2, r))
    return f


def teeth(fa, p, h):
    """a jaw: a dark line between two teeth, and under them the bone"""
    u = (p[:, 0] + h[0]) % .75; return np.where((p[:, 2] < 0) & (u < .25), 2.2, np.where(np.abs(p[:, 2]) < .13, 1., 0)) + (soft(p, .8, 4) - .5) * .8


def bark(vio, k):
    """a root: cords that wind along it, bright on their upper side, the deep colour between them, more of it the more `vio`"""
    def f(fa, p, h):
        a = angle(p); w = a * 3 + p[:, 2] * .55 + k + soft(p + 11 * k, 1.8, 6) * 3.5; c = np.sin(w); deep = soft(p + 7 * k, 2.2, 5) < .25 + vio * .5
        return np.where(c < -.35, 2.2, np.where(c > .72, -.4, .6)) + deep * .8 + (hsh(fl(a * 4 + 30), fl(p[:, 2] / .5 + 90), k) > .95) * .8
    return f


def metal(fa, p, h):
    """a stud: bright above, rust under it"""
    return np.clip(-p[:, 2] / h[2] * 1.5, -1, 1.4) + (soft(p, .6, 4) > .68) * 1.2


def link(fa, p, h):
    """a bar of a chain: its upper left edge bright, the other worn dark, a rust spot"""
    a, b = np.where(fa == 0, p[:, 1], p[:, 0]), p[:, 2]; w = np.where(fa == 0, h[1], h[0]); return np.where((a < -w + .25) | (b > h[2] - .25), -.9, np.where((a > w - .25) | (b < .25 - h[2]), 1.1, .2)) + (soft(p + 9, .7, 4) > .72) * 1.


def moss(fa, p, h):
    """moss: thin in places, so the stone's dark shows"""
    return (soft(p + 3, .9, 4) > .6) * 1. - .2
