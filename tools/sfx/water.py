# /// script
# requires-python = "==3.13.*"
# dependencies = ["numpy", "soundfile", "scipy"]
# ///
"""Makes the river village's two loops, game/art/ambience/stream.ogg and fall.ogg (core/sfx_scene.gd): our own, no pack's.

    uv run tools/sfx/water.py            write both, and print how loud all the ambience is (tools/sfx/measure.py's measure)

What is heard of running water is its bubbles: each rings like a small bell as it closes, the bigger the lower, higher and higher while it comes up, and dies
away at once (K. van den Doel, "Physically based models for liquid sounds", 2005: a bubble of radius r m rings at 3 / r Hz and dies by
0.13 / r + 0.0072 r^-1.5 a second). The stream is a few hundred a second over a little noise, the fall thousands over much of it. All of it wraps round
the loop's end.
"""
import pathlib
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import measure

OUT = pathlib.Path(__file__).resolve().parents[2] / "game" / "art" / "ambience"
SR = 32000
rng = np.random.default_rng(1230)


def noise(n: int, lo: float, hi: float, slope: float) -> np.ndarray:
    """Round noise between lo and hi Hz falling by `slope` (0 white, 1 pink, 2 brown)."""
    f = np.fft.rfftfreq(n, 1 / SR)
    a = np.zeros_like(f)
    a[1:] = f[1:] ** (-slope / 2) / (1 + (lo / f[1:]) ** 4) / (1 + (f[1:] / hi) ** 4)
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / x.std()


def slow(n: int, turns: tuple[int, ...]) -> np.ndarray:
    """0 .. 1, up and down so many times in the loop."""
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (k * t + rng.random())) / (1 + i * 0.4) for i, k in enumerate(turns))
    return (x - x.min()) / (x.max() - x.min())


def bubbles(n: int, a_second: float, small: float, big: float, lean: float, swell: np.ndarray) -> np.ndarray:
    """Two ears full of them: radii `small` .. `big` m, the small ones the more often the greater `lean`; `swell` (0 .. 1): where they come thick.
    Each has its own place between the ears."""
    x = np.zeros((n, 2))
    where = swell / swell.sum()
    for at in rng.choice(n, int(a_second * n / SR), p=where):
        r = small * (big / small) ** (rng.random() ** lean)
        dies = 0.13 / r + 0.0072 * r ** -1.5
        t = np.arange(int(SR * min(6.0 / dies, 0.5))) / SR
        rises = 0.1 * rng.random() ** 2 * dies
        one = np.sin(2 * np.pi * 3.0 / r * (t + rises * t * t / 2)) * np.exp(-dies * t) * (r / big) ** 0.4 * rng.random() ** 2
        one[: 24] *= np.linspace(0, 1, 24)
        side = rng.random() * np.pi / 2
        i = (at + np.arange(len(t))) % n
        x[i, 0] += one * np.cos(side)
        x[i, 1] += one * np.sin(side)
    return x / x.std()


def write(name: str, x: np.ndarray, rms_db: float) -> None:
    x = x * 10 ** (rms_db / 20) / np.sqrt((x ** 2).mean())
    x = np.tanh(x)
    assert np.abs(x).max() < 0.95
    sf.write(OUT / name, x.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print(name, f"{len(x) / SR:.1f} s, peak {20 * np.log10(np.abs(x).max()):.1f} dB, {(OUT / name).stat().st_size // 1024} KB")


def stream() -> np.ndarray:
    n = SR * 13
    bed = np.stack([noise(n, 250, 2600, 1.2) * (0.7 + 0.3 * slow(n, (2, 3, 7))) for _ in range(2)], 1)
    return bubbles(n, 420, 0.0009, 0.0065, 1.3, 0.6 + slow(n, (1, 3, 4, 9))) + 0.3 * bed


def fall() -> np.ndarray:
    n = SR * 17
    bed = np.stack([noise(n, 220, 5200, 0.7) * (0.9 + 0.1 * slow(n, (3, 5, 8, 13))) for _ in range(2)], 1)
    deep = np.stack([noise(n, 70, 260, 1.0) * (0.7 + 0.3 * slow(n, (2, 5, 9))) for _ in range(2)], 1)
    return bed + 0.45 * deep + 0.6 * bubbles(n, 1500, 0.0015, 0.013, 0.9, 0.7 + 0.3 * slow(n, (2, 5, 11)))


if __name__ == "__main__":
    write("stream.ogg", stream(), -24.0)
    write("fall.ogg", fall(), -24.0)
    for f in sorted(OUT.glob("*.ogg")):
        print(f"{f.name:12s} heard at {measure.measure(f)[0]:.1f} dB")
