# 구도 "마"의 희귀 생물 발자국(R106 발굴). 모두 코드로 그리고 생성 도구는 쓰지 않았다.
# 실행: python src/prints.py [--copy]. 출력: ../prints_f01.png (--copy: game/art/fable/prints_f01.png에도)
# 한 칸 44x44(땅의 1px이 네 도트), 발끝이 위. 열: 등불 여우, 은빛 사슴, 재 올빼미(Prints3D.KINDS).
# 빨강은 눌린 깊이, 초록은 밀려 올라온 테, 파랑은 둘레에서 깜빡이는 빛과 그 때. 색은 게임이 준다(view3d/prints.gdshader).
"""A rare creature's prints: what of the ground is pressed, its rim, and what glimmers round it."""
import math, random, sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parents[1]
CELL, DOTS = 44, 4.0


def stroke(x, y, a, b, r0, r1):
    """How deep (x, y) is in a rounded stroke from a to b: 1 in its middle, 0 at its edge."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy)))
    return 1 - math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) / (r0 + (r1 - r0) * t)


def egg(x, y, at, rx, ry, turn=0.0):
    c, s, u, v = math.cos(turn), math.sin(turn), x - at[0], y - at[1]
    return 1 - math.hypot((u * c + v * s) / rx, (-u * s + v * c) / ry)


def fox(x, y):
    """A small pad of three lobes, four toes, the two in the middle well before the others, and no more of the claws than their points: with long claws and a broad
    pad it was read as a bear's."""
    s = abs(x)
    return max(egg(x, y, (0, 1.75), 1.3, 1.1), egg(s, y, (0.95, 2.5), 0.85, 0.85),
               egg(s, y, (0.95, -1.95), 0.8, 1.3, 0.08), egg(s, y, (2.25, 0.05), 0.75, 1.25, 0.3),
               stroke(s, y, (1.05, -3.75), (1.06, -3.9), 0.2, 0.16), stroke(s, y, (2.8, -1.65), (2.85, -1.8), 0.2, 0.16))


def stag(x, y):
    """The two halves of a hoof, straight inside and round outside, and the dew claws behind."""
    s, t, half = abs(x), (y + 4.0) / 6.6, -1.0
    if 0 <= t <= 1:
        out = 0.45 + 1.95 * math.sin(min(1.0, t * 1.18) * math.pi / 2) ** 0.9 * (1 if t < 0.8 else math.sqrt(max(0.0, 1 - ((t - 0.8) / 0.22) ** 2)))
        inn = 0.38 + 0.25 * t
        half = 1 - abs(s - (out + inn) / 2) / ((out - inn) / 2) if out - inn > 0.1 else -1.0
    return max(half, egg(s, y, (1.7, 3.9), 0.55, 0.62))


def owl(x, y):
    """Three toes before and one behind, each of pads, a talon at its end."""
    deep, a = egg(x, y, (0, 0.9), 1.15, 1.05), (0.0, 0.9)
    for b in ((0, -3.5), (-3.1, -1.9), (3.1, -1.9), (0, 3.5)):
        far = math.hypot(b[0] - a[0], b[1] - a[1])
        u = ((b[0] - a[0]) / far, (b[1] - a[1]) / far)
        deep = max(deep, stroke(x, y, a, b, 0.62, 0.5), stroke(x, y, (b[0] + u[0] * 0.9, b[1] + u[1] * 0.9), (b[0] + u[0] * 1.6, b[1] + u[1] * 1.6), 0.34, 0.2),
                   *(egg(x, y, (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k), 0.82, 0.82) for k in (0.38, 0.72, 1.0)))
    return deep


def main():
    im = Image.new("RGB", (CELL * 3, CELL))
    for k, f in enumerate((fox, stag, owl)):
        rnd = random.Random(7 + k)
        deep = [[f((x + 0.5 - CELL / 2) / DOTS, (y + 0.5 - CELL / 2) / DOTS) for x in range(CELL)] for y in range(CELL)]
        for y in range(CELL):
            for x in range(CELL):
                if deep[y][x] > 0:
                    im.putpixel((k * CELL + x, y), (round(110 + 145 * min(1.0, deep[y][x] * 1.5)), 0, 0))
                    continue
                near = min((math.hypot(i, j) for i in range(-4, 5) for j in range(-4, 5) if 0 <= x + i < CELL and 0 <= y + j < CELL and deep[y + j][x + i] > 0), default=9)
                if near <= 1.0:
                    im.putpixel((k * CELL + x, y), (0, 255, 0))
                elif near <= 3.7 and rnd.random() < 0.20:
                    im.putpixel((k * CELL + x, y), (0, 0, 40 + rnd.randrange(215)))
    out = [HERE / "prints_f01.png"]
    if "--copy" in sys.argv:
        out.append(HERE.parents[3] / "game/art/fable/prints_f01.png")
    for p in out:
        im.save(p, optimize=True)
        print(p.name, im.size)


if __name__ == "__main__":
    main()
