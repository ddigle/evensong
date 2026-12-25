# 시프 안의 숫자를 지금 다섯 클래스와 견준다. 다섯의 숫자는 game/core/config.gd에서 읽고, 시프의 것은 아래 THIEF(모두 PROVISIONAL 제안)다.
# 실행: python3 assets/concept/03-pixel/thief-draft/src/balance.py
# 한 적 앞에 붙어 서서 계속 때린다고 본다(걷기, 대시, 빗나감, 장비, 열정 없음). 60틱 = 1초. 맞으면 18틱 멈추고 하던 동작이 끊긴다(Config.HURT_TICKS).
"""Damage per second and time to kill, the thief's proposal beside the five classes."""
import random
import re
from pathlib import Path

CONFIG = (Path(__file__).resolve().parents[5] / "game" / "core" / "config.gd").read_text(encoding="utf-8")
RIG = (Path(__file__).resolve().parents[5] / "game" / "actors" / "rig_data.gd").read_text(encoding="utf-8")


def const(name):
    return int(re.search(rf"^const {name}: int = (\d+)", CONFIG, re.M).group(1))


FT, HURT = const("ACTION_FRAME_TICKS"), const("HURT_TICKS")
ANIMS = re.search(r"enum Anim \{(.*?)\}", RIG).group(1).replace(" ", "").split(",")
FRAMES = dict(zip(ANIMS, map(int, re.search(r"FRAME_COUNTS: PackedInt32Array = \[(.*?)\]", RIG).group(1).split(","))))
WEAPON_ANIM = {"sword": "SWORD", "pickaxe": "PICKAXE", "sickle": "SICKLE", "bow": "BOW", "holy_light": "MAGIC"}


def weapon(w):
    row = re.search(rf'&"{w}": \[(\d), (\d+), ([\d.]+), ([\d.]+), (\d+)', CONFIG)
    return dict(dmg=int(row.group(2)), reach=float(row.group(3)), ticks=FRAMES[WEAPON_ANIM[w]] * FT, land=[int(row.group(5)) * FT])


def skill(s):
    row = re.search(rf'&"{s}": \{{(.*?)\}}', CONFIG, re.S).group(1)
    cd = eval(re.search(r'"cooldown": ([\d* ]+)', row).group(1))
    an = re.search(r"Anim\.(\w+)", row).group(1)
    d = re.search(r'"damage": (\d+)', row)
    return dict(name=s, cd=cd, dmg=int(d.group(1)) if d else 0, ticks=FRAMES[an] * FT, land=[int(re.search(r'"impact": (\d+)', row).group(1)) * FT])


CLASSES = {  # class: weapon, the damaging skills worth playing on one target (the rest hit less than the basic attack does meanwhile)
    "팔라딘": ("sword", ["crushing_blow"]), "광부": ("pickaxe", ["heavy_strike"]), "약초사": ("sickle", []),
    "아처": ("bow", ["piercing_arrow", "arrow_rain"]), "인도자": ("holy_light", ["holy_burst"]),
}
# --- the proposal
THIEF = dict(dmg=6, reach=20.0, ticks=8 * FT, land=[1 * FT, 5 * FT])  # two cuts in one eight frame action
GAIN, CAP, PER = 5, 100, 0.6  # combo per cut that hits, its cap, percent more damage per point
SLIP = dict(name="slip", cd=360, dmg=10, ticks=24, land=[12])
FLURRY = dict(name="flurry", cd=360, dmg=5, ticks=48, land=[6, 18, 30, 42])
FINISH = dict(name="finish", cd=600, dmg=10, per=0.3, need=50, ticks=36, land=[18])


def run(basic, skills, seconds=60, hit_every=0, combo=False, hp=0, start=0, finish_at=100, seed=0):
    """Total damage in `seconds` (or, with hp, the tick the target falls)."""
    end, t, total, meter = seconds * 60, 0, 0, start
    ready = {s["name"]: 0 for s in skills}
    rng, hurt = random.Random(seed), []
    while hit_every and (not hurt or hurt[-1] < end):  # blows come unevenly, half to one and a half times the interval apart
        hurt.append((hurt[-1] if hurt else 0) + rng.randint(hit_every * 30, hit_every * 90))
    while t < end:
        act = basic
        for s in skills:
            if ready[s["name"]] <= t and (s["name"] != "finish" or meter >= finish_at):
                act = s
                break
        cut = next((h for h in hurt if t < h <= t + act["ticks"]), None)
        for land in act["land"]:
            at = t + land
            if at >= end or cut is not None and at >= cut:
                break
            d = act["dmg"]
            if act.get("name") == "finish":
                d, meter = round(d + act["per"] * meter), 0
            elif combo:
                d = int(d * (1 + PER * meter / 100) + 0.5)
                meter = min(CAP, meter + GAIN)
            if act.get("name") == "arrow_rain":
                d += 20  # all of a full focus (damage_per_focus_pct)
            total += d
            if hp and total >= hp:
                return at
            if "name" in act:
                ready[act["name"]] = at + act["cd"]
        if cut is None:
            t += act["ticks"]
        else:
            t = cut + HURT
            meter = 0 if combo else meter
    return total


def dps(basic, skills, hit_every, **kw):
    """Mean of 300 minutes: blows at an even interval always meet the same moment of a swing, which skews a class up or down."""
    n = 300 if hit_every else 1
    return sum(run(basic, skills, 60, hit_every, seed=i, **kw) for i in range(n)) / n / 60


if __name__ == "__main__":
    knife = const("HERETIC_HP")
    print(f"| 클래스 | 기본 공격 | 닿는 거리 | 초당(기본만) | {knife} HP 처치 | 60초(안 맞음) | 10초마다 맞음 | 5초마다 맞음 | 3초마다 맞음 |")
    print("|---|---|---|---|---|---|---|---|---|")
    for c, (w, sk) in CLASSES.items():
        b, ss = weapon(w), [skill(s) for s in sk]
        row = [dps(b, ss, h) for h in (0, 10, 5, 3)]
        print(f"| {c} | {b['dmg']} / {b['ticks'] / 60:.1f}초 | {b['reach']:.0f} | {b['dmg'] / b['ticks'] * 60:.1f} | {run(b, [], hp=knife) / 60:.1f}초 | "
              + " | ".join(f"{d:.1f}" for d in row) + " |")
    kit = [FINISH, FLURRY, SLIP]
    row = [max(dps(THIEF, kit, h, combo=True, finish_at=n) for n in (50, 70, 100)) for h in (0, 10, 5, 3)]
    lo, hi = THIEF["dmg"] * 2 / THIEF["ticks"] * 60, 2 * int(THIEF["dmg"] * (1 + PER) + 0.5) / THIEF["ticks"] * 60
    kill = [run(THIEF, [], combo=True, hp=knife, start=s) / 60 for s in (0, 100)]
    print(f"| 시프 (제안) | {THIEF['dmg']} x 2 / {THIEF['ticks'] / 60:.1f}초 | {THIEF['reach']:.0f} | {lo:.1f} -> {hi:.1f} | {kill[0]:.1f} -> {kill[1]:.1f}초 | "
          + " | ".join(f"{d:.1f}" for d in row) + " |")
    print("basic only, with combo:", [round(dps(THIEF, [], h, combo=True), 1) for h in (0, 10, 5, 3)])
    print("flurry at combo 0 / 100:", [sum(int(5 * (1 + PER * min(100, m + GAIN * k) / 100) + 0.5) for k in range(4)) for m in (0, 100)],
          " finish at 50 / 100:", [round(10 + 0.3 * m) for m in (50, 100)])
    for s in ("ground_slam", "piercing_arrow", "crushing_blow", "fan_shot", "holy_burst", "heavy_strike", "sweep", "arrow_rain", "rockfall"):
        k = skill(s)
        print(f"  {s}: {k['dmg']} dmg, {k['cd'] / 60:.0f} s, action {k['ticks'] / 60:.1f} s")
