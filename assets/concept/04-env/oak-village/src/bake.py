"""Solids -> atlases of views (one picture of palette slots a solid), their shadows and their numbers for layout.json. Baked ones are kept
in the system's temporary folder by a hash of the code that makes them."""
import hashlib, math, os, tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image
import belfry, houses, kit, looks, nature, ray, things

MODELS = {**{k: (houses, f) for k, f in houses.ALL.items()}, **{k: (things, f) for k, f in things.ALL.items()}, **{k: (nature, f) for k, f in nature.ALL.items()}, **{k: (looks, f) for k, f in looks.ALL.items()}, **{k: (belfry, f) for k, f in belfry.ALL.items()}}
CACHE = Path(tempfile.gettempdir()) / "oak_village_cache"; WORKERS = 10
SRC = {m: Path(m.__file__).read_bytes() for m in (houses, things, nature, ray, kit)}
MAX_SIDE = 8192


def spec(model, turn=0, args=None, phases=1, fps=0, sway=0., step=1., rise=2., part=None, views=None, like=None):
    """step, rise: px the highest point moves a view sideways and in height; views: (nk, nb) given; like: a solid whose views it takes"""
    return dict(model=model, turn=turn, args=args or {}, phases=phases, fps=fps, sway=sway, step=step, rise=rise, part=part, views=views, like=like)


def build(sp, ph=0):
    s = ray.S(sp["turn"]); a = dict(sp["args"]); a.update({"ph": ph / sp["phases"]} if sp["phases"] > 1 else {}); MODELS[sp["model"]][1](s, **a); return s


def odd(v): n = max(1, math.ceil(v)); return n + 1 - n % 2


def plan(key, specs):
    """w, h, ox, oy, nk, nb, top and the frame box of a solid, before it is drawn"""
    sp = specs[key]; ss = [build(sp, p) for p in range(sp["phases"])]; top = max(max(o["q"][:, 2].max() for o in s.o) for s in ss)
    nk, nb = sp["views"] or (odd(2 * ray.KMAX * top / sp["step"] + 1), odd(2 * ray.BSPAN * top / sp["rise"] + 1))
    if sp["like"]: q = plan(sp["like"], specs); nk, nb = q["nk"], q["nb"]
    vs = ray.EXTREMES if nk > 1 else ((0, ray.BMID),); bs = [ray.bounds(s, vs, 1) for s in ss]; box = [int(f(b[i] for b in bs)) for i, f in enumerate((min, min, max, max))]
    if sp["part"]:      # only the box of that part
        for s in ss: s.o = [o for o in s.o if o["part"] == sp["part"]]
        bs = [ray.bounds(s, vs, 1) for s in ss]; box = [int(f(b[i] for b in bs)) for i, f in enumerate((min, min, max, max))]
    return dict(w=box[2] - box[0], h=box[3] - box[1], ox=-box[0], oy=-box[1], nk=nk, nb=nb, top=int(round(top)), box=box)


def _row(job):
    sp, ph, b, ks, box = job; s = build(sp, ph); return np.concatenate([ray.view(s, k, b, box, sp["part"]) for k in ks], 1)


def digest(sp, p): m = MODELS[sp["model"]][0]; return hashlib.md5(SRC[ray] + SRC[kit] + SRC[m] + repr((sorted(sp.items(), key=str), p)).encode()).hexdigest()


def bake(specs, log=print):
    """-> {key: (info for layout.json, atlas array, shadow array)}"""
    CACHE.mkdir(exist_ok=True); plans = {k: plan(k, specs) for k in specs}; jobs, where = [], {}; out = {}
    for k, sp in specs.items():
        p = plans[k]; f = CACHE / (digest(sp, p) + ".npz"); where[k] = f
        if f.exists(): continue
        ks, bs = ray.grid(p["nk"], p["nb"]); jobs += [(k, (sp, ph, b, ks, p["box"])) for ph in range(sp["phases"]) for b in bs]
    jobs.sort(key=lambda j: -plans[j[0]]["w"] * plans[j[0]]["h"] * plans[j[0]]["nk"]); rows = {}
    if jobs:
        with ProcessPoolExecutor(WORKERS) as ex:
            for (k, j), r in zip(jobs, ex.map(_row, [j for _, j in jobs], chunksize=1)): rows.setdefault(k, []).append(r)
        for k, rs in rows.items():
            im = np.concatenate(rs, 0); sh, foot = ray.shadow(build(specs[k])) if not specs[k]["part"] else (np.zeros((1, 1), np.uint8), (0, 0)); np.savez_compressed(where[k], im=im, sh=sh, foot=foot)
    total = 0
    for k, sp in specs.items():
        z = np.load(where[k]); p = plans[k]; im = trim(z["im"], p, sp["phases"]); total += im.size; assert max(im.shape) <= MAX_SIDE, (k, im.shape)
        info = {q: p[q] for q in ("w", "h", "ox", "oy", "nk", "nb")}; info.update(sx=int(z["foot"][0]), sy=int(z["foot"][1]), phases=sp["phases"], fps=sp["fps"], top=p["top"], sway=sp["sway"]); out[k] = (info, im, z["sh"])
    log(f"solids {len(out)} atlases {total / 1e6:.1f} Mpx, {len(jobs)} rows drawn"); return out


def trim(im, p, phases):
    """cut the frame to the px any view uses"""
    a = im.reshape(p["nb"] * phases, p["h"], p["nk"], p["w"]); ys = np.flatnonzero(a.any((0, 2, 3))); xs = np.flatnonzero(a.any((0, 1, 2)))
    y0, y1, x0, x1 = ys[0], ys[-1] + 1, xs[0], xs[-1] + 1; a = a[:, y0:y1, :, x0:x1]; p.update(w=int(x1 - x0), h=int(y1 - y0), ox=int(p["ox"] - x0), oy=int(p["oy"] - y0)); return a.reshape(a.shape[0] * a.shape[1], -1)


def palette():
    o = np.zeros((2, 256, 4), np.uint8)
    for i in range(1, len(kit.SLOTS)): o[0, i] = o[1, i] = (*kit.SLOTS[i], 255); o[1, i, 3] = 255 if kit.SHINES[i] else 0
    return Image.fromarray(o)


def table(baked):
    for k, (i, im, _) in sorted(baked.items(), key=lambda q: -q[1][1].size): print(f"{k:14s} top {i['top']:3d} frame {i['w']:3d}x{i['h']:3d} views {i['nk']:2d}x{i['nb']:2d} phases {i['phases']:2d} atlas {im.shape[1]}x{im.shape[0]} {im.size / 1e6:.2f} Mpx")


def save(baked, out):
    for d, n in (("solids", 1), ("shadows", 2)):
        (out / d).mkdir(parents=True, exist_ok=True)
        for k, v in baked.items(): Image.fromarray(v[n]).save(out / d / f"{k}.png", optimize=True)
    palette().save(out / "palette.png")
