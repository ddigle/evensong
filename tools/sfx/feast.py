# /// script
# requires-python = "==3.13.*"
# dependencies = ["numpy", "soundfile"]
# ///
"""Makes the tune the village dances to, game/art/ambience/feast.ogg (core/sfx_scene.gd): our own notes and our own sounds, no pack's.

    uv run tools/sfx/feast.py

Six-eight in D dorian, sixteen bars of 1.25 s: eight bars are one turn of the dance and its rest (Feast.TURN_TICKS), so the claps fall where the
ring stands. Everything is laid round the loop's end, so the end meets the beginning.
"""
import pathlib

import numpy as np
import soundfile as sf

OUT = pathlib.Path(__file__).resolve().parents[2] / "game" / "art" / "ambience"
SR = 32000
BAR = 1.25
EIGHTH = BAR / 6
rng = np.random.default_rng(1226)

# six eighths a bar; "-" holds the note before, "." is still; ' an octave up
A = ["A - F D - F", "A - B c' - A", "G - E C - E", "G - A B - G", "A - F D - F", "A B c' d' - c'", "B - G A F E", "D - - D - ."]
B = ["d' - d' c' - A", "B - G A - -", "G - A B - G", "A - F D - -", "d' - e' f' - d'", "c' - A G - E", "F - E D - C", "D - - D - ."]
CHORDS = ["D", "D", "C", "G", "D", "D", "G", "D", "D", "G", "G", "D", "D", "C", "C", "D"]
STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
BARS = A + B
N = int(SR * BAR * len(BARS))


def hz(note: str, octave: int = 4) -> float:
    n = STEP[note[0].upper()] + 12 * (octave + note.count("'") - 4)
    return 261.626 * 2 ** (n / 12)


def pluck(f: float, sec: float, soft: float) -> np.ndarray:
    """A plucked string (Karplus and Strong's): a burst of noise going round a line that dulls it."""
    d = int(round(SR / f)) + 1  # the line is whole samples: made a little low, and read as much faster
    n = int(SR * sec)
    line = rng.uniform(-1, 1, d)
    for _ in range(int(soft)):
        line = (line + np.roll(line, 1)) / 2
    out = np.empty(n)
    for i in range(0, n, d):
        m = min(d, n - i)
        out[i:i + m] = line[:m]
        line = 0.4985 * (line + np.roll(line, 1))
    out = np.interp(np.arange(n) * f * (d + 0.5) / SR, np.arange(n), out, right=0.0)
    return out / np.abs(out).max() * np.minimum(1, np.arange(n)[::-1] / (0.05 * SR))


def pipe(f: float, sec: float) -> np.ndarray:
    """A wooden pipe: few overtones, a breath and a slow tremble."""
    t = np.arange(int(SR * sec)) / SR
    ph = 2 * np.pi * f * t + 0.05 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t * 4, 1)
    x = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.09 * np.sin(3 * ph)
    x += 0.03 * np.convolve(rng.normal(size=len(t)), np.ones(6) / 6, "same")
    return x * np.minimum(1, t / 0.03) * np.minimum(1, t[::-1] / 0.05)


def drum(low: float, sec: float, skin: float) -> np.ndarray:
    t = np.arange(int(SR * sec)) / SR
    x = np.sin(2 * np.pi * (low * t + 0.02 * low * (1 - np.exp(-t * 30)))) * np.exp(-t * 11)
    return x + skin * np.convolve(rng.normal(size=len(t)), np.ones(9) / 9, "same") * np.exp(-t * 55)


def clap() -> np.ndarray:
    n = int(SR * 0.16)
    t = np.arange(n) / SR
    x = np.diff(rng.normal(size=n + 1)) * 0.3 + np.convolve(rng.normal(size=n), np.ones(5) / 5, "same")
    env = sum(np.where(t >= at, np.exp(-(t - at) * 60), 0) for at in (0.0, 0.011, 0.024))
    return x * env * 0.5


def put(mix: np.ndarray, x: np.ndarray, sec: float, left: float, right: float) -> None:
    at = (int(SR * sec) + np.arange(len(x))) % N
    np.add.at(mix[:, 0], at, x * left)
    np.add.at(mix[:, 1], at, x * right)


mix = np.zeros((N, 2))
for b, bar in enumerate(BARS):
    notes = bar.split()
    assert len(notes) == 6, bar
    i = 0
    while i < 6:
        long = 1
        while i + long < 6 and notes[i + long] == "-":
            long += 1
        if notes[i] not in ".-":
            at = b * BAR + i * EIGHTH + rng.uniform(0, 0.008)
            put(mix, pipe(hz(notes[i], 5), long * EIGHTH * 0.95), at, 0.16, 0.24)
            put(mix, pluck(hz(notes[i], 4), 0.9, 2), at, 0.30, 0.17)
        i += long
    root = CHORDS[b]
    fifth = hz(root, 3) * 1.5
    put(mix, pluck(hz(root, 2), 1.4, 5), b * BAR, 0.34, 0.34)
    for e, f in ((2, fifth), (3, hz(root, 3)), (5, fifth)):
        put(mix, pluck(f, 0.8, 4), b * BAR + e * EIGHTH, 0.12, 0.22)
    put(mix, drum(82, 0.4, 0.5), b * BAR, 0.5, 0.5)
    put(mix, drum(110, 0.3, 0.7), b * BAR + 3 * EIGHTH, 0.32, 0.32)
    put(mix, drum(170, 0.12, 1.2), b * BAR + 5 * EIGHTH, 0.10, 0.12)
    if b % 8 >= 6:  # the ring stands: hands
        for e in ((3,) if b % 8 == 6 else (0, 3, 4)):
            put(mix, clap(), b * BAR + e * EIGHTH, 0.42, 0.42)
wet = np.zeros_like(mix)  # the plaza's walls
for sec, much in ((0.031, 0.22), (0.047, 0.18), (0.083, 0.12), (0.127, 0.08)):
    wet += np.roll(mix[:, ::-1], int(SR * sec), 0) * much
mix += wet
mix *= 10 ** (-22 / 20) / np.sqrt((mix ** 2).mean())
mix = np.tanh(mix)
assert np.abs(mix).max() < 0.99
sf.write(OUT / "feast.ogg", mix.astype(np.float32), SR, format="OGG", subtype="VORBIS")
print(f"feast.ogg {N / SR:.1f} s, peak {20 * np.log10(np.abs(mix).max()):.1f} dB, {(OUT / 'feast.ogg').stat().st_size // 1024} KB")
