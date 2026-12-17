"""Synthesizes the game sounds (no samples, no licences).

    python tools/make_audio.py            # -> assets/audio/*.ogg

Tiles sound like thick acrylic blocks on felt: a short filtered clack with a low "thock". A tile that reaches
its home cell rings a soft kalimba note; the notes climb a major pentatonic scale as more tiles are in place.
The solve jingle is a bell arpeggio with a shimmer tail. Music comes from Suno (assets/music/).
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "assets", "audio")
rng = np.random.default_rng(15)
MAJOR_PENTA = [0, 2, 4, 7, 9]


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12.0)


def penta(i, base=67):  # G4
    return base + 12 * (i // 5) + MAJOR_PENTA[i % 5]


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(t, a, d):
    e = np.minimum(t / max(a, 1e-4), 1.0)
    return e * np.exp(-np.maximum(t - a, 0) / d)


def band(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def lowpass(x, f, order=2):
    b, a = butter(order, f / (SR / 2), btype="low")
    return lfilter(b, a, x)


def comb(x, delay, g):
    a = np.zeros(delay + 1)
    a[0] = 1.0
    a[-1] = -g
    return lfilter([1.0], a, x)


def allpass(x, delay, g):
    b = np.zeros(delay + 1)
    b[0] = -g
    b[-1] = 1.0
    a = np.zeros(delay + 1)
    a[0] = 1.0
    a[-1] = -g
    return lfilter(b, a, x)


def reverb(x, wet=0.25, size=1.0):
    out = []
    for side, combs in enumerate(([1557, 1617, 1491, 1422], [1277, 1356, 1188, 1116])):
        y = sum(comb(x, int(d * size), 0.8) for d in combs) * 0.25
        for d in (225, 556, 441):
            y = allpass(y, d + side * 7, 0.5)
        out.append(y)
    return np.stack(out, axis=1) * wet + np.stack([x, x], axis=1) * (1 - wet)


def normalize(st, peak=0.89):
    return st * (peak / (np.max(np.abs(st)) + 1e-9))


def fade_out(st, secs):
    n = int(secs * SR)
    if n > 0:
        st[-n:] *= np.linspace(1, 0, n)[:, None] if st.ndim == 2 else np.linspace(1, 0, n)
    return st


def pad_to(x, n):
    return np.pad(x, (0, max(0, n - len(x))))[:n]


def save(st, name, q=4):
    if st.ndim == 1:
        st = np.stack([st, st], axis=1)
    st = np.clip(st, -1, 1)
    path = os.path.join(AUDIO, name + ".ogg")
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "x.wav")
        wavfile.write(wav, SR, (st * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(q), path],
                       check=True)
    print("wrote", name, f"{os.path.getsize(path) // 1024} KB")


# ---------------------------------------------------------------- voices

def clack(pitch=1.0, weight=1.0, dur=0.22):
    """Acrylic block sliding on felt and stopping: soft swish, a click and a low thock."""
    t = t_axis(dur)
    swish = band(rng.normal(0, 1, len(t)), 600, 3000) * env_ad(t, 0.035, 0.03) * 0.25
    n = int(0.006 * SR)
    click = np.zeros_like(t)
    click_start = int(0.045 * SR)
    burst = band(rng.normal(0, 1, n * 3), 1800 * pitch, 6500, 2) * np.exp(-np.arange(n * 3) / (n * 0.6))
    click[click_start:click_start + len(burst)] += burst * 0.9
    tt = np.maximum(t - 0.045, 0)
    body = np.sin(2 * np.pi * 190 * pitch * tt) * np.exp(-tt / 0.035) * (t > 0.045) * 0.7 * weight
    body += np.sin(2 * np.pi * 420 * pitch * tt) * np.exp(-tt / 0.02) * (t > 0.045) * 0.25
    y = swish + click + body
    return normalize(reverb(y, 0.12, 0.6), 0.6)


def kalimba(f, dur=1.2, bright=1.0):
    t = t_axis(dur)
    y = np.sin(2 * np.pi * f * t) * env_ad(t, 0.002, 0.5)
    y += 0.35 * bright * np.sin(2 * np.pi * f * 2.0 * t) * env_ad(t, 0.002, 0.18)
    y += 0.18 * bright * np.sin(2 * np.pi * f * 5.4 * t) * env_ad(t, 0.001, 0.06)
    y += 0.08 * np.sin(2 * np.pi * f * 0.5 * t) * env_ad(t, 0.004, 0.25)
    return y


def bell(f, dur, bright=1.0, decay=1.0):
    t = t_axis(dur)
    parts = [(1.0, 1.0, 1.0), (2.0, 0.5, 0.7), (3.0, 0.22 * bright, 0.45), (4.16, 0.16 * bright, 0.3),
             (5.43, 0.1 * bright, 0.2), (6.79, 0.06 * bright, 0.14)]
    y = np.zeros_like(t)
    for ratio, amp, dk in parts:
        fr = f * ratio
        if fr < SR * 0.45:
            y += amp * np.sin(2 * np.pi * fr * t + rng.uniform(0, 6.28)) * env_ad(t, 0.002, dk * decay)
    return y


def glints(dur, count, lo=2500, hi=6000, amp=0.12):
    t = t_axis(dur)
    y = np.zeros_like(t)
    for _ in range(count):
        s = rng.uniform(0, dur * 0.7)
        f = rng.uniform(lo, hi)
        i = int(s * SR)
        tt = t[: len(t) - i]
        y[i:] += amp * np.sin(2 * np.pi * f * tt) * env_ad(tt, 0.002, rng.uniform(0.05, 0.18))
    return y


def whoosh(dur=0.45, lo=300, hi=2600, up=True):
    t = t_axis(dur)
    nse = rng.normal(0, 1, len(t))
    out = np.zeros_like(t)
    steps = 24
    seg = len(t) // steps
    for k in range(steps):
        x = k / (steps - 1)
        f = lo + (hi - lo) * (x if up else 1 - x)
        part = band(nse, max(80, f * 0.7), min(SR * 0.45, f * 1.4))
        w = np.exp(-((np.arange(len(t)) - (k + 0.5) * seg) / (seg * 1.2)) ** 2)
        out += part * w
    return out * np.sin(np.pi * np.minimum(t / dur, 1)) ** 1.5


# ---------------------------------------------------------------- sounds

def main():
    os.makedirs(AUDIO, exist_ok=True)
    save(clack(1.0), "slide")
    save(clack(1.12, 0.9), "slide2")
    save(clack(0.9, 1.1), "slide3")

    t = t_axis(0.2)
    y = np.sin(2 * np.pi * 120 * t) * env_ad(t, 0.002, 0.05) + band(rng.normal(0, 1, len(t)), 200, 900) * env_ad(t, 0.001, 0.02) * 0.4
    save(normalize(reverb(y, 0.1), 0.55), "bump")

    for i in range(12):
        f = hz(penta(i))
        y = kalimba(f, 1.4, 1.0 + i * 0.04)
        save(normalize(fade_out(reverb(y, 0.28), 0.1), 0.62), f"home_{i + 1:02d}", q=3)

    # the missing tile lifts off: airy rise + glassy ting
    y = whoosh(0.6, 400, 2400, True) * 0.5
    y = pad_to(y, int(0.9 * SR))
    ting = bell(hz(88), 0.9, 1.2, 0.5) * 0.35
    y += pad_to(np.concatenate([np.zeros(int(0.35 * SR)), ting]), len(y))
    save(normalize(fade_out(reverb(y, 0.3), 0.15), 0.6), "lift")

    # the last tile drops home: thock + chord
    t = t_axis(1.6)
    y = np.sin(2 * np.pi * 95 * t) * env_ad(t, 0.002, 0.08) * 1.0
    y += band(rng.normal(0, 1, len(t)), 1500, 6000) * env_ad(t, 0.001, 0.01) * 0.5
    for m in (67, 74, 79):
        y += bell(hz(m), 1.6, 1.0, 0.7) * 0.22
    save(normalize(fade_out(reverb(y, 0.32), 0.2), 0.8), "drop")

    # shuffle: a rattle of clacks
    total = int(1.3 * SR)
    y = np.zeros((total, 2))
    tpos = 0.0
    k = 0
    while tpos < 1.05:
        c = clack(rng.uniform(0.85, 1.25), rng.uniform(0.5, 1.0), 0.2)
        i = int(tpos * SR)
        c = c[: total - i]
        y[i:i + len(c)] += c * rng.uniform(0.35, 0.7)
        tpos += rng.uniform(0.035, 0.075)
        k += 1
    save(normalize(fade_out(y, 0.15), 0.6), "shuffle")

    # solve jingle: rising bell arpeggio over a warm chord + shimmer
    dur = 3.2
    t = t_axis(dur)
    y = np.zeros_like(t)
    notes = [67, 71, 74, 79, 83, 86, 91]
    for j, m in enumerate(notes):
        s = int(j * 0.085 * SR)
        b = bell(hz(m), dur - j * 0.085, 1.2, 0.9) * (0.5 if j < len(notes) - 1 else 0.7)
        y[s:s + len(b)] += b[: len(y) - s]
    for m in (55, 59, 62, 67):
        y += 0.12 * np.sin(2 * np.pi * hz(m) * t) * env_ad(t, 0.25, 1.4)
    y += glints(dur, 40, 3000, 7500, 0.05)
    save(normalize(fade_out(reverb(y, 0.38, 1.2), 0.4), 0.86), "solve")

    # star: bright ding (played three times with rising pitch)
    y = bell(hz(84), 1.1, 1.5, 0.55)
    y = y + pad_to(glints(0.6, 6, 4000, 8000, 0.08), len(y))
    save(normalize(fade_out(reverb(y, 0.3), 0.1), 0.7), "star")

    # record fanfare
    dur = 2.4
    t = t_axis(dur)
    y = np.zeros_like(t)
    for j, (m, at) in enumerate([(72, 0.0), (76, 0.12), (79, 0.24), (84, 0.42)]):
        s = int(at * SR)
        b = bell(hz(m), dur - at, 1.4, 1.0) * (0.6 if j < 3 else 0.9)
        b += 0.25 * kalimba(hz(m - 12), dur - at)
        y[s:s + len(b)] += b[: len(y) - s]
    y += glints(dur, 30, 3500, 8000, 0.05)
    save(normalize(fade_out(reverb(y, 0.35, 1.1), 0.3), 0.85), "record")

    save(normalize(reverb(whoosh(0.42, 350, 2200, True), 0.2), 0.45), "whoosh")
    y = whoosh(0.55, 900, 3800, True) * 0.4 + pad_to(glints(0.55, 8, 3000, 7000, 0.1), int(0.55 * SR))
    save(normalize(reverb(y, 0.35), 0.45), "peek")
    y = glints(0.7, 14, 3500, 8500, 0.12)
    save(normalize(fade_out(reverb(y, 0.4), 0.15), 0.5), "sparkle")


if __name__ == "__main__":
    main()
