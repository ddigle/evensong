# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""사냥감·희귀 생물 다섯과 순례 상인, 새 화풍(R70) 시트 만들기. 입력은 src/<종류>/(PixelLab 캐릭터 ZIP, id는 ../prompts.md)와
손그림(owl_first.py), 출력은 ../(시트·비교·GIF)와 game/art/fable/(바이트 복사, --copy).

실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/build.py <명령> [--copy]
  sheets    생물 다섯의 회전·걷기 시트와 상인 서기 시트
  preview   비교 그림(옛 그림 / 새 그림 / 새 그림 + 맞는 상자, 새 몸 옆, 3배)과 걷기 GIF(2배)
  stats     걷기 안정 수치(tools/art/facestab.py, 머리 쪽 절반이 장마다 바뀌는 비율)
  all       sheets + preview + stats
--copy: 게임에 들어가는 시트(지금은 상인뿐)를 game/art/fable/로 바이트 복사한다. 생물 다섯은 f02(build_f02.py)가 게임에 들어가고
여기서 만드는 f01은 기록으로 남는다.

시트 배치는 옛 것(03-pixel prompts.md 16차, game/actors/creature_view.gd)과 같다: 회전은 한 줄 네 칸(남·동·북·서, 서 = 동 반전),
걷기는 세 줄(남·동·북) 6장. 칸 맨 아래 줄에 발(걷기는 방향마다 6장 중 가장 낮은 픽셀, 회전은 그림마다), 가로는 방향마다 걷기
6장 무게중심 평균을 칸 가운데 축((W-1)/2)에(회전도 같은 값). 칸은 종류마다 모두 들어가는 가장 작은 4의 배수(CELLS로 찍음).
상인은 몸 서기와 같은 배치(32칸, 4장 × 남·동·북, 발 y 31).
"""
import os, shutil, sys
from collections import Counter
from pathlib import Path
from PIL import Image, ImageDraw

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
OLD = REPO / "assets" / "concept" / "03-pixel"
sys.path.insert(0, str(REPO / "tools" / "art"))
sys.path.insert(0, str(SRC))
if len(sys.argv) < 2:
    raise SystemExit(__doc__)
import facestab, style_b, walklock  # noqa: E402  (style_b reads sys.argv[1] at import: our command, never used here)
import owl_first  # noqa: E402

FACES = ["south", "east", "north"]
FRAMES = 6
NS = REPO / "assets" / "concept" / "04-env" / "fable-draft" / "village_front_v01.png"


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


def hexs(c):
    return "#%02x%02x%02x" % c


# ---- palette: the north star's colours (no pure black) + the wild colours the village lacks (fable-heretics' rule)
OUTLINE = (25, 16, 15)  # #19100f, the north star's and the fable body's outline
WILD = [hexc(h) for h in (
    "#2e2834", "#4a4250", "#6e6670", "#958e8c", "#c4bcac",  # ash (fable-surface ASH_RAMP): the ash owl
    "#5f6878", "#8a93a0", "#b4bcc6", "#d6dce2", "#eef1f2",  # silver (cool grey to white): the silver stag's coat
    "#efe8d6", "#d8d2c0",  # bone / ivory
    "#ffe08a", "#ffc94d", "#f2a033",  # lamp gold: the fox's lantern, the owl's eyes
    "#c8956a", "#bc8259", "#9a6a48", "#f0d9b7",  # warm fur and cream (the hare's brown snapped to a pink skin tone without them)
    "#a26223", "#7b2c1f",  # the merchant's ochre pack and russet cloak
    "#ee7c2a", "#d2551c", "#ddbe92", "#fcd50d",  # the fox's orange, its shade, its chest and the lantern's bright yellow
)]
NS_PAL = [c for c, _ in Counter(Image.open(NS).convert("RGB").get_flattened_data()).most_common() if c != (0, 0, 0)]
PAL = NS_PAL + WILD


def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


_snap = {}


def snap_colour(c, pal):
    if sum(c) < 110:
        return OUTLINE
    key = (c, id(pal))
    if key not in _snap:
        _snap[key] = min(pal, key=lambda q: dist(q, c))
    return _snap[key]


def kind_palette(imgs):
    """The kind's own colours: its standing pictures' colours snapped to PAL."""
    pal = {snap_colour(p[:3], PAL) for im in imgs for p in im.get_flattened_data() if p[3] >= 128}
    return sorted(pal | {OUTLINE})


def quantise(img, pal):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            px[x, y] = (0, 0, 0, 0) if p[3] < 128 else snap_colour(p[:3], pal) + (255,)
    return out


# ---- per kind: PixelLab character (pro flash, ../prompts.md), its walk (template walk-6-frames, south / east / north)
#   walk     the walk animation's name in the ZIP (default "walk")
#   lock     faces whose walk frames get the standing picture's head (lock_heads; default all three)
#   stand    face -> walk frame whose picture stands in for the rotation (the rotation drew another animal than the walk)
#   shadow   drop the light grey ground shadow the rotation drew under the feet (face list)
#   hand     face -> rows drawn by hand (owl_first.py), in place of PixelLab's rotation
#   hop      no PixelLab walk: a six-frame hop made from the standing pictures (hop())
KINDS = {
    "hare": {"cid": "503962f4-53ae-404d-ab6e-329018e3ed27"},
    # the walk drew another deer than the rotation (a longer neck, a white chest): it stands as it walks
    "deer": {"cid": "bed715ab-8481-46fb-99ec-e8a50c3c849f", "stand": {"south": 0, "east": 0, "north": 0}},
    # skeleton-v3 walk: the template walk lost the lantern (a plain cream tip, as 16차); this one keeps the gold tip and the curl
    # (south: no head lock, the curled tail is in the head's box and would be pasted back where it was)
    "lamp_fox": {"cid": "d7d3a45e-5e08-46e4-ad10-3afbfc8b4f0c", "walk": "walk_sk", "lock": ["east", "north"]},
    # the walk drew the stag smaller (antlers 5 px lower): it stands as it walks
    "silver_stag": {"cid": "20a444fe-9fb5-4926-9b63-080dc36d5873", "stand": {"south": 0, "east": 0, "north": 0}},
    "ash_owl": {"cid": "545591c2-4caf-4f67-9095-ca6506edc69c", "hand": {"north": owl_first.NORTH}, "hop": True},
}
MERCHANT_CID = "7aea75fa-7e50-43d2-85f4-c36065f99ca2"
# Old cells (game/actors/creature_view.gd CELLS, 16차) for the comparison
OLD_CELLS = {"hare": (24, 24), "deer": (40, 36), "lamp_fox": (36, 24), "silver_stag": (44, 44), "ash_owl": (16, 24)}
# Config.CREATURES hit boxes (radius, height) and rare kinds, for the comparison's marks (the rules: the same with both sets)
HIT = {"hare": (8, 20), "deer": (12, 34), "lamp_fox": (10, 23), "silver_stag": (12, 42), "ash_owl": (7, 22)}
RARE = {"lamp_fox", "silver_stag", "ash_owl"}


def state(kind):
    return SRC / kind / "Idle"


def rot(kind, face):
    cfg = KINDS.get(kind, {})
    if face in cfg.get("hand", {}):
        return owl_first.place(cfg["hand"][face])
    return Image.open(state(kind) / "rotations" / f"{face}.png").convert("RGBA")


def raw_walk(kind, face):
    d = state(kind) / "animations" / KINDS[kind].get("walk", "walk") / face
    return [Image.open(d / f).convert("RGBA") for f in sorted(os.listdir(d)) if f.endswith(".png")]


def drop_shadow(img):
    """The ground shadow: light, nearly grey pixels (chroma < 24, min channel > 110) in the picture's bottom three rows."""
    out = img.copy()
    px = out.load()
    bb = out.getbbox()
    n = 0
    for y in range(bb[3] - 3, bb[3]):
        for x in range(out.width):
            p = px[x, y]
            if p[3] >= 128 and max(p[:3]) - min(p[:3]) < 24 and min(p[:3]) > 110:
                px[x, y] = (0, 0, 0, 0)
                n += 1
    return out, n


def islands(im):
    px = im.load()
    W, H = im.size
    seen, comps = set(), []
    for y in range(H):
        for x in range(W):
            if px[x, y][3] < 128 or (x, y) in seen:
                continue
            stack, comp = [(x, y)], []
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        n = (cx + dx, cy + dy)
                        if 0 <= n[0] < W and 0 <= n[1] < H and n not in seen and px[n][3] >= 128:
                            seen.add(n)
                            stack.append(n)
            comps.append(comp)
    return comps


def drop_specks(im, upto=2):
    """Specks: 8-connected pieces of at most `upto` px apart from the largest piece."""
    comps = islands(im)
    if len(comps) < 2:
        return im, 0
    big = max(comps, key=len)
    out = im.copy()
    px = out.load()
    n = 0
    for c in comps:
        if c is not big and len(c) <= upto:
            for p in c:
                px[p] = (0, 0, 0, 0)
                n += 1
    return out, n


def outline(img):
    """A light silhouette edge (sum of channels >= 200) gets the outline colour outside it (4 neighbours), like 16차's rule, never below
    the picture's lowest row (the feet stay on it); returns the px added."""
    out = img.copy()
    src, px = img.load(), out.load()
    W, H = img.size
    low = bottom(img)
    n = 0
    for y in range(min(H, low + 1)):
        for x in range(W):
            if src[x, y][3] >= 128:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                X, Y = x + dx, y + dy
                if 0 <= X < W and 0 <= Y < H and src[X, Y][3] >= 128 and sum(src[X, Y][:3]) >= 200:
                    px[x, y] = OUTLINE + (255,)
                    n += 1
                    break
    return out, n


def hop(base):
    """The owl's walk (no PixelLab walk: its body is 'custom', no skeleton): stand, crouch (top half 1 px down), up 1, up 2, up 1, crouch.
    Every frame differs from the next and the cycle loops; the feet leave the ground by at most 2 px."""
    bb = base.getbbox()
    cut = bb[1] + (bb[3] - bb[1]) // 2
    crouch = Image.new("RGBA", base.size)
    crouch.alpha_composite(base.crop((0, cut, base.width, base.height)), (0, cut))
    crouch.alpha_composite(base.crop((0, 0, base.width, cut)), (0, 1))
    return [base, crouch, walklock.shift(base, 0, -1), walklock.shift(base, 0, -2), walklock.shift(base, 0, -1), crouch]


def head_box(img, face):
    """The head's box in a standing picture: south / north the top 45 % (head and ears or antlers), east the front (right) 45 %
    of the top 55 %."""
    bb = img.getbbox()
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    if face == "east":
        return (bb[2] - int(round(w * 0.45)), bb[1], bb[2], bb[1] + int(round(h * 0.55)))
    return (bb[0], bb[1], bb[2], bb[1] + int(round(h * 0.45)))


def lock_heads(ref, frames, face, max_miss=0.5):
    """fable-heretics' face lock (style_b.head_lock) on a creature's head box: the standing picture's head pasted where it is found in
    each walk frame (a frame that misses more than max_miss of it keeps its own head); returns frames and the (dx, dy, miss) log."""
    box = head_box(ref, face)
    part = ref.crop(box)
    out, log = [], []
    for f in frames:
        dx, dy, miss = style_b.find_offset(part, f, box[0], box[1], 3)
        o = f.copy()
        if miss <= max_miss:
            o.alpha_composite(part, (box[0] + dx, box[1] + dy))
            style_b.clear_ghost(o, part, box[0] + dx, box[1] + dy, rows=2)
            log.append((dx, dy, round(miss, 2)))
        else:
            log.append(None)
        out.append(o)
    return out, log


def centroid_x(im):
    xs = [x for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3] >= 128]
    return sum(xs) / len(xs)


def bottom(im):
    return im.getbbox()[3] - 1


def kind_frames(kind, log):
    """{face: (stand, [6 walk frames])}, cleaned and snapped to the kind's palette (32 canvases)."""
    cfg = KINDS[kind]
    stands, walks = {}, {}
    for face in FACES:
        st = rot(kind, face)
        if face in cfg.get("shadow", []):
            st, n = drop_shadow(st)
            log.append(f"{kind} {face}: rotation ground shadow {n} px dropped")
        if cfg.get("hop"):
            fr = None
        else:
            fr = raw_walk(kind, face)
            if face in cfg.get("stand", {}):
                st = fr[cfg["stand"][face]].copy()
                log.append(f"{kind} {face}: standing picture = walk frame {cfg['stand'][face]}")
        stands[face], walks[face] = st, fr
    pal = kind_palette(stands.values())
    log.append(f"{kind}: {len(pal)} colours")
    out = {}
    for face in FACES:
        st = quantise(stands[face], pal)
        if walks[face] is None:
            frs = hop(st)
        elif face in cfg.get("lock", FACES):
            frs, lk = lock_heads(st, [quantise(f, pal) for f in walks[face]], face)
            log.append(f"{kind} {face}: head lock {lk}")
        else:
            frs = [quantise(f, pal) for f in walks[face]]
        cleaned = []
        for i, f in enumerate([st] + frs):
            f, n1 = drop_specks(f)
            f, n2 = outline(f)
            if n1 or n2:
                log.append(f"{kind} {face} {'stand' if i == 0 else 'walk %d' % (i - 1)}: specks {n1}, outline +{n2}")
            cleaned.append(f)
        out[face] = (cleaned[0], cleaned[1:])
    return out


def pack(frames):
    """Cell (W, H) multiples of 4 and the sheets: rotations S, E, N, W (= E mirrored); walk rows S, E, N."""
    shifts = {}
    need_l = need_r = need_h = 0
    for face in FACES:
        st, frs = frames[face]
        c = sum(centroid_x(f) for f in frs) / len(frs)
        ground = max(bottom(f) for f in frs)
        shifts[face] = (c, ground)
        for f, g in [(st, bottom(st))] + [(f, ground) for f in frs]:
            bb = f.getbbox()
            need_l = max(need_l, c - bb[0])
            need_r = max(need_r, bb[2] - 1 - c)
            need_h = max(need_h, g - bb[1] + 1)
    W = 4
    while True:
        axis = (W - 1) / 2
        if all(_fits(frames[f], shifts[f], W) for f in FACES):
            break
        W += 4
    H = (need_h + 3) // 4 * 4
    rots, walk = Image.new("RGBA", (W * 4, H)), Image.new("RGBA", (W * FRAMES, H * 3))
    for r, face in enumerate(FACES):
        st, frs = frames[face]
        c, ground = shifts[face]
        dx = round((W - 1) / 2 - c)
        rots.alpha_composite(_cell(st, dx, bottom(st), W, H), (r * W, 0))
        if face == "east":
            rots.alpha_composite(_cell(st, dx, bottom(st), W, H).transpose(Image.FLIP_LEFT_RIGHT), (3 * W, 0))
        for i, f in enumerate(frs):
            walk.alpha_composite(_cell(f, dx, ground, W, H), (i * W, r * H))
    return (W, H), rots, walk


def _fits(fr, shift, W):
    st, frs = fr
    c, ground = shift
    dx = round((W - 1) / 2 - c)
    for f in [st] + frs:
        bb = f.getbbox()
        if bb[0] + dx < 0 or bb[2] - 1 + dx > W - 1:
            return False
    return True


def _cell(f, dx, ground, W, H):
    """Frame `f` (canvas) moved so its column axis lands dx over and row `ground` on the cell's bottom row."""
    c = Image.new("RGBA", (W, H))
    bb = f.getbbox()
    piece = f.crop(bb)
    c.alpha_composite(piece, (bb[0] + dx, H - 1 - (ground - bb[1])))
    return c


def save(img, name):
    p = OUT / name
    img.save(p)
    print("wrote", p.relative_to(REPO), img.size)
    return p


CELLS = {}


def build_creatures():
    log = []
    for kind in KINDS:
        cell, rots, walk = pack(kind_frames(kind, log))
        CELLS[kind] = cell
        save(rots, f"{kind}_f01_rotations.png")
        save(walk, f"{kind}_f01_walk.png")
    for line in log:
        print("  ", line)
    print("CELLS", {k: v for k, v in CELLS.items()})


# ---- the merchant: rotations by PixelLab, the breathing idle by script (fable-heretics idle_rows: the top 55 % 1 px down on 2-3)
def build_merchant():
    stands = {face: Image.open(state("merchant") / "rotations" / f"{face}.png").convert("RGBA") for face in FACES}
    pal = kind_palette(stands.values())
    print("   merchant:", len(pal), "colours")
    sheet = Image.new("RGBA", (32 * 4, 32 * 3))
    for r, face in enumerate(FACES):
        st, _ = drop_specks(quantise(stands[face], pal))
        st, _ = outline(st)
        bb = st.getbbox()
        dx = round(15.5 - centroid_x(st))
        base = Image.new("RGBA", (32, 32))
        base.alpha_composite(st.crop(bb), (bb[0] + dx, 31 - (bb[3] - 1 - bb[1])))
        bb = base.getbbox()
        cut = bb[1] + int(round((bb[3] - bb[1]) * 0.55))
        low = Image.new("RGBA", base.size)
        low.alpha_composite(base.crop((0, cut, 32, 32)), (0, cut))
        low.alpha_composite(base.crop((0, 0, 32, cut)), (0, 1))
        for i, f in enumerate([base, base, low, low]):
            sheet.alpha_composite(f, (i * 32, r * 32))
    save(sheet, "merchant_f01_idle.png")


# ---- previews
def ground(size, seed=0):
    tiles = [Image.open(t).convert("RGBA") for t in sorted(GAME.glob("tiles_grass_var_*_f01.png"))]
    g = Image.new("RGBA", size)
    for ty in range(0, size[1], 16):
        for tx in range(0, size[0], 16):
            g.alpha_composite(tiles[(tx * 7 + ty * 13 + seed) // 16 % len(tiles)], (tx, ty))
    return g


def cell_im(path, col, row, cell):
    im = Image.open(path).convert("RGBA")
    return im.crop((col * cell[0], row * cell[1], col * cell[0] + cell[0], row * cell[1] + cell[1]))


def height_of(rot_path, walk_path, cell):
    top = cell[1]
    for path, cols, rows in ((rot_path, 4, 1), (walk_path, 6, 3)):
        im = Image.open(path).convert("RGBA")
        for r in range(rows):
            for c in range(cols):
                bb = im.crop((c * cell[0], r * cell[1], c * cell[0] + cell[0], r * cell[1] + cell[1])).getbbox()
                if bb:
                    top = min(top, bb[1])
    return cell[1] - top


BAR_BACK, BAR_FILL, NOTCH, GLOW = (0x1a, 0x17, 0x14), (0xa3, 0x49, 0x2c), (0xef, 0xe3, 0xc6), (0xf4, 0xc9, 0x5d)


def marks(can, kind, feet, tall, box=False):
    """The game's code-drawn marks (CreatureView): the HP bar (14 px, 60 % full; the rare kinds' notch at 30 %) 2 px over the tallest
    picture, the rare kinds' gold ring (hit radius + 3 px, 3 px tall; both phases), and with box the hit box (dotted)."""
    d = ImageDraw.Draw(can)
    fx, fy = feet
    top = fy - tall - 2 - 2 - 2
    d.rectangle((fx - 8, top, fx + 7, top + 3), fill=BAR_BACK)
    d.rectangle((fx - 7, top + 1, fx - 7 + 8, top + 2), fill=BAR_FILL)
    if kind in RARE:
        d.point((fx - 7 + 14 * 30 // 100, top + 1), fill=NOTCH)
        d.point((fx - 7 + 14 * 30 // 100, top + 2), fill=NOTCH)
        import math
        r = HIT[kind][0] + 3
        for i in range(20):
            a = math.tau * i / 20
            can.putpixel((fx + round(r * math.cos(a)), fy + round(3 * math.sin(a)) - 1), GLOW + (255,))
    if box:
        r, h = HIT[kind]
        for x in range(fx - r, fx + r + 1):
            for y in (fy - h, fy):
                if (x + y) % 2 == 0:
                    can.putpixel((x, y), (255, 255, 255, 255))
        for y in range(fy - h, fy + 1):
            for x in (fx - r, fx + r):
                if (x + y) % 2 == 0:
                    can.putpixel((x, y), (255, 255, 255, 255))


def compare():
    """Old vs new east standing pictures beside the new body, on the fable grass, 3x: band 1 old, band 2 new, band 3 new + hit boxes."""
    body = Image.open(GAME / "body_f01_idle.png").convert("RGBA").crop((0, 32, 32, 64))  # east
    body = body.crop(body.getbbox())
    new_cells = {k: Image.open(OUT / f"{k}_f01_rotations.png").size for k in KINDS}
    new_cells = {k: (w // 4, h) for k, (w, h) in new_cells.items()}
    slot = 50
    W, BAND = 8 + 26 + slot * 6, 60
    can = ground((W, BAND * 3))
    for band in range(3):
        y0 = band * BAND + BAND - 6
        can.alpha_composite(body, (6, y0 - body.height + 1))
        for i, kind in enumerate(list(KINDS) + ["merchant"]):
            fx = 34 + i * slot + slot // 2
            if kind == "merchant":
                p = (REPO / "assets/concept/03-pixel/merchant_v02_idle.png") if band == 0 else (OUT / "merchant_f01_idle.png")
                pic = cell_im(p, 0, 1, (32, 32))
                can.alpha_composite(pic, (fx - 16, y0 - 31))
                continue
            if band == 0:
                cell = OLD_CELLS[kind]
                rp, wp = OLD / f"{kind}_v02_rotations.png", OLD / f"{kind}_v02_walk.png"
            else:
                cell = new_cells[kind]
                rp, wp = OUT / f"{kind}_f01_rotations.png", OUT / f"{kind}_f01_walk.png"
            pic = cell_im(rp, 1, 0, cell)
            can.alpha_composite(pic, (fx - cell[0] // 2, y0 + 1 - cell[1]))
            marks(can, kind, (fx, y0), height_of(rp, wp, cell), box=band == 2)
    save(can.resize((W * 3, BAND * 9), Image.NEAREST), "creatures_f01_compare.png")
    save(can, "creatures_f01_compare_1x.png")


def gif():
    """Walk (six frames, twice) S, E, W, N per kind + the merchant's idle, 2x on the grass."""
    cells = {k: (Image.open(OUT / f"{k}_f01_rotations.png").width // 4, Image.open(OUT / f"{k}_f01_rotations.png").height) for k in KINDS}
    slot = 40
    W, H = slot * 4, slot * (len(KINDS) + 1)
    bg = ground((W, H))
    walks = {k: Image.open(OUT / f"{k}_f01_walk.png").convert("RGBA") for k in KINDS}
    idle = Image.open(OUT / "merchant_f01_idle.png").convert("RGBA")
    frames = []
    for t in range(12):
        fr = bg.copy()
        for ki, kind in enumerate(KINDS):
            w, h = cells[kind]
            for di, (row, flip) in enumerate([(0, False), (1, False), (1, True), (2, False)]):
                c = walks[kind].crop((t % 6 * w, row * h, t % 6 * w + w, row * h + h))
                if flip:
                    c = c.transpose(Image.FLIP_LEFT_RIGHT)
                fr.alpha_composite(c, (di * slot + (slot - w) // 2, ki * slot + slot - 4 - h))
        for di, (row, flip) in enumerate([(0, False), (1, False), (1, True), (2, False)]):
            c = idle.crop((t // 3 % 4 * 32, row * 32, t // 3 % 4 * 32 + 32, row * 32 + 32))
            if flip:
                c = c.transpose(Image.FLIP_LEFT_RIGHT)
            fr.alpha_composite(c, (di * slot + 4, len(KINDS) * slot + slot - 4 - 32))
        frames.append(fr.resize((W * 2, H * 2), Image.NEAREST).convert("RGB"))
    p = OUT / "creatures_f01_preview.gif"
    frames[0].save(p, save_all=True, append_images=frames[1:], duration=120, loop=0)
    print("wrote", p.relative_to(REPO), len(frames), "frames")


def stats():
    """facestab per walk row (the top half's pixels that change after the best shift, % of frame 0's) and the feet spread."""
    for kind in KINDS:
        rp = OUT / f"{kind}_f01_rotations.png"
        w, h = Image.open(rp).width // 4, Image.open(rp).height
        walk = Image.open(OUT / f"{kind}_f01_walk.png").convert("RGBA")
        for r, face in enumerate(FACES):
            frs = [walk.crop((i * w, r * h, i * w + w, r * h + h)) for i in range(FRAMES)]
            s = facestab.stab(frs)
            tot = s[0][3]
            feet = [bottom(f) for f in frs]
            print(f"   {kind:12} {face:5} top-half px {tot:3}, changed {[x[0] for x in s]} (avg {sum(x[0] for x in s) / len(s) / tot * 100:.0f}%), "
                  f"feet rows {feet}")
        # the rare kinds' marks (16차's flaws): the fox's lantern = gold px per picture; the owl = near-white px (it came out white)
        rot = Image.open(rp).convert("RGBA")
        pics = [rot.crop((i * w, 0, i * w + w, h)) for i in range(3)] + \
            [walk.crop((i * w, r * h, i * w + w, r * h + h)) for r in range(3) for i in range(FRAMES)]
        if kind == "lamp_fox":
            gold = [sum(1 for p in f.get_flattened_data() if p[3] >= 128 and p[0] > 230 and p[1] > 160 and p[2] < 150) for f in pics]
            print(f"   lamp_fox lantern gold px (S E N standing, then walk S, E, N): {gold}")
        if kind == "ash_owl":
            white = sum(1 for f in pics for p in f.get_flattened_data() if p[3] >= 128 and min(p[:3]) > 200)
            print(f"   ash_owl near-white px over all 21 pictures: {white}")


def copy_to_game():
    files = [OUT / "merchant_f01_idle.png"]
    for f in files:
        shutil.copyfile(f, GAME / f.name)
        print("copied", f.name, "->", (GAME / f.name).relative_to(REPO))


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd in ("sheets", "all"):
        build_creatures()
        build_merchant()
    if cmd in ("preview", "all"):
        compare()
        gif()
    if cmd in ("stats", "all"):
        stats()
    if "--copy" in sys.argv:
        copy_to_game()
