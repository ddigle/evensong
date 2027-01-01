# /// script
# requires-python = "==3.13.*"
# dependencies = ["numpy", "soundfile", "scipy"]
# ///
"""Makes five sounds of our own that no pack had, game/art/sfx/sign_*.ogg (core/sfx_table.gd): the horn of the heretic who runs for help, the pilgrim's
hand bell, a vow kept, a vow broken and a foe that a talent holds still.

    uv run tools/sfx/signs.py       write them, then run tools/sfx/measure.py for the table of loudness

A horn is a row of whole harmonics that grows brighter as it is blown harder; a bell is a row that is not whole (hum, prime, tierce, quint, nominal and
above), the higher the sooner gone.
"""
import pathlib

import numpy as np
import soundfile as sf

OUT = pathlib.Path(__file__).resolve().parents[2] / "game" / "art" / "sfx"
SR = 44100
rng = np.random.default_rng(1231)
# A bell's partials: how many times its note, how strong, how long it rings (of the bell's own time).
BELL = ((0.5, 0.35, 1.6), (1.0, 1.0, 1.0), (1.2, 0.45, 0.8), (1.5, 0.3, 0.6), (2.0, 0.8, 0.55), (2.67, 0.3, 0.35), (3.0, 0.25, 0.3), (4.07, 0.2, 0.2), (5.4, 0.12, 0.14))


def bell(note: float, sec: float, rings: float, warble: float = 0.0) -> np.ndarray:
    """A bell of `note` Hz, `rings` sec to a third of its strength. `warble`: how far its two halves are off each other, as in one with a crack."""
    t = np.arange(int(SR * sec)) / SR
    x = np.zeros_like(t)
    for times, much, long in BELL:
        for off in (-warble, warble):
            x += 0.5 * much * np.sin(2 * np.pi * note * times * (1 + off) * t + rng.random() * 6.28) * np.exp(-t / (rings * long))
    strike = rng.standard_normal(len(t)) * np.exp(-t * 500) * 0.35
    x += strike
    return x * np.minimum(t / 0.0012, 1)


def lay(parts: list[tuple[float, float, np.ndarray]], sec: float) -> np.ndarray:
    """Each part (when, how strong, what) on one strip."""
    x = np.zeros(int(SR * sec))
    for at, much, one in parts:
        i = int(at * SR)
        n = min(len(one), len(x) - i)
        x[i:i + n] += much * one[:n]
    return x


def horn() -> np.ndarray:
    """Two notes, a short one and a fourth above it a long one, blown hard."""
    sec = 0.98
    t = np.arange(int(SR * sec)) / SR
    note = np.where(t < 0.17, 330.0, 440.0)
    k = np.hanning(int(SR * 0.03))
    note = np.convolve(np.pad(note, len(k), mode="edge"), k / k.sum(), "same")[len(k):-len(k)]
    note = note * (1 - 0.05 * np.exp(-t * 45)) * (1 + 0.006 * np.sin(2 * np.pi * 6.2 * t) * np.clip((t - 0.4) / 0.3, 0, 1))
    blown = np.minimum(t / 0.02, 1) * np.clip((sec - t) / 0.22, 0, 1) ** 1.4
    blown *= 1 - 0.75 * np.exp(-((t - 0.165) / 0.018) ** 2)
    turn = 2 * np.pi * np.cumsum(note) / SR
    x = np.zeros_like(t)
    for h in range(1, 15):
        f = note * h
        bright = (0.35 + 0.65 * blown) ** (h * 0.45)
        body = 1 / (1 + ((f - 1150) / 900) ** 2) + 0.35 / (1 + ((f - 420) / 260) ** 2)
        x += np.sin(h * turn + 0.3 * h) * body * bright
    breath = np.convolve(rng.standard_normal(len(t)), np.hanning(24), "same")
    return x * blown + 0.05 * breath * blown


def hand_bell() -> np.ndarray:
    """Shaken: five light strokes not quite in time."""
    return lay([(at, much, bell(note, 0.8, 0.16)) for at, much, note in
        ((0.0, 0.8, 1960), (0.105, 0.55, 1985), (0.2, 1.0, 1960), (0.318, 0.5, 1985), (0.41, 0.75, 1960))], 1.15)


def vow_kept() -> np.ndarray:
    """Three bells, each above the one before, the last ringing out."""
    return lay([(0.0, 0.7, bell(587.3, 1.2, 0.3)), (0.17, 0.75, bell(880.0, 1.2, 0.32)), (0.34, 1.0, bell(1174.7, 1.5, 0.5))], 1.85)


def vow_broken() -> np.ndarray:
    """One low bell that cracks as it is struck: two halves off each other, soon dead."""
    t = np.arange(int(SR * 0.07)) / SR
    crack = np.convolve(rng.standard_normal(len(t)), np.hanning(6), "same") * np.exp(-t * 70)
    return lay([(0.0, 1.0, bell(262.0, 0.9, 0.17, 0.021)), (0.045, 0.28, crack), (0.1, 0.14, crack)], 0.9)


def held() -> np.ndarray:
    """Two low bells with a hand on them, the second below the first: what moved stands still."""
    return lay([(0.0, 0.8, bell(493.9, 0.3, 0.045)), (0.07, 1.0, bell(329.6, 0.38, 0.075))], 0.45)


def write(name: str, x: np.ndarray) -> None:
    x = x - x.mean()
    n = int(SR * 0.03)
    x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * 0.8
    sf.write(OUT / name, x.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print(name, f"{len(x) / SR:.2f} s, {(OUT / name).stat().st_size // 1024} KB")


if __name__ == "__main__":
    write("sign_horn.ogg", horn())
    write("sign_hand_bell.ogg", hand_bell())
    write("sign_vow_kept.ogg", vow_kept())
    write("sign_vow_broken.ogg", vow_broken())
    write("sign_held.ogg", held())
