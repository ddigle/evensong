"""The six skill icons, 16x16 like 05-ui/fable-skills: put together from parts by code, one outline round the whole. Built by thief.py icons."""
import math
from PIL import Image

K = (25, 16, 15)
C = {  # the fable icons' colours (05-ui/fable-skills/src/palette.txt)
    "1": (243, 244, 246), "2": (166, 168, 170), "3": (111, 113, 113), "8": (246, 197, 103), "9": (200, 122, 20), "7": (115, 68, 48),
    "y": (251, 225, 121), "o": (248, 161, 2), "O": (235, 118, 32), "r": (190, 40, 30), "R": (122, 24, 24), "i": (249, 237, 213),
    "b": (92, 122, 134), "B": (58, 76, 92), "d": (59, 56, 58), "g": (118, 122, 130),
}


def blade(la, gx, gy, angle, n, grip=2.6, w=1.0):
    """A blade with its guard at (gx, gy), pointing `angle` degrees clockwise from up, n px of steel."""
    a = math.radians(angle)
    ux, uy, vx, vy = math.sin(a), -math.cos(a), math.cos(a), math.sin(a)
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - gx, y + 0.5 - gy
            u, v = dx * ux + dy * uy, dx * vx + dy * vy
            if -grip <= u < -0.6 and abs(v) <= 0.8:
                la[(x, y)] = "7"
            elif -0.6 <= u < 0.7 and abs(v) <= 2.2:
                la[(x, y)] = "8" if v < 0 else "9"
            elif 0.7 <= u <= n and abs(v) <= min(w, (n + 0.4 - u) * 0.7):
                la[(x, y)] = "1" if v < 0.1 else "2"


def arc(la, cx, cy, r0, r1, a0, a1, inner, outer):
    """A crescent from angle a0 to a1 (clockwise from up), thickest in its last third."""
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d, a = math.hypot(dx, dy), math.degrees(math.atan2(dx, -dy)) % 360
            for k in (0, 360):
                if a0 <= a + k <= a1:
                    f = (a + k - a0) / (a1 - a0)
                    lo = r1 - (r1 - r0) * math.sin(math.pi * f ** 1.4)
                    if lo <= d <= r1:
                        la[(x, y)] = outer if d > (lo + r1) / 2 else inner


def dots(la, text, x0=0, y0=0):
    for y, r in enumerate(text):
        for x, ch in enumerate(r):
            if ch != ".":
                la[(x + x0, y + y0)] = ch


def slip():  # 파고들기: a figure's shade left behind, the blade already past it
    la = {}
    dots(la, ["..BB.", ".BbbB", ".BbbB", "..BB.", ".BBBB", "BBbBB", ".BBB.", ".B.B."], 0, 5)
    dots(la, ["yy....", "..yyy.", ".ii..."], 5, 2)
    dots(la, ["ii", ".y"], 6, 12)
    blade(la, 9.2, 9.6, 52, 7.4, 3)
    return la


def parry():  # 흘려 베기: two blades crossed, a spark where the blow slid off
    la = {}
    blade(la, 3.6, 12.6, 45, 12, 2.6)
    blade(la, 12.4, 12.6, -45, 12, 2.6)
    dots(la, ["..y..", ".yiy.", "yiiiy", ".yiy.", "..y.."], 6, 6)
    dots(la, ["O", "o", "y"], 8, 1)
    return la


def flurry():  # 연속 베기: four cuts side by side
    la = {}
    for i, (x0, c0, c1) in enumerate([(0, "O", "o"), (3, "o", "y"), (6, "y", "i"), (9, "i", "1")]):
        for k in range(11 - (i == 0) * 3):
            x, y = x0 + (k * 5) // 10 + 1, 13 - k - i % 2
            la[(x, y)] = c1
            la[(x + 1, y)] = c0
    return la


def cross():  # 가로질러 베기: both blades out ahead, the streaks of a run behind
    la = {}
    for y, x0, x1 in ((3, 1, 5), (7, 0, 6), (12, 1, 5)):
        for x in range(x0, x1):
            la[(x, y)] = "y" if x > (x0 + x1) // 2 else "O"
    blade(la, 7, 5, 78, 8, 2.2)
    blade(la, 7, 10.6, 102, 8, 2.2)
    return la


def finish():  # 마무리 일격: one heavy blade coming down into a red burst
    la = {}
    cx, cy = 5.5, 10.5
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d, a = math.hypot(dx, dy), math.degrees(math.atan2(dx, -dy)) % 45
            reach = 5.6 - min(a, 45 - a) * 0.13
            if d <= reach:
                la[(x, y)] = "i" if d < reach * 0.45 else "y" if d < reach * 0.7 else "O" if d < reach * 0.88 else "r"
    blade(la, 11.6, 4.4, 225, 8.6, 3.2, 1.5)
    return la


def dance():  # 칼춤: a ring of two crescents round a small figure
    la = {}
    arc(la, 8, 8, 4.2, 7.4, 20, 190, "o", "y")
    arc(la, 8, 8, 4.2, 7.4, 200, 370, "2", "1")
    dots(la, [".BB.", "BbbB", ".BB.", "BbbB"], 6, 6)
    return la


ICONS = {"slip": slip, "parry": parry, "flurry": flurry, "cross": cross, "finish": finish, "dance": dance}


def picture(la):
    im = Image.new("RGBA", (16, 16))
    for (x, y) in la:
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < 16 and 0 <= ny < 16 and (nx, ny) not in la:
                im.putpixel((nx, ny), K + (255,))
    for (x, y), q in la.items():
        if 0 <= x < 16 and 0 <= y < 16:
            im.putpixel((x, y), C[q] + (255,))
    return im


def build(out):
    sheet = Image.new("RGBA", (6 * 20 * 6, 20 * 6 + 24), (38, 34, 32, 255))
    for i, (n, fn) in enumerate(ICONS.items()):
        im = picture(fn())
        im.save(out / f"icon_{n}_d01.png")
        sheet.alpha_composite(im.resize((96, 96), Image.NEAREST), (i * 120 + 12, 12))
        sheet.alpha_composite(im, (i * 120 + 52, 120))
    sheet.save(out / "icons_d01.png")
    print("wrote", len(ICONS), "icons")
