#!/usr/bin/env python3
"""The drones and stingers from ObsydianX's Horror SFX Volume 1 packs
(obsydianx.itch.io, CC BY 4.0), cut down to what the game uses, into
audio/obsydianx/.

  python3 tools/import_obsydianx.py <folder with the packs unzipped in it>

Files are found by name anywhere under the folder. Only the files listed here
are copied (the packs are ~300 MB; the game needs a few MB).

Drones (LOOPS): the packs' drones are a minute long, fade in at the start and
out at the end. Each is cut to its steady middle and made a seamless loop: the
last XFADE seconds are crossfaded (equal power) over the first, so the end
runs straight into the start. 32 kHz stereo (they're wide; the stereo is most
of what makes them big), Vorbis q3.
Stingers (HITS): trimmed to where they've died away (-60 dB), a short fade
out, 32 kHz stereo, q4.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio", "obsydianx")
SR = 32000
XFADE = 4.0

# name: (source file, start s, end s). The end is before the source's fade out.
LOOPS = {
    # The title: slow swells, like breathing, every few seconds.
    "menu_drone": ("horror_01_drone_17.ogg", 3.0, 55.0),
    # The title once you've finished it: the same place, but broken.
    "menu_drone_after": ("horror_01_drone_glitch_03.ogg", 2.0, 54.0),
    # In the game, under the tension: low and steady...
    "drone_low": ("horror_01_drone_13.ogg", 3.0, 52.0),
    # ...and the upper one that comes in when it's after you.
    "drone_high": ("horror_01_drone_19.ogg", 3.0, 54.0),
}

# name_N: source files. Each becomes name_0, name_1, ...
HITS = {
    # A new shift / continue: the hit as the screen goes black.
    "menu_start": ["horror_01_stinger_impact_02.ogg"],
    # The Thing sees you: a hit under its own sting (AudioDirector.sting()).
    "sting": ["horror_01_stinger_impact_01.ogg", "horror_01_stinger_impact_03.ogg",
              "horror_01_stinger_impact_04.ogg", "horror_01_stinger_impact_05.ogg"],
    # Caught: a deep drum under the death sting.
    "caught_hit": ["horror_01_stinger_drum_1_03.ogg"],
    # The credits after the ending: one long ring-mod piano note.
    "credits_piano": ["horror_01_stinger_piano_ring_mod_12.ogg"],
}


def find(root, name):
    for d, _, files in os.walk(root):
        if name in files:
            return os.path.join(d, name)
    sys.exit("not found under %s: %s" % (root, name))


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64).reshape(-1, 2)


def write(name, x, q):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        tmp = f.name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q),
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", dst], check=True)
    os.unlink(tmp)
    print("wrote audio/obsydianx/%s.ogg  %.1f s  %d KB" % (name, len(x) / SR, os.path.getsize(dst) // 1024))
    return dst


def loop(x, a, b):
    seg = x[int(a * SR):int(b * SR)]
    n = int(XFADE * SR)
    t = np.linspace(0.0, 1.0, n)[:, None]
    fade_in = np.sin(t * np.pi / 2)
    fade_out = np.cos(t * np.pi / 2)
    y = seg[:len(seg) - n].copy()
    y[:n] = seg[:n] * fade_in + seg[len(seg) - n:] * fade_out
    return y


def hit(x):
    env = np.abs(x).max(axis=1)
    peak = env.max()
    loud = np.where(env > peak * 10 ** (-60 / 20))[0]
    end = min(len(x), int(loud[-1]) + int(0.05 * SR)) if len(loud) else len(x)
    y = x[:end].copy()
    n = min(int(0.25 * SR), len(y))
    y[len(y) - n:] *= np.linspace(1.0, 0.0, n)[:, None]
    return y


def write_import(name):
    """Godot: the drones loop (the flag lives in the .import file)."""
    path = os.path.join(OUT, name + ".ogg.import")
    with open(path, "w") as f:
        f.write('[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n'
                '[deps]\n\nsource_file="res://audio/obsydianx/%s.ogg"\n\n'
                '[params]\n\nloop=true\nloop_offset=0\nbpm=0\nbeat_count=0\nbar_beats=4\n' % name)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    root = sys.argv[1]
    for name, (src, a, b) in LOOPS.items():
        write(name, loop(load(find(root, src)), a, b), 3)
        if not os.path.exists(os.path.join(OUT, name + ".ogg.import")):
            write_import(name)
    for name, srcs in HITS.items():
        for i, src in enumerate(srcs):
            write("%s_%d" % (name, i), hit(load(find(root, src))), 4)


if __name__ == "__main__":
    main()
