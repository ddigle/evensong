# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""생물 시트 재기: 걷는 장마다 몸이 서 있는 그림 그대로인지(장마다 모양이 바뀐다는 지적, PR #141. 보스 2의 measure()와 같은 생각).
실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/measure.py <f01|f02>   → ../measure_<판>.txt와 표준 출력

몸 = 서 있는 칸에서 다리 줄(LEGS: 맨 아래에서 몇 줄)을 뺀 것. 장마다 몸을 정수 px(±3, 달리기 ±5)로 옮겨 가장 잘 맞는 자리에서
  same   서 있는 몸의 픽셀 가운데 그 장에서 색까지 같은 비율
  head   그 가운데 머리 쪽(남·북은 몸의 위 절반, 동은 오른쪽 45%)만의 비율(머리만 따로 다시 맞춘다)
  torso  나머지의 비율(따로 다시 맞춘다: 머리가 1 px 끄덕이면 same은 낮아지고 head와 torso는 그대로다)
와 그때의 이동(dx, dy), 그려진 크기, 맨 윗줄과 맨 아랫줄, 픽셀 수를 적는다. 같은 자를 두 판에 댄다.
same은 다리가 안 움직여도 높으므로 걸음의 크기도 잰다(맨 끝 표): 이웃한 두 장에서 아래 6줄의 달라진 픽셀 수(평균)와, 남·북에서 몸 가운데로 나눈
왼쪽·오른쪽 발이 가장 높이 뜬 높이(px, 그 반쪽의 가장 낮은 픽셀). 서 있는 칸의 발 가운데(맨 아래 두 줄)와 칸 가운데의 차이도 적는다.
"""
import sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent
KINDS = ["hare", "deer", "lamp_fox", "silver_stag", "ash_owl"]
FACES = ["south", "east", "north"]
# rows from the bottom that are legs (they differ from frame to frame: that is the walk)
LEGS = {"f01": {"hare": (2, 3, 2), "deer": (5, 8, 6), "lamp_fox": (3, 4, 2), "silver_stag": (7, 8, 7), "ash_owl": (1, 1, 1)},
        "f02": {"hare": (2, 3, 2), "deer": (6, 7, 6), "lamp_fox": (3, 4, 3), "silver_stag": (7, 8, 7), "ash_owl": (1, 1, 1)}}


def cell(im, col, row, w, h):
    return im.crop((col * w, row * h, col * w + w, row * h + h))


def points(im, rows=None):
    px = im.load()
    return {(x, y): px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3] >= 128 and (rows is None or y < rows)}


def best(part, frame, reach):
    """(share of `part` found in `frame` in the same colour, (dx, dy)) at the best whole-px shift."""
    top = (-1.0, 0, 0, 0)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            n = sum(1 for (x, y), c in part.items() if frame.get((x + dx, y + dy)) == c)
            top = max(top, (n / len(part), -abs(dx) - abs(dy), dx, dy))
    return top[0], (top[2], top[3])


def head_of(body, face):
    xs, ys = [p[0] for p in body], [p[1] for p in body]
    if face == "east":
        cut = max(xs) - round((max(xs) - min(xs) + 1) * 0.45)
        return {p: c for p, c in body.items() if p[0] > cut}
    cut = min(ys) + (max(ys) - min(ys) + 1) // 2
    return {p: c for p, c in body.items() if p[1] < cut}


def gait(rot, sheet, r, w, h):
    """(px changed per frame in the lowest 6 rows, how high the left and the right foot get), and the standing feet's middle off the cell's."""
    frames = [cell(sheet, f, r, w, h) for f in range(6)]
    legs = [{p: c for p, c in points(im).items() if p[1] >= h - 6} for im in frames]
    moved = sum(sum(1 for p in a.keys() | b.keys() if a.get(p) != b.get(p)) for a, b in zip(legs, legs[1:] + legs[:1])) / 6
    xs = [x for x, y in points(cell(rot, r, 0, w, h)) if y >= h - 2]
    mid = (min(xs) + max(xs) + 1) / 2
    lift = []
    for left in (True, False):
        low = [max((y for x, y in points(im) if (x + 0.5 < mid) == left and abs(x + 0.5 - mid) < 8), default=0) for im in frames]
        lift.append(max(low) - min(low))
    return moved, lift, mid - w / 2


def measure(tag):
    lines, worst = [], {}
    for kind in KINDS:
        rot = Image.open(OUT / f"{kind}_{tag}_rotations.png").convert("RGBA")
        w, h = rot.width // 4, rot.height
        for anim, reach in (("walk", 3), ("run", 5)):
            path = OUT / f"{kind}_{tag}_{anim}.png"
            if not path.exists():
                continue
            sheet = Image.open(path).convert("RGBA")
            for r, face in enumerate(FACES):
                body = points(cell(rot, r, 0, w, h), h - LEGS[tag][kind][r])
                head = head_of(body, face)
                torso = {p: c for p, c in body.items() if p not in head}
                for f in range(6):
                    im = cell(sheet, f, r, w, h)
                    pts = points(im)
                    s, at = best(body, pts, reach)
                    s2, at2 = best(head, pts, reach)
                    s3, at3 = best(torso, pts, reach)
                    bb = im.getbbox()
                    lines.append(f"{kind:11} {face:5} {anim:4} {f}  {bb[2] - bb[0]:2}x{bb[3] - bb[1]:2} top {bb[1]:2} bottom {bb[3] - 1:2} "
                                 f"area {len(pts):3}  same {s * 100:3.0f}% {at}  head {s2 * 100:3.0f}% {at2}  torso {s3 * 100:3.0f}% {at3}")
                    key = (kind, face, anim)
                    worst[key] = [min(a, b) for a, b in zip(worst.get(key, [1.0] * 3), [s, s2, s3])]
                    worst.setdefault((kind, face, anim, "sum"), []).append((s, s2, s3))
    lines.append("")
    lines.append("summary, % (worst / average of the six frames)")
    for kind in KINDS:
        for anim in ("walk", "run"):
            row = []
            for face in FACES:
                if (kind, face, anim) not in worst:
                    continue
                a = worst[(kind, face, anim, "sum")]
                row.append(face + " " + " ".join(f"{name} {worst[(kind, face, anim)][i] * 100:3.0f}/{sum(x[i] for x in a) / 6 * 100:3.0f}"
                                                 for i, name in enumerate(("same", "head", "torso"))))
            if row:
                lines.append(f"{kind:11} {anim:4} " + "   ".join(row))
    lines += ["", "the steps: px changed per frame in the lowest 6 rows, the highest lift of the left / right foot (south, north); the standing feet's middle"]
    for kind in KINDS:
        rot = Image.open(OUT / f"{kind}_{tag}_rotations.png").convert("RGBA")
        w, h = rot.width // 4, rot.height
        for anim in ("walk", "run"):
            path = OUT / f"{kind}_{tag}_{anim}.png"
            if not path.exists():
                continue
            row = []
            for r, face in enumerate(FACES):
                moved, lift, off = gait(rot, Image.open(path).convert("RGBA"), r, w, h)
                row.append(f"{face} {moved:3.0f} px" + (f" lift {lift[0]}/{lift[1]}" if face != "east" else "") + (f" feet {off:+.1f}" if anim == "walk" else ""))
            lines.append(f"{kind:11} {anim:4} " + "   ".join(row))
    return lines


if __name__ == "__main__":
    tag = sys.argv[1]
    out = measure(tag)
    (OUT / f"measure_{tag}.txt").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print("\n".join(out[out.index("") + 1:] if "-v" not in sys.argv else out))
