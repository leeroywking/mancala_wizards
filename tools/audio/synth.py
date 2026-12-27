"""Synthesises every sound in the game from scratch (numpy only).

    python tools/audio/synth.py assets/audio

Nothing is sampled or downloaded, so the sounds carry the repo's licence.
"""
import sys
import wave

import numpy as np

SR = 22050
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(sec, attack=0.004, decay=0.3):
    x = t(sec)
    return np.minimum(x / attack, 1.0) * np.exp(-x / decay)


def noise(sec, lo, hi):
    """White noise band-limited to lo..hi Hz with soft edges."""
    n = int(SR * sec)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    shape = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    out = np.fft.irfft(spec * shape, n)
    return out / (np.abs(out).max() + 1e-9)


def pluck(freq, sec=0.5, decay=0.16, bright=0.25):
    """A kalimba-like tine: a sine with two quick-dying upper partials."""
    x = t(sec)
    y = np.sin(2 * np.pi * freq * x) * env(sec, 0.003, decay)
    y += bright * np.sin(2 * np.pi * freq * 3.01 * x) * env(sec, 0.002, decay / 4)
    y += bright * 0.5 * np.sin(2 * np.pi * freq * 5.4 * x) * env(sec, 0.002, decay / 8)
    click = noise(sec, 1500, 6000) * env(sec, 0.001, 0.006) * 0.15
    return y + click


def bell(freq, sec=1.0, decay=0.4):
    x = t(sec)
    y = np.zeros_like(x)
    for ratio, amp, d in [(1, 1, 1), (2.0, 0.45, 0.7), (2.76, 0.3, 0.45),
                          (5.4, 0.18, 0.25), (8.93, 0.08, 0.15)]:
        y += amp * np.sin(2 * np.pi * freq * ratio * x) * env(sec, 0.003, decay * d)
    return y


def mix(sec, *parts):
    """parts: (start seconds, samples, gain)."""
    out = np.zeros(int(SR * sec))
    for start, y, gain in parts:
        i = int(SR * start)
        y = y[:max(0, len(out) - i)]
        out[i:i + len(y)] += y * gain
    return out


def fade(y, sec=0.02):
    n = int(SR * sec)
    y = y.copy()
    y[-n:] *= np.linspace(1, 0, n)
    return y


def save(path, y, peak=0.8):
    y = fade(y / (np.abs(y).max() + 1e-9) * peak)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype('<i2').tobytes())


def hz(semitones_from_a4):
    return 440 * 2 ** (semitones_from_a4 / 12)


# C major pentatonic from C5: a sow climbs it one stone at a time.
SCALE = [3, 5, 7, 10, 12, 15, 17, 19, 22, 24]


def build(out):
    for i, s in enumerate(SCALE):
        save(f'{out}/note{i}.wav', pluck(hz(s), 0.45), 0.55)

    # A stone reaching a store: the tine plus a small bell an octave up.
    save(f'{out}/store.wav',
         mix(0.8, (0, pluck(hz(15), 0.5), 0.7), (0.01, bell(hz(27), 0.8, 0.3), 0.4)),
         0.6)

    # Lifting a handful: a short rising breath.
    x = t(0.22)
    sweep = np.sin(2 * np.pi * np.cumsum(300 + 900 * x / 0.22) / SR)
    save(f'{out}/pickup.wav',
         noise(0.22, 600, 3500) * np.sin(np.pi * x / 0.22) ** 2 * 0.8
         + sweep * np.sin(np.pi * x / 0.22) ** 2 * 0.15, 0.35)

    # Capture: a quick run of tines swirling upward into a bell.
    run = [(0.05 * i, pluck(hz(s), 0.3, 0.09), 0.6)
           for i, s in enumerate([7, 10, 12, 15, 19])]
    save(f'{out}/capture.wav', mix(0.95, *run, (0.27, bell(hz(24), 0.65, 0.3), 0.8)), 0.7)

    # Extra turn: three bells rising.
    save(f'{out}/extra.wav',
         mix(1.1, (0, bell(hz(12), 0.9), 0.8), (0.1, bell(hz(17), 0.9), 0.8),
             (0.2, bell(hz(24), 0.9), 0.9)), 0.7)

    # The tally ticking up.
    save(f'{out}/tally.wav', pluck(hz(27), 0.15, 0.04, 0.4), 0.35)

    # A strike leaving: a rising whoosh.
    x = t(0.5)
    shape = np.sin(np.pi * (x / 0.5) ** 0.7) ** 2
    save(f'{out}/cast.wav',
         noise(0.5, 400, 5000) * shape
         + 0.3 * np.sin(2 * np.pi * np.cumsum(200 + 1400 * (x / 0.5) ** 2) / SR) * shape,
         0.55)

    # A strike landing: a soft low thump with a little sparkle.
    x = t(0.5)
    thump = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-x / 0.08) + 45) / SR) * env(0.5, 0.002, 0.12)
    save(f'{out}/hit.wav',
         mix(0.6, (0, thump, 1.0), (0, noise(0.3, 200, 2500) * env(0.3, 0.001, 0.05), 0.4),
             (0.03, bell(hz(19), 0.5, 0.15), 0.18)), 0.8)

    # Sweep: wind chimes drifting home.
    chimes = [(0.07 * i + 0.02 * rng.random(), bell(hz(s), 0.8, 0.25), 0.5)
              for i, s in enumerate([24, 19, 22, 15, 17, 12, 15, 10, 12, 7])]
    save(f'{out}/sweep.wav', mix(1.5, *chimes), 0.6)

    # Refill: stones tumbling back into the pits.
    taps = [(0.035 * i + 0.02 * rng.random(),
             pluck(hz(rng.choice(SCALE[:6]) - 12), 0.2, 0.05, 0.5), 0.3 + 0.4 * rng.random())
            for i in range(22)]
    save(f'{out}/refill.wav', mix(1.1, *taps), 0.55)

    # The storm growing: a far-off roll of thunder.
    x = t(2.2)
    roll = noise(2.2, 60, 700) * (np.exp(-x / 0.7) + 0.5 * np.exp(-((x - 0.6) / 0.25) ** 2))
    save(f'{out}/thunder.wav', roll * np.minimum(x / 0.05, 1), 0.75)

    # A spell: a shimmer of detuned bells.
    shim = [(0.03 * i, bell(hz(s) * (1 + 0.004 * (i % 2)), 0.9, 0.3), 0.5)
            for i, s in enumerate([12, 19, 24, 31, 36])]
    x = t(1.1)
    save(f'{out}/spell.wav',
         mix(1.1, *shim, (0, noise(1.1, 3000, 9000) * np.exp(-x / 0.25), 0.12)), 0.65)

    # Winning a duel: a small fanfare.
    fan = [(0.0, 3), (0.14, 7), (0.28, 10), (0.42, 15)]
    save(f'{out}/win.wav',
         mix(2.0, *[(s, bell(hz(n), 1.4, 0.5), 0.7) for s, n in fan],
             (0.42, bell(hz(3), 1.5, 0.6), 0.5), (0.42, bell(hz(10), 1.5, 0.6), 0.5)), 0.7)

    # Losing one: three notes falling.
    save(f'{out}/lose.wav',
         mix(1.8, (0, bell(hz(3), 1.2, 0.45), 0.7), (0.25, bell(hz(0), 1.2, 0.45), 0.7),
             (0.5, bell(hz(-4), 1.3, 0.6), 0.8)), 0.6)

    # Buttons, coins, boons.
    save(f'{out}/tap.wav', pluck(hz(10), 0.12, 0.03, 0.3), 0.3)
    save(f'{out}/coin.wav',
         mix(0.5, (0, bell(hz(31), 0.4, 0.12), 0.8), (0.07, bell(hz(36), 0.4, 0.15), 0.9)), 0.5)
    save(f'{out}/boon.wav',
         mix(1.6, (0, bell(hz(3), 1.5, 0.6), 0.6), (0.03, bell(hz(7), 1.5, 0.6), 0.6),
             (0.06, bell(hz(10), 1.5, 0.6), 0.6), (0.09, bell(hz(15), 1.5, 0.6), 0.7)), 0.6)


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else 'assets/audio')
