#!/usr/bin/env python3
"""THE TAPE's own sounds: the filmer (his feet, his breathing, the camera in
his hand, the door, the fall) and the few Thing sounds the game has no
recording for (its hands slammed down by the lens, its jaw). Everything else
the Thing does on the tape is the game's own creature recordings.

All synthesised here (numpy; no samples), mono 22050 Hz, written as
audio/tape/<name>.ogg. Deterministic: the same files every run.

    python3 tools/gen_tape_audio.py          (then let Godot import them)

They're written dry-ish and LOUD (peak 0.95): the levels, the clipping and the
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


def tremble(n, hz, depth, rng):
    """A shaky amplitude: a tremor at ~hz, a little irregular."""
    t = tt(n)
    ph = np.cumsum(hz * wobble(n, 2.0, rng, 0.25)) / SR
    return 1.0 - depth * (0.5 + 0.5 * np.sin(2.0 * np.pi * ph + rng.uniform(0, 6.28)))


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


def stft_shape(x, shape, win=512, hop=128):
    """Filter x with a response that changes over time: shape(times (F,1),
    freqs (1,B)) -> gain (F,B). Hann windows, overlap-add."""
    n = len(x)
    pad = np.concatenate([np.zeros(win), x, np.zeros(win)])
    w = np.hanning(win + 1)[:-1]
    nf = (len(pad) - win) // hop + 1
    idx = np.arange(win)[None, :] + hop * np.arange(nf)[:, None]
    spec = np.fft.rfft(pad[idx] * w, axis=1)
    freqs = np.fft.rfftfreq(win, 1.0 / SR)
    times = (hop * np.arange(nf) + win / 2 - win) / SR
    spec = spec * shape(times[:, None], freqs[None, :])
    frames = np.fft.irfft(spec, win, axis=1) * w
    out = np.zeros(len(pad))
    norm = np.zeros(len(pad))
    np.add.at(out, idx, frames)
    np.add.at(norm, idx, np.broadcast_to(w * w, frames.shape))
    out /= np.maximum(norm, 1e-3)
    return out[win:win + n]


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


# ------------------------------------------------------------- his breathing
# Noise through a mouth: a few broad resonances that slide a little. In is
# brighter (and in a panic, a thin whistle of a tight throat), out duller with
# a huff at the front. Ragged: the level wanders, sometimes it catches. No
# voice in any of it (a breath of creak at most): no words, no screams.

MOUTH_OUT = [(650, 320, 1.0), (1250, 420, 0.7), (2550, 650, 0.38), (3900, 1800, 0.16)]
MOUTH_IN = [(900, 420, 0.55), (1700, 520, 0.8), (2900, 750, 0.7), (4300, 1600, 0.45)]
NOSE = [(280, 130, 0.45), (1050, 320, 0.22), (2450, 520, 0.6), (3500, 900, 0.42)]
TEETH = [(1200, 500, 0.25), (3700, 1500, 1.0), (5600, 2000, 0.6)]


def _breath(dur, shape_peaks, rng, env, floor=0.08, tilt=-2.0, slide=0.06, stridor=None):
    """A breath: shaped noise, `env` (n,) its level. `stridor` = (f0, f1, bw,
    gain): a narrow whistle gliding f0 -> f1."""
    n = nlen(dur)
    sl = rng.uniform(-slide, slide)
    base = peaks(shape_peaks, floor, tilt)

    def shape(times, f):
        u = np.clip(times / dur, 0.0, 1.0)
        g = base(f / (1.0 + sl * u))
        if stridor is not None:
            f0, f1, bw, a = stridor
            fs = f0 + (f1 - f0) * u
            g = g + a / (1.0 + ((f - fs) / (bw * 0.5)) ** 2)
        return g * r_band(150, 6500, 2)(f)

    return stft_shape(rng.standard_normal(n), shape) * env


def _env_in(n, rng, attack, release, rag):
    t = tt(n)
    d = n / SR
    e = np.clip(t / attack, 0, 1) * np.clip((d - t) / release, 0, 1)
    e = e ** 0.8 * (0.85 + 0.3 * t / d)
    return e * wobble(n, 14.0, rng, rag)


def _env_out(n, rng, rag, huff=0.5):
    t = tt(n)
    d = n / SR
    e = np.clip(t / 0.012, 0, 1) * (1.0 - t / d) ** 0.7
    e = e * (1.0 + huff * np.exp(-t / 0.05))
    return e * wobble(n, 12.0, rng, rag)


def _fry(n, rng, hz, amp, start=0.4):
    """A little glottal creak at the tail of a breath (not a voice)."""
    imp = np.zeros(n)
    i = int(n * start)
    while i < n:
        imp[i] = rng.uniform(0.6, 1.0)
        i += max(int(SR / (hz * rng.uniform(0.8, 1.25))), 1)
    return spec_filter(imp, peaks(MOUTH_OUT, 0.02)) * amp


def pant_in(i):
    rng = rng_for("pant_in", i)
    d = rng.uniform(0.2, 0.34)
    n = nlen(d)
    st = (rng.uniform(1500, 2100), rng.uniform(1900, 2600), rng.uniform(70, 140), rng.uniform(0.6, 1.8))
    x = _breath(d, MOUTH_IN, rng, _env_in(n, rng, rng.uniform(0.03, 0.06), 0.04, 0.4), 0.12, -1.0, 0.08, st)
    if i % 3 == 2:      # a catch in the middle of it (a hitch)
        c = rng.uniform(0.35, 0.6) * d
        x *= 1.0 - 0.85 * np.exp(-((tt(n) - c) / 0.018) ** 2)
    return normalize(fade(x))


def pant_out(i):
    rng = rng_for("pant_out", i)
    d = rng.uniform(0.24, 0.42)
    n = nlen(d)
    x = _breath(d, MOUTH_OUT, rng, _env_out(n, rng, 0.35, rng.uniform(0.4, 0.9)), 0.07, -2.5, 0.06)
    if i % 2 == 0:      # the huff hits the mic: a wind thump
        x += lp(rng.standard_normal(n), 260.0, 2) * expdec(n, 0.05, 0.0, 0.006) * rng.uniform(1.2, 2.2)
    if i in (1, 4):
        x += _fry(n, rng, rng.uniform(55, 80), 0.1)
    return normalize(fade(x))


def nerv_in(i):
    rng = rng_for("nerv_in", i)
    d = rng.uniform(0.55, 0.8)
    n = nlen(d)
    e = _env_in(n, rng, 0.14, 0.1, 0.2) * tremble(n, rng.uniform(6.5, 9.0), 0.3, rng)
    mix = NOSE if i % 2 == 0 else [(a, b, c * 0.7) for a, b, c in NOSE] + [(f, bw, g * 0.5) for f, bw, g in MOUTH_IN]
    return normalize(fade(_breath(d, mix, rng, e, 0.06, -1.5, 0.05), 0.02, 0.03))


def nerv_out(i):
    rng = rng_for("nerv_out", i)
    d = rng.uniform(0.75, 1.05)
    n = nlen(d)
    t = tt(n)
    e = np.clip(t / 0.04, 0, 1) * (1.0 - t / d) ** 0.9 * tremble(n, rng.uniform(5.5, 8.0), 0.5, rng)
    return normalize(fade(_breath(d, MOUTH_OUT, rng, e * wobble(n, 9.0, rng, 0.15), 0.06, -3.0, 0.05), 0.01, 0.04))


def gasp(i):
    """A sharp, scared in: hard attack, a tight throat, cut off by a catch."""
    rng = rng_for("gasp", i)
    d = rng.uniform(0.34, 0.5)
    n = nlen(d)
    t = tt(n)
    e = np.clip(t / 0.018, 0, 1) * (0.55 + 0.45 * np.exp(-t / 0.09)) * np.clip((d - t) / 0.025, 0, 1)
    st = (rng.uniform(1300, 1700), rng.uniform(2000, 2500), rng.uniform(90, 160), rng.uniform(2.0, 3.2))
    x = _breath(d, MOUTH_IN, rng, e * wobble(n, 18.0, rng, 0.25), 0.15, 0.0, 0.1, st)
    click = modal(n, [(rng.uniform(280, 420), 0.006, 0.35)], rng, d - 0.012)
    return normalize(fade(x + click * np.max(np.abs(x))))


def catch(i):
    """A hitch: a tiny involuntary in, stopped dead."""
    rng = rng_for("catch", i)
    d = rng.uniform(0.1, 0.16)
    n = nlen(d)
    t = tt(n)
    e = np.clip(t / 0.012, 0, 1) * np.clip((d - t) / 0.012, 0, 1)
    st = (rng.uniform(1500, 1900), rng.uniform(1700, 2200), 120, 1.5)
    x = _breath(d, MOUTH_IN, rng, e, 0.1, 0.0, 0.05, st)
    click = modal(n, [(rng.uniform(300, 450), 0.005, 0.3)], rng, d - 0.008)
    return normalize(fade(x + click * np.max(np.abs(x)), 0.001, 0.004))


def leak(i):
    """Holding it: a little air gets out through the nose, shaking."""
    rng = rng_for("leak", i)
    d = rng.uniform(0.3, 0.55)
    n = nlen(d)
    t = tt(n)
    e = np.sin(np.pi * t / d) ** 1.5 * tremble(n, rng.uniform(8.0, 11.0), 0.75, rng)
    return normalize(fade(_breath(d, NOSE, rng, e, 0.04, -1.0, 0.03), 0.02, 0.03))


def release(i):
    """A held breath let go, slowly, through the teeth: it shakes."""
    rng = rng_for("release", i)
    d = rng.uniform(1.1, 1.4)
    n = nlen(d)
    t = tt(n)
    e = np.clip(t / 0.08, 0, 1) * (1.0 - t / d) ** 0.6 * tremble(n, rng.uniform(5.0, 7.0), 0.6, rng)
    a = _breath(d, TEETH, rng, e, 0.05, 0.0, 0.04)
    b = _breath(d, MOUTH_OUT, rng, e, 0.05, -3.0, 0.04)
    return normalize(fade(a * 0.7 + b * 0.5, 0.02, 0.05))


def winded(i):
    """The wind knocked out of him: thin, strangled pulls at the air."""
    rng = rng_for("winded", i)
    d = rng.uniform(0.45, 0.65)
    n = nlen(d)
    t = tt(n)
    pulls = [(0.04, d - 0.06)] if i != 1 else [(0.03, d * 0.4), (d * 0.5, d - 0.05)]
    e = np.zeros(n)
    for a0, a1 in pulls:
        u = np.clip((t - a0) / (a1 - a0), 0, 1)
        e += np.where((t >= a0) & (t <= a1), np.sin(np.pi * u) ** 0.6 * (0.6 + 0.4 * u), 0.0)
    st = (rng.uniform(1000, 1250), rng.uniform(1500, 1800), rng.uniform(60, 90), 4.0)
    x = _breath(d, [(f, bw, g * 0.4) for f, bw, g in MOUTH_IN], rng, e * wobble(n, 22.0, rng, 0.35), 0.05, -1.0, 0.0, st)
    click = modal(n, [(rng.uniform(250, 350), 0.006, 0.4)], rng, 0.02)
    return normalize(fade(x + click * np.max(np.abs(x))))


def strain():
    """Shoving the door shut: air forced out through a tight mouth (no voice)."""
    rng = rng_for("strain")
    d = 0.5
    n = nlen(d)
    t = tt(n)
    e = np.clip(t / 0.02, 0, 1) * (1.0 - t / d) ** 0.5 * (1.0 + 0.8 * np.exp(-t / 0.06))
    e *= 1.0 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * 21.0 * t))
    x = _breath(d, [(1100, 300, 1.0), (2300, 500, 0.7), (3600, 1200, 0.3)], rng, e, 0.06, -1.5, 0.04)
    x += lp(rng.standard_normal(n), 240.0) * expdec(n, 0.06) * 1.6
    x += _fry(n, rng, 70.0, 0.06, 0.2)
    return normalize(fade(x))


# ------------------------------------------------------------- his feet

def run_step(i):
    """A running step, from a camera held at his chest: the heel on concrete,
    his weight coming down, the grit, and the camera itself jolting in his
    hand (the housing knocks, the plastic ticks), his jacket."""
    rng = rng_for("run_step", i)
    n = nlen(0.55)
    w = rng.uniform(0.85, 1.15)
    x = np.zeros(n)
    x += bp(rng.standard_normal(n), 600, 5000) * expdec(n, 0.004 * w) * 1.0
    x += modal(n, [(rng.uniform(65, 95), 0.05, 0.9), (rng.uniform(140, 190), 0.03, 0.5)], rng, 0.002, 0.3)
    x += lp(rng.standard_normal(n), 420) * expdec(n, 0.03, 0.0, 0.002) * 1.1
    sl = rng.uniform(0.008, 0.016)
    x += bp(rng.standard_normal(n), 300, 2200) * expdec(n, 0.02, sl, 0.001) * 0.65
    x += grit(n, 500, rng, 2200, 7000) * expdec(n, 0.04, 0.003) * 1.6
    jolt = rng.uniform(0.01, 0.022)
    x += bp(rng.standard_normal(n), 80, 520) * expdec(n, 0.07, jolt, 0.005) * 1.2
    for k in range(rng.integers(1, 4)):
        x += modal(n, [(rng.uniform(2500, 6000), 0.007, 0.22)], rng, jolt + rng.uniform(0.005, 0.06))
    t = tt(n)
    rust = np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.08)
    x += bp(rng.standard_normal(n), 1500, 6000) * rust * 0.18
    return normalize(fade(reverb(x, 0.8, 0.22, rng), 0.0, 0.05))


def walk_step(i):
    """A slow, careful step: the sole rolling on gritty concrete."""
    rng = rng_for("walk_step", i)
    n = nlen(0.5)
    t = tt(n)
    x = np.zeros(n)
    x += bp(rng.standard_normal(n), 800, 4000) * expdec(n, 0.004) * 0.5
    x += modal(n, [(rng.uniform(70, 100), 0.04, 0.35)], rng, 0.002, 0.2)
    sc = np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.07)
    x += bp(rng.standard_normal(n), 600, 4200) * sc * 0.4
    x += grit(n, 350, rng, 2000, 6500) * np.exp(-t / 0.09) * 0.9
    x += bp(rng.standard_normal(n), 90, 400) * expdec(n, 0.05, 0.012, 0.01) * 0.35
    return normalize(fade(reverb(x, 0.8, 0.25, rng), 0.0, 0.05))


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

def handle(i):
    """The camera in a sweating hand: the grip shifting, a thumb over the mic,
    the housing creaking."""
    rng = rng_for("handle", i)
    d = rng.uniform(0.3, 0.6)
    n = nlen(d + 0.05)
    t = tt(n)
    e = np.zeros(n)
    for k in range(rng.integers(2, 5)):
        c = rng.uniform(0.02, d - 0.05)
        e += np.exp(-((t - c) / rng.uniform(0.02, 0.06)) ** 2) * rng.uniform(0.5, 1.0)
    x = bp(rng.standard_normal(n), 60, 600) * e * 1.4
    x += bp(rng.standard_normal(n), 800, 3200) * e * stickslip(n, rng, 20, 60, 0.5) * 0.35
    cr = grit(n, 220, rng, 1500, 5000) * np.clip(e, 0, 1)
    x += cr * 1.2
    return normalize(fade(x, 0.005, 0.03))


def cam_hit():
    """The camera hitting the concrete: the loudest thing on the tape. The
    shock through the housing into the mic (it overloads), the plastic
    cracking, the tape transport rattling inside; it bounces once, skids."""
    rng = rng_for("cam_hit")
    n = nlen(1.1)
    t = tt(n)
    x = np.zeros(n)

    def hit(at, g):
        y = np.zeros(n)
        y += rng.standard_normal(n) * expdec(n, 0.0022, at) * 1.3
        for k in range(4):
            y += hp(rng.standard_normal(n), 900) * expdec(n, 0.0012, at + rng.uniform(0.0, 0.006)) * 0.9
        y += modal(n, [(180, 0.06, 0.9), (310, 0.05, 0.7), (470, 0.04, 0.55), (820, 0.03, 0.4), (1250, 0.02, 0.3)],
                   rng, at, 0.15)
        y += modal(n, [(rng.uniform(62, 80), 0.07, 1.6), (rng.uniform(125, 150), 0.08, 1.2)], rng, at, 0.5)
        y += lp(rng.standard_normal(n), 300) * expdec(n, 0.04, at, 0.001) * 1.4
        return y * g

    x += hit(0.0, 1.0)
    for k in range(7):
        x += modal(n, [(rng.uniform(3000, 6000), 0.005, 0.28)], rng, rng.uniform(0.01, 0.16))
    b = rng.uniform(0.11, 0.13)
    x += hit(b, 0.42)
    sk = np.clip((t - b - 0.03) / 0.02, 0, 1) * np.clip((b + 0.36 - t) / 0.12, 0, 1)
    x += bp(rng.standard_normal(n), 700, 6000) * stickslip(n, rng, 50, 120) * sk * 0.5
    x += grit(n, 900, rng, 1500, 6500) * sk * 1.0
    x += modal(n, [(rng.uniform(3500, 5000), 0.004, 0.12)], rng, 0.48)
    x = reverb(x, 1.0, 0.12, rng)
    # (the mic is IN the thing that hit the floor: it's overloaded before the
    # bus even sees it)
    x = np.tanh(normalize(x) * 2.6) / np.tanh(2.6)
    return normalize(fade(x, 0.0, 0.08))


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


# ------------------------------------------------------------- the door

def slam():
    """The door slammed shut right beside the camera: the boom of it, the
    panel ringing, the latch, the frame rattling, the corridor after."""
    rng = rng_for("slam")
    n = nlen(2.1)
    x = np.zeros(n)
    x += rng.standard_normal(n) * expdec(n, 0.003) * 1.2
    x += modal(n, [(52, 0.38, 1.0), (78, 0.3, 0.75), (113, 0.25, 0.55), (167, 0.2, 0.35)], rng, 0.0, 0.25)
    x += modal(n, [(340, 0.35, 0.3), (520, 0.3, 0.24), (870, 0.25, 0.18), (1310, 0.2, 0.12), (1960, 0.16, 0.08)], rng)
    x += modal(n, [(2300, 0.1, 0.4), (3400, 0.07, 0.3), (4700, 0.05, 0.2)], rng, 0.008)
    x += hp(rng.standard_normal(n), 1500) * expdec(n, 0.01, 0.008) * 0.5
    for k in range(6):
        x += modal(n, [(rng.uniform(1800, 4200), 0.02, rng.uniform(0.05, 0.15))], rng, rng.uniform(0.04, 0.22))
    x += lp(rng.standard_normal(n), 500) * expdec(n, 0.08, 0.0, 0.002) * 0.9
    return normalize(fade(reverb(x, 1.3, 0.45, rng), 0.0, 0.2))


def door_thud():
    """It hits the door from the other side: a huge, dull boom through it, and
    the latch on this side chattering in its keeper."""
    rng = rng_for("door_thud")
    n = nlen(1.9)
    x = np.zeros(n)
    x += lp(rng.standard_normal(n) * expdec(n, 0.006), 900) * 1.4
    x += modal(n, [(46, 0.4, 1.2), (71, 0.3, 0.9), (104, 0.24, 0.6), (150, 0.18, 0.4)], rng, 0.0, 0.35)
    x += lp(modal(n, [(330, 0.3, 0.3), (510, 0.25, 0.25), (860, 0.2, 0.15)], rng), 1200)
    at = 0.004
    gap = 0.03
    for k in range(14):
        x += modal(n, [(rng.uniform(2200, 3400), 0.012, 0.45 * np.exp(-k / 6.0)),
                       (rng.uniform(4000, 5200), 0.006, 0.25 * np.exp(-k / 6.0))], rng, at)
        at += gap * rng.uniform(0.8, 1.2)
        gap *= 1.08
    return normalize(fade(reverb(x, 1.2, 0.4, rng), 0.0, 0.2))


def door_burst():
    """The door bursting in: wood splitting, the latch tearing out of the
    frame, the boom, the door smashing into the wall, bits coming down."""
    rng = rng_for("door_burst")
    n = nlen(2.4)
    t = tt(n)
    x = np.zeros(n)
    x += lp(rng.standard_normal(n) * expdec(n, 0.005), 1500) * 1.3
    x += modal(n, [(58, 0.35, 1.2), (88, 0.28, 0.8), (131, 0.2, 0.5)], rng, 0.0, 0.3)
    imp = np.zeros(n)
    k = 110
    pos = (np.sort(rng.exponential(0.05, k)) * SR).astype(int)
    pos = pos[pos < nlen(0.25)]
    imp[pos] += rng.uniform(-1, 1, len(pos)) * np.exp(-pos / nlen(0.12))
    x += bp(imp, 700, 6500) * 3.0
    tear = np.clip(t / 0.01, 0, 1) * np.exp(-t / 0.07)
    x += bp(rng.standard_normal(n), 1000, 5000) * tear * 0.8
    x += modal(n, [(1830, 0.18, 0.3), (2910, 0.14, 0.25), (4120, 0.1, 0.18)], rng, 0.012)
    w = 0.14
    x += rng.standard_normal(n) * expdec(n, 0.003, w) * 0.9
    x += modal(n, [(52, 0.35, 0.9), (78, 0.3, 0.6), (340, 0.3, 0.25), (520, 0.25, 0.2), (870, 0.2, 0.15)], rng, w, 0.2)
    x += lp(rng.standard_normal(n), 500) * expdec(n, 0.07, w, 0.002) * 0.8
    for k in range(10):
        at = rng.uniform(0.25, 1.1)
        g = rng.uniform(0.05, 0.22) * np.exp(-(at - 0.25) / 0.5)
        x += modal(n, [(rng.uniform(1500, 5000), 0.01, g)], rng, at)
        x += hp(rng.standard_normal(n), 1500) * expdec(n, 0.002, at) * g
    return normalize(fade(reverb(x, 1.3, 0.45, rng), 0.0, 0.2))


# ------------------------------------------------------------- him going down

def body_fall():
    """Him hitting the floor a metre from the camera: hands and knees, then
    his chest; the air forced out of him (no voice)."""
    rng = rng_for("body_fall")
    n = nlen(1.3)
    t = tt(n)
    x = np.zeros(n)
    x += bp(rng.standard_normal(n), 300, 3200) * expdec(n, 0.015) * 0.9
    x += modal(n, [(95, 0.04, 0.5)], rng, 0.0, 0.2)
    b = 0.07
    x += lp(rng.standard_normal(n), 320) * expdec(n, 0.07, b, 0.003) * 1.6
    x += modal(n, [(58, 0.08, 1.2), (82, 0.06, 0.6)], rng, b, 0.3)
    x += bp(rng.standard_normal(n), 400, 2500) * expdec(n, 0.02, b) * 0.6
    x += bp(rng.standard_normal(n), 1500, 6000) * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.18) * 0.22
    air = pant_out(0)
    place(x, air, b + 0.03, 0.55)
    return normalize(fade(reverb(x, 1.2, 0.3, rng), 0.0, 0.15))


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


# ------------------------------------------------------------- the Thing, close

def slap(i):
    """Its hand slammed down on the concrete right by the lens: a heavy wet
    smack, its weight, nails clicking, the wet coming off it."""
    rng = rng_for("slap", i)
    n = nlen(1.0)
    t = tt(n)
    x = np.zeros(n)
    x += bp(rng.standard_normal(n), 300, 6000) * expdec(n, 0.008) * 1.3
    # (its weight: kept above the mic's 140 Hz cut, so the camcorder hears it)
    x += bp(rng.standard_normal(n), 150, 800) * expdec(n, 0.06, 0.0, 0.001) * 1.8
    x += modal(n, [(rng.uniform(130, 160), 0.09, 1.3), (rng.uniform(230, 280), 0.06, 0.7)], rng, 0.0, 0.3)
    for k in range(rng.integers(26, 40)):
        at = rng.uniform(0.02, 0.24)
        g = 0.3 * np.exp(-(at - 0.02) / 0.09) * rng.uniform(0.4, 1.0)
        x += modal(n, [(rng.uniform(600, 2600), rng.uniform(0.003, 0.006), g)], rng, at)
    wet = np.clip(t / 0.01, 0, 1) * np.exp(-t / 0.08) * stickslip(n, rng, 30, 80, 0.3)
    x += bp(rng.standard_normal(n), 1000, 4000) * wet * 0.35
    for k in range(rng.integers(2, 5)):
        x += modal(n, [(rng.uniform(3000, 5000), 0.004, 0.35)], rng, rng.uniform(0.03, 0.12))
    return normalize(fade(reverb(x, 1.0, 0.25, rng), 0.0, 0.1))


def jaw():
    """Its jaw coming down past where a jaw stops, right at the lens: a slow
    creak of gristle (clicks speeding up, slowing), wet strings pulling apart,
    a last pop as it unhinges."""
    rng = rng_for("jaw")
    d = 1.3
    n = nlen(d + 0.3)
    t = tt(n)
    x = np.zeros(n)
    at = 0.03
    while at < 1.08:
        u = at / 1.08
        rate = 7.0 + 26.0 * np.sin(np.pi * u) ** 1.2
        g = (0.25 + 0.6 * u) * rng.uniform(0.5, 1.0)
        x += modal(n, [(rng.uniform(300, 900), rng.uniform(0.01, 0.025), g)], rng, at)
        x += bp(rng.standard_normal(n), 400, 2500) * expdec(n, 0.004, at) * g * 0.6
        at += rng.uniform(0.7, 1.3) / rate
    for k in range(70):
        a = 1.1 * np.sqrt(rng.uniform(0.0, 1.0))
        x += modal(n, [(rng.uniform(1500, 4200), 0.003, rng.uniform(0.04, 0.16) * (0.3 + a))], rng, a)
    sal = bp(rng.standard_normal(n), 2000, 5000) * stickslip(n, rng, 40, 110, 0.2) * np.clip(t / 1.1, 0, 1) ** 2
    x += sal * 0.25 * (t < 1.15)
    pop = 1.12
    x += modal(n, [(rng.uniform(180, 240), 0.03, 1.6), (rng.uniform(520, 650), 0.015, 0.8)], rng, pop, 0.2)
    x += bp(rng.standard_normal(n), 300, 4000) * expdec(n, 0.004, pop) * 1.4
    return normalize(fade(x, 0.0, 0.1))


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
    sets = [
        ("pant_in", 6, pant_in), ("pant_out", 6, pant_out), ("nerv_in", 4, nerv_in), ("nerv_out", 4, nerv_out),
        ("gasp", 3, gasp), ("catch", 3, catch), ("leak", 3, leak), ("release", 2, release),
        ("winded", 3, winded), ("run_step", 8, run_step), ("walk_step", 8, walk_step), ("scuff", 4, scuff),
        ("handle", 5, handle), ("glitch", 2, glitch), ("drag", 3, drag), ("nails", 3, nails), ("slap", 2, slap),
    ]
    for name, count, fn in sets:
        for i in range(count):
            out.append(write("%s_%d" % (name, i), fn(i)))
    for name, fn in [("strain", strain), ("cam_hit", cam_hit), ("slam", slam), ("door_thud", door_thud),
                     ("door_burst", door_burst), ("body_fall", body_fall), ("jaw", jaw), ("room", room)]:
        out.append(write(name, fn()))
    print("wrote %d files to %s" % (len(out), OUT))


if __name__ == "__main__":
    sys.exit(main())
