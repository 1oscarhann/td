#!/usr/bin/env python3
"""The title's logo: "it's warm" over "down here", in the game's pixel font
(Pixelify Sans), melting. The further down, the warmer:
  - "it's warm" is cold ash on the bright part of the smear and barely sags;
  - "down here" sags like warm wax between its letters' ends, and drips run off
    its bottom edge, glowing ember at the tips.
After the ending it's "it's warm" over "in here" (the title says it's inside).

Drawn at 44 px (four game pixels per font pixel, the headings' size, crisp
in Pixelify). Each letter of the warm line sinks whole, by its own amount
(deepest mid-word, a pixel or two of unevenness): bending the strokes
instead tore letters apart ("down" read "pown"). The drips hang off
the ends of its strokes, stroke-wide at the top, thinning to 2 px, a bead at
the end.

    python3 tools/make_logo.py     (writes art/ui/logo.png, logo_after.png)

Deterministic (seeded): the same drips every run.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
FONT = os.path.join(ROOT, "fonts", "PixelifySans.ttf")
OUT = os.path.join(ROOT, "art", "ui")
SCALE = 4                  # game px per font px (44 px Pixelify)
LINE_GAP = 1               # font px between the lines
INDENT = 3                 # font px: the second line starts a little right
PAD = 2                    # transparent border (the title's heat shimmer
                           # shifts rows a pixel sideways)

ASH = (62, 49, 54)         # the top: cold, dark, on the bright smear
RUST = (104, 34, 28)
EMBER = (176, 52, 26)
HOT = (232, 112, 40)       # drip tips
RIM = (246, 234, 236, 140)  # the light rim under the cold line (like the headings)
EDGE = (20, 6, 8, 200)     # a dark edge round the warm line (it sits in the dark)


def line_mask(text):
    """The text at 44 px (four game px per font px: crisp), as a set of game
    pixels."""
    f = ImageFont.truetype(FONT, 11 * SCALE)
    w = int(f.getlength(text)) + 8
    im = Image.new("L", (w, 16 * SCALE), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((2, 0), text, font=f, fill=255)
    px = im.load()
    return {(x, y) for x in range(im.width) for y in range(im.height) if px[x, y] > 127}


def words(pts):
    """[x0, x1] of each word (a gap wider than a letter gap splits words)."""
    cols = sorted({x for x, _ in pts})
    spans, start, last = [], cols[0], cols[0]
    for c in cols[1:]:
        if c - last > 2 * SCALE + 1:
            spans.append((start, last))
            start = c
        last = c
    spans.append((start, last))
    return spans


def sag(pts, depth):
    """Each word bows down in the middle like warm wax: each column shifts down
    by a whole game pixel at a time (a bend, not a tear)."""
    if depth <= 0:
        return set(pts)
    out = set()
    spans = words(pts)
    for x, y in pts:
        for x0, x1 in spans:
            if x0 <= x <= x1:
                u = (x - x0) / max(1, x1 - x0)
                out.add((x, y + int(round(depth * math.sin(math.pi * u) ** 1.5))))
    return out


def sunk_line(text, depth, rng):
    """The warm line: every letter whole (legible), but each sunk its own way:
    deepest mid-word, a pixel or two of unevenness, like things settling into
    something soft. Whole game pixels."""
    f = ImageFont.truetype(FONT, 11 * SCALE)
    out = set()
    n = len(text)
    # word spans by character index
    spans, k = [], 0
    while k < n:
        if text[k] == " ":
            k += 1
            continue
        j = k
        while j < n and text[j] != " ":
            j += 1
        spans.append((k, j - 1))
        k = j
    for i, ch in enumerate(text):
        if ch == " ":
            continue
        # one font pixel of extra tracking so the sunk letters never touch
        x0 = 2 + int(round(f.getlength(text[:i]))) + i * SCALE
        k0, k1 = next(sp for sp in spans if sp[0] <= i <= sp[1])
        u = (i - k0 + 0.5) / (k1 - k0 + 1)
        drop = int(round(depth * math.sin(math.pi * u) ** 1.2)) + rng.choice([0, 0, 1, 2])
        for (x, y) in line_mask(ch):
            out.add((x - 2 + x0, y + drop))
    return out


def norm(pts, dx, dy):
    x0 = min(x for x, _ in pts)
    y0 = min(y for _, y in pts)
    return {(x - x0 + dx, y - y0 + dy) for x, y in pts}


def build(top_text, bottom_text, seed):
    rng = random.Random(seed)
    a = norm(line_mask(top_text), PAD, PAD)
    b = sunk_line(bottom_text, 6, rng)
    a_bottom = max(y for _, y in a)
    b = norm(b, PAD + INDENT * SCALE, a_bottom + 1 + LINE_GAP * SCALE)
    pts = a | b
    W = max(x for x, _ in pts) + 12
    letters_h = max(y for _, y in pts) + 1
    H = letters_h + 40
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()

    def mix(c0, c1, t):
        t = min(1.0, max(0.0, t))
        return tuple(int(round(c0[i] + (c1[i] - c0[i]) * t)) for i in range(3))

    def colour(y):
        """By height: cold ash at the top, rust, ember at the bottom of the
        letters, hot below them (the drips)."""
        t = y / letters_h
        if t < 0.42:
            return mix(ASH, RUST, (t / 0.42) ** 1.8)
        if t <= 1.0:
            return mix(RUST, EMBER, (t - 0.42) / 0.58)
        return mix(EMBER, HOT, (t - 1.0) / 0.35)

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c

    # the drips: hanging off the warm line's strokes where a stroke ends
    # (a bottom edge at least 3 px wide), stroke-wide at the top, thinning,
    # a fat bead at the end
    runs = []
    for y in sorted({y for _, y in b}):
        xs = sorted(x for x, yy in b if yy == y and (x, y + 1) not in b)
        k = 0
        while k < len(xs):
            j = k
            while j + 1 < len(xs) and xs[j + 1] == xs[j] + 1:
                j += 1
            # only the foot of a vertical stem (4-5 px wide, standing at least
            # two font pixels tall): a drip off an arm or a bowl turns r into
            # n and e into g
            cx = (xs[k] + xs[j]) // 2
            stem = all((cx, y - d) in b for d in range(1, 2 * SCALE + 1))
            if 3 <= xs[j] - xs[k] + 1 <= SCALE + 1 and stem:
                runs.append((xs[k], xs[j], y))
            k = j + 1
    rng.shuffle(runs)
    drip_px = set()
    chosen = []
    for (x0, x1, y) in runs:
        if len(chosen) >= 6:
            break
        if any(abs(x0 - c[0]) < 14 for c in chosen):
            continue
        chosen.append((x0, x1, y))
        length = rng.randint(7, 26)
        w0 = min(4, x1 - x0 + 1)
        for k in range(1, length + 1):
            u = k / length
            w = max(2, int(round(w0 - (w0 - 2) * min(1.0, u * 2.2))))
            cx = x0 + (w0 - w) // 2
            for dx in range(w):
                drip_px.add((cx + dx, y + k))
        by = y + length
        for dy, ws in [(1, 4), (2, 4), (3, 4), (4, 2)]:
            for dx in range(ws):
                drip_px.add((x0 + (w0 - ws) // 2 + dx, by + dy))
    # one small one off the cold line, barely started
    cold = sorted((x, y) for (x, y) in a if (x, y + 1) not in a and (x - 1, y + 1) not in a
                  and (x + 1, y + 1) not in a and (x, y + 2) not in b)
    if cold:
        x, y = cold[len(cold) // 3]
        for k in range(1, 4):
            drip_px.add((x, y + k))
            drip_px.add((x + 1, y + k))
    warm = b | drip_px
    allp = a | warm
    # the rim under the cold line (light, 1 px down-right: like the headings)
    for (x, y) in a:
        if (x + 1, y + 1) not in a:
            put(x + 1, y + 1, RIM)
    # a dark edge round everything warm (it sits on the dark part)
    for (x, y) in warm:
        for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1)):
            q = (x + ox, y + oy)
            if q not in allp:
                put(q[0], q[1], EDGE)
    # the letters and drips: shaded by height, a lit top edge on every stroke
    for (x, y) in allp:
        c = colour(y)
        if (x, y - 1) not in allp:
            c = tuple(min(255, int(v * 1.3 + 12)) for v in c)
        put(x, y, c + (255,))
    # the block cursor goes after the warm line's last letter, standing on
    # its baseline (title.gd draws it: it blinks)
    bx = max(x for x, _ in b)
    base = max(y for x, y in b if x >= bx - 4 * SCALE)
    cursor = (bx + 1 + 6, base + 1 - 28, 12, 28)
    bbox = img.getbbox()
    return img.crop((0, 0, bbox[2] + PAD, bbox[3] + PAD)), cursor


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, bottom in (("logo.png", "down here"), ("logo_after.png", "in here")):
        img, cur = build("it's warm", bottom, 7)
        img.save(os.path.join(OUT, name))
        # (copy these into title.gd's LOGO_CURSOR / LOGO_AFTER_CURSOR)
        print(name, img.size, "cursor Rect2(%d, %d, %d, %d)" % cur)


if __name__ == "__main__":
    main()
