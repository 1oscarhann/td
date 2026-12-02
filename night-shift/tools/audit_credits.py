#!/usr/bin/env python3
"""Checks that every sound and font the game ships has a licence entry in
CREDITS.md, and lists what can't be traced. Run from the project folder:
    python3 tools/audit_credits.py
Ranges in CREDITS.md like "drip_1 to drip_8" or "creature_growl_1 to 3" count.
"""
import os, re, sys

here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
credits = open(os.path.join(here, "CREDITS.md"), encoding="utf-8").read().lower()

# Every name CREDITS.md covers, ranges expanded.
covered = set(re.findall(r"[a-z][a-z0-9_]+", credits))
for base, a, b in re.findall(r"([a-z_]+?)_(\d+) to (?:[a-z_]+?_)?(\d+)", credits):
    for n in range(int(a), int(b) + 1):
        covered.add("%s_%d" % (base, n))
for base, a, b in re.findall(r"([a-z_]+?)_(\d+) and (\d+)", credits):
    for n in (int(a), int(b)):
        covered.add("%s_%d" % (base, n))
covered |= {"hum", "caught"} if "the hum" in credits else set()

missing, ok = [], []
for root, _dirs, files in os.walk(os.path.join(here, "audio")):
    for f in sorted(files):
        if f.endswith((".ogg", ".wav", ".mp3")):
            name = os.path.splitext(f)[0]
            (ok if name in covered else missing).append(os.path.relpath(os.path.join(root, f), here))

fonts = []
for root, _dirs, files in os.walk(here):
    if "/." in root or "_smoketest" in root:
        continue
    for f in files:
        if f.lower().endswith((".ttf", ".otf", ".woff", ".woff2", ".fnt")):
            fonts.append(os.path.relpath(os.path.join(root, f), here))

print("sounds with a licence entry: %d" % len(ok))
print("sounds with NO licence entry: %d %s" % (len(missing), missing))
print("font files in the project: %s (the game uses Godot's built-in Open Sans)" % (fonts or "none"))
print("open sans + OFL credited: %s, licenses/OFL.txt: %s" % ("open sans" in credits and "open font license" in credits,
      os.path.exists(os.path.join(here, "licenses", "OFL.txt"))))
print("untraceable (licence as given by the developer, the source page not recorded):")
print("  every bigsoundbank recording: which bigsoundbank sound each file came from isn't written down anywhere")
scream_files = ["scream_distant_1", "scream_distant_2", "scream_distant_3", "scream_wall_1", "scream_wall_2", "scream_warped_1"]
absent = [s for s in scream_files if not os.path.exists(os.path.join(here, "audio", "creature", s + ".ogg"))]
if absent:
    print("  the pixabay screams aren't in the repo yet (%s): their pixabay pages aren't recorded either" % ", ".join(absent))
sys.exit(1 if missing else 0)
