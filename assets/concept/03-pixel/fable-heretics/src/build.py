# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""이단 5종(R70, gameplay-design §9) 새 화풍 시트 만들기. 입력은 src/<종류>/(PixelLab 캐릭터 ZIP, id는 ../prompts.md),
출력은 ../(시트·목업·GIF)와 game/art/enemies/(바이트 복사, --copy).

실행: uv run -q --python 3.13 assets/concept/03-pixel/fable-heretics/src/build.py <명령> [종류...] [--copy]
  start <종류>      공격 v3의 시작 그림 src/<종류>/start64_<방향>.png (64칸, 손질한 걷기 첫 장을 (16, 16)에)
  sheets [종류...]  시트(+ 정예), 기본은 다섯 종류 모두
  fx                효과 그림(석궁 화살, 화염병, 불타는 땅, 사제 치유·보호막 표시 + 빛 마스크)
  masks [종류...]   밤에도 보이는 예고 빛 마스크(칼잡이 칼날, 사제 향로 지팡이; 다 만든 시트에서), 기본은 둘 다
  preview           목업(3배)과 종류마다 걷기·공격 GIF(2배)
  manifest          heretics_f01.json
  all               sheets + masks + fx + manifest + preview
--copy: 게임에 들어가는 파일을 game/art/enemies/로 바이트 복사한다.
얼굴 고정과 칸 자르기는 tools/art/style_b.py·walklock.py(21차)를 그대로 쓴다.
"""
import json, os, shutil, sys
from collections import Counter
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "enemies"
sys.path.insert(0, str(REPO / "tools" / "art"))
if len(sys.argv) < 2:
    raise SystemExit(__doc__)
import style_b, walklock  # noqa: E402  (style_b reads sys.argv[1] at import: it is our command, never used as a folder here)

FACES = ["south", "east", "north"]
NS = REPO / "assets" / "concept" / "04-env" / "fable-draft" / "village_front_v01.png"
FABLE = REPO / "game" / "art" / "fable"


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


def hexs(c):
    return "#%02x%02x%02x" % c


# ---- palette (brief §5.6 R19 threat side: ash, bone, blood red; heretic fire = demon orange; warm brown-black outline)
# The north star's 37 colours (no pure black) plus the threat colours the village lacks.
OUTLINE = (25, 16, 15)  # #19100f, the north star's and the fable body's outline
THREAT = [hexc(h) for h in (
    "#2e2834", "#4a4250", "#6e6670", "#958e8c", "#c4bcac",  # ash (fable-surface ASH_RAMP)
    "#3a3436", "#57504f", "#7a726c", "#a39c8c", "#d8d2c0", "#efe8d6",  # warm ash -> bone
    "#3a1414", "#5c1010", "#8f1a1a", "#c8321f",  # blood red
    "#ff7a1a", "#ffb347", "#ffe08a",  # demon orange fire (boss / candB flame values + a hot core)
    "#3b1f4d", "#5e2d7a", "#8a5fb0", "#b493cf",  # corruption violet (brief §4)
)]
NS_PAL = [c for c, _ in Counter(Image.open(NS).convert("RGB").get_flattened_data()).most_common() if c != (0, 0, 0)]
PAL = NS_PAL + THREAT


def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


_snap = {}


def snap_colour(c, pal=None):
    if sum(c) < 110:
        return OUTLINE
    pal = pal or PAL
    key = (c, id(pal))
    if key not in _snap:
        _snap[key] = min(pal, key=lambda q: dist(q, c))
    return _snap[key]


def kind_palette(rots, extra=()):
    """The kind's own colours: its rotations' colours snapped to PAL (+ named extras for items only seen in actions)."""
    pal = {snap_colour(p[:3]) for r in rots for p in r.get_flattened_data() if p[3] >= 128}
    return sorted(pal | {hexc(h) for h in extra} | {OUTLINE})


def quantise(img, pal):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = snap_colour(p[:3], pal) + (255,)
    return out


# ---- per kind: PixelLab character, its actions (64 cells, column 0 = walk frame 0, playback from column 1)
#   v3 action: src = animation name per direction (one v3 call per direction, start = src/<kind>/start64_<dir>.png)
#   template action: tpl = the template animation's name (32 canvas, like hurt / death), put in 64 cells
#   order = which generated frame plays at each column 1.. (holds repeat one), key = the column the game acts on
KINDS = {
    # knife: the blade only in the attack (its telegraph). 2nd take (attack2_*): the 1st drew a body-long sabre. ORDER skips
    # the south take's scythe-on-a-pole frames (2-4) and the east take's pick-like frames (4-5); key = the slash.
    # The wind-up (columns 1-2, 2026-12-11 animation pass): before, the blade popped up in column 1 and columns 1-3 were the
    # same picture. South and east: the held frame with its raised arm and blade 5 then 2 px lower (lowered(); the generated
    # rise takes drew a pole blade / a pick there, another weapon than the held one). North: a third take ("rise", rest -> held).
    "knife": {"cid": "483f81a0-a868-47a4-b7f4-ace420c5bb54", "extra": ("#d8d2c0", "#a39c8c", "#efe8d6"),
              "actions": {"attack": {"src": {"south": "attack2_s", "east": "attack2_e", "north": "attack2_n"},
                                     "more": {"rise": {"north": "rise"}},
                                     "order": {"south": [("lower", 1, 5), ("lower", 1, 2), 1, 5, 6, 6, 7, 8],
                                               "east": [("lower", 3, 5), ("lower", 3, 2), 3, 6, 7, 7, 2, 8],
                                               "north": [("rise", 1), ("rise", 2), 3, 5, 6, 6, 7, 8]},
                                     "key": 4, "key_name": "hit"}}},
    # crossbow: raise, aim (hold = the game loops these columns while it aims), release (key), recoil, lower.
    # South frames 2 and 5 drew a bolt flying up out of the head: skipped. North 1st take drew a crossbow twice the body's
    # width over the head: rerolled (attack2_n).
    "crossbow": {"cid": "f782e17b-704a-4f1e-80fd-143ce1918383", "extra": ("#c8321f",),
                 "recolour": {"#8a4032": "#c8321f"},  # the red cloth mask snapped to rust: blood red, the kind's mark
                 "actions": {"attack": {"src": {"south": "attack_s", "east": "attack_e", "north": "attack2_n"},
                                        "order": {"south": [1, 3, 3, 3, 4, 6, 7, 8], "east": [1, 2, 3, 3, 4, 5, 6, 8],
                                                  "north": [1, 2, 3, 3, 4, 5, 7, 8]},
                                        "clip_above": {"south": 3},  # sparks drawn above the head (the locked head sits 2 px up)
                                        "key": 5, "key_name": "release", "hold": [3, 4]}}},
    # firebomb: wind-up (flask behind the head), lob (key = release: the game spawns fx_flask on its arc), a new flask from
    # the belt. 1st take = template throw-object (lay flat in the south, never let go in the north): rerolled as v3.
    # Fire and eyes glow: _emissive per sheet (the burning flask lights the night, R70 day / night).
    "firebomb": {"cid": "2b9900c0-5cd2-40e0-a578-6c292045f680", "extra": (), "emissive": True,
                 "actions": {"throw": {"src": {"south": "throw_s", "east": "throw_e", "north": "throw_n"},
                                       "order": {"south": [1, 2, 2, 3, 4, 6, 7], "east": [1, 2, 3, 6, 7, 7, 8],
                                                 "north": [2, 3, 4, 6, 7, 7, 8]},
                                       "lock": False, "key": 4, "key_name": "release"}}},
    # flagellant: the rust blindfold and welts -> blood red (the description's red blindfold)
    # windup = template crouching (hold the last column while it telegraphs; key = the column after which it dashes),
    # charge = template running-6-frames (loop), stun = hurt's recoil columns rocking (script, loop) after it hits a wall
    "flagellant": {"cid": "538b5bbd-5063-4c97-9245-da5067a28630", "extra": ("#c8321f", "#8f1a1a"),
                   "recolour": {"#8a4032": "#c8321f", "#582e26": "#8f1a1a"}, "recolour_rows": (0, 1),  # north: rust = scalp
                   "actions": {"windup": {"tpl": "windup", "key": 5, "key_name": "dash", "hold": [5]},
                               "charge": {"tpl": "charge", "loop": True}},
                   "script_anims": {"stun": lambda out: pick_cols(out["hurt"], 32, [1, 2, 3, 2])},
                   "script_meta": {"stun": {"loop": True, "cell": 32}}},
    # priest: raises the censer staff, the censer flares at the top (key = cast: the game puts heal / shield on an ally)
    "priest": {"cid": "94e2207e-9b2d-4039-ba10-337164b33eea", "extra": (),
               "actions": {"cast": {"src": {"south": "cast2", "east": "cast_e", "north": "cast2"},
                                    "order": {"south": [1, 1, 2, 3, 5, 6], "north": [1, 1, 2, 3, 5, 6]}, "lock": {"south": False, "north": False}, "specks": {"north": (2, 2)}, "key": 4, "key_name": "cast"}}},
}
# Elites (R70 정예, the game scales them ~1.2x): one recolour per kind on its biggest mass, a colour family the base lacks.
ELITE = {
    "knife": {"#958e8c": "#8f1a1a", "#7a726c": "#5c1010", "#c4bcac": "#c8321f"},  # blood-red hood
    "crossbow": {"#3a3436": "#3b1f4d", "#534445": "#8a5fb0", "#57504f": "#5e2d7a"},  # violet cap and jerkin
    "firebomb": {"#3a3436": "#7a726c", "#534445": "#a39c8c", "#57504f": "#c4bcac", "#6c5d58": "#d8d2c0"},  # bone wraps
    "flagellant": {"#c4bcac": "#6e6670", "#a39c8c": "#57504f", "#958e8c": "#4a4250", "#827164": "#3a3436"},  # ash skin
    "priest": {"#c4bcac": "#b6983e", "#c7a482": "#b6983e", "#d8d2c0": "#f6c567", "#efe8d6": "#f6c567",
               "#a08973": "#846b2a", "#827164": "#584d23"},  # gilded mitre and stole
}
for _k, _m in ELITE.items():
    KINDS[_k]["elite"] = _m


def state(kind):
    return SRC / kind / "Idle"


def rot(kind, face):
    return Image.open(state(kind) / "rotations" / f"{face}.png").convert("RGBA")


def frames(kind, anim, face):
    d = state(kind) / "animations" / anim / face
    return [Image.open(d / f).convert("RGBA") for f in sorted(os.listdir(d)) if f.endswith(".png")]


def has(kind, anim):
    return (state(kind) / "animations" / anim).exists()


def walk_rows(kind):
    rows = []
    for face in FACES:
        r, fr = rot(kind, face), frames(kind, "walk", face)
        base, locked = walklock.skel_lock(r, fr)
        locked = walklock.add_bob(locked, base)
        rows.append(style_b.cut_fixed(locked, style_b.ground_row(fr)))
    return rows


def idle_rows(kind):
    """Idle by script (no generation): the rotation where the walk's skeleton keeps it, the head and shoulders 1px down on
    frames 2-3 (a breath; the pack's idle moves 1px). Same cut as the walk, so idle <-> walk never jumps."""
    rows = []
    for face in FACES:
        fr = frames(kind, "walk", face)
        base = walklock.place(rot(kind, face), fr[0].size, fr[0])
        bb = base.getbbox()
        cut = bb[1] + int(round((bb[3] - bb[1]) * 0.55))
        low = Image.new("RGBA", base.size)
        low.alpha_composite(base.crop((0, cut, base.width, base.height)), (0, cut))
        low.alpha_composite(base.crop((0, 0, base.width, cut)), (0, 1))
        rows.append(style_b.cut_fixed([base, base, low, low], style_b.ground_row(fr)))
    return rows


def pose_rows(kind, anim, max_miss=0.5):
    """Template poses (hurt taking-punch, death falling-back-death, and template actions): the rotation found in frame 0,
    cut to the walk's place, head lock (a tilted head keeps the AI head)."""
    rows, logs = [], []
    for face in FACES:
        fr = frames(kind, anim, face)
        r = rot(kind, face)
        base = walklock.place(r, fr[0].size, fr[0])
        locked, log = style_b.head_lock(base, fr, max_miss=max_miss)
        # where the walk keeps the rotation, so the pose starts where the walk stands
        wfr = frames(kind, "walk", face)
        wbase = walklock.place(r, wfr[0].size, wfr[0])
        dx = base.getbbox()[0] - wbase.getbbox()[0]
        dy = base.getbbox()[1] - wbase.getbbox()[1]
        g = style_b.ground_row(wfr) + dy
        cut = style_b.cut_fixed([walklock.shift(f, -dx, 0) for f in locked], g)
        # the first frame stands where idle stands (the template's own ground sat 1-2 px higher: a hop on every hit)
        stand = style_b.cut_fixed([wbase], style_b.ground_row(wfr))[0]
        d = stand.getbbox()[3] - cut[0].getbbox()[3]
        if d and abs(d) <= 2:
            cut = [walklock.shift(f, 0, d) for f in cut]
        rows.append(cut)
        logs.append(log)
    return rows, logs


def sheet(rows, cell):
    n = max(len(r) for r in rows)
    s = Image.new("RGBA", (cell * n, cell * len(rows)))
    for y, r in enumerate(rows):
        for x, f in enumerate(r):
            s.alpha_composite(f, (x * cell, y * cell))
    return s


def save(img, name):
    p = OUT / name
    img.save(p)
    print("wrote", p.relative_to(REPO), img.size)
    return p


def in64(f32):
    c = Image.new("RGBA", (64, 64))
    c.alpha_composite(f32, (16, 16))
    return c


def start_frames(kind):
    """64x64 start pictures for the v3 actions: the finished walk frame 0 at (16, 16) (feet y=47), like heretic_v02."""
    w = walk_rows(kind)
    pal = kind_palette([rot(kind, f) for f in FACES], KINDS[kind].get("extra", ()))
    for i, face in enumerate(FACES):
        p = SRC / kind / f"start64_{face}.png"
        in64(quantise(w[i][0], pal)).save(p)
        print("wrote", p.relative_to(REPO))


def islands(im):
    """8-connected opaque islands, largest last."""
    px = im.load()
    seen, out = set(), []
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] >= 128 and (x, y) not in seen:
                stack, isl = [(x, y)], []
                seen.add((x, y))
                while stack:
                    cx, cy = stack.pop()
                    isl.append((cx, cy))
                    for nx in (cx - 1, cx, cx + 1):
                        for ny in (cy - 1, cy, cy + 1):
                            if 0 <= nx < im.width and 0 <= ny < im.height and px[nx, ny][3] >= 128 and (nx, ny) not in seen:
                                seen.add((nx, ny))
                                stack.append((nx, ny))
                out.append(isl)
    return sorted(out, key=len)


def drop_islands(im, upto=16, gap=4):
    """Clears loose specks (swoosh dashes, sparks) of at most `upto` px lying `gap` px or more from the body; a held item
    near the hand stays."""
    im = im.copy()
    px = im.load()
    isls = islands(im)
    if not isls:
        return im
    body = isls[-1]
    for isl in isls[:-1]:
        if len(isl) <= upto and min(max(abs(x - bx), abs(y - by)) for x, y in isl for bx, by in body) >= gap:
            for q in isl:
                px[q] = (0, 0, 0, 0)
    return im


def find_start(st, f0):
    """Where the 64 start picture's figure sits in the stored v3 canvas (frame 0 is the start, stored re-measured)."""
    bb = st.getbbox()
    part = st.crop(bb)
    best = None
    W, H = f0.size
    for oy in range(0, H - part.height + 1):
        for ox in range(0, W - part.width + 1):
            c = Image.new("RGBA", f0.size)
            c.alpha_composite(part, (ox, oy))
            d = walklock.band_diff(c, f0, 0, H, 0, 0)
            if best is None or d < best[0]:
                best = (d, ox - bb[0], oy - bb[1])
    return best


def v3_cells(kind, cfg, src, face, walk_first):
    """One v3 take in 64 cells: aligned on the start picture, head lock against it, loose specks dropped; [0] = the walk's frame 0."""
    fr = frames(kind, src, face)
    st = Image.open(SRC / kind / f"start64_{face}.png").convert("RGBA")
    d, ox, oy = find_start(st, fr[0])
    cells = []
    for f in fr:
        c = Image.new("RGBA", (64, 64))
        c.paste(f, (-ox, -oy), f)
        cells.append(c)
    lock = cfg.get("lock", True)
    if lock.get(face, True) if isinstance(lock, dict) else lock:  # per direction when a dict
        locked, log = style_b.head_lock(st, cells[1:], max_miss=cfg.get("miss", 0.5))
    else:  # the head band holds the item (it would be pasted back after the throw); v3 kept the head close
        locked, log = cells[1:], None
    seq = [in64(walk_first)] + [drop_islands(f) for f in locked]
    if face in cfg.get("specks", {}):  # also single sparks close to the body (the censer's glints): (at most px, from px away)
        seq = [seq[0]] + [drop_islands(f, *cfg["specks"][face]) for f in seq[1:]]
    clip = cfg.get("clip_above", {}).get(face)
    if clip is not None:  # clear what the model drew above the head (sparks, a bolt flying off)
        top = st.getbbox()[1] - clip
        for f in seq[1:]:
            f.paste((0, 0, 0, 0), (0, 0, 64, max(0, top)))
    return seq, (d, ox, oy, log)


def lowered(rest, held, dy):
    """The held frame with what it raised out of the body moved down dy px: an in-between on the way up that keeps the same
    blade on the same side. Raised = its pixels outside the rest picture's figure, in the pieces that reach past the rest
    figure's sides (arm and blade). The held hood sits 2 px over the rest one, so its edge is outside the rest figure too, but
    it stays: moved with the blade it covered the south eyes (review of #181)."""
    out, rp, hp = held.copy(), rest.load(), held.load()
    op = out.load()
    w, h = held.size
    left, top, right, bottom = rest.getbbox()
    waist = (top + bottom) // 2  # the feet and hem below it stay where they are
    raised = Image.new("RGBA", held.size)
    for y in range(waist):
        for x in range(w):
            if hp[x, y][3] >= 128 and rp[x, y][3] < 128:
                raised.putpixel((x, y), hp[x, y])
    moved = [(x, y, hp[x, y]) for isl in islands(raised) if any(not left <= x < right for x, _ in isl) for x, y in isl]
    for x, y, _ in moved:
        op[x, y] = (0, 0, 0, 0)
    for x, y, c in moved:
        if y + dy < h:
            op[x, y + dy] = c
    return out


def action_rows(kind, anim, walk0):
    """Actions in 64 cells (● R26; heretic_v02 layout): column 0 = the walk's frame 0 at (16, 16), then the played frames.
    v3: the generated frames aligned on the start picture, head lock against it (a frame whose head turned away keeps the
    AI head), loose specks dropped. Template: cut like hurt / death, put at (16, 16). Then ORDER."""
    cfg = KINDS[kind]["actions"][anim]
    rows, logs = [], []
    for i, face in enumerate(FACES):
        if "tpl" in cfg:
            prow, plog = pose_rows(kind, cfg["tpl"])
            seq = [in64(walk0[i])] + [in64(f) for f in prow[i]]
            log, d, ox, oy = plog[i], None, None, None
        else:
            seq, (d, ox, oy, log) = v3_cells(kind, cfg, cfg["src"][face], face, walk0[i])
            more = {name: v3_cells(kind, cfg, src[face], face, walk0[i])[0] for name, src in cfg.get("more", {}).items() if face in src}
        order = cfg.get("order", {}).get(face)
        if order:  # an entry is a frame of src, ("lower", frame, px) or (name, frame) of a take in "more"
            seq = [seq[0]] + [lowered(seq[0], seq[k[1]], k[2]) if isinstance(k, tuple) and k[0] == "lower"
                              else more[k[0]][k[1]] if isinstance(k, tuple) else seq[k] for k in order]
        rows.append(seq)
        logs.append((d, ox, oy, log))
    return rows, logs


def build_kind(kind):
    cfg = KINDS[kind]
    rots = [rot(kind, f) for f in FACES]
    pal = kind_palette(rots, cfg.get("extra", ()))
    out = {}
    wr = walk_rows(kind)
    out["walk"] = sheet(wr, 32)
    out["idle"] = sheet(idle_rows(kind), 32)
    for anim in ("hurt", "death"):
        if not has(kind, anim):
            print(kind, anim, "not generated yet")
            continue
        rows, logs = pose_rows(kind, anim)
        print(kind, anim, logs)
        out[anim] = sheet(rows, 32)
    walk0 = [r[0] for r in wr]
    for anim, acfg in cfg.get("actions", {}).items():
        srcs = [acfg["tpl"]] if "tpl" in acfg else list(acfg["src"].values())
        if not all(has(kind, s) for s in srcs):
            print(kind, anim, "not generated yet")
            continue
        rows, logs = action_rows(kind, anim, walk0)
        print(kind, anim, logs)
        out[anim] = sheet(rows, 64)
    for anim, fn in cfg.get("script_anims", {}).items():  # made from the other sheets, no generation
        out[anim] = fn(out)
    res = {}
    for anim, s in out.items():
        q = remap(quantise(s, pal), cfg.get("recolour", {}), cfg.get("recolour_rows", (0, 1, 2)))
        save(q, f"heretic_{kind}_f01_{anim}.png")
        e = remap(q, cfg.get("elite", {}))
        bad = {p[:3] for p in e.get_flattened_data() if p[3] and p[:3] not in PAL and p[:3] != OUTLINE}
        assert not bad, (kind, anim, [hexs(c) for c in bad])
        save(e, f"heretic_{kind}_f01_{anim}_elite.png")
        if cfg.get("emissive"):  # one mask serves base and elite (the elite maps never touch fire colours)
            save(emissive(q, FIRE), f"heretic_{kind}_f01_{anim}_emissive.png")
        res[anim] = q
    print(kind, "palette", len(pal), " ".join(hexs(c) for c in pal))
    return res


def pick_cols(img, cell, cols):
    out = Image.new("RGBA", (cell * len(cols), img.height))
    for i, c in enumerate(cols):
        out.alpha_composite(img.crop((c * cell, 0, c * cell + cell, img.height)), (i * cell, 0))
    return out


def remap(img, m, rows=(0, 1, 2)):
    """Exact colour swap (hex -> hex) on the given direction rows: the kind's fixes and the elite recolours (no
    generation, R70 '정예')."""
    if not m:
        return img
    mm = {hexc(a): hexc(b) for a, b in m.items()}
    out = img.copy()
    px = out.load()
    rh = out.height // 3
    for y in range(out.height):
        if y // rh not in rows:
            continue
        for x in range(out.width):
            p = px[x, y]
            if p[3] and p[:3] in mm:
                px[x, y] = mm[p[:3]] + (255,)
    return out


# ---- effects (drawn here, no generation): every colour from PAL; fire = demon orange (brief §5.7 R49)
# Map letters -> colours. '.' = transparent.
FXC = {"o": OUTLINE, "w": hexc("#734430"), "W": hexc("#ae7344"), "i": hexc("#6e6670"), "I": hexc("#c4bcac"),
       "r": hexc("#8f1a1a"), "R": hexc("#c8321f"), "c": hexc("#8a4032"), "C": hexc("#bf7460"), "k": hexc("#3a3436"),
       "K": hexc("#57504f"), "f": hexc("#ff7a1a"), "F": hexc("#ffb347"), "y": hexc("#ffe08a"), "d": hexc("#5c1010"),
       "v": hexc("#5e2d7a"), "V": hexc("#8a5fb0"), "L": hexc("#b493cf"), "b": hexc("#d8d2c0"), "B": hexc("#efe8d6"),
       "a": hexc("#3b1f4d")}
# glow strength per fire / magic colour for the _emissive masks (A=255 where it glows, RGB = strength; the boss / candB
# format: #ff7a1a 205, #c8321f 150, #8f1a1a 100, #5c1010 60)
GLOW = {hexc("#ffe08a"): 255, hexc("#ffb347"): 230, hexc("#ff7a1a"): 205, hexc("#c8321f"): 150, hexc("#8f1a1a"): 100,
        hexc("#5c1010"): 60, hexc("#b493cf"): 200, hexc("#8a5fb0"): 150, hexc("#5e2d7a"): 90, hexc("#efe8d6"): 220,
        hexc("#d8d2c0"): 170, hexc("#3b1f4d"): 50}

BOLT = [  # 16x16, pointing east (the game rotates it): iron head, wooden shaft, blood-red fletching
    "................",
    "................",
    "................",
    "................",
    "................",
    "................",
    "..ooo.......oo..",
    ".orroooooooooIo.",
    ".orrwwWWWWWWiIIo",
    "..ooo.oooooooio.",
    "............oo..",
    "................",
    "................",
    "................",
    "................",
    "................",
]
FLASK = [  # 16x16: a round clay flask with a rag stopper; the fuse flame (rows 1-4) is added per frame
    "................",
    "................",
    "................",
    "................",
    "................",
    "......oooo......",
    ".....okKKko.....",
    "......oCco......",
    ".....occcco.....",
    "....ocCCccco....",
    "....oCCcccco....",
    "....occcccco....",
    "....occcccco....",
    ".....occcco.....",
    "......oooo......",
    "................",
]
FLASK_FIRE = [  # rows 1-4, 4 frames
    ["................", ".......f........", "......fFf.......", "......Fyf......."],
    ["........f.......", ".......fF.......", "......fyF.......", "......fFf......."],
    [".......f........", "......fF........", "......FyFf......", ".......Ff......."],
    ["................", "........f.......", ".......Ff.......", "......fyF......."],
]


def draw(rows, size=16):
    im = Image.new("RGBA", (size, size))
    px = im.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in FXC:
                px[x, y] = FXC[ch] + (255,)
    return im


def emissive(im, only=None):
    """Same size; A=255 on glowing pixels (GLOW colours, or `only` of them), RGB = glow strength."""
    out = Image.new("RGBA", im.size)
    pi, po = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = pi[x, y]
            g = GLOW.get(p[:3]) if p[3] >= 128 else None
            if g is not None and (only is None or p[:3] in only):
                po[x, y] = (g, g, g, 255)
    return out


FIRE = {hexc(h) for h in ("#ffe08a", "#ffb347", "#ff7a1a", "#c8321f", "#8f1a1a", "#5c1010")}

# Playtest night-3 (R70 darkness): the blow's warning glows at night like the firebomb's fire. Made from the finished sheets (no generation),
# in the wind-up columns and the key (first_column .. key): the knife's blade (its bright edge, found only in the attack, and the blade
# colours touching it) and the priest's raised censer staff (what rises over the top of its rest pose, column 0, the outline left dark).
# One mask serves base and elite (the same layout).
WARN = {"knife": ("attack", {hexc("#efe8d6")}, {hexc("#efe8d6"), hexc("#d8d2c0"), hexc("#a39c8c")}),
        "priest": ("cast", None, None)}
WARN_STRENGTH = 220


def warn_mask(kind):
    anim, seeds, colours = WARN[kind]
    im = Image.open(OUT / f"heretic_{kind}_f01_{anim}.png").convert("RGBA")
    px = im.load()
    cell, key, rh = 64, KINDS[kind]["actions"][anim]["key"], im.height // 3
    lit = set()
    for row in range(3):
        rest_top = min(y for y in range(row * rh, row * rh + rh) for x in range(cell) if px[x, y][3] >= 128)
        for col in range(1, key + 1):
            x0, y0 = col * cell, row * rh
            for y in range(y0, y0 + rh):
                for x in range(x0, x0 + cell):
                    p = px[x, y]
                    if p[3] < 128:
                        continue
                    if seeds is None:
                        if y < rest_top and p[:3] != OUTLINE:  # raised over the rest pose's top
                            lit.add((x, y))
                    elif p[:3] in seeds:
                        lit.add((x, y))
            if seeds is not None:  # grow from the blade's edge into the blade colours touching it (inside this cell)
                todo = [q for q in lit if x0 <= q[0] < x0 + cell and y0 <= q[1] < y0 + rh]
                while todo:
                    x, y = todo.pop()
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                        if x0 <= nx < x0 + cell and y0 <= ny < y0 + rh and (nx, ny) not in lit:
                            q = px[nx, ny]
                            if q[3] >= 128 and q[:3] in colours:
                                lit.add((nx, ny))
                                todo.append((nx, ny))
    out = Image.new("RGBA", im.size)
    po = out.load()
    for q in lit:
        po[q] = (WARN_STRENGTH, WARN_STRENGTH, WARN_STRENGTH, 255)
    save(out, f"heretic_{kind}_f01_{anim}_emissive.png")
    print(kind, anim, "warning glow px", len(lit))


def strip(frs):
    s = Image.new("RGBA", (sum(f.width for f in frs), frs[0].height))
    x = 0
    for f in frs:
        s.alpha_composite(f, (x, 0))
        x += f.width
    return s


def fx_flask():
    out = []
    for fr in FLASK_FIRE:
        im = draw(FLASK)
        px = im.load()
        for y, r in enumerate(fr):
            for x, ch in enumerate(r):
                if ch in FXC:
                    px[x, 1 + y] = FXC[ch] + (255,)
        out.append(im)
    return strip(out)


TONGUE = {6: [".f.", ".F.", "fyf", "FyF", "fFf", "RfR"], 5: [".f.", "fF.", "FyF", "fFf", "RfR"],
          4: [".F.", "fyf", "fFf", "RfR"], 3: [".f.", "fFf", "RfR"], 2: ["fFf", "RfR"]}


def fx_burn():
    """Burning ground, a 16x16 tile, 4-frame loop: a charred patch with glowing cracks (see-through at the rim so it sits
    on any ground) and four flame tongues whose heights cycle out of step."""
    frs = []
    tongues = [(4, 12, 0), (8, 14, 2), (11, 11, 1), (7, 9, 3)]  # (x centre, base row, phase)
    for k in range(4):
        im = Image.new("RGBA", (16, 16))
        px = im.load()
        for y in range(16):
            for x in range(16):
                dx, dy = (x - 7.5) / 7.5, (y - 10.5) / 5.0
                r = dx * dx + dy * dy
                if r < 0.6:
                    px[x, y] = FXC["r" if (x * 5 + y * 3) % 11 == 0 else ("d" if (x * 3 + y * 7) % 13 == 0 else "k")] + (255,)
                elif r < 1.0 and (x * 7 + y * 3 + k) % 3:
                    px[x, y] = FXC["K"] + (255,)
        for (tx, by, ph) in tongues:
            t = TONGUE[[3, 5, 6, 4][(k + ph) % 4]]
            for j, row in enumerate(t):
                y = by - (len(t) - 1 - j)
                for i, ch in enumerate(row):
                    if ch in FXC and 0 <= y < 16:
                        px[tx - 1 + i, y] = FXC[ch] + (255,)
        frs.append(im)
    return strip(frs)


def fx_heal():
    """Priest's heal on an ally (heretic magic, violet): three sparks rising and fading, 16x16, 4-frame loop."""
    frs = []
    sparks = [(4, 0), (8, 2), (12, 1)]
    for k in range(4):
        im = Image.new("RGBA", (16, 16))
        px = im.load()
        for (sx, ph) in sparks:
            t = (k + ph) % 4
            y = 13 - t * 3
            if t == 0:
                px[sx, y] = FXC["V"] + (255,)
            elif t in (1, 2):
                c, arm = ("L", "V") if t == 1 else ("B", "L")
                px[sx, y] = FXC[c] + (255,)
                for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    px[sx + ax, y + ay] = FXC[arm] + (255,)
                px[sx, y + 2] = FXC["v"] + (255,)
            else:
                px[sx, y] = FXC["v"] + (255,)
        frs.append(im)
    return strip(frs)


def fx_shield():
    """Priest's shield on an ally: a plain ward ring (no symbol, game-concept §7 open) pulsing pale violet / bone,
    16x16, 4-frame loop; drawn over the ally's head or centred on it by the game."""
    frs = []
    for k in range(4):
        im = Image.new("RGBA", (16, 16))
        px = im.load()
        rad = [5.0, 5.5, 6.0, 5.5][k]
        hi = k % 2
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                if abs(d - rad) < 0.6:
                    top = y < 8
                    px[x, y] = FXC[("B" if hi else "L") if top else ("L" if hi else "V")] + (255,)
                elif abs(d - rad) < 1.3 and d < rad and (x + y + k) % 2:
                    px[x, y] = FXC["a"] + (255,)
        frs.append(im)
    return strip(frs)


FX = {  # name: (builder, frames, emissive colours: None = no mask, "all" = every glow colour)
    "bolt": (lambda: draw(BOLT), 1, None),
    "flask": (fx_flask, 4, FIRE),
    "burn": (fx_burn, 4, FIRE),
    "heal": (fx_heal, 4, "all"),
    "shield": (fx_shield, 4, "all"),
}


def build_fx():
    res = {}
    for name, (fn, n, em) in FX.items():
        im = fn()
        save(im, f"fx_{name}_f01.png")
        res[name] = {"file": f"fx_{name}_f01.png", "frame": [16, 16], "frames": n}
        if em is not None:
            save(emissive(im, None if em == "all" else em), f"fx_{name}_f01_emissive.png")
            res[name]["emissive"] = f"fx_{name}_f01_emissive.png"
        res[name]["loop"] = n > 1
    res["bolt"]["points"] = "east"
    return res


# ---- manifest: what the game reads (cells, feet, first column, key / hold columns, loops)
BASE_ANIMS = {"walk": True, "idle": True, "hurt": False, "death": False}  # name: loops
# feet_y = the walk's ground row every sheet of a kind is cut to (style_b.cut_fixed): 31 in 32 cells, 47 in 64 cells


def build_manifest():
    kinds = {}
    for kind, cfg in KINDS.items():
        anims = {}
        names = list(BASE_ANIMS) + list(cfg.get("actions", {})) + list(cfg.get("script_anims", {}))
        for anim in names:
            f = OUT / f"heretic_{kind}_f01_{anim}.png"
            if not f.exists():
                continue
            im = Image.open(f)
            acfg = cfg.get("actions", {}).get(anim) or cfg.get("script_meta", {}).get(anim, {})
            cell = 64 if (anim in cfg.get("actions", {}) or acfg.get("cell") == 64) else 32
            cols = im.width // cell
            first = 1 if cell == 64 else 0
            e = {"file": f.name, "elite": f.stem + "_elite.png", "cell": cell, "columns": cols, "first_column": first,
                 "frames": cols - first, "feet_y": 31 if cell == 32 else 47, "loop": BASE_ANIMS.get(anim, acfg.get("loop", False))}
            if (OUT / (f.stem + "_emissive.png")).exists():
                e["emissive"] = f.stem + "_emissive.png"
            if "key" in acfg:
                e["key"] = {acfg["key_name"]: acfg["key"]}
            if "hold" in acfg:
                e["hold"] = acfg["hold"]
            anims[anim] = e
        kinds[kind] = {"anims": anims}
    man = {
        "_": "이단 5종 새 화풍 f01 (R70). 줄 = south, east, north; west = east 좌우 반전. 64칸 동작: (16, 16)에 32칸, "
             "칸 0 = 걷기 첫 장(시작 그림), 재생은 first_column부터. key = 게임이 행동하는 칸(0부터 센 칸 번호), "
             "hold = 겨누는 동안 반복해도 되는 칸. elite = 같은 배치의 정예 색(게임이 ~1.2배로 키움). "
             "만든 곳: assets/concept/03-pixel/fable-heretics/src/build.py",
        "rows": FACES, "west": "mirror east",
        "kinds": kinds,
        "fx": build_fx(),
    }
    p = OUT / "heretics_f01.json"
    p.write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("wrote", p.relative_to(REPO))
    return man


# ---- previews (not game files): a 3x mockup on fable ground next to the player body, a 2x GIF per kind
def ground(size, kind, seed=0):
    tiles = sorted(FABLE.glob(f"tiles_{kind}_var_*_f01.png"))
    tiles = [Image.open(t).convert("RGBA") for t in tiles]
    g = Image.new("RGBA", size)
    for ty in range(0, size[1], 16):
        for tx in range(0, size[0], 16):
            g.alpha_composite(tiles[(tx * 7 + ty * 13 + seed) // 16 % len(tiles)], (tx, ty))
    return g


def cell_of(img, col, row, cell):
    return img.crop((col * cell, row * cell, col * cell + cell, row * cell + cell))


def mockup():
    body = Image.open(FABLE / "body_f01_idle.png").convert("RGBA")
    figs = [("body", body, 1.0)]
    for kind in KINDS:
        figs.append((kind, Image.open(OUT / f"heretic_{kind}_f01_idle.png").convert("RGBA"), 1.0))
    for kind in KINDS:
        figs.append((kind + " elite", Image.open(OUT / f"heretic_{kind}_f01_idle_elite.png").convert("RGBA"), 1.2))
    slot = 40
    W = slot * len(figs) + 8
    bands = [("grass", 0), ("ash", 1)]  # grass: facing south; ash: facing east
    H = 48 * len(bands)
    canvas = Image.new("RGBA", (W, H))
    for bi, (gname, row) in enumerate(bands):
        canvas.alpha_composite(ground((W, 48), gname, bi), (0, bi * 48))
        for i, (_, sheet_im, sc) in enumerate(figs):
            c = cell_of(sheet_im, 0, row, 32)
            if sc != 1.0:
                n = int(round(32 * sc))
                c = c.resize((n, n), Image.NEAREST)
            x = 4 + i * slot + (slot - c.width) // 2
            y = bi * 48 + 44 - c.height  # feet (cell bottom) on the band's line
            canvas.alpha_composite(c, (x, y))
    out = canvas.resize((W * 3, H * 3), Image.NEAREST)
    save(out, "heretics_f01_mockup.png")
    save(canvas, "heretics_f01_mockup_1x.png")  # the brief judges the kinds apart at 1x


def play_list(kind):
    """GIF sequence: (sheet image, cell, columns) — walk twice, then each action (loops twice)."""
    cfg = KINDS[kind]
    seq = []
    walk = Image.open(OUT / f"heretic_{kind}_f01_walk.png").convert("RGBA")
    seq += [(walk, 32, c) for c in range(6)] * 2
    for anim in list(cfg.get("actions", {})) + list(cfg.get("script_anims", {})):
        f = OUT / f"heretic_{kind}_f01_{anim}.png"
        if not f.exists():
            continue
        im = Image.open(f).convert("RGBA")
        acfg = cfg.get("actions", {}).get(anim) or cfg.get("script_meta", {}).get(anim, {})
        cell = 64 if (anim in cfg.get("actions", {}) or acfg.get("cell") == 64) else 32
        cols = list(range(1 if cell == 64 else 0, im.width // cell))
        seq += [(im, cell, c) for c in cols] * (2 if acfg.get("loop") else 1)
    return seq


def gif(kind):
    seq = play_list(kind)
    bg = ground((256, 64), "grass")
    frames = []
    for im, cell, col in seq:
        fr = bg.copy()
        for di, (row, flip) in enumerate([(0, False), (1, False), (1, True), (2, False)]):  # S, E, W, N
            c = cell_of(im, col, row, cell)
            if cell == 32:
                c = in64(c)
            if flip:
                c = c.transpose(Image.FLIP_LEFT_RIGHT)
            fr.alpha_composite(c, (di * 64, 0))
        frames.append(fr.resize((512, 128), Image.NEAREST).convert("RGB"))
    p = OUT / f"heretic_{kind}_f01_preview.gif"
    frames[0].save(p, save_all=True, append_images=frames[1:], duration=100, loop=0)
    print("wrote", p.relative_to(REPO), len(frames), "frames")


def copy_to_game():
    GAME.mkdir(parents=True, exist_ok=True)
    files = sorted(OUT.glob("heretic_*_f01_*.png")) + sorted(OUT.glob("fx_*_f01*.png")) + [OUT / "heretics_f01.json"]
    for f in files:
        shutil.copyfile(f, GAME / f.name)
    print("copied", len(files), "files to", GAME.relative_to(REPO))


if __name__ == "__main__":
    cmd, args = sys.argv[1], [a for a in sys.argv[2:] if not a.startswith("--")]
    if cmd == "start":
        for k in args:
            start_frames(k)
    elif cmd == "sheets":
        for k in args or list(KINDS):
            build_kind(k)
    elif cmd == "fx":
        build_fx()
    elif cmd == "masks":
        for k in args or list(WARN):
            warn_mask(k)
    elif cmd == "manifest":
        build_manifest()
    elif cmd == "preview":
        mockup()
        for k in args or list(KINDS):
            gif(k)
    elif cmd == "all":
        for k in KINDS:
            build_kind(k)
        for k in WARN:
            warn_mask(k)
        build_manifest()  # writes the fx too
        mockup()
        for k in KINDS:
            gif(k)
    else:
        raise SystemExit(__doc__)
    if "--copy" in sys.argv:
        copy_to_game()
