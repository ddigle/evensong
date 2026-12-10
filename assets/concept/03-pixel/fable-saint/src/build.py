# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""보스 2 타락한 성자(R77) 새 화풍 시트 만들기.
입력: src/saint/(PixelLab 캐릭터 ZIP), src/parts.py(손그림 조각). id는 ../prompts.md.
출력: ../saint_f01_<동작>.png(+ _emissive), saint_f01.json, 대조·미리보기. --copy면 game/art/fable/saint/로 바이트 복사.
실행: uv run -q --python 3.13 assets/concept/03-pixel/fable-saint/src/build.py [--copy]

칸 64x64, 줄 = 남·동·북(서 = 동 반전), 발점 (32, 58): 그림의 맨 아랫줄은 y 57, 몸의 가운데는 x 31과 32 사이.
장마다 몸이 바뀌지 않게(사람의 지적, PR #141) 몸은 첫 그림 하나를 조각으로 나눠 정수 px로 옮기기만 한다:
  뿌리(생성한 미끄러지기에서 뿌리 줄만) < 먼 팔 < 몸통 < 가까운 팔 < 머리 < 후광 < 머리 위로 든 주먹
팔만 장마다 다르다(남·북 = skeleton-v3 장면에서 몸통과 다른 픽셀, 동 = parts.py). 죽음의 뒤 장면만 생성 그림이다. measure()가 잰다.
"""
import json, math, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
import beam  # noqa: E402
import parts  # noqa: E402
import pillar  # noqa: E402

OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "saint"
FACES = ["south", "east", "north"]
CELL, FEET = 64, (32, 58)
OFF = {"south": (13, 18), "east": (13, 18), "north": (12, 18)}  # the 40x40 canvas in the cell: feet row 39 -> 57, the middle on x 32
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in parts.PAL.items()}
KEY = {v: k for k, v in RGB.items()}
BODY_PAL = [RGB[k] for k in RGB if k not in "GHI"]  # the halo's golds are used nowhere else
GLOW = {"I": 255, "H": 215, "G": 140, "J": 200}  # _emissive: A 255 = glows, RGB = strength (the boss 1 / heretic format)
GROUND = 39  # the feet row of the 40 canvas
HEM = 31  # the first row of the roots: below it the glide clip's roots, the robe above never changes
ANIMS = {"walk": (6, None, 8), "idle": (4, None, 4), "scatter": (8, 5, 10), "cross": (8, 5, 10), "slam": (8, 5, 10), "hurt": (6, None, 15),
         "death": (7, None, 8)}  # frames, hit column (0-based), a fitting fps


# effects: what the game needs to know; anchor = the point of the frame that sits on the ground point (the beam: its start)
FX = {"slam": {"fps": 20, "loop": False, "radius": 48, "anchor": [56, 56], "layer": "ground"},
      "scatter_drop": {"fps": 12, "loop": True, "anchor": [8, 26], "layer": "air"},
      "scatter_land": {"fps": 20, "loop": False, "radius": 22, "anchor": [32, 30], "layer": "ground"},
      "root_rise": {"fps": 15, "loop": False, "radius": 16, "anchor": [24, 45], "layer": "world"}}
FX_SIZE, FX_AT = {}, {}  # filled by main() for the pictures of the whole


# ---- layers: dict (x, y) -> colour letter, in 40-canvas coordinates (may reach outside 0..39)
def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


_near = {}


def near(c):
    if c not in _near:
        _near[c] = KEY[min(BODY_PAL, key=lambda q: dist(q, c))]
    return _near[c]


def read(path):
    im = Image.open(path).convert("RGBA")
    ox, oy = (im.width - 40) // 2, (im.height - 40) // 2
    px = im.load()
    return {(x - ox, y - oy): near(px[x, y][:3]) for y in range(im.height) for x in range(im.width) if px[x, y][3] >= 128}


def rot(face):
    return read(SRC / "saint" / "Idle" / "rotations" / f"{face}.png")


def clip(name, face, k):
    return read(SRC / "saint" / "Idle" / "animations" / name / face / f"frame_{k:03d}.png")


def part(p):
    x0, y0, rows = p
    return {(x0 + i, y0 + j): c for j, r in enumerate(rows) for i, c in enumerate(r) if c not in " ."}


def move(layer, dx, dy):
    return {(x + dx, y + dy): c for (x, y), c in layer.items()}


def over(*layers):
    out = {}
    for la in layers:
        out.update(la)
    return out


def islands(pts):
    left, out = set(pts), []
    while left:
        st = [left.pop()]
        isl = list(st)
        while st:
            x, y = st.pop()
            for q in [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                if q in left:
                    left.remove(q)
                    st.append(q)
                    isl.append(q)
        out.append(isl)
    return out


def in_box(p, b):
    return b[0] <= p[0] <= b[2] and b[1] <= p[1] <= b[3]


ARM_MAP = {"1": "k", "2": "a", "3": "a", "4": "b", "g": "a", "h": "a", "i": "b", "J": "x"}


def diff(g, base, drop=4):
    """What frame g draws besides the body: the arms. Loose specks of `drop` px or fewer go; browns on the sleeves are greys."""
    pts = [p for p, c in g.items() if base.get(p) != c and p[1] < HEM]
    return {p: ARM_MAP.get(g[p], g[p]) for isl in islands(pts) if len(isl) > drop for p in isl}


# ---- the halo: a broken golden ring, the same pixels in every frame
def halo_ring(cx, cy, rx, ry, gap, crack):
    """2 px of gold with a dark line on both sides; the missing piece `gap` and the hairline `crack` in degrees (0 = east, counter-clockwise)."""
    gold = {}
    for y in range(-8, 20):
        for x in range(0, 40):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            e, inner = math.hypot(dx / rx, dy / ry), math.hypot(dx / (rx - 2.05), dy / (ry - 2.05))
            a = math.degrees(math.atan2(-dy, dx)) % 360
            if e <= 1 < inner and not gap[0] <= a <= gap[1]:
                gold[(x, y)] = "I" if 60 <= a <= 170 and e > 1 - 1.1 / min(rx, ry) else ("G" if 200 <= a <= 340 else "H")
    ring = dict(gold)
    for x, y in gold:
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            ring.setdefault(q, "k")
    t = math.radians(crack)
    for r in (0.0, 1.0, 2.0):
        p = (int(cx + (rx - r - 0.4) * math.cos(t)), int(cy - (ry - r - 0.4) * math.sin(t)))
        if p in gold:
            ring[p] = "k"
    return ring


HALO = {"south": halo_ring(19, 4, 8.2, 8.2, (22, 58), 128), "east": halo_ring(17.5, 4, 5.4, 8.2, (0, 78), 128),
        "north": halo_ring(20, 4, 8.2, 8.2, (122, 158), 52)}
# the piece that broke off, floating in the gap
CHIP = {"south": part((25, -5, ["kkk.", "kIHk", ".kHk", "..kk"])), "east": part((21, -5, ["kkk", "kIk", "kHk", "kkk"])),
        "north": part((11, -5, [".kkk", "kHIk", "kHk.", "kk.."]))}


# ---- the pieces of the rest picture
HEAD_BOX = {"south": (13, 2, 24, 12), "east": (16, 2, 27, 12), "north": (15, 1, 24, 7)}


def make_pieces(face):
    r, hb = rot(face), HEAD_BOX[face]
    if face == "east":  # the arm goes: what is under it is drawn in parts.ROBE_E
        robe = {p: c for p, c in r.items() if p[1] <= HEM and not in_box(p, hb) and not (12 <= p[0] <= 20 and p[1] >= 14)}
        robe, head = over(robe, part(parts.ROBE_E)), part(parts.HEAD_E)
        full = over(robe, head)
        arm = {p: c for p, c in r.items() if 12 <= p[0] <= 20 and 14 <= p[1] <= 29 and c in "abcdkuvwx"}
        solid = {p for p, c in arm.items() if c != "k" and p[0] >= 13}
        arm = {(x, y): c for (x, y), c in arm.items()
               if (x, y) in solid or (c == "k" and any(q in solid for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))))}
    else:  # the robe without its arms: the clip frame with both arms raised (skeleton-v3 left the rest of the body pixel for pixel)
        up = clip("scatter", face, 4)
        if face == "south":
            robe = {p: c for p, c in up.items() if 7 <= p[1] <= HEM and (12 + (p[1] < 13) <= p[0] <= 26 - (p[1] < 22) or p[1] > 21)}
        else:
            robe = {p: c for p, c in up.items() if 8 <= p[1] <= HEM and (12 <= p[0] <= 27 or p[1] > 18)}
        stole = {(x, y) for x in (13, 24) for y in (10, 11, 12)} if face == "south" else set()  # the head box's corners
        robe = {p: c for p, c in robe.items() if not in_box(p, hb) or p in stole}
        head = {p: c for p, c in r.items() if in_box(p, hb) and p not in stole}
        full = over(robe, head)
        arm = diff(r, full)
    robe = dict(robe)
    for p, c in parts.HEM_FIX[face].items():
        if c == ".":
            robe.pop(p, None)
        else:
            robe[p] = c
    halo = {p: c for p, c in over(HALO[face], CHIP[face]).items() if p[1] >= -5}
    if face != "north":  # behind the head and the shoulders (from behind the ring is the nearest thing: nothing hides it)
        halo = {p: c for p, c in halo.items() if p not in head and p not in robe and p[1] <= 9}
    return {"robe": robe, "head": head, "arm": arm, "roots": {p: c for p, c in r.items() if p[1] >= HEM}, "full": full, "halo": halo}


# ---- frames. A pose: body (dx, dy) of everything above the roots, head (dx, dy) on top of that, the arms, the roots
def compose(pc, near_arm=None, far_arm=None, body=(0, 0), head=(0, 0), roots=None, front=None, dead=False):
    hd = {p: ("k" if dead and c == "J" else c) for p, c in pc["head"].items()}
    at = (body[0] + head[0], body[1] + head[1])
    out = over(pc["roots"] if roots is None else roots, move(far_arm or {}, *body), move(pc["robe"], *body), move(near_arm or {}, *body),
               move(hd, *at), move(pc["halo"], *at), move(front or {}, *body))
    return {p: c for p, c in out.items() if p[1] <= GROUND}  # what sinks below the ground line is gone


def splay(roots, n):
    """The roots pushed out to both sides by a body that comes down on them."""
    mid = sum(x for x, _ in roots) / len(roots)
    return {(x + (-n if x < mid else n), y): c for (x, y), c in roots.items()}


def hunch(glide, k):
    """The cross's wind-up: folded in on itself, so that throwing the arms open at the hit is a rise."""
    return dict(body=(0, 3 if k else 2), head=(0, 1 if k else 0), roots=splay(glide[3], 1))


def poses_south_north(pc, face, glide):
    n, hb = face == "north", HEAD_BOX[face]

    def arms(name, k, shift=(0, 0), behind=False):
        a = diff(move(clip(name, face, k), *shift), pc["full"])
        a = {p: c for p, c in a.items() if not (in_box(p, hb) and p in pc["head"])}
        return {p: c for p, c in a.items() if p not in pc["robe"]} if behind else a

    scatter = [dict(near_arm=arms("scatter", k)) for k in range(8)]
    cross = [dict(near_arm=arms("cross", k, behind=n)) for k in (0, 1, 2, 3, 3, 4, 5, 7)]
    cross[1]["body"] = (0, 1)
    for k in range(3):
        cross[2 + k].update(hunch(glide, k))
    left = part(parts.FISTS_UP)
    raised = over({(37 - x, y): {"d": "c", "c": "b", "x": "w"}.get(c, c) for (x, y), c in left.items()}, left)
    raised = over({p: c for p, c in arms("slam", 3).items() if p[1] >= 12}, move(raised, int(n), 0))
    # the body crouches under the raised fists: they stay over the ring and the figure inside its 45 px
    slam = [dict(near_arm=arms("slam", 0)), dict(near_arm=arms("slam", 1), body=(0, 2))]
    slam += [dict(near_arm=raised, body=(0, 6), roots=splay(glide[3], 1)) for _ in range(3)]
    low = {p: c for p, c in arms("slam", 6, (0, -1), behind=n).items() if p[1] >= 8}
    slam += [dict(near_arm=low, body=(0, 7), head=(0, 1), roots=splay(glide[3], 4)) for _ in range(2)]
    slam += [dict(near_arm=arms("slam", 7), body=(0, 3), roots=splay(glide[3], 1))]
    if n:
        for k in range(1, 5):
            cross[k]["front"] = {p: c for p, c in over(*map(part, parts.CLAWS_N)).items() if (p[0], p[1] - cross[k].get("head", (0, 0))[1]) not in pc["halo"]}
    return scatter, cross, slam, arms("scatter", 0)


def poses_east(pc, glide):
    arm = {k: part(getattr(parts, k)) for k in dir(parts) if k.startswith(("NEAR_", "FAR_"))}
    rest, low = pc["arm"], arm["NEAR_LOW"]
    up = dict(near_arm=arm["NEAR_UP_BACK"], far_arm=arm["FAR_UP"])
    scatter = [dict(near_arm=rest, far_arm=move(arm["FAR_MID"], -1, 5)), dict(near_arm=rest, far_arm=arm["FAR_MID"]), up, up, up,
               dict(near_arm=arm["NEAR_FWD"], far_arm=move(arm["FAR_FWD"], 0, 4)), dict(near_arm=low), dict(near_arm=rest)]
    fold, wide = dict(near_arm=arm["NEAR_CHEST"]), dict(near_arm=arm["NEAR_BACK"], far_arm=arm["FAR_FWD"])
    cross = [dict(near_arm=move(arm["NEAR_CHEST"], 0, 2)), dict(fold, body=(0, 1))]
    cross += [dict(fold, far_arm=move(arm["FAR_MID"], 1, 3), **hunch(glide, k)) for k in range(3)] + [wide, wide, dict(near_arm=low)]
    lift = dict(near_arm=arm["NEAR_UP"], far_arm=arm["FAR_FIST_UP"])
    down = dict(near_arm=move(low, 1, 3), body=(1, 7), head=(1, 1), roots=splay(glide[3], 3))
    slam = [fold, dict(near_arm=arm["NEAR_FWD"]), lift, lift, lift, down, down, dict(near_arm=low, body=(0, 3), roots=splay(glide[3], 1))]
    return scatter, cross, slam, low


def death(pc, face, glide):
    """Sinks on its own pixels, then the generated heap with the halo fallen beside it (north: the clip sinks well by itself from column 2)."""
    seq = [compose(pc, near_arm=pc["arm"], body=(0, 2), head=(0, 1)),
           compose(pc, near_arm=pc["arm"], body=(0, 5), head=(0, 2), roots=splay(glide[3], 3)),
           compose(pc, near_arm=pc["arm"], body=(0, 10), head=(0, 2), roots=splay(glide[3], 5), dead=True)]

    def gen(k, dy=0, eye=()):
        g = {p: ("k" if c == "J" else c) for p, c in move(clip("death", face, k), 0, dy).items() if p[1] <= GROUND}
        return over(g, {p: "k" for p in eye})
    down = part(parts.HALO_DOWN)
    if face == "south":
        seq += [over(move(pc["halo"], 10, 18), gen(7)), over(gen(8), move(down, -2, 31))]
    elif face == "east":
        seq += [over(move(pc["halo"], 12, 21), gen(7, eye=[(34, 29)])), over(gen(8, -1, eye=[(36, 34)]), move(down, 4, 31))]
    else:
        seq = seq[:2] + [over(gen(5), move(pc["halo"], 0, 12)), over(gen(6), move(pc["halo"], 0, 17)), over(gen(7), move(down, 12, 31)),
                         over(gen(8), move(down, 12, 31))]
    return seq + [seq[-1]] * (7 - len(seq))


def build_frames():
    sheets, pieces = {}, {}
    for face in FACES:
        pc = pieces[face] = make_pieces(face)
        glide = [{p: c for p, c in clip("glide", face, k).items() if p[1] >= HEM} for k in range(1, 7)]
        rest = pc["arm"]
        scatter, cross, slam, flung = poses_east(pc, glide) if face == "east" else poses_south_north(pc, face, glide)
        back = 1 if face == "south" else -1
        hurt = [dict(near_arm=flung, body=(2 * back, 1)), dict(near_arm=flung, body=(3 * back, 2), head=(back, 1)),
                dict(near_arm=flung, body=(2 * back, 2), head=(0, 1)), dict(near_arm=rest, body=(back, 2), head=(0, 1)),
                dict(near_arm=rest, body=(back, 1)), dict(near_arm=rest)]
        poses = {"walk": [dict(near_arm=rest, roots=r) for r in glide], "idle": [dict(near_arm=rest, body=(0, d)) for d in (0, 0, 1, 1)],
                 "scatter": scatter, "cross": cross, "slam": slam, "hurt": hurt}
        sheets[face] = {a: [compose(pc, **p) for p in v] for a, v in poses.items()}
        sheets[face]["death"] = death(pc, face, glide)
    return pieces, sheets


# ---- output
def to_image(layer, face):
    im = Image.new("RGBA", (CELL, CELL))
    for (x, y), c in layer.items():
        at = (x + OFF[face][0], y + OFF[face][1])
        assert 0 <= at[0] < CELL and 0 <= at[1] < CELL, (face, at)
        im.putpixel(at, RGB[c] + (255,))
    return im


def emissive(im):
    glow = {RGB[k]: v for k, v in GLOW.items()}
    out = Image.new("RGBA", im.size)
    out.putdata([(glow[p[:3]],) * 3 + (255,) if p[3] and p[:3] in glow else (0, 0, 0, 0) for p in im.get_flattened_data()])
    return out


def save(im, name):
    (OUT / name).parent.mkdir(parents=True, exist_ok=True)
    im.save(OUT / name, optimize=True)


def fx_strips():
    """The vfx_workbench exports (src/vfx, recipes in src/recipes.json) as strips, and the beams drawn by beam.py."""
    out = {}
    for name, m in FX.items():
        cells = [f["frame"] for f in json.loads((SRC / "vfx" / f"{name}.json").read_text(encoding="utf8"))["frames"]]
        img = Image.open(SRC / "vfx" / f"{name}.png").convert("RGBA")
        w, h = cells[0]["w"], cells[0]["h"]
        s = Image.new("RGBA", (w * len(cells), h))
        for k, c in enumerate(cells):
            s.alpha_composite(img.crop((c["x"], c["y"], c["x"] + w, c["y"] + h)), (k * w, 0))
        s.putalpha(s.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
        save(s, f"vfx/{name}_f01.png")
        out[name] = {"file": f"vfx/{name}_f01.png", "frame": [w, h], "frames": len(cells), **m}
    for name, s, w, h, at, points in zip(("beam", "beam_diag"), beam.strips(), (beam.LENGTH, beam.DIAG), (beam.WIDTH, beam.DIAG),
                                         ([0, beam.WIDTH // 2], list(beam.DIAG_AT)), ("east", "south-east")):
        save(s, f"vfx/{name}_f01.png")
        out[name] = {"file": f"vfx/{name}_f01.png", "frame": [w, h], "frames": beam.FRAMES, "fps": 20, "loop": False, "length": beam.LENGTH,
                     "width": beam.WIDTH, "anchor": at, "points": points, "layer": "ground"}
    for name, m in out.items():  # the widest frame against the rule's size
        im = Image.open(OUT / m["file"])
        w, h = m["frame"]
        b = [im.crop((k * w, 0, (k + 1) * w, h)).getbbox() for k in range(m["frames"])]
        print(f"fx {name:13} {w}x{h} x{m['frames']}  widest {max(x[2] - x[0] for x in b if x)}x{max(x[3] - x[1] for x in b if x)}", m.get("radius", ""))
    return out


def floor(w, h):
    t = Image.open(REPO / "game" / "art" / "fable" / "dungeon2" / "tiles_dungeon2_f01.png").convert("RGBA").crop((32, 32, 48, 48))
    g = Image.new("RGBA", (w, h))
    for y in range(0, h, 16):
        for x in range(0, w, 16):
            g.paste(t, (x, y))
    return g


def measure(pieces):
    """On the saved sheets, per frame against idle column 0: the figure's box, and how many pixels of the head, the halo and the robe are found
    unchanged at the best whole-pixel offset (what an arm covers is missing, nothing may be redrawn; the death's heap is). Then how far each held warning column
    is from standing."""
    lines, bad = [], []
    for j, face in enumerate(FACES):
        ox, oy = OFF[face]
        pc = {k: {(x + ox, y + oy): RGB[c] for (x, y), c in pieces[face][k].items()} for k in ("head", "halo", "robe")}
        for a, (n, _, _) in ANIMS.items():
            im = Image.open(OUT / f"saint_f01_{a}.png").convert("RGBA")
            for i in range(n):
                cell = im.crop((i * CELL, j * CELL, (i + 1) * CELL, (j + 1) * CELL))
                px, b = cell.load(), cell.getbbox()
                got = {}
                for k, la in pc.items():
                    best = (-1, None)
                    for dy in range(-2, 14):
                        for dx in range(-5, 6):
                            hit = sum(1 for (x, y), c in la.items() if 0 <= x + dx < CELL and 0 <= y + dy < CELL and px[x + dx, y + dy] == c + (255,))
                            best = max(best, (hit, (dx, dy)), key=lambda t: t[0])
                    got[k] = (100 * best[0] // len(la), best[1])
                area = sum(1 for p in cell.get_flattened_data() if p[3])
                lines.append(f"{face:5} {a:7} {i}  {b[2] - b[0]:2}x{b[3] - b[1]:2} top {b[1]:2} bottom {b[3] - 1}  area {area:4}  "
                             + "  ".join(f"{k} {v[0]:3}% {v[1]}" for k, v in got.items()))
                if a != "death" and (got["head"][0] < 97 or got["halo"][0] < 99) or b[1] < 13 or b[3] != 58:
                    bad.append(lines[-1])
    idle = Image.open(OUT / "saint_f01_idle.png")
    for a, (_, hit, _) in ANIMS.items():
        for j, face in enumerate(FACES if hit else []):
            stand = idle.crop((0, j * CELL, CELL, (j + 1) * CELL)).get_flattened_data()
            held = Image.open(OUT / f"saint_f01_{a}.png").crop(((hit - 1) * CELL, j * CELL, hit * CELL, (j + 1) * CELL)).get_flattened_data()
            n = sum((p[3] > 0) != (q[3] > 0) for p, q in zip(stand, held))
            lines.append(f"warning {a:7} {face:5} column {hit - 1}: {n} px of the silhouette differ from standing")
            if n < 110:
                bad.append(lines[-1])
    (OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
    print(len(lines), "lines measured,", len(bad), "outside the limits")
    print("\n".join(bad))


def contact():
    ims = [Image.open(OUT / f"saint_f01_{a}.png") for a in ANIMS]
    g = floor(CELL * 8, sum(i.height for i in ims))
    y = 0
    for i in ims:
        g.alpha_composite(i, (0, y))
        y += i.height
    save(g, "contact_saint_1x.png")
    save(g.resize((g.width * 3, g.height * 3), Image.NEAREST), "contact_saint.png")


def scene():
    """contact_scene_1x.png (and _3x): how it looks in a fight, every picture at 1x at its ground point: the player, the corrupted kinds and the
    pillars beside the saint; scatter, cross (+ and X) and slam with their effects at the rule's sizes."""
    fable = REPO / "game" / "art" / "fable"
    g = floor(640, 560)

    def put(path, box, at, point, flip=None, turn=0):
        im = Image.open(path).convert("RGBA").crop((box[0], box[1], box[0] + box[2], box[1] + box[3]))
        ax, ay = point
        for _ in range(turn):  # a quarter turn clockwise
            im, ax, ay = im.transpose(Image.ROTATE_270), im.height - ay, ax
        if flip and "x" in flip:
            im, ax = im.transpose(Image.FLIP_LEFT_RIGHT), im.width - ax
        if flip and "y" in flip:
            im, ay = im.transpose(Image.FLIP_TOP_BOTTOM), im.height - ay
        pad = Image.new("RGBA", g.size)
        pad.paste(im, (at[0] - ax, at[1] - ay))
        g.alpha_composite(pad)

    def saint(anim, col, row, at):
        put(OUT / f"saint_f01_{anim}.png", (col * CELL, row * CELL, CELL, CELL), at, FEET)

    def fx(name, k, at, root=OUT / "vfx", size=None, point=None, **kw):
        w, h = size or FX_SIZE[name]
        put(root / f"{name}_f01.png", (k * w, 0, w, h), at, point or FX_AT[name], **kw)

    def man(path, at, cell=32):
        put(path, (0, 0, cell, cell), at, (cell // 2, cell))
    who = [fable / "body_f01_idle.png"] + [fable / "corrupted" / f"{k}_f01_idle.png" for k in ("bloated", "hound", "root")]
    for i, f in enumerate(who):
        man(f, (30 + 30 * i, 80))
    for i in range(3):
        saint("idle", 0, i, (160 + 44 * i, 80))
    for i in range(4):
        put(OUT / "pillar_f01.png", (32 * i, 0, 32, 64), (310 + 40 * i, 80), (16, 62))
    fx("root_rise", 5, (480, 80))
    for i in range(4):
        fx("scatter_drop", i, (520 + 20 * i, 80))
    at = (110, 200)  # scatter
    for k, q in enumerate([(-60, 30), (-10, 50), (50, 40), (80, -10), (-75, -25)]):
        if k < 2:
            fx("pool", 0, (at[0] + q[0], at[1] + q[1]), fable / "corrupted" / "vfx", (48, 44), (24, 22))
        else:
            fx("scatter_land", (3, 2, 1)[k - 2], (at[0] + q[0], at[1] + q[1]))
    saint("scatter", 5, 0, at)
    man(who[0], (70, 215))
    at = (300, 200)  # slam
    fx("slam", 3, at)
    saint("slam", 5, 0, at)
    man(who[0], (342, 205))
    saint("slam", 4, 0, (410, 200))
    saint("slam", 4, 1, (460, 200))
    saint("slam", 4, 2, (510, 200))
    saint("cross", 4, 0, (560, 200))
    saint("scatter", 4, 1, (605, 200))
    for at, kind in (((200, 432), "beam"), ((480, 432), "beam_diag")):  # cross: the beams start at the body's middle
        mid = (at[0], at[1] - 18)
        for i in range(4):
            if kind == "beam":
                fx("beam", 1, mid, turn=i)
            else:
                fx("beam_diag", 1, mid, flip=("", "x", "y", "xy")[i])
        saint("cross", 5, 0, at)
        man(who[0], (at[0] + 60, at[1] + 40))
    save(g, "contact_scene_1x.png")
    save(g.resize((g.width * 3, g.height * 3), Image.NEAREST), "contact_scene_3x.png")


def fx_contact(fx):
    """contact_fx.png: every effect strip, frame by frame, at 2x on the floor."""
    h = sum(m["frame"][1] + 4 for m in fx.values())
    g = floor(max(m["frame"][0] * m["frames"] for m in fx.values()), h)
    y = 0
    for m in fx.values():
        g.alpha_composite(Image.open(OUT / m["file"]), (0, y))
        y += m["frame"][1] + 4
    save(g.resize((g.width * 2, g.height * 2), Image.NEAREST), "contact_fx.png")


def gifs():
    """preview_<anim>.gif: the three rows side by side at 3x on the floor; an attack holds its last warning column, as the game does."""
    for a, (n, hit, fps) in ANIMS.items():
        s = Image.open(OUT / f"saint_f01_{a}.png")
        seq = list(range(n)) if hit is None else list(range(hit)) + [hit - 1] * 3 + list(range(hit, n))
        if a == "death":
            seq += [n - 1] * 6
        out = []
        for c in seq:
            g = floor(CELL * 3, CELL)
            for j in range(3):
                g.alpha_composite(s.crop((c * CELL, j * CELL, (c + 1) * CELL, (j + 1) * CELL)), (j * CELL, 0))
            out.append(g.resize((g.width * 3, g.height * 3), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
        out[0].save(OUT / f"preview_{a}.gif", save_all=True, append_images=out[1:], duration=round(1000 / fps), loop=0, disposal=2)


def main():
    pieces, sheets = build_frames()
    man = {"_": "보스 2 타락한 성자 새 화풍 f01 (R77). 줄 = south, east, north; west = east 좌우 반전. 칸은 모두 64x64, 발점 feet = (32, 58)(맨 아랫줄 y 57, 가운데 x 31과 32 사이). "
                "첫 장을 따로 두지 않는다: columns = frames, 0번 칸부터 재생. hit_column = 때리는 칸(0부터, 세 줄이 같다), 그 앞 칸을 때릴 때까지 붙든다. 기절은 hurt 1번 칸. "
                "emissive = 빛 마스크(A 255 = 빛남, RGB = 세기): 후광과 눈. 만든 곳: assets/concept/03-pixel/fable-saint/src/build.py",
           "rows": FACES, "west": "mirror east", "feet": list(FEET), "anims": {}}
    for a, (n, hit, fps) in ANIMS.items():
        s = Image.new("RGBA", (CELL * n, CELL * 3))
        for j, f in enumerate(FACES):
            assert len(sheets[f][a]) == n, (f, a)
            for i, la in enumerate(sheets[f][a]):
                s.paste(to_image(la, f), (i * CELL, j * CELL))
        save(s, f"saint_f01_{a}.png")
        save(emissive(s), f"saint_f01_{a}_emissive.png")
        man["anims"][a] = {"file": f"saint_f01_{a}.png", "emissive": f"saint_f01_{a}_emissive.png", "cell": CELL, "columns": n, "frames": n,
                           "hit_column": hit, "fps": fps, "loop": a in ("walk", "idle")}
    body, glint = pillar.sheets()
    save(body, "pillar_f01.png")
    save(glint, "pillar_f01_glint.png")
    man["pillar"] = {"file": "pillar_f01.png", "glint": "pillar_f01_glint.png", "cell": [pillar.W, pillar.H], "bottom_row": 61, "centre_x": 16,
                     "states": ["intact", "cracked", "badly_cracked", "broken"]}
    man["fx"] = fx_strips()
    (OUT / "saint_f01.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n", encoding="utf8", newline="\n")
    measure(pieces)
    contact()
    FX_SIZE.update({k: m["frame"] for k, m in man["fx"].items()})
    FX_AT.update({k: m["anchor"] for k, m in man["fx"].items()})
    scene()
    fx_contact(man["fx"])
    gifs()
    if "--copy" in sys.argv:
        (GAME / "vfx").mkdir(parents=True, exist_ok=True)
        for f in ["saint_f01.json", "pillar_f01.png", "pillar_f01_glint.png"] + [m["file"] for m in man["fx"].values()] + [f"saint_f01_{a}{s}.png" for a in ANIMS for s in ("", "_emissive")]:
            shutil.copyfile(OUT / f, GAME / f)


if __name__ == "__main__":
    main()
