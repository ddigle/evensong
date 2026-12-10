# 몸 시트 재기(사람의 지적: 장마다 몸 모양이 바뀐다). 성자의 measure()와 같은 방법을 몸 13동작 x 3방향에 쓴다.
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/measure.py [시트 폴더] [--out 파일]
#   폴더를 안 주면 game/art/fable(게임이 읽는 파일), 파일을 안 주면 ../measure_f01.txt
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Per frame: the figure's box, area, colours, loose islands, baked light, and how much of the head and the torso are the rest picture's own pixels.

head / torso: the share of the rest picture's pixels (walk column 0: the head's rows 14..21, the torso's core rows 22..27 x 12..19, no arms)
found unchanged (exact colour) at the best whole-pixel offset. It cannot tell a pixel that was redrawn from one that an arm or a tool covers, so a
swing whose arms cross the chest scores low even when nothing was redrawn. redrawn (only for the game's own sheets, which the puppet drew): the
head's and the torso's pixels that differ from the rest picture at the pose's offset and lie outside the arms, the tool and their outline (their
places alone, rig.cover(), not the finished picture). It has to be 0. covered: the torso core's share under arms and tool.
idle: the same against the idle sheet's first picture. light: pixels of the healing light's colours (#f2c94c #ffe8a0 and paler) in the body sheet.
"""
import sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
REPO = SRC.parents[4]
ANIMS = {"walk": (6, 32, 0), "idle": (4, 32, 0), "pickaxe": (6, 64, 1), "hoe": (6, 64, 1), "sickle": (6, 64, 1), "axe": (6, 64, 1),
         "watering": (8, 64, 1), "sword": (8, 64, 1), "bow": (8, 64, 1), "magic": (6, 64, 1), "throw": (7, 32, 0), "hurt": (6, 32, 0),
         "death": (7, 64, 0)}  # frames played, cell, first column (game/actors/rig_data.gd)
FACES = ["south", "east", "north"]
HEAD, TORSO, CORE = (14, 21), (22, 27), (12, 19)


def frame(folder, anim, row, col):
    """The frame in 32-frame coordinates: {(x, y): rgb}, a 64 cell's frame may reach outside 0..31."""
    _, cell, _ = ANIMS[anim]
    im = Image.open(Path(folder) / f"body_f01_{anim}.png").convert("RGBA").crop((col * cell, row * cell, (col + 1) * cell, (row + 1) * cell))
    o = (cell - 32) // 2
    px = im.load()
    return {(x - o, y - o): px[x, y][:3] for y in range(cell) for x in range(cell) if px[x, y][3] >= 128}


def part(f, rows, xs=(0, 31), dy=0):
    return {(x, y): c for (x, y), c in f.items() if rows[0] + dy <= y <= rows[1] + dy and xs[0] <= x <= xs[1]}


def found(p, f, radius=14):
    """(share %, offset) of p's pixels that f holds unchanged at the best offset; the smaller move on a tie."""
    best = (-1, 0, (0, 0))
    for dy in range(-6, radius + 1):
        for dx in range(-8, 9):
            n = sum(1 for (x, y), c in p.items() if f.get((x + dx, y + dy)) == c)
            best = max(best, (n, -abs(dx) - abs(dy), (dx, dy)))
    return 100 * best[0] // max(len(p), 1), best[2]


def islands(f):
    todo, out = set(f), []
    while todo:
        stack, n = [todo.pop()], 1
        while stack:
            x, y = stack.pop()
            for q in ((x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                if q in todo:
                    todo.discard(q)
                    stack.append(q)
                    n += 1
        out.append(n)
    return sorted(out, reverse=True)


def light(c):
    r, g, b = c
    return r >= 235 and g >= 195 and b >= 70 and r >= b


def measure(folder):
    lines, summary = [], []
    for anim, (n, _, first) in ANIMS.items():
        for row, face in enumerate(FACES):
            rest = frame(folder, "walk", row, 0)
            stand = frame(folder, "idle", row, 0)
            top = min(y for _, y in stand) - min(y for _, y in rest)
            refs = [part(rest, HEAD), part(rest, TORSO, CORE)]
            irefs = [part(stand, HEAD, dy=top), part(stand, TORSO, CORE, dy=top)]
            worst = {"head": 100, "torso": 100, "ihead": 100, "itorso": 100}
            areas, boxes, loose, lit, cols = [], [], 0, 0, set()
            for i in range(n):
                f = frame(folder, anim, row, first + i)
                (h, ho), (t, to) = (found(p, f) for p in refs)
                (ih, _), (it, _) = (found(p, f) for p in irefs)
                for k, v in zip(worst, (h, t, ih, it)):
                    worst[k] = min(worst[k], v)
                xs, ys = [x for x, _ in f], [y for _, y in f]
                isl = islands(f)
                li = sum(1 for c in f.values() if light(c))
                cols |= set(f.values())
                areas.append(len(f))
                boxes.append((max(xs) - min(xs) + 1, max(ys) - min(ys) + 1))
                loose, lit = max(loose, len(isl) - 1), max(lit, li)
                lines.append(f"{anim:8} {face:5} {i}  box {boxes[-1][0]:2}x{boxes[-1][1]:2} x {min(xs):3}..{max(xs):2} y {min(ys):3}..{max(ys):2}  "
                             f"area {len(f):3}  colours {len(set(f.values())):2}  head {h:3}% {str(ho):8} torso {t:3}% {str(to):8}  "
                             f"idle head {ih:3}% torso {it:3}%  loose {len(isl) - 1}  light {li}")
            summary.append(f"{anim:8} {face:5}  head {worst['head']:3}%  torso {worst['torso']:3}%  idle head {worst['ihead']:3}%  idle torso {worst['itorso']:3}%  "
                           f"area {min(areas):3}..{max(areas):3}  loose {loose}  light {lit:3}  colours {len(cols)}")
    return summary, lines


def redrawn(folder):
    """One line per row: how many frames, the most covered torso, and the redrawn pixels of the sheets in folder (see above)."""
    sys.path.insert(0, str(SRC))
    import poses
    import rig
    out, total = [], 0
    for anim, (n, _, first) in ANIMS.items():
        for row, face in enumerate(FACES):
            head, torso = (rig.grid(p[face]) for p in (rig.P.HEAD, rig.P.TORSO))
            bad = [0, 0]
            most = 0
            for i, p in enumerate(poses.ANIMS[anim][face]):
                f = frame(folder, anim, row, first + i)
                pose = p.get("lie", p)
                if "px" in p:  # lying: turned back upright first (rig.lying)
                    f = {(y - 10, 38 - x): c for (x, y), c in f.items()}
                cover = rig.cover(face, pose)
                t = rig.move(torso, *pose.get("t", (0, 0)))
                h = rig.move(head, *(pose.get("h") or pose.get("t", (0, 0))))
                if p.get("head_up"):  # the head is not turned yet: looked for in the frame as drawn
                    up = rig.move(head, 4, 8)
                    bad[0] += sum(1 for q, c in up.items() if f.get((q[1] - 10, 38 - q[0])) != rig.RGB[c])
                    h = {(y - 10, 38 - x): c for (x, y), c in up.items()}
                else:
                    bad[0] += sum(1 for q, c in h.items() if q not in cover and f.get(q) != rig.RGB[c])
                bad[1] += sum(1 for q, c in t.items() if q not in cover and q not in h and f.get(q) != rig.RGB[c])
                most = max(most, 100 * sum(1 for q in t if q in cover) // len(t))
            total += sum(bad)
            out.append(f"{anim:8} {face:5}  frames {n}  redrawn head {bad[0]} torso {bad[1]}  covered torso up to {most}%")
    out.append(f"total redrawn {total}")
    return out


if __name__ == "__main__":
    args = sys.argv[1:]
    out = SRC.parent / "measure_f01.txt"
    if "--out" in args:
        i = args.index("--out")
        out = Path(args[i + 1])
        del args[i:i + 2]
    game = REPO / "game" / "art" / "fable"
    s, l = measure(args[0] if args else game)
    r = [] if args else ["# redrawn pixels (has to be 0)"] + redrawn(game) + [""]
    out.write_text("\n".join(r + ["# the worst frame of each row (src/measure.py)"] + s + ["", "# every frame"] + l) + "\n", encoding="utf8", newline="\n")
    print("\n".join(r + s))
