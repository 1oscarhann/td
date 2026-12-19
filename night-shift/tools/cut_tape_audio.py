#!/usr/bin/env python3
"""THE TAPE's recorded sounds: the filmer (his breathing, his feet, the camera
in his hand, the door, the fall) and the Thing up close (its limbs landing, its
hands slammed down by the lens, its jaw), cut and layered from real
recordings. bigsoundbank.com, CC0 (public domain): every source is listed in
SOURCES below by its sound number, and in CREDITS.md.

Writes audio/tape/<name>.ogg (mono 22050 Hz), the same names the synth used to
make. tools/gen_tape_audio.py still makes what no recording here covers (the
tape breaking up, his nails on the concrete, the scuffs, the room tone).

    python3 tools/cut_tape_audio.py      (downloads the sources once, then
                                          let Godot import the files)

The sources are cached outside the project (~/.cache/night-shift-bsb, or
$BSB_CACHE). Deterministic: the same files every run.

Levels: each set keeps the recording's own dynamics (his exhales louder than
his inhales, the way they were breathed); the hits are written hot. How loud
anything plays, the band-limiting and the clipping are the camcorder mic's job
(AudioDirector's TapeMic bus) and the cue levels (scenes/tape/tape_sound.gd).
"""
import os
import subprocess
import sys
import urllib.request

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_tape_audio as g   # noqa: E402  (the helpers and the writer)

SR = g.SR
CACHE = os.environ.get("BSB_CACHE", os.path.join(os.path.expanduser("~"), ".cache", "night-shift-bsb"))

# Sound number -> what it is (bigsoundbank.com/UPLOAD/ogg/<n>.ogg, CC0).
SOURCES = {
    "1103": "Breathless Man (out of breath after exercise)",
    "2195": "Man Breathing (slowly, through his nose)",
    "1404": "Sigh by the nose",
    "1405": "Sigh by the Mouth",
    "1603": "Blow Hard #2",
    "1639": "Strangled man #1",
    "1640": "Strangled man #2",
    "0514": "Footsteps, Shoe on Concrete (a man running in sneakers)",
    "0606": "Step, Shoe on Stone Staircase",
    "1104": "Synthetic Coat Rubbed",
    "0223": "Door Slamming #2",
    "2358": "Metal barrier: Closure #1",
    "2359": "Metal Barrier: Closure #2",
    "2360": "Metal barrier: Closure #3",
    "1084": "Shot of shovel",
    "2452": "Body Fall #1",
    "1836": "Jumping on Concrete #2",
    "0597": "Slaps",
    "2459": "Punch #4", "2460": "Punch #5", "2461": "Punch #6", "2462": "Punch #7",
    "2463": "Punch #8", "2464": "Punch #9", "2465": "Punch #10", "2466": "Punch #11",
    "2467": "Punch #12", "2468": "Punch #13",
    "0596": "Bones cracking #1", "1408": "Bones cracking #2", "1409": "Bones cracking #3",
    "2587": "Gore (grapefruit) #1", "2588": "Gore (grapefruit) #2", "2593": "Gore (pepper) #1",
}


# ------------------------------------------------------------------ sources

_loaded = {}


def src(n):
    """Sound n as mono float at SR (downloaded once into the cache)."""
    if n in _loaded:
        return _loaded[n]
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, n + ".ogg")
    if not os.path.exists(path) or os.path.getsize(path) < 1000:
        url = "https://bigsoundbank.com/UPLOAD/ogg/%s.ogg" % n
        print("  fetching", url)
        with urllib.request.urlopen(url, timeout=60) as r, open(path + ".part", "wb") as f:
            f.write(r.read())
        os.replace(path + ".part", path)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    _loaded[n] = x
    return x


def cut(n, a, b, fi=0.004, fo=0.03):
    """Seconds a..b of sound n, faded at both ends."""
    x = src(n)[int(a * SR):int(b * SR)].copy()
    return g.fade(x, fi, fo)


def rate(x, r):
    """Played at r times the speed (r < 1: slower, lower, heavier)."""
    n = int(len(x) / r)
    return np.interp(np.arange(n) * r, np.arange(len(x)), x)


def at(dst, x, t, gain=1.0):
    g.place(dst, x, t, gain)


def peak(x):
    return float(np.max(np.abs(x))) + 1e-9


def env_db(x, win=0.06, hop=0.005):
    h = int(SR * hop)
    n = max(len(x) // h, 1)
    e = np.array([np.mean(x[i * h:(i + 1) * h] ** 2) for i in range(n)])
    k = max(int(win / hop), 1)
    ker = np.hanning(2 * k + 1)
    ker /= ker.sum()
    return 10 * np.log10(np.convolve(e, ker, "same") + 1e-12), hop


def breaths(x, min_len, depth):
    """Split continuous breathing at the dips between breaths: [(start, end)]
    in seconds, in order."""
    db, hop = env_db(x)
    mins = [i for i in range(1, len(db) - 1) if db[i] <= db[i - 1] and db[i] <= db[i + 1]]
    keep = [0]
    for m in mins:
        if (m - keep[-1]) * hop < min_len:
            if db[m] < db[keep[-1]] and keep[-1] != 0:
                keep[-1] = m
            continue
        if db[keep[-1]:m].max() - max(db[m], db[keep[-1]]) >= depth:
            keep.append(m)
        elif db[m] < db[keep[-1]]:
            keep[-1] = m
    keep.append(len(db) - 1)
    return [(keep[i] * hop, keep[i + 1] * hop) for i in range(len(keep) - 1)]


def active(x, below=14.0, pre=0.05, post=0.12):
    """Trim x to where it's within `below` dB of its loudest (plus a little)."""
    db, hop = env_db(x, 0.03)
    on = np.where(db > db.max() - below)[0]
    a = max(on[0] * hop - pre, 0.0)
    b = min(on[-1] * hop + post, len(x) / SR)
    return g.fade(x[int(a * SR):int(b * SR)].copy(), 0.01, 0.06)


def norm_set(xs, pk=0.9):
    """One gain for the whole set: they keep their own levels."""
    m = max(peak(x) for x in xs)
    return [x * (pk / m) for x in xs]


def clean(x, lo=80.0):
    """Off the rumble (handling, traffic), nothing else."""
    return g.hp(x, lo, 2)


def onsets(x, rise=10.0, gap=0.08, hop=0.005):
    h = int(SR * hop)
    n = len(x) // h
    e = np.array([np.sqrt(np.mean(x[i * h:(i + 1) * h] ** 2) + 1e-12) for i in range(n)])
    db = 20 * np.log10(e)
    out = []
    last = -1
    for i in range(4, n):
        base = db[max(0, i - 8):i - 1].mean()
        if db[i] - base > rise and (last < 0 or (i - last) * hop > gap):
            j = i + int(np.argmax(db[i:i + 8]))
            out.append((i * hop, float(db[j])))
            last = i
    return out, float(db.max())


# ------------------------------------------------------------------ his breathing

def pant():
    """Running: 1103, a man properly out of breath, cut at every dip between
    breaths. They alternate out (loud, low) / in (quiet, airy): even cuts are
    his exhales, odd cuts his inhales, in the order he breathed them."""
    x = clean(src("1103"))
    cuts = [g.fade(x[int(a * SR):int(b * SR)].copy(), 0.008, 0.05) for a, b in breaths(x, 0.25, 5.0)]
    cuts = norm_set(cuts)
    return cuts[0::2], cuts[1::2]


def nerv():
    """Walking: 2195, slow breaths through the nose, each one trimmed to the
    breath (the pauses between are the scheduler's). Even cuts out, odd in."""
    x = clean(src("2195"), 100.0)
    cuts = [active(x[int(a * SR):int(b * SR)].copy()) for a, b in breaths(x, 0.4, 8.0)]
    cuts = norm_set(cuts[:20])
    return cuts[0::2], cuts[1::2]


# (sound, start, end): picked by eye from the spectrograms. Unvoiced, sharp.
GASPS = [("1639", 6.93, 7.42), ("1639", 7.55, 7.98), ("1640", 0.03, 0.42)]
CATCHES = [("1640", 3.47, 3.66), ("1639", 0.79, 1.0), ("1640", 2.52, 2.75)]
# Choked, voiced pulls at the air (the wind knocked out of him; no words).
CHOKES = [("1639", 1.81, 2.0), ("1640", 1.98, 2.2), ("1639", 2.65, 2.85)]


def gasp(i):
    s, a, b = GASPS[i]
    return clean(cut(s, a, b, 0.002, 0.06))


def catch(i):
    s, a, b = CATCHES[i]
    return clean(cut(s, a, b, 0.002, 0.04))


def winded(i):
    """A choked pull at the air, then what little comes back out."""
    s, a, b = CHOKES[i]
    x = np.zeros(g.nlen(0.9))
    at(x, clean(cut(s, a, b, 0.002, 0.04)), 0.0)
    outs, _ins = pant()
    tail = outs[(i * 5 + 3) % len(outs)]
    at(x, tail[:g.nlen(0.6)] * np.linspace(1, 0, g.nlen(0.6)) ** 1.5, 0.17, 0.5)
    return x


def leak(i):
    """Holding it: a little air escaping through the nose."""
    outs, _ins = nerv()
    x = outs[(i * 3 + 1) % len(outs)]
    x = x[:g.nlen(0.7)]
    return g.fade(g.hp(x, 300, 2), 0.02, 0.25)


def release(i):
    """A held breath let go: a real shaky exhale."""
    if i == 0:
        return clean(cut("1405", 1.95, 4.7, 0.01, 0.4))
    return clean(cut("1404", 2.86, 5.9, 0.01, 0.5))


def strain():
    """Shoving the door shut: air forced out hard (no voice)."""
    return clean(cut("1603", 0.55, 1.52, 0.005, 0.15))


# ------------------------------------------------------------------ his feet

def _steps(n, count, min_rel, min_gap, length):
    x = clean(src(n), 60.0)
    on, pk = onsets(x, 10.0)
    picks = []
    for k, (t, d) in enumerate(on):
        nxt = on[k + 1][0] if k + 1 < len(on) else t + 1.0
        if d - pk >= min_rel and nxt - t >= min_gap:
            picks.append((d, t, min(nxt - 0.01, t + length)))
    picks.sort(key=lambda p: -p[0])
    picks = sorted(picks[:count], key=lambda p: p[1])
    return [g.fade(x[int((t - 0.006) * SR):int(e * SR)].copy(), 0.002, 0.03) for _d, t, e in picks]


def run_steps():
    """0514: a man running in sneakers on concrete."""
    return [s / peak(s) * 0.9 for s in _steps("0514", 10, -12.0, 0.14, 0.2)]


def walk_steps():
    """0606: shoes on stone steps: careful, one at a time."""
    return [s / peak(s) * 0.9 for s in _steps("0606", 10, -14.0, 0.2, 0.3)]


# ------------------------------------------------------------------ the camera

HANDLE_AT = [0.3, 1.36, 2.54, 4.52, 5.86]


def handle(i):
    """The camera in a sweating hand: sleeve and grip rubbing right on the
    mic, a thumb knocking the body."""
    x = np.zeros(g.nlen(0.6))
    a = HANDLE_AT[i]
    at(x, g.hp(cut("1104", a, a + 0.45, 0.01, 0.12), 200), 0.0, 1.0 / peak(cut("1104", a, a + 0.45)))
    k = rate(cut("2464", 0.0, 0.25, 0.001, 0.05), 1.6)
    at(x, g.hp(k, 300), 0.02 + 0.03 * (i % 3), 0.5 / peak(k))
    return g.normalize(x, 0.9)


def cam_hit():
    """The camera hitting the concrete, the mic inside it: the loudest thing on
    the tape. A body-weight thump, the plastic cracking, the clatter."""
    x = np.zeros(g.nlen(1.2))
    jump = cut("1836", 0.39, 1.1, 0.001, 0.2)
    at(x, jump / peak(jump), 0.0, 1.0)
    p = rate(cut("2463", 0.0, 0.5, 0.001, 0.1), 0.7)
    at(x, p / peak(p), 0.012, 0.9)
    s = cut("0597", 1.14, 1.5, 0.001, 0.08)
    at(x, g.hp(s, 500) / peak(s), 0.004, 0.75)
    rng = g.rng_for("cam_hit")
    n = len(x)
    for k, a in enumerate([0.115, 0.205, 0.33, 0.42, 0.115, 0.205]):     # the housing cracking, bits rattling
        c = g.hp(cut("1409", a - 0.01, a + 0.07, 0.001, 0.03), 1200)
        at(x, c / peak(c), 0.006 + 0.03 * k + rng.uniform(0.0, 0.02), rng.uniform(0.15, 0.35) * (1.0 - 0.1 * k))
    x += g.modal(n, [(62.0, 0.09, 0.9), (88.0, 0.06, 0.5)], rng, 0.0, 0.25)
    return g.normalize(g.fade(x, 0.0, 0.2), 0.97)


# ------------------------------------------------------------------ the door

def slam():
    """The fire door slammed shut right beside the camera: the steel boom of
    it, the leaf hitting the frame, ringing on."""
    x = np.zeros(g.nlen(2.4))
    m = cut("2358", 1.82, 4.1, 0.001, 0.5)
    at(x, m / peak(m), 0.0, 1.0)
    d = cut("0223", 0.0, 0.85, 0.001, 0.2)
    at(x, d / peak(d), 0.03, 0.8)
    rng = g.rng_for("slam")
    x += g.modal(len(x), [(55.0, 0.14, 0.9), (78.0, 0.1, 0.5)], rng, 0.03, 0.2)
    return g.normalize(g.fade(x, 0.0, 0.3), 0.97)


def door_thud():
    """It hits the door from the other side: the whole steel leaf booms, the
    frame rattles."""
    x = np.zeros(g.nlen(2.0))
    m = g.lp(cut("2360", 0.2, 2.1, 0.001, 0.5), 2600)
    at(x, m / peak(m), 0.0, 1.0)
    s = cut("1084", 3.2, 3.8, 0.001, 0.15)
    at(x, s / peak(s), 0.005, 0.5)
    rng = g.rng_for("door_thud")
    x += g.modal(len(x), [(44.0, 0.2, 1.3), (66.0, 0.12, 0.7), (97.0, 0.07, 0.4)], rng, 0.0, 0.15)
    return g.normalize(g.fade(x, 0.0, 0.3), 0.97)


def door_burst():
    """The door bursting in: steel slamming back against the wall, the latch
    tearing out, the frame cracking."""
    x = np.zeros(g.nlen(2.2))
    m = cut("2359", 1.06, 3.3, 0.001, 0.5)
    at(x, m / peak(m), 0.0, 1.0)
    d = cut("0223", 2.74, 3.5, 0.001, 0.2)
    at(x, d / peak(d), 0.02, 0.9)
    c = cut("1408", 0.18, 0.75, 0.001, 0.1)
    at(x, c / peak(c), 0.0, 0.55)
    c2 = cut("1409", 0.1, 0.5, 0.001, 0.1)
    at(x, c2 / peak(c2), 0.05, 0.4)
    rng = g.rng_for("door_burst")
    x += g.modal(len(x), [(50.0, 0.16, 1.0), (73.0, 0.1, 0.5)], rng, 0.01, 0.2)
    return g.normalize(g.fade(x, 0.0, 0.3), 0.97)


# ------------------------------------------------------------------ the fall

def body_fall():
    """Him hitting the floor a metre from the camera: knees, then all of him."""
    x = cut("2452", 0.11, 1.45, 0.001, 0.25)
    return g.normalize(clean(x, 60.0), 0.97)


def drag(i):
    """Him dragged back over the concrete, one yank: his coat grinding on it,
    his body, the jerk at the start (the old synth grit under it)."""
    d = [0.3, 0.45, 0.4][i]
    a = [0.3, 2.5, 5.0][i]
    r = rate(cut("1104", a, a + d * 0.75 + 0.1, 0.005, 0.08), 0.75)
    x = np.zeros(g.nlen(d + 0.45))
    at(x, r / peak(r), 0.0, 1.0)
    syn = g.drag(i)
    at(x, syn / peak(syn), 0.0, 0.6)
    p = rate(cut("2461", 0.0, 0.35, 0.001, 0.08), 0.6)
    at(x, p / peak(p), 0.0, 0.7)
    return g.normalize(x, 0.95)


# ------------------------------------------------------------------ the Thing, close

def limb(i):
    """One of its clusters of limbs landing (they come down in fours, a few
    hundredths apart): one heavy, fleshy blow (a punch, slowed: heavier), the
    rest following it (bone ticks), something wet. Heavy and dull, never a
    click."""
    rng = g.rng_for("limb", i)
    x = np.zeros(g.nlen(0.4))
    pn = "%d" % (2459 + i)
    on, _ = onsets(src(pn), 10.0)
    t0 = max(on[-1][0] - 0.01, 0.0) if on else 0.0
    p = rate(cut(pn, t0, t0 + 0.3, 0.001, 0.06), rng.uniform(0.55, 0.7))
    at(x, p / peak(p), 0.0, 1.0)
    for k in range(3):
        tick = cut("1409", [0.11, 0.2, 0.41][k], [0.11, 0.2, 0.41][k] + 0.06, 0.001, 0.03)
        at(x, g.hp(tick, 800) / peak(tick), 0.011 * (k + 1) + rng.uniform(-0.003, 0.003), rng.uniform(0.12, 0.25))
        q = rate(cut(pn, t0, t0 + 0.12, 0.001, 0.04), rng.uniform(0.75, 0.95))
        at(x, q / peak(q), 0.012 * (k + 1), rng.uniform(0.3, 0.5))
    ws =[0.5, 0.75, 1.08, 1.3, 2.36, 3.87, 4.42, 5.29][i % 8]
    w = cut("2588", ws, ws + 0.18, 0.002, 0.06)
    at(x, w / peak(w), 0.008, 0.22)
    return g.normalize(g.fade(x, 0.0, 0.08), 0.95)


SLAPS_AT = [1.14, 2.04]


def slap(i):
    """Its hand slammed down on the concrete right by the lens: skin smacking,
    its weight behind it, wet coming off it."""
    x = np.zeros(g.nlen(0.9))
    s = cut("0597", SLAPS_AT[i], SLAPS_AT[i] + 0.4, 0.001, 0.1)
    at(x, s / peak(s), 0.0, 1.0)
    p = rate(cut("2460", 0.02, 0.4, 0.001, 0.08), 0.6)
    at(x, p / peak(p), 0.0, 0.95)
    w = cut("2587", 0.18 + 0.2 * i, 0.6 + 0.2 * i, 0.002, 0.1)
    at(x, w / peak(w), 0.01, 0.5)
    rng = g.rng_for("slap_rec", i)
    x += g.modal(len(x), [(rng.uniform(120, 150), 0.07, 0.7)], rng, 0.0, 0.3)
    return g.normalize(g.fade(x, 0.0, 0.15), 0.97)


def jaw():
    """Its jaw coming down past where a jaw stops, right at the lens: gristle
    and bone cracking (slow, then faster), wet strings, a last pop."""
    x = np.zeros(g.nlen(1.6))
    c = cut("1409", 0.08, 0.7, 0.002, 0.08)
    at(x, c / peak(c), 0.05, 0.6)
    for k, (a, t) in enumerate([(8.92, 0.45), (12.28, 0.7), (9.05, 0.92), (12.4, 1.02)]):
        b = cut("0596", a, a + 0.12, 0.002, 0.04)
        at(x, b / peak(b), t, 0.55 + 0.1 * k)
    w = cut("2593", 0.2, 0.62, 0.003, 0.1)
    at(x, w / peak(w), 0.3, 0.45)
    w2 = cut("2588", 1.25, 1.6, 0.003, 0.1)
    at(x, w2 / peak(w2), 0.85, 0.45)
    pop = cut("1408", 0.2, 0.5, 0.001, 0.08)
    at(x, pop / peak(pop), 1.12, 1.0)
    rng = g.rng_for("jaw_rec")
    x += g.modal(len(x), [(rng.uniform(180, 240), 0.03, 0.6)], rng, 1.12, 0.2)
    return g.normalize(g.fade(x, 0.0, 0.12), 0.95)


# ------------------------------------------------------------------ write

def main():
    out = []
    outs, ins = pant()
    for i, x in enumerate(outs):
        out.append(g.write("pant_out_%d" % i, x))
    for i, x in enumerate(ins):
        out.append(g.write("pant_in_%d" % i, x))
    nouts, nins = nerv()
    for i, x in enumerate(nouts):
        out.append(g.write("nerv_out_%d" % i, x))
    for i, x in enumerate(nins):
        out.append(g.write("nerv_in_%d" % i, x))
    for name, count, fn in [("gasp", 3, gasp), ("catch", 3, catch), ("winded", 3, winded), ("leak", 3, leak),
                            ("release", 2, release), ("handle", 5, handle), ("drag", 3, drag),
                            ("limb", 8, limb), ("slap", 2, slap)]:
        for i in range(count):
            out.append(g.write("%s_%d" % (name, i), fn(i)))
    for i, x in enumerate(run_steps()):
        out.append(g.write("run_step_%d" % i, x))
    for i, x in enumerate(walk_steps()):
        out.append(g.write("walk_step_%d" % i, x))
    for name, fn in [("strain", strain), ("cam_hit", cam_hit), ("slam", slam), ("door_thud", door_thud),
                     ("door_burst", door_burst), ("body_fall", body_fall), ("jaw", jaw)]:
        out.append(g.write(name, fn()))
    print("wrote %d files to %s" % (len(out), g.OUT))
    counts = {}
    for p in out:
        b = os.path.basename(p)[:-4]
        k = b.rsplit("_", 1)[0] if b.rsplit("_", 1)[-1].isdigit() else b
        counts[k] = counts.get(k, 0) + 1
    print("counts:", ", ".join("%s %d" % kv for kv in sorted(counts.items())))


if __name__ == "__main__":
    sys.exit(main())
