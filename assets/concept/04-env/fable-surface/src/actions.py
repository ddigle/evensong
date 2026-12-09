# 2-3 새 화풍 몸 동작(R70: 새 화풍 기본, 몸 동작 먼저). 입력은 src/actions/의 PixelLab 결과(id는 ../prompts.md §5), 출력은 ../ 의 PNG.
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/actions.py <명령>   (swap_groups 때문에 3.14)
#   start            src/actions/start64_<방향>.png (body_f01_walk.png 첫 장을 64칸 (16, 16)에, 생성의 시작·끝 그림)
#   fetch <name>...  캐릭터 ZIP에서 그 애니메이션들을 src/actions/raw/<name>_<방향>.png (프레임 가로 띠)로
#   review <동작> <남> <동> <북> <out.png>   후보 검토 그림 (모든 생성 프레임, 머리 고정·정리 뒤)
#   build [동작...]  body_f01_<동작>.png 11장 (CHOICE·RETIME)
#   sigs             상징 장비 sig_<직업>_f01.png 5장 (손으로 찍은 점)
#   copy             game/art/fable로 (그 전에 tools/art/swap_groups.py <이 폴더> --fable)
#   gif              body_f01_actions_x2.gif 미리보기
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable body's actions and poses from PixelLab downloads (src/actions/raw), the same layout as style B."""
import io, json, shutil, sys, urllib.request, zipfile
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
ACT = SRC / "actions"
RAW = ACT / "raw"
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
CHAR = "fe8931d5-72c3-4e57-b018-056e8cc1c8b9"
FACES = ["south", "east", "north"]


def get(url):
    """urllib with a plain client name (the file host refuses urllib's default one)."""
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "evensong-art/1.0"})).read()


def walk0(row):
    s = Image.open(OUT / "body_f01_walk.png").convert("RGBA")
    return s.crop((0, row * 32, 32, row * 32 + 32))


def start():
    ACT.mkdir(parents=True, exist_ok=True)
    for row, face in enumerate(FACES):
        c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        c.alpha_composite(walk0(row), (16, 16))
        c.save(ACT / f"start64_{face}.png")
        print("wrote", (ACT / f"start64_{face}.png").relative_to(REPO))


def fetch(names):
    """The character's ZIP (every animation) -> one horizontal strip per animation name and direction."""
    data = get(f"https://api.pixellab.ai/mcp/characters/{CHAR}/download")
    z = zipfile.ZipFile(io.BytesIO(data))
    RAW.mkdir(parents=True, exist_ok=True)
    files = z.namelist()
    for name in names:
        for face in FACES:
            fr = sorted(f for f in files if f"/animations/{name}/{face}/" in f and f.endswith(".png"))
            if not fr:
                continue
            ims = [Image.open(io.BytesIO(z.read(f))).convert("RGBA") for f in fr]
            w, h = ims[0].size
            strip = Image.new("RGBA", (w * len(ims), h))
            for i, im in enumerate(ims):
                strip.alpha_composite(im, (i * w, 0))
            p = RAW / f"{name}_{face}.png"
            strip.save(p)
            note_frames(f"{name}_{face}", len(ims))
            print("wrote", p.relative_to(REPO), len(ims), "frames", (w, h))


def fetch_frames(name, face, template, n):
    """While the character has a job running its ZIP is locked (HTTP 423): the frames one by one from get_character's
    frame URL template ({i} = frame number). The URL is not written down (it holds the account path)."""
    ims = [Image.open(io.BytesIO(get(template.replace("{i}", str(i))))).convert("RGBA")
           for i in range(n)]
    w, h = ims[0].size
    strip = Image.new("RGBA", (w * n, h))
    for i, im in enumerate(ims):
        strip.alpha_composite(im, (i * w, 0))
    RAW.mkdir(parents=True, exist_ok=True)
    p = RAW / f"{name}_{face}.png"
    strip.save(p)
    note_frames(f"{name}_{face}", n)
    print("wrote", p.relative_to(REPO), n, "frames", (w, h))


# ---- building the sheets (style B's rules, tools/art/style_b.py: start picture in column 0, head lock, one palette)
sys.path.insert(0, str(REPO / "tools" / "art"))
import walklock  # noqa: E402  (band_diff, quantise)

# action -> (frames played, cell, start column). Same as game/actors/rig_data.gd FRAME_COUNTS / CELLS / FIRST_COLUMN.
LAYOUT = {"pickaxe": (6, 64, 1), "hoe": (6, 64, 1), "sickle": (6, 64, 1), "watering": (8, 64, 1), "sword": (8, 64, 1),
          "bow": (8, 64, 1), "magic": (6, 64, 1), "throw": (7, 32, 0), "hurt": (6, 32, 0), "death": (7, 64, 0),
          "axe": (6, 64, 1)}
# Adopted PixelLab animation per action and direction (../prompts.md §5); missing = "fa_<action>_<s|e|n>".
CHOICE = {
    "pickaxe": {"south": "fa_pickaxe3_s", "east": "fa_pickaxe4_e", "north": "fa_pickaxe3_n"},
    "hoe": {"south": "fa_hoe2_s", "north": "fa_hoe2_n"},
    "sickle": {"north": "fa_sickle2_n"},
    "sword": {"south": "fa_sword3_s"},
    "throw": {"south": "fa_throw2_s"},
    "hurt": {"south": "fa_hurt3_s", "east": "fa_hurt3_e", "north": "fa_hurt3_n"},
    "death": {"south": "fa_death2_s", "north": "fa_death2_n"},
    "axe": {"south": "fa_axe2_s", "east": "fa_axe2_e"},
    "magic": {"south": "fa_magic4_s", "north": "fa_magic4_n"},  # 2nd round: no light on the body (the user: the shape changed)
}
# Which generated frames (1 = the first after the start picture) play at each column, so the contact lands on the column
# config.gd expects (0-based: pickaxe / hoe / sickle / axe / magic / throw 3, sword 4, watering 5, bow 6). Missing = 1..n.
SWING = [1, 2, 2, 3, 4, 5]  # contact on generated frame 3: the wind-up held one more frame
RETIME = {
    "pickaxe": {"south": SWING, "north": SWING},
    "hoe": {"east": SWING},
    "sickle": {"east": SWING},
    "axe": {f: SWING for f in FACES},
    "magic": {f: SWING for f in FACES},
    "sword": {"south": [1, 2, 3, 4, 6, 7, 8, 8], "north": [1, 2, 3, 4, 6, 7, 8, 8]},  # 5 = the blade hidden mid-swing
    "bow": {f: [1, 2, 3, 4, 4, 5, 6, 7] for f in FACES},  # full draw held, 6 = the string let go
    "throw": {"south": [1, 2, 2, 3, 5, 6, 7], "east": [2, 3, 4, 6, 7, 8, 8], "north": [1, 2, 2, 3, 5, 6, 7]},
    "death": {f: [2, 3, 4, 5, 6, 7, 8] for f in FACES},  # 8 generated (even), 7 played: the first, still standing, goes
}
TOL = 60  # sum of RGB differences under which an AI pixel counts as the reference colour (RigData.ANCHOR_TOLERANCE)
OUTLINE = (25, 16, 15)  # the fable body's own warm brown-black outline (#19100f)


def raw_frames(name, face):
    """A strip's frames: the stored canvas can be wider than tall, so the frame count is the strip's in raw/frames.json."""
    s = Image.open(RAW / f"{name}_{face}.png").convert("RGBA")
    n = json.loads((RAW / "frames.json").read_text(encoding="utf-8"))[f"{name}_{face}"]
    w = s.width // n
    return [s.crop((i * w, 0, i * w + w, s.height)) for i in range(n)]


def note_frames(key, n):
    p = RAW / "frames.json"
    d = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
    d[key] = n
    p.write_text(json.dumps(dict(sorted(d.items())), indent=1), encoding="utf-8")


def head_box(img, frac=0.5):
    bb = img.getbbox()
    return (bb[0], bb[1], bb[2], bb[1] + int(round((bb[3] - bb[1]) * frac)))


def find_offset(part, f, x0, y0, search):
    """Best move of `part` (pasted at x0, y0) inside frame f: fewest opaque part pixels without a close colour."""
    pts = [(x, y, p) for y in range(part.height) for x in range(part.width) if (p := part.getpixel((x, y)))[3] >= 128]
    pf = f.load()
    W, H = f.size
    best = None
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            miss = 0
            for x, y, p in pts:
                X, Y = x0 + x + dx, y0 + y + dy
                q = pf[X, Y] if 0 <= X < W and 0 <= Y < H else (0, 0, 0, 0)
                if q[3] < 128 or abs(q[0] - p[0]) + abs(q[1] - p[1]) + abs(q[2] - p[2]) >= TOL:
                    miss += 1
            key = (miss, abs(dx) + abs(dy))
            if best is None or key < best[0]:
                best = (key, dx, dy)
    return best[1], best[2], best[0][0] / max(len(pts), 1)


def clear_ghost(o, part, x0, y0, rows=3):
    """Clears AI pixels in the head's own colours just above the pasted head's outline (no second hairline)."""
    pp, po = part.load(), o.load()
    cols = {pp[x, y][:3] for y in range(part.height) for x in range(part.width) if pp[x, y][3] >= 128}
    mask = {(x0 + x, y0 + y) for y in range(part.height) for x in range(part.width) if pp[x, y][3] >= 128}
    near = {(x, y - d) for (x, y) in mask for d in range(1, rows + 1)} - mask
    for (x, y) in near:
        if not (0 <= x < o.width and 0 <= y < o.height) or y >= y0 + part.height - 2:
            continue
        q = po[x, y]
        if q[3] >= 128 and any(abs(q[0] - c[0]) + abs(q[1] - c[1]) + abs(q[2] - c[2]) < 24 for c in cols):
            po[x, y] = (0, 0, 0, 0)


def head_lock(ref, frames, search=6, max_miss=0.5, cleaner=None, clear_above=False):
    """● R63 face lock: the reference head's exact pixels pasted where the head is found in each frame. A frame whose best
    match still misses more than max_miss of the head (a falling body) keeps the AI head. `cleaner` runs on each frame after
    the head is found and before it is pasted (the clean-up may not eat the face). `clear_above` (poses, nothing held): rows
    above the pasted head are cleared (hit sparks). Returns (frames, log)."""
    box = head_box(ref)
    part = ref.crop(box)
    out, log = [], []
    for f in frames:
        dx, dy, miss = find_offset(part, f, box[0], box[1], search)
        o = cleaner(f.copy()) if cleaner else f.copy()
        if miss <= max_miss:
            if clear_above:
                o.paste((0, 0, 0, 0), (0, 0, o.width, max(0, box[1] + dy)))
            o.alpha_composite(part, (box[0] + dx, box[1] + dy))
            clear_ghost(o, part, box[0] + dx, box[1] + dy)
            log.append((dx, dy, round(miss, 2)))
        else:
            log.append(None)
        out.append(o)
    return out, log


def to_cells(frames, st):
    """Frames of a v3 animation in its stored canvas -> 64 cells: the start picture `st` (64x64) is found in frame 0 and
    the canvas is moved so it lands where it stands in the cell (feet y=47)."""
    bb = st.getbbox()
    part = st.crop(bb)
    W, H = frames[0].size
    best = None
    for oy in range(0, H - part.height + 1):
        for ox in range(0, W - part.width + 1):
            c = Image.new("RGBA", (W, H))
            c.alpha_composite(part, (ox, oy))
            d = walklock.band_diff(c, frames[0], 0, H, 0, 0)
            if best is None or d < best[0]:
                best = (d, ox, oy)
    ox, oy = best[1] - bb[0], best[2] - bb[1]
    cells = []
    for f in frames:
        c = Image.new("RGBA", (64, 64))
        c.paste(f, (-ox, -oy), f)
        cells.append(c)
    return cells, best[0]


def islands(im):
    """8-connected opaque islands, largest first."""
    px = im.load()
    seen, out = set(), []
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] and (x, y) not in seen:
                stack, isl = [(x, y)], []
                seen.add((x, y))
                while stack:
                    cx, cy = stack.pop()
                    isl.append((cx, cy))
                    for nx in (cx - 1, cx, cx + 1):
                        for ny in (cy - 1, cy, cy + 1):
                            if 0 <= nx < im.width and 0 <= ny < im.height and px[nx, ny][3] and (nx, ny) not in seen:
                                seen.add((nx, ny))
                                stack.append((nx, ny))
                out.append(isl)
    return sorted(out, key=len, reverse=True)


def drop_specks(im, keep=4):
    """Loose dots (islands of fewer than `keep` pixels) cleared."""
    px = im.load()
    for isl in islands(im)[1:]:
        if len(isl) < keep:
            for q in isl:
                px[q] = (0, 0, 0, 0)
    return im


def pale(p):
    """Near-white, low saturation: swoosh arcs, impact bursts, sparkles (and a steel highlight, which has an outline)."""
    return p[3] >= 128 and min(p[:3]) >= 150 and max(p[:3]) - min(p[:3]) <= 60


def light(p):
    """Effect colours: pale, or a light warm colour (with the body's palette given to v3 the arcs come out in the cheek pink
    #f3ae94 and the light skin #edb864). Blue (the watering can's water) is not."""
    return pale(p) or (p[3] >= 128 and sum(p[:3]) >= 480 and p[2] <= p[0] + 30)


def strip_effects(im, outlined_min=0.35, warm_min=5):
    """v3 draws motion arcs and bursts even when told not to. Each 8-connected patch of light pixels whose edge mostly does
    not touch a dark outline pixel (a tool's steel is outlined, an effect is not) is cleared; a warm patch (not pale) only
    from `warm_min` pixels (a lit knuckle stays). Runs before the head paste, so the face is never touched."""
    px = im.load()
    W, H = im.size
    seen = set()
    for y in range(H):
        for x in range(W):
            if (x, y) in seen or not light(px[x, y]):
                continue
            stack, patch = [(x, y)], []
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                patch.append((cx, cy))
                for nx in (cx - 1, cx, cx + 1):
                    for ny in (cy - 1, cy, cy + 1):
                        if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and light(px[nx, ny]):
                            seen.add((nx, ny))
                            stack.append((nx, ny))
            edge = outlined = 0
            for cx, cy in patch:
                ns = [px[nx, ny] if 0 <= nx < W and 0 <= ny < H else (0, 0, 0, 0)
                      for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1))]
                if any(not light(q) for q in ns):
                    edge += 1
                    if any(q[3] >= 128 and sum(q[:3]) < 200 for q in ns):
                        outlined += 1
            warm = not all(pale(px[q]) for q in patch)
            if edge and outlined / edge < outlined_min and (len(patch) >= warm_min or not warm):
                for q in patch:
                    px[q] = (0, 0, 0, 0)
    return im


# The healing light is the magic action's own picture, so its pale glow stays: east only (a small orb at the hand). South and
# north were redrawn without light (fa_magic*_s/_n 2nd round): the old wings and burst covered the body and changed its shape.
KEEP_EFFECTS = {("magic", "east")}
CHEEK = (243, 174, 148)  # #f3ae94: on the body only the cheeks (the pasted head brings them back)
STEEL = (166, 168, 170)  # #a6a8aa
TOOLS = {"pickaxe", "hoe", "sickle", "sword", "axe", "bow"}


def unpink(im):
    """With the body's palette v3 paints the tool's metal (and the arrow) in the cheek pink: -> steel."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] >= 128 and abs(p[0] - CHEEK[0]) + abs(p[1] - CHEEK[1]) + abs(p[2] - CHEEK[2]) < 60:
                px[x, y] = STEEL + (255,)
    return im


POSES = {"hurt", "throw", "death"}


def drop_white(im):
    """Near-white (a hit flash ring, a sparkle): the body has none."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] >= 128 and min(px[x, y][:3]) >= 215:
                px[x, y] = (0, 0, 0, 0)
    return im


def drop_ground(im, st):
    """A ground line v3 draws under the feet: a run of 6+ dark pixels on the feet rows, cleared outside the start's feet."""
    bb = st.getbbox()
    sp = st.load()
    bottom = bb[3] - 1
    xs = [x for y in range(bottom - 2, bottom + 1) for x in range(st.width) if sp[x, y][3]]
    lo, hi = min(xs) - 1, max(xs) + 1
    px = im.load()
    for y in range(bottom - 1, min(bottom + 2, im.height)):
        run = []
        for x in range(im.width + 1):
            if x < im.width and px[x, y][3] >= 128 and sum(px[x, y][:3]) < 200:
                run.append(x)
                continue
            if len(run) >= 6:
                for rx in run:
                    if rx < lo or rx > hi:
                        px[rx, y] = (0, 0, 0, 0)
            run = []
    return im


def keep_body(im, min_size=100):
    """Poses hold nothing: loose islands (a thrown ball, a hit spark) go, unless big."""
    px = im.load()
    for isl in islands(im)[1:]:
        if len(isl) < min_size:
            for q in isl:
                px[q] = (0, 0, 0, 0)
    return im


def clean(anim, f, st, face=""):
    if (anim, face) in KEEP_EFFECTS:
        return f
    f = drop_ground(drop_white(strip_effects(f)), st)
    if anim in POSES:
        f = keep_body(f)
    return unpink(f) if anim in TOOLS else f


def drop_outlines(im, dark_min=0.8):
    """A loose island that is (almost) all outline colour is the edge of an arc v3 drew (the arc's fill is gone): cleared."""
    px = im.load()
    for isl in islands(im)[1:]:
        dark = sum(1 for q in isl if sum(px[q][:3]) < 200)
        if dark / len(isl) >= dark_min:
            for q in isl:
                px[q] = (0, 0, 0, 0)
    return im


def body_palette():
    """The fable body's own colours (walk and idle sheets)."""
    pal = set()
    for n in ("walk", "idle"):
        pal |= {p[:3] for p in Image.open(OUT / f"body_f01_{n}.png").convert("RGBA").get_flattened_data() if p[3] >= 128}
    return sorted(pal)


def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


def one_palette(s, body, extra_max=6):
    """Every opaque pixel -> the body's colours, plus up to `extra_max` tool colours for pixels far from every body colour;
    near-black (the AI's outline) -> the body's outline first; alpha 0 or 255. Same colours in every frame: no flicker."""
    s = s.copy()
    px = s.load()
    for y in range(s.height):
        for x in range(s.width):
            p = px[x, y]
            if p[3] >= 128 and p[0] + p[1] + p[2] < 60:
                px[x, y] = OUTLINE + (255,)
    far = [p[:3] for p in s.get_flattened_data() if p[3] >= 128 and min(dist(p[:3], c) for c in body) > 1800]
    extra = []
    if far and extra_max:
        strip = Image.new("RGB", (len(far), 1))
        strip.putdata(far)
        q = strip.quantize(colors=min(extra_max, len(set(far))), method=Image.Quantize.MEDIANCUT)
        p = q.getpalette()[: 3 * len(q.getcolors())]
        extra = [tuple(p[i:i + 3]) for i in range(0, len(p), 3)]
    return walklock.quantise(s, body + extra), extra


def action_rows(anim):
    n, cell, first = LAYOUT[anim]
    rows, logs = [], []
    for row, face in enumerate(FACES):
        st = Image.open(ACT / f"start64_{face}.png").convert("RGBA")
        name = CHOICE.get(anim, {}).get(face, f"fa_{anim}_{face[0]}")
        if not (RAW / f"{name}_{face}.png").exists():  # not generated yet: the start picture stands in (pilot)
            rows.append([st.crop((16, 16, 48, 48)) if cell == 32 else st] * (n + first))
            logs.append((name, "MISSING"))
            continue
        cells, d = to_cells(raw_frames(name, face), st)
        locked, log = head_lock(st, cells[1:], max_miss=MAX_MISS.get(anim, 0.5), cleaner=lambda f: clean(anim, f, st, face), clear_above=anim in POSES)
        locked = [keep_body(f) if anim in POSES else drop_specks(drop_outlines(f)) for f in locked]
        order = RETIME.get(anim, {}).get(face) or list(range(1, n + 1))
        played = [locked[k - 1] for k in order]
        seq = ([st] if first else []) + played
        if cell == 32:
            seq = [f.crop((16, 16, 48, 48)) for f in seq]
        rows.append(seq)
        logs.append((name, "start diff %d" % d, log))
    return rows, logs


# Poses: a frame whose head tilts keeps the AI head (a pasted upright head doubles); death falls.
MAX_MISS = {"magic": 1.0, "death": 0.2}  # the healing light tints the head: pasted anyway; a falling head keeps the AI's


def sheet(rows, cell):
    n = max(len(r) for r in rows)
    s = Image.new("RGBA", (cell * n, cell * len(rows)))
    for y, r in enumerate(rows):
        for x, f in enumerate(r):
            s.alpha_composite(f, (x * cell, y * cell))
    return s


HIT = {"pickaxe": 3, "hoe": 3, "sickle": 3, "axe": 3, "magic": 3, "throw": 3, "sword": 4, "watering": 5, "bow": 6}


def try_row(anim, face, name):
    """Review: one candidate's frames after the cell cut, head lock and clean-up, every generated frame (tick marks above =
    its number), on grass."""
    st = Image.open(ACT / f"start64_{face}.png").convert("RGBA")
    cells, d = to_cells(raw_frames(name, face), st)
    locked, log = head_lock(st, cells[1:], max_miss=MAX_MISS.get(anim, 0.5), cleaner=lambda f: clean(anim, f, st, face), clear_above=anim in POSES)
    seq = [st] + [drop_specks(drop_outlines(f)) for f in locked]
    g = Image.new("RGBA", (65 * len(seq), 64), (92, 120, 64, 255))
    for i, f in enumerate(seq):
        g.alpha_composite(f, (i * 65, 0))
        for y in range(0, 2):
            for x in range(i * 65, i * 65 + 2 * i, 2):
                g.putpixel((x, y), (255, 255, 255, 255))
    print(name, face, "start diff", d, log)
    return g


def review(anim, names, out, scale=3):
    rows = [try_row(anim, face, n) for face, n in zip(FACES, names) if (RAW / f"{n}_{face}.png").exists()]
    g = Image.new("RGBA", (max(r.width for r in rows), 65 * len(rows)), (60, 80, 50, 255))
    for i, r in enumerate(rows):
        g.alpha_composite(r, (0, i * 65))
    g.resize((g.width * scale, g.height * scale), Image.NEAREST).save(out)


def build(anims):
    body = body_palette()
    for anim in anims:
        rows, logs = action_rows(anim)
        for l in logs:
            print(anim, *l)
        n, cell, first = LAYOUT[anim]
        # poses hold nothing (generated without the palette): every colour is the body's
        s, extra = one_palette(sheet(rows, cell), body, 0 if anim in POSES else 6)
        p = OUT / f"body_f01_{anim}.png"
        s.save(p)
        print("wrote", p.relative_to(REPO), s.size, "extra colours", len(extra))


def gifs(scale=2, ms=110):
    """Preview: every action (rows) facing south, east, north, west (west = east mirrored, as the game draws it), each looping
    its own frames; 2x, on grass. ../body_f01_actions_x2.gif."""
    anims = ["walk", "idle"] + list(LAYOUT)
    sheets = {a: Image.open(OUT / f"body_f01_{a}.png").convert("RGBA") for a in anims}
    cells = {a: LAYOUT[a][1] if a in LAYOUT else 32 for a in anims}
    counts = {a: sheets[a].width // cells[a] for a in anims}
    frames = []
    for t in range(max(counts.values())):
        g = Image.new("RGBA", (4 * 48, len(anims) * 48), (92, 120, 64, 255))
        for r, a in enumerate(anims):
            c = cells[a]
            k = t % counts[a]
            for col, row in enumerate([0, 1, 2, 1]):
                f = sheets[a].crop((k * c, row * c, k * c + c, row * c + c))
                if col == 3:
                    f = f.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                box = Image.new("RGBA", (48, 48))  # the 32 frame at (8, 16): feet on the box's last row
                if c == 32:
                    box.alpha_composite(f, (8, 16))
                else:
                    box.alpha_composite(f.crop((8, 0, 56, 48)))
                g.alpha_composite(box, (col * 48, r * 48))
        frames.append(g.resize((g.width * scale, g.height * scale), Image.NEAREST).convert("P", palette=Image.Palette.ADAPTIVE))
    p = OUT / "body_f01_actions_x2.gif"
    frames[0].save(p, save_all=True, append_images=frames[1:], duration=ms, loop=0, disposal=2)
    print("wrote", p.relative_to(REPO), len(frames), "frames")


# ---- signature layers (● R21) at the new size, drawn here pixel by pixel: one 32 cell per direction (south, east, north) on walk
# frame 0, like the v03 layers (game/actors/rig_data.gd fable_signature_for). Letters = fill colours; "." = empty; the outline is
# added around every fill pixel ("auto"), except the bow string's.
SIG_COLOURS = {
    "L": (166, 168, 170), "M": (118, 122, 130), "D": (74, 76, 86),  # steel (the tools' grey)
    "G": (216, 169, 67), "g": (182, 152, 62),  # brass (north star #d8a943, body #b6983e)
    "w": (174, 115, 68), "W": (115, 68, 48),  # wood (#ae7344, #734430)
    "s": (199, 164, 130),  # bow string (#c7a482)
    "l": (109, 89, 36), "k": (72, 59, 25), "y": (171, 141, 64),  # leather, its shade, the tie
    "e": (148, 129, 52), "E": (132, 107, 42),  # sprout (north star olive #948134, #846b2a)
    "H": (251, 225, 121), "h": (246, 197, 103), "c": (216, 169, 67), "C": (204, 134, 48), "a": (249, 237, 213),  # halo gold
}
NO_OUTLINE = {"s"}

SHIELD_FRONT = ["LLGMM",
                "LGGGM",
                "LLGMM",
                "LLGMD",
                ".LGM.",
                ".MMD.",
                "..D.."]
SHIELD_SIDE = ["LM",
               "GD",
               "LM",
               "LM",
               "LD",
               "MD"]
SHIELD_BACK = ["DMMMD",
               "DlllD",
               "DkkkD",
               "DlllD",
               ".DlD.",
               ".DDD.",
               "..D.."]
PICK = [".LLLLM.",
        "L..w.MD",
        "...W...",
        "..W....",
        "..W....",
        ".W.....",
        ".W....."]
POUCH = [".e.e.",
         "..E..",
         ".yyy.",
         "lllll",
         "llllk",
         ".llk."]
HALO = [".aHHHHa.",
        "h......h",
        ".cCCCCc."]


def mirror(art):
    return [r[::-1] for r in art]


def paint(cell, art, x0, y0, outline=True):
    """Fill pixels of `art` at (x0, y0) in the 32 cell, then (outline) the body's outline on every empty 4-neighbour."""
    px = cell.load()
    pts = [(x0 + x, y0 + y, ch) for y, r in enumerate(art) for x, ch in enumerate(r) if ch != "."]
    for x, y, ch in pts:
        px[x, y] = SIG_COLOURS[ch] + (255,)
    if outline:
        for x, y, ch in pts:
            if ch in NO_OUTLINE:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < cell.width and 0 <= ny < cell.height and px[nx, ny][3] == 0:
                    px[nx, ny] = OUTLINE + (255,)


def line(a, b):
    """8-connected pixels from a to b."""
    (x0, y0), (x1, y1) = a, b
    n = max(abs(x1 - x0), abs(y1 - y0))
    return [(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)) for i in range(n + 1)]


def bow_art(a, b, bulge, string=True):
    """A bow from end a to end b bowed `bulge` px to the left of a->b, as (art rows, x0, y0): wood limbs (light outer half
    of the length, dark the rest), the string straight from end to end."""
    (ax, ay), (bx, by) = a, b
    mx, my = (ax + bx) / 2, (ay + by) / 2
    dx, dy = bx - ax, by - ay
    ln = (dx * dx + dy * dy) ** 0.5
    cx, cy = mx + dy / ln * bulge * 2, my - dx / ln * bulge * 2  # control point (quadratic: the curve reaches half of it)
    pts = []
    for i in range(41):
        t = i / 40
        x = (1 - t) ** 2 * ax + 2 * (1 - t) * t * cx + t * t * bx
        y = (1 - t) ** 2 * ay + 2 * (1 - t) * t * cy + t * t * by
        p = (round(x), round(y))
        if not pts or pts[-1] != p:
            pts.append(p)
    xs = [p[0] for p in pts] + [ax, bx]
    ys = [p[1] for p in pts] + [ay, by]
    x0, y0 = min(xs), min(ys)
    grid = [["."] * (max(xs) - x0 + 1) for _ in range(max(ys) - y0 + 1)]
    if string:
        for x, y in line(a, b):
            grid[y - y0][x - x0] = "s"
    for i, (x, y) in enumerate(pts):
        grid[y - y0][x - x0] = "w" if abs(i - len(pts) / 2) < len(pts) / 4 else "W"
    return ["".join(r) for r in grid], x0, y0


def sigs():
    out = {}
    # paladin: the large shield on the left arm, in front (south: the image's right; east: held before the chest; north: its back)
    c = Image.new("RGBA", (96, 32))
    for i, (art, x, y) in enumerate([(SHIELD_FRONT, 19, 21), (SHIELD_SIDE, 19, 21), (SHIELD_BACK, 19, 21)]):
        cell = Image.new("RGBA", (32, 32))
        paint(cell, art, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_paladin_shield_f01.png"] = c
    # miner: the pickaxe on the back (behind the body facing south / east, so only the head over the shoulder shows; across the
    # back facing north)
    c = Image.new("RGBA", (96, 32))
    for i, (art, x, y) in enumerate([(PICK, 18, 11), (mirror(PICK), 6, 12), (None, 0, 0)]):
        cell = Image.new("RGBA", (32, 32))
        if art is None:
            head = [".LLLLM.", "L..w.MD"]  # over the right shoulder, the handle down across the back
            stick = [["."] * 32 for _ in range(32)]
            for x, y in line((11, 29), (20, 19)):
                stick[y][x] = "W" if y > 24 else "w"
            paint(cell, ["".join(r) for r in stick], 0, 0)
            paint(cell, head, 17, 17)
            paint(cell, head, 17, 17, outline=False)
        else:
            paint(cell, art, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_miner_pickaxe_f01.png"] = c
    # archer: the big bow on the back (south / east: the limbs past the body's edge; north: across the back, string out)
    c = Image.new("RGBA", (96, 32))
    for i, (a, b, bulge, string) in enumerate([((10, 30), (10, 13), 2, False), ((11, 30), (11, 13), 2, True),
                                               ((8, 30), (23, 16), 2, True)]):
        cell = Image.new("RGBA", (32, 32))
        art, x0, y0 = bow_art(a, b, bulge, string)
        paint(cell, art, x0, y0)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_archer_bow_f01.png"] = c
    # cleric: the halo, one image (rig_data FABLE_HALO_POS), no outline: it glows
    c = Image.new("RGBA", (8, 3))
    paint(c, HALO, 0, 0, outline=False)
    out["sig_cleric_halo_f01.png"] = c
    # herbalist: the seed pouch at the right hip, in front (south: the image's left; east: the back hip; north: the image's right)
    c = Image.new("RGBA", (96, 32))
    for i, (x, y) in enumerate([(7, 24), (10, 24), (20, 24)]):
        cell = Image.new("RGBA", (32, 32))
        paint(cell, POUCH, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_herbalist_pouch_f01.png"] = c
    for name, im in out.items():
        im.save(OUT / name)
        print("wrote", (OUT / name).relative_to(REPO), im.size)


# What the game loads (game/art/fable): tests/test_actors.gd checks these are byte copies of the files here. Walk and idle come from
# build.py but get the colour groups here too (tools/art/swap_groups.py --fable), so they are copied again.
GAME_FILES = [f"body_f01_{a}.png" for a in ["walk", "idle"] + list(LAYOUT)] + ["sig_paladin_shield_f01.png", "sig_miner_pickaxe_f01.png",
    "sig_archer_bow_f01.png", "sig_cleric_halo_f01.png", "sig_herbalist_pouch_f01.png"]


def copy():
    for n in GAME_FILES:
        shutil.copyfile(OUT / n, GAME / n)
        print("copied", n)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "start":
        start()
    elif cmd == "fetch":
        fetch(sys.argv[2:])
    elif cmd == "frames":  # frames <name> <face> <url template with {i}> <n>
        fetch_frames(sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]))
    elif cmd == "review":  # review <anim> <name south> <name east> <name north> <out.png>
        review(sys.argv[2], sys.argv[3:6], sys.argv[6])
    elif cmd == "build":  # build [anim ...]
        build([a for a in sys.argv[2:] if not a.startswith("--")] or list(LAYOUT))
    elif cmd == "sigs":
        sigs()
    elif cmd == "copy":
        copy()
    elif cmd == "gif":
        gifs()
    else:
        raise SystemExit("unknown command " + cmd)
