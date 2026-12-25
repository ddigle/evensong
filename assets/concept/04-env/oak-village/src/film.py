"""Pictures of the built village as the game shows it, made from the built files only (atlases, layout.json): the three tiers' previews, and
  uv run ... film.py <built folder> <out.webp> [stills.png]     a walk through it, 480 x 270.
"""
import json, math, random, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from ray import BMID, BSPAN, KMAX

VW, VH, FRAMES, LOOP = 480, 270, 96, 24
ART = Path(__file__).resolve().parents[5] / "game/art"
SHADOW = (np.array([0x2a, 0x18, 0x20]), .36)


class Village:
    def __init__(s, folder):
        s.dir = Path(folder); s.L = json.loads((s.dir / "layout.json").read_text()); s.pal = np.array(Image.open(s.dir / "palette.png")); rd = lambda d, k: np.array(Image.open(s.dir / d / f"{k}.png"))
        s.L["pieces"] = [e for e in s.L["pieces"] if s.L["solids"][e["solid"]]["w"] > 1]; s.L["solids"] = {k: i for k, i in s.L["solids"].items() if i["w"] > 1}      # looks.py's have no flat picture
        s.solid = {k: rd("solids", k) for k in s.L["solids"]}; s.shade = {k: rd("shadows", k) for k in s.L["solids"]}; s.pic = {p["name"]: np.array(Image.open(s.dir / "pictures" / f"{p['name']}.png").convert("RGBA")) for p in s.L["pictures"]}
        s.w, s.h = s.L["size"][0] * 16, s.L["size"][1] * 16; m = np.array(Image.open(s.dir / "grass_macro.png").convert("RGB")); from ground import MAP_AT
        s.floor = np.tile(np.roll(m, (-MAP_AT[1] * 16 % 512, -MAP_AT[0] * 16 % 512), (0, 1)), (3, 3, 1))[:s.h, :s.w].copy(); g = np.array(Image.open(s.dir / "ground.png")); s.floor[g[..., 3] > 0] = g[g[..., 3] > 0][:, :3]

    def frame(s, key, k, b, ph=0):
        i = s.L["solids"][key]; c = round((k + KMAX) / (2 * KMAX) * (i["nk"] - 1)) if i["nk"] > 1 else 0; r = round((BMID + BSPAN - b) / (2 * BSPAN) * (i["nb"] - 1)) if i["nb"] > 1 else 0; r += ph * i["nb"]
        return s.pal[0][s.solid[key][r * i["h"]:(r + 1) * i["h"], c * i["w"]:(c + 1) * i["w"]]], i


def put(o, im, x, y):
    h, w = im.shape[:2]; a, b, c, d = max(0, -x), max(0, -y), min(w, o.shape[1] - x), min(h, o.shape[0] - y)
    if a < c and b < d: q = im[b:d, a:c]; m = q[..., 3] > 0; o[y + b:y + d, x + a:x + c][m] = q[..., :3][m]


def sway(im, foot, top, amount, ph):
    """the wind: rows move by whole px, the more the higher"""
    if not amount: return im
    out = im.copy(); s_ = math.sin(ph) * 1.6 * amount
    for y in range(im.shape[0]):
        d = round(s_ * max(0, (foot - y) / max(1, top)) ** 1.5)
        if d: out[y] = np.roll(im[y], d, 0)
    return out


def shot(v, tier, box=None, t=0., walker=None, folk=True):
    """box: the camera's rectangle; None: everything, each thing seen from the middle"""
    L = v.L; x0, y0, w, h = box or (0, 0, v.w, v.h); up = {g["id"] for g in L["groups"] if g["tier"] <= tier}; o = v.floor[y0:y0 + h, x0:x0 + w].copy(); cx, cy = x0 + w / 2, y0 + h / 2; tau = 2 * math.pi
    kb = lambda x, y: (max(-1.25, min(1.25, (x - cx) / 240)) * .19, .92 - max(-1.2, min(1.2, (y - cy) / 135)) * .12) if box else (0., .92)
    on = lambda e: (not e.get("group") or e["group"] in up) and not ("until" in e and e["until"] in up); see = lambda x, y, r=130: x0 - r < x < x0 + w + r and y0 - 40 < y < y0 + h + 160
    for i, j in L["soil"]:
        a, b = i * 16 - x0, j * 16 - y0
        if 0 <= a < w - 16 and 0 <= b < h - 16: q = np.array(Image.open(Path(ART).parents[1] / "assets/concept/04-env/fable-surface/tiles_soil_var_1_f01.png").convert("RGB")); o[b:b + 16, a:a + 16] = q
    items = [(e["y"] + e["sort"] - (1e4 if e["sort"] < -30 else 0), "s", e["solid"], e["x"], e["y"], e) for e in L["pieces"] if on(e) and see(e["x"], e["y"])]
    items += [(j * 16 + 16, "s", f"tree_{(i * 7 + j * 13) % 10}", i * 16 + 8, j * 16 + 16, {}) for i, j in L["trees"] if see(i * 16, j * 16)]
    items += [(e["y"], "p", e["name"], e["x"], e["y"], e) for e in L["pictures"] if see(e["x"], e["y"], 20)]
    ax, ay = L["altar"][0] * 16 + 24, L["altar"][1] * 16 + 48; items.append((ay, "a", L["altars"][str(tier)]["base"], ax, ay, {})); S = L["sails"]
    if S["group"] in up: items.append((S["y"] + S["sort"], "w", "sails", S["x"], S["y"], S))
    if folk:
        for q in L["villagers"]:
            if not q["group"] or q["group"] in up: i, j = q["day"][0][-1]; items.append((j * 16 + 14, "f", q["id"], i * 16 + 8, j * 16 + 14, {}))
    if walker: items.append((walker[1], "m", walker[2], walker[0], walker[1], {}))
    sh = np.zeros((h, w), bool)
    for _, kind, key, x, y, e in items:
        if kind in "sa": i = L["solids"][key]; m = v.shade[key]; l, u = x - i["sx"] - x0, y - i["sy"] - y0
        elif kind in "fm": yy, xx = np.mgrid[0:8, 0:18]; m = (((xx - 8.5) / 8.5) ** 2 + ((yy - 3) / 2.6) ** 2 <= 1); l, u = x - 7 - x0, y - 3 - y0
        else: continue
        a, b, c, d = max(0, -l), max(0, -u), min(m.shape[1], w - l), min(m.shape[0], h - u)
        if a < c and b < d: sh[u + b:u + d, l + a:l + c] |= m[b:d, a:c] > 0
    o[sh] = (o[sh] * (1 - SHADOW[1]) + SHADOW[0] * SHADOW[1]).astype(np.uint8); r = random.Random(9); wet = {tuple(c) for c in L["water"]}
    for _ in range(90):     # light on the water
        i, j = r.choice(L["water"]); a, b, p = i * 16 + r.randrange(12) - x0, j * 16 + r.randrange(16) - y0, r.random()
        if (t + p) % 1 < .3 and (i + 1, j) in wet and (i - 1, j) in wet and (i, j + 1) in wet and (i, j - 1) in wet and 0 <= a < w - 8 and 0 <= b < h: o[b, a:a + 2 + int((t + p) % 1 * 14)] = (0x8f, 0xa9, 0xab)
    for _, kind, key, x, y, e in sorted(items, key=lambda q: q[0]):
        X, Y = x - x0, y - y0
        if kind == "p": im = v.pic[key]; put(o, sway(im, im.shape[0], im.shape[0], e["sway"], t * tau - x * .03 - y * .01), X - im.shape[1] // 2, Y - im.shape[0]); continue
        if kind in "fm": put(o, key if kind == "m" else person(key, t), X - 16, Y - 29); continue
        k, b = kb(x, y)
        if kind == "w": mx, my = next((q["x"], q["y"]) for q in L["pieces"] if q["solid"] == "mill"); k, b = kb(mx, my); im, i = v.frame(key, 0, .92, int(t * S["frames"]) % S["frames"]); put(o, im, round(X + k * S["z"]) - i["ox"], round(Y - b * S["z"]) - i["oy"]); continue
        i = v.L["solids"][key]; im, i = v.frame(key, k, b, int(t * i["phases"] + x * .13) % i["phases"]); put(o, sway(im, i["oy"], i["top"], i["sway"], t * tau - x * .021), X - i["ox"], Y - i["oy"])
        if kind == "a":
            q = L["altars"][str(tier)]
            for n, (fx, fy, fz) in enumerate(q["flames"] + q["candles"]): f, fi = v.frame("flame", 0, .92, int(t * 24 + n * 5) % L["solids"]["flame"]["phases"]); put(o, f, round(X + fx + k * fz) - fi["ox"], round(Y + fy - b * fz) - fi["oy"])
    for x, y, z, g in L["smoke"]:
        if g and g not in up: continue
        k, b = kb(x, y)
        for i in range(5):
            u = (t + i / 5) % 1; px, py, rr = x + k * z - x0 + u * 13 + math.sin(u * 6 + i) * 1.5, y - b * z - y0 - u * 30, 1.6 + u * 4
            for yy in range(int(py - rr), int(py + rr) + 1):
                for xx in range(int(px - rr), int(px + rr) + 1):
                    if (xx - px) ** 2 + (yy - py) ** 2 <= rr * rr and (u < .45 or (xx + yy) % 2 == 0) and (u < .8 or xx % 2 == 0 and yy % 2 == 0) and 0 <= xx < w and 0 <= yy < h: o[yy, xx] = (0xbb, 0xa5, 0x8a) if xx - px + yy - py < 0 else (0xa0, 0x89, 0x73)
    return o


def person(n, t): return np.array(Image.open(ART / f"fable/folk/{n}_f01_idle.png").convert("RGBA"))[:32, 32 * (int(t * 4) % 4):32 * (int(t * 4) % 4) + 32]


def previews(folder, out, debug=False):
    v = Village(folder); L = v.L
    for t in range(3):
        im = Image.fromarray(shot(v, t)); d = ImageDraw.Draw(im, "RGBA")
        if debug:
            up = {g["id"] for g in L["groups"] if g["tier"] <= t}
            for cs, c in [(L["solid"], (255, 0, 0, 150))] + [(g["cells"], (255, 0, 255, 170)) for g in L["groups"] if g["id"] in up] + [(L["water"], (0, 80, 255, 120))]:
                for i, j in cs:
                    b = L["fine"].get(f"{i},{j}", 65535)
                    for q in range(16):
                        if b >> q & 1: x, y = i * 16 + q % 4 * 4, j * 16 + q // 4 * 4; d.rectangle((x, y, x + 3, y + 3), fill=c)
            for f in L["villagers"]:
                for w in f["day"] + [f["evening"], f["home"]]: d.line([(a * 16 + 8, b * 16 + 8) for a, b in w] + [(w[-1][0] * 16 + 9, w[-1][1] * 16 + 9)], fill=(255, 255, 255, 170))
            for a, b in L["slots"]: x, y = L["altar"][0] * 16 + 24 + a, L["altar"][1] * 16 + 24 + b; d.rectangle((x - 5, y - 4, x + 5, y), fill=(0, 255, 255, 200))
            for a, b in L["floor"]: d.rectangle((a * 16 + 6, b * 16 + 6, a * 16 + 9, b * 16 + 9), fill=(255, 255, 0, 120))
        im.save(out / (f"preview_tier{t}.png" if not debug else f"debug_tier{t}.png"))


def camera(f): q = f / FRAMES * 2 * math.pi; return 424 + 244 * math.sin(q), 300 - 84 * math.cos(q) ** 2 + 44 * math.sin(2 * q)


def _start(folder): global V; V = Village(folder)


def step(f):
    c, n = camera(f), camera(f + 1); dx, dy = n[0] - c[0], n[1] - c[1]; row = 1 if abs(dx) > abs(dy) else 0 if dy > 0 else 2; walk = Image.open(ART / "fable/body_f01_walk.png").convert("RGBA"); i = (f // 2) % (walk.width // 32); me = np.array(walk)[32 * row:32 * row + 32, 32 * i:32 * i + 32]
    if row == 1 and dx < 0: me = me[:, ::-1]
    x0, y0 = max(0, min(V.w - VW, round(c[0] - VW / 2))), max(0, min(V.h - VH, round(c[1] - VH / 2))); return shot(V, 2, (x0, y0, VW, VH), f / LOOP, (round(c[0]), round(c[1]), me))


if __name__ == "__main__":
    with ProcessPoolExecutor(10, initializer=_start, initargs=(sys.argv[1],)) as ex: fr = [Image.fromarray(a) for a in ex.map(step, range(FRAMES), chunksize=2)]
    fr[0].save(sys.argv[2], save_all=True, append_images=fr[1:], duration=110, loop=0, lossless=True, method=4); print(sys.argv[2], Path(sys.argv[2]).stat().st_size)
    if len(sys.argv) > 3:
        o = Image.new("RGB", (960, 1080)); [o.paste(fr[k], (480 * (n % 2), 270 * (n // 2))) for n, k in enumerate(range(0, 96, 12))]; o.save(sys.argv[3])
