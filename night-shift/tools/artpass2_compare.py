#!/usr/bin/env python3
"""Art pass 2, part 5: before/after side-by-sides.

    python3 tools/artpass2_compare.py

Reads ../screenshots/artpass2/before/ and after/ (640x360 game frames, the
same names), writes ../screenshots/artpass2/side_by_side/<name>.png (before on
the left, after on the right, native pixels, labelled) and all.png (every
pair, one sheet). An "after" with no "before" (or the other way round) is
shown with an empty half, so nothing silently drops out.
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.join(os.path.dirname(HERE), "screenshots", "artpass2")
W, H, BAR = 640, 360, 14

# The order they're read in: the rooms, then the ending, start to finish.
ORDER = ["room_1_D1", "room_2_D2", "room_3_D3", "room_3_D3_b", "room_4_D4", "room_5_D5", "room_6_D6", "room_6_D6_b",
         "01_he_stops", "02_the_arm_takes_it", "03_push_in_3x", "04_the_feet", "05_the_climb", "06_the_ribs",
         "07_the_face", "08_its", "09_warm_down_here", "10_the_drop", "10b_the_floor", "10c_at_rest", "11_the_badge",
         "12_swallowed", "13_title_after"]


def load(kind, name):
    fp = os.path.join(ROOT, kind, name + ".png")
    if not os.path.exists(fp):
        return None
    im = Image.open(fp).convert("RGB")
    if im.size != (W, H):
        im = im.resize((W, H), Image.NEAREST)
    return im


def pair(name):
    out = Image.new("RGB", (W * 2 + 2, H + BAR), (12, 8, 10))
    d = ImageDraw.Draw(out)
    for i, kind in enumerate(("before", "after")):
        im = load(kind, name)
        x = i * (W + 2)
        if im is None:
            d.text((x + 8, BAR + H // 2), "(no %s shot: %s)" % (kind, "new" if kind == "before" else "unchanged"),
                   fill=(150, 120, 120))
        else:
            out.paste(im, (x, BAR))
        d.text((x + 4, 2), "%s  %s" % (kind.upper(), name), fill=(230, 200, 190))
    return out


def main():
    os.makedirs(os.path.join(ROOT, "side_by_side"), exist_ok=True)
    names = [n for n in ORDER if load("before", n) is not None or load("after", n) is not None]
    for kind in ("before", "after"):
        for f in sorted(os.listdir(os.path.join(ROOT, kind))):
            n = f[:-4]
            if f.endswith(".png") and n not in names:
                names.append(n)
    pairs = [pair(n) for n in names]
    for n, im in zip(names, pairs):
        im.save(os.path.join(ROOT, "side_by_side", n + ".png"), optimize=True)
    sheet = Image.new("RGB", (pairs[0].width, sum(p.height for p in pairs)), (0, 0, 0))
    y = 0
    for p in pairs:
        sheet.paste(p, (0, y))
        y += p.height
    sheet.save(os.path.join(ROOT, "side_by_side", "all.png"), optimize=True)
    print("wrote %d side-by-sides + all.png to %s" % (len(pairs), os.path.join(ROOT, "side_by_side")))


if __name__ == "__main__":
    main()
