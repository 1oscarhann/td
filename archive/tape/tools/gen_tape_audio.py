#!/usr/bin/env python3
"""THE TAPE's synthesised sounds: only what no recording covers. The tape
itself breaking up, his shoes scuffing, his nails on the concrete, the room
tone, and the grind under his coat being dragged (tools/cut_tape_audio.py
layers that one under the real thing). Everything else on the tape is a
recording: his breathing, feet, the door, the fall, the Thing (cut_tape_audio.py
and the game's own creature recordings).

numpy, no samples, mono 22050 Hz, written as audio/tape/<name>.ogg.
Deterministic: the same files every run. Run this, then cut_tape_audio.py:

    python3 tools/gen_tape_audio.py && python3 tools/cut_tape_audio.py

They're written LOUD (peak 0.95): the levels, the clipping and the
band-limiting are the camcorder mic's job (AudioDirector's TapeMic bus).
"""
import os
import subprocess
import sys
import tempfile
import wave
import zlib

import numpy as np

SR = 22050
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "tape"))


# ------------------------------------------------------------------ helpers

def rng_for(name, i=0):
    return np.random.default_rng(zlib.crc32(("%s:%d" % (name, i)).encode()))


def nlen(sec):
    return int(round(sec * SR))


def tt(n):
    return np.arange(n) / SR


def spec_filter(x, resp):
    """Filter x by a zero-phase response resp(freqs) (FFT, padded: no wrap)."""
    n = len(x)
    big = 1 << int(np.ceil(np.log2(max(n, 2) * 2)))
    f = np.fft.rfftfreq(big, 1.0 / SR)
    return np.fft.irfft(np.fft.rfft(x, big) * resp(f), big)[:n]


def r_band(lo, hi, o=2):
    def r(f):
        f = np.maximum(f, 1e-3)
        g = np.ones_like(f)
        if lo:
            g = g / np.sqrt(1.0 + (lo / f) ** (2 * o))
        if hi:
            g = g / np.sqrt(1.0 + (f / hi) ** (2 * o))
        return g
    return r


def bp(x, lo, hi, o=2):
    return spec_filter(x, r_band(lo, hi, o))


def lp(x, hi, o=2):
    return spec_filter(x, r_band(0, hi, o))


def hp(x, lo, o=2):
    return spec_filter(x, r_band(lo, 0, o))


def peaks(fs, floor=0.0, tilt=0.0):
    """A spectral shape: resonant peaks [(f0, bandwidth, gain)] over a floor,
    tilted (dB/octave above 1 kHz, negative = darker)."""
    def r(f):
        g = np.full_like(f, floor, dtype=float)
        for f0, bw, a in fs:
            g = g + a / (1.0 + ((f - f0) / (bw * 0.5)) ** 2)
        if tilt:
            g = g * np.where(f > 1000.0, (np.maximum(f, 1.0) / 1000.0) ** (tilt / 6.02), 1.0)
        return g
    return r


def expdec(n, tau, delay=0.0, attack=0.0):
    t = tt(n) - delay
    e = np.where(t >= 0.0, np.exp(-np.maximum(t, 0.0) / tau), 0.0)
    if attack > 0.0:
        e = e * np.clip(t / attack, 0.0, 1.0)
    return e


def modal(n, modes, rng, delay=0.0, drop=0.0):
    """Decaying sines [(freq, tau, amp)] from `delay`; `drop` bends them down
    a little at the start (a hit's pitch sag)."""
    t = tt(n) - delay
    m = t >= 0.0
    tm = t[m]
    y = np.zeros(n)
    for f, tau, a in modes:
        ph = rng.uniform(0.0, 2.0 * np.pi)
        fi = f * (1.0 + drop * np.exp(-tm / 0.02))
        y[m] += a * np.sin(2.0 * np.pi * np.cumsum(fi) / SR + ph) * np.exp(-tm / tau)
    return y


def place(dst, src, at, gain=1.0):
    i = int(round(at * SR))
    if i < 0 or i >= len(dst):
        return
    k = min(len(src), len(dst) - i)
    dst[i:i + k] += src[:k] * gain


def wobble(n, rate, rng, depth):
    """1 + depth * smooth random wander at about `rate` Hz (raggedness)."""
    w = lp(rng.standard_normal(n), rate, 1)
    w /= max(np.max(np.abs(w)), 1e-9)
    return np.maximum(1.0 + depth * w, 0.0)


def grit(n, rate, rng, lo=2000.0, hi=7000.0):
    """Sparse random ticks: grit under a sole, chips of something."""
    imp = np.zeros(n)
    k = rng.poisson(rate * n / SR)
    imp[rng.integers(0, n, k)] += rng.uniform(-1.0, 1.0, k)
    return bp(imp, lo, hi)


def stickslip(n, rng, lo_hz, hi_hz, sharp=0.25):
    """A friction pulse train (stick, slip, stick): sharp attacks, rates
    wandering between lo_hz and hi_hz."""
    out = np.zeros(n)
    i = 0
    while i < n:
        per = max(int(SR / rng.uniform(lo_hz, hi_hz)), 2)
        k = min(per, n - i)
        out[i:i + k] = np.exp(-np.arange(k) / (per * sharp)) * rng.uniform(0.35, 1.0)
        i += per
    return out


def room_ir(rt60, dur, rng, bright=1.0):
    """A concrete corridor: a few hard early reflections, then a tail whose
    highs die first."""
    n = nlen(dur)
    t = tt(n)
    lo = lp(rng.standard_normal(n), 1400.0) * np.exp(-6.91 * t / rt60)
    hi = hp(rng.standard_normal(n), 1400.0) * np.exp(-6.91 * t / (rt60 * 0.4)) * bright
    ir = lo + hi
    ir[:nlen(0.006)] = 0.0
    for d in rng.uniform(0.006, 0.04, 7):
        ir[int(d * SR)] += rng.uniform(0.5, 1.2) * rng.choice([-1.0, 1.0]) * np.exp(-d / 0.05)
    return ir / np.sqrt(np.sum(ir ** 2))


def reverb(x, rt60, wet, rng, bright=1.0):
    """x + its corridor (x must already have room for the tail)."""
    ir = room_ir(rt60, rt60 * 1.1, rng, bright)
    big = 1 << int(np.ceil(np.log2(len(x) + len(ir))))
    y = np.fft.irfft(np.fft.rfft(x, big) * np.fft.rfft(ir, big), big)[:len(x)]
    ex = np.sqrt(np.mean(x ** 2))
    ey = max(np.sqrt(np.mean(y ** 2)), 1e-9)
    return x + wet * y * ex / ey


def normalize(x, peak=0.95):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def fade(x, a=0.002, r=0.01):
    n = len(x)
    e = np.ones(n)
    ka, kr = nlen(a), nlen(r)
    if ka:
        e[:ka] = np.linspace(0.0, 1.0, ka)
    if kr:
        e[-kr:] = np.minimum(e[-kr:], np.linspace(1.0, 0.0, kr))
    return x * e


# ------------------------------------------------------------- his feet


def scuff(i):
    """A shoe dragged / a stumble: grit, friction, a heel catching."""
    rng = rng_for("scuff", i)
    d = rng.uniform(0.28, 0.5)
    n = nlen(d + 0.5)
    t = tt(n)
    e = np.clip(t / 0.015, 0, 1) * np.clip((d - t) / 0.06, 0, 1) * (1.0 - 0.4 * t / d)
    x = bp(rng.standard_normal(n), 500, 6000) * stickslip(n, rng, 40, 95) * e * 0.8
    x += grit(n, 900, rng, 1800, 7000) * e * 1.5
    x += bp(rng.standard_normal(n), 80, 400) * expdec(n, 0.05, 0.0, 0.004) * 0.7
    x += bp(rng.standard_normal(n), 700, 5000) * expdec(n, 0.006, d - 0.01) * 0.7
    x += modal(n, [(rng.uniform(70, 100), 0.05, 0.6)], rng, d - 0.01, 0.2)
    return normalize(fade(reverb(x, 0.8, 0.22, rng), 0.0, 0.05))


# ------------------------------------------------------------- the camera


def glitch(i):
    """The tape itself breaking up: head-switch buzz, garble, the track
    dropping in and out."""
    rng = rng_for("glitch", i)
    d = 0.55 if i == 0 else 0.4
    n = nlen(d)
    t = tt(n)
    buzz = np.sign(np.sin(2 * np.pi * 59.94 * t)) * 0.5 + np.sign(np.sin(2 * np.pi * 15734.0 / 64.0 * t)) * 0.2
    x = bp(buzz + rng.standard_normal(n) * 0.8, 200, 5500)
    gate = np.zeros(n)
    i0 = 0
    while i0 < n:
        k = nlen(rng.uniform(0.015, 0.06))
        gate[i0:i0 + k] = rng.choice([0.0, 0.4, 1.0], p=[0.25, 0.35, 0.4])
        i0 += k
    gate = lp(gate, 300, 1)
    warble = np.sin(2 * np.pi * np.cumsum(400 + 300 * np.sin(2 * np.pi * 7 * t)) / SR)
    x = x * gate + warble * 0.25 * gate
    return normalize(fade(x * np.clip((d - t) / 0.1, 0, 1), 0.002, 0.02))


def room():
    """Room tone, 3 s, loops: a dead basement (a low rumble far off, the
    building) and the camcorder's own transport motor whining under it."""
    rng = rng_for("room")
    n = nlen(3.0)
    t = tt(n)
    spec = (rng.standard_normal(n // 2 + 1) + 1j * rng.standard_normal(n // 2 + 1))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    shape = 1.0 / (1.0 + (f / 180.0) ** 2) + 0.02 / (1.0 + (f / 2500.0) ** 2)
    shape[f < 40] = 0
    rumble = np.fft.irfft(spec * shape, n)
    rumble /= np.max(np.abs(rumble))
    motor = np.zeros(n)
    for k, a in [(3300, 0.5), (6600, 0.18), (1650, 0.22)]:     # whole cycles in 3 s
        fq = k / 3.0
        motor += a * np.sin(2 * np.pi * fq * t + 0.3 * np.sin(2 * np.pi * (21 / 3.0) * t))
    x = rumble * 0.8 + motor * 0.12
    return normalize(x, 0.9)


# ------------------------------------------------------------- him going down


def drag(i):
    """Him dragged back over the concrete, one yank: his clothes and body
    grinding, the jerk at the start."""
    rng = rng_for("drag", i)
    d = [0.3, 0.45, 0.4][i]
    n = nlen(d + 0.45)
    t = tt(n)
    e = np.clip(t / 0.03, 0, 1) * np.clip((d - t) / 0.08, 0, 1)
    x = bp(rng.standard_normal(n), 200, 3500) * stickslip(n, rng, 15, 50, 0.4) * e * 1.2
    x += bp(rng.standard_normal(n), 120, 900) * e * 0.5
    x += grit(n, 700, rng, 1500, 6000) * e * 1.3
    x += lp(rng.standard_normal(n), 400) * expdec(n, 0.04, 0.0, 0.002) * 1.0
    return normalize(fade(reverb(x, 1.1, 0.28, rng), 0.0, 0.1))


def nails(i):
    """His fingernails dragged over the concrete by the camera: a thin,
    juddering scratch."""
    rng = rng_for("nails", i)
    d = rng.uniform(0.3, 0.45)
    n = nlen(d + 0.1)
    t = tt(n)
    e = np.clip(t / 0.01, 0, 1) * np.clip((d - t) / 0.04, 0, 1)
    ss = stickslip(n, rng, 80, 190, 0.15)
    x = spec_filter(ss - np.mean(ss), peaks([(rng.uniform(2800, 3300), 300, 1.0), (rng.uniform(4000, 4600), 400, 0.7)], 0.05))
    x = x * e * 1.3
    x += bp(rng.standard_normal(n), 2000, 7000) * stickslip(n, rng, 20, 45, 0.3) * e * 0.5
    x += grit(n, 800, rng, 2500, 7500) * e
    return normalize(fade(x, 0.001, 0.02))


# ------------------------------------------------------------- write

def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        tmp = f.name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "6",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", dst], check=True)
    os.unlink(tmp)
    return dst


def main():
    out = []
    for name, count, fn in [("scuff", 4, scuff), ("glitch", 2, glitch), ("nails", 3, nails)]:
        for i in range(count):
            out.append(write("%s_%d" % (name, i), fn(i)))
    out.append(write("room", room()))
    print("wrote %d files to %s" % (len(out), OUT))

if __name__ == "__main__":
    sys.exit(main())
