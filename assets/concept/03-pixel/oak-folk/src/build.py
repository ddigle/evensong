# 큰나무 마을(R92) 주민 넷: 몸 인형(04-env/fable-surface/src의 rig.py, poses.py)에 주민의 조각(folk_parts.py)을 끼워 서기·걷기를 그린다.
# 실행: uv run -q --with pillow python assets/concept/03-pixel/oak-folk/src/build.py [--copy]
#   출력: ../<주민>_f01_idle.png(4칸), ../<주민>_f01_walk.png(6칸): 32 px 칸, 줄 남·동·북(서쪽은 동쪽을 뒤집음, R19). ../sheet_v01.png 6배 모음
#   --copy: game/art/fable/folk/로 바이트 그대로 복사
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the four villagers' idle and walk sheets from the fable body's puppet."""
import shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
BODY = REPO / "assets" / "concept" / "04-env" / "fable-surface"
GAME = REPO / "game" / "art" / "fable" / "folk"
sys.dont_write_bytecode = True
sys.path[:0] = [str(SRC), str(BODY / "src")]
import poses  # noqa: E402
import rig  # noqa: E402
import rig_parts as P  # noqa: E402
from folk_parts import FOLK  # noqa: E402

BASE = dict(rgb=dict(rig.RGB), head=P.HEAD, torso=P.TORSO, arm=P.REST_ARM)


def dress(who):
    """The rig draws `who` from here on."""
    d = FOLK[who]
    rig.RGB.clear()
    rig.RGB.update(BASE["rgb"] | {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in d["pal"].items()})
    P.HEAD, P.TORSO, P.REST_ARM = d["head"], d["torso"], d.get("arm", BASE["arm"])
    for part in ("head", "torso"):
        for face, (_, _, rows) in d[part].items():
            assert len({len(r) for r in rows}) == 1, (who, part, face, [len(r) for r in rows])


def build():
    out = {}
    for who in FOLK:
        dress(who)
        for anim in ("idle", "walk"):
            im = rig.sheet(anim, poses.ANIMS[anim])
            im.save(OUT / f"{who}_f01_{anim}.png")
            out[who, anim] = im
    return out


def contact(sheets, k=6):
    """The player's body, then each villager: idle and walk over the village's grass; a 1x strip under them."""
    rows = [(Image.open(BODY / "body_f01_idle.png").convert("RGBA"), Image.open(BODY / "body_f01_walk.png").convert("RGBA"))]
    rows += [(sheets[w, "idle"], sheets[w, "walk"]) for w in FOLK]
    w = sum(i.width for i in rows[0])
    im = Image.new("RGBA", (w, 96 * len(rows)), (148, 129, 52, 255))
    for n, (idle, walk) in enumerate(rows):
        im.alpha_composite(idle, (0, 96 * n))
        im.alpha_composite(walk, (idle.width, 96 * n))
    big = im.resize((im.width * k, im.height * k), Image.NEAREST)
    strip = Image.new("RGBA", (big.width, 40), (148, 129, 52, 255))
    for n, (idle, _) in enumerate(rows):
        for f in range(3):
            strip.alpha_composite(idle.crop((0, 32 * f, 32, 32 * f + 32)), (20 + n * 120 + f * 34, 4))
    s = Image.new("RGBA", (big.width, big.height + strip.height))
    s.paste(big, (0, 0))
    s.paste(strip, (0, big.height))
    s.convert("RGB").save(OUT / "sheet_v01.png")


if __name__ == "__main__":
    contact(build())
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for p in sorted(OUT.glob("*_f01_*.png")):
            shutil.copyfile(p, GAME / p.name)
            print("copied", p.name)
