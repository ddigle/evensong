# /// script
# requires-python = "==3.13.*"
# dependencies = ["numpy", "soundfile", "scipy"]
# ///
"""Makes the weather's two loops, game/art/ambience/rain.ogg and wind.ogg (core/sfx_scene.gd): our own, from noise, no pack's.

    uv run tools/sfx/weather.py

Every filter runs in the frequency domain over the whole loop, so its end meets its beginning.
"""
import pathlib

import numpy as np
import soundfile as sf

OUT = pathlib.Path(__file__).resolve().parents[2] / "game" / "art" / "ambience"
SR = 32000
rng = np.random.default_rng(1226)


def noise(n: int, lo: float, hi: float, slope: float) -> np.ndarray:
    """Round noise between lo and hi Hz falling by `slope` (0 white, 1 pink, 2 brown)."""
    f = np.fft.rfftfreq(n, 1 / SR)
    a = np.zeros_like(f)
    a[1:] = f[1:] ** (-slope / 2) / (1 + (lo / f[1:]) ** 4) / (1 + (f[1:] / hi) ** 4)
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / x.std()


def slow(n: int, turns: tuple[int, ...]) -> np.ndarray:
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (k * t + rng.random())) / (1 + i * 0.4) for i, k in enumerate(turns))
    return (x - x.min()) / (x.max() - x.min())


def drops(n: int, count: int) -> np.ndarray:
    """Single drops near by: short falling chirps, wrapped round the loop's end."""
    x = np.zeros(n)
    for _ in range(count):
        m = int(SR * rng.uniform(0.006, 0.022))
        t = np.arange(m) / SR
        f = rng.uniform(900, 3800)
        one = np.sin(2 * np.pi * f * t * (1 + 6 * t)) * np.exp(-t / (m / SR / 5)) * rng.uniform(0.15, 1.0) ** 2
        np.add.at(x, (rng.integers(n) + np.arange(m)) % n, one)
    return x


def write(name: str, chans: list[np.ndarray], rms_db: float) -> None:
    x = np.stack(chans, 1)
    x *= 10 ** (rms_db / 20) / np.sqrt((x ** 2).mean())
    x = np.tanh(x)
    assert np.abs(x).max() < 0.99
    sf.write(OUT / name, x.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print(name, f"{len(x) / SR:.1f} s, peak {20 * np.log10(np.abs(x).max()):.1f} dB, {(OUT / name).stat().st_size // 1024} KB")


OUT.mkdir(exist_ok=True)
n = SR * 12
hush = 0.85 + 0.15 * slow(n, (1, 2, 5))
write("rain.ogg", [(noise(n, 500, 7000, 0.9) + 0.5 * noise(n, 120, 700, 1.0)) * hush + 5.0 * drops(n, 900) for _ in range(2)], -24.0)
n = SR * 16
gust = 0.25 + 0.75 * slow(n, (1, 2, 3, 5)) ** 1.5
write("wind.ogg", [noise(n, 90, 420, 1.0) * gust + 0.35 * noise(n, 500, 1300, 1.0) * gust ** 2.5 for _ in range(2)], -24.0)
