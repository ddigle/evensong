# /// script
# dependencies = ["pillow"]
# ///
import sys, os, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
import facestab


def body_motion(seq):
    """% of torso-band pixels (rows 50-80% of height) that differ from frame 0 after the head-aligned shift."""
    f0 = seq[0]; bb = f0.getbbox(); h = bb[3] - bb[1]
    y0, y1 = bb[1] + int(h * 0.5), bb[1] + int(h * 0.8)
    out = []
    for f in seq[1:]:
        dy = f.getbbox()[1] - bb[1]
        d = n = 0
        for y in range(y0, y1):
            for x in range(f0.width):
                p = f0.getpixel((x, y)); Y = y + dy
                q = f.getpixel((x, Y)) if 0 <= Y < f.height and x < f.width else (0, 0, 0, 0)
                if p[3] > 128:
                    n += 1; d += (q[3] < 128 or q[:3] != p[:3])
        out.append(d / max(n, 1))
    return out


def stats(seq):
    r = facestab.stab(seq)
    face = sum(x[0] for x in r) / len(r) / r[0][3]
    feet = [f.getbbox()[3] for f in seq]
    tops = [f.getbbox()[1] for f in seq]
    return face, sum(body_motion(seq)) / (len(seq) - 1), max(feet) - min(feet), sum(1 for t in tops if t < tops[0])


P = 'C:/dev/share/refs/tiny-farm-rpg/Character/Character/Pre-made/Alex/Walk.png'
sh = Image.open(P).convert('RGBA')
rows = []
for row, face in ((0, 'south'), (2, 'east'), (1, 'north')):
    rows.append(("pack", face, stats([sh.crop((k * 32, row * 32, k * 32 + 32, row * 32 + 32)) for k in range(6)])))
# reuse get() without rebuilding images: exec only the top of the module
src = open("page3_imgs.py", encoding="utf-8").read().split("stats = {}")[0]
ns = {"__name__": "x", "__file__": os.path.abspath("page3_imgs.py")}; exec(src, ns)
for fin in "AB":
    for role in ("paladin", "cleric", "miner"):
        for face in ("south", "east", "north"):
            rows.append((f"{fin} {role} 1st", face, stats(ns["get"]((fin, role, face), 0))))
            rows.append((f"{fin} {role} final", face, stats(ns["get"]((fin, role, face), 1))))
for name, face, (fc, bm, fe, bob) in rows:
    print(f"{name:18} {face:5} face {fc*100:4.0f}%  body-motion {bm*100:4.0f}%  feet-spread {fe}px  bob-frames {bob}")
