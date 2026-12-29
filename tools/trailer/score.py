"""Lays sound under the filmed trailer.

    uv run --with numpy python tools/trailer/score.py TRAILER_DIR

Reads sounds.log and marks.log written by film_test.dart, places the game's
own sound effects where the game played them, adds a small music-box tune
(synthesised here, so it carries the repo's licence; the game itself has no
music), and muxes the result with picture.mp4 into trailer.mp4.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
FPS = 60
out = Path(sys.argv[1])
audio = Path(__file__).resolve().parents[2] / "assets" / "audio"


def load(name):
    with wave.open(str(audio / f"{name}.wav")) as w:
        assert w.getnchannels() == 1 and w.getsampwidth() == 2
        x = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0
        rate = w.getframerate()
    n = int(len(x) * SR / rate)
    return np.interp(np.arange(n) * rate / SR, np.arange(len(x)), x)


marks = {}
for line in (out / "marks.log").read_text().split("\n"):
    if line:
        frame, name = line.split()
        marks[name] = int(frame) / FPS
total = marks["end"] + 0.3
mix = np.zeros((int(total * SR) + SR, 2))


def put(x, at, gain=1.0, pan=0.0):
    i = int(at * SR)
    if i >= len(mix):
        return
    x = x[: len(mix) - i]
    mix[i : i + len(x), 0] += x * gain * (1 - max(pan, 0))
    mix[i : i + len(x), 1] += x * gain * (1 + min(pan, 0))


# The game's sounds, where the game played them.
cache = {}
for line in (out / "sounds.log").read_text().split("\n"):
    if not line:
        continue
    frame, name, vol = line.split()
    if name not in cache:
        cache[name] = load(name)
    put(cache[name], int(frame) / FPS, 0.5 * float(vol))


def tine(freq, sec=1.6, decay=0.45):
    t = np.arange(int(SR * sec)) / SR
    env = np.minimum(t / 0.004, 1) * np.exp(-t / decay)
    y = np.sin(2 * np.pi * freq * t) * env
    y += 0.22 * np.sin(2 * np.pi * freq * 3.01 * t) * env * np.exp(-t / 0.08)
    y += 0.1 * np.sin(2 * np.pi * freq * 5.4 * t) * env * np.exp(-t / 0.04)
    return y


def pad(freqs, sec):
    t = np.arange(int(SR * sec)) / SR
    env = np.minimum(t / 0.9, 1) * np.minimum((sec - t) / 0.9, 1)
    y = sum(np.sin(2 * np.pi * f * t + i) for i, f in enumerate(freqs))
    return y * env / len(freqs)


def hz(semis):  # semitones above C3
    return 130.81 * 2 ** (semis / 12)


# C major, to sit with the game's sowing notes (C major pentatonic).
# Four bars round: C, Am, F, G. Eight plucks to the bar.
BEAT = 60 / 92
BAR = 4 * BEAT
chords = [
    ([0, 7, 12, 16], [12, 16, 19, 24, 19, 16, 21, 19]),
    ([-3, 4, 9, 12], [9, 12, 16, 21, 16, 12, 19, 16]),
    ([-7, 0, 5, 9], [5, 9, 12, 17, 12, 9, 16, 12]),
    ([-5, 2, 7, 11], [7, 11, 14, 19, 14, 11, 16, 14]),
]
rng = np.random.default_rng(3)
start, finale, title = 0.15, marks["finale"], marks["title"]
bar = 0
while start + bar * BAR < title - 0.2:
    at = start + bar * BAR
    notes, tune = chords[bar % 4]
    big = at >= finale - 0.5
    put(pad([hz(n) for n in notes], BAR + 0.8), at, 0.05)
    for k, n in enumerate(tune):
        when = at + k * BEAT / 2
        if when >= title - 0.1:
            break
        # The opening bars are sparse; the finale doubles at the octave.
        if bar < 2 and k % 2:
            continue
        put(tine(hz(n + 12)), when, 0.11 * (1.15 if k % 4 == 0 else 0.8),
            rng.uniform(-0.25, 0.25))
        if big:
            put(tine(hz(n + 24), 1.0, 0.3), when, 0.05, rng.uniform(-0.4, 0.4))
    put(tine(hz(notes[0]), 2.4, 0.9), at, 0.16)
    bar += 1

# Home on the title: a rolled C chord left to ring.
for k, n in enumerate([0, 12, 16, 19, 24, 28, 31, 36]):
    put(tine(hz(n), 4.5, 1.6), title + 0.25 + k * 0.09, 0.13,
        (k - 3.5) / 9)
put(pad([hz(0), hz(7), hz(12), hz(16)], 4.5), title + 0.2, 0.06)

n = int(total * SR)
mix = mix[:n]
fade = int(0.8 * SR)
mix[-fade:] *= np.linspace(1, 0, fade)[:, None]
peak = np.abs(mix).max()
print(f"peak before limiting {peak:.2f}")
mix = np.tanh(mix * 1.3) * 0.89
with wave.open(str(out / "sound.wav"), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())

subprocess.run(
    ["ffmpeg", "-y", "-loglevel", "error", "-i", str(out / "picture.mp4"),
     "-i", str(out / "sound.wav"), "-c:v", "copy", "-c:a", "aac", "-b:a",
     "192k", "-shortest", "-movflags", "+faststart", str(out / "trailer.mp4")],
    check=True)
print(out / "trailer.mp4")
