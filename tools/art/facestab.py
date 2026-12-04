# /// script
# dependencies = ["pillow"]
# ///
"""Face stability: per frame, best integer shift of the frame-0 head region; count head pixels that differ after alignment.
usage: facestab.py label sheet.png frame_w frame_h row [ncols]   or   facestab.py label --frames f0.png f1.png ..."""
import sys
from PIL import Image


def head_box(f):
    bb = f.getbbox()
    h = bb[3] - bb[1]
    return (bb[0], bb[1], bb[2], bb[1] + int(h * 0.5))


def diff(a, b, box, dx, dy):
    pa, pb = a.load(), b.load()
    W, H = b.size
    n = d = 0
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            p = pa[x, y]
            if p[3] < 128:
                continue
            n += 1
            X, Y = x + dx, y + dy
            q = pb[X, Y] if 0 <= X < W and 0 <= Y < H else (0, 0, 0, 0)
            if q[3] < 128 or q[:3] != p[:3]:
                d += 1
    return d, n


def stab(frames):
    f0 = frames[0]
    box = head_box(f0)
    out = []
    for f in frames[1:]:
        best = min((diff(f0, f, box, dx, dy) + (dx, dy) for dx in range(-3, 4) for dy in range(-3, 4)), key=lambda t: t[0])
        out.append((best[0], best[2], best[3], best[1]))
    return out


if __name__ == "__main__":
    label = sys.argv[1]
    if sys.argv[2] == "--frames":
        frames = [Image.open(p).convert("RGBA") for p in sys.argv[3:]]
    else:
        sheet = Image.open(sys.argv[2]).convert("RGBA")
        fw, fh, row = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
        n = int(sys.argv[6]) if len(sys.argv) > 6 else sheet.width // fw
        frames = [sheet.crop((k * fw, row * fh, k * fw + fw, row * fh + fh)) for k in range(n)]
    r = stab(frames)
    tot = r[0][3]
    print(f"{label}: head px {tot}, changed per frame {[x[0] for x in r]} (avg {sum(x[0] for x in r)/len(r)/tot*100:.0f}%), shifts {[(x[1], x[2]) for x in r]}")
