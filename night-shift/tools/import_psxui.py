#!/usr/bin/env python3
"""The menus' art, from FREE PSX UI by rohhsa (rohhsa.itch.io), skin 01 (the
dark rust one). Writes art/ui/psx/:

  bg.png      640x360  the start screen's smear with its baked words wiped off
                       (our words are drawn over it in the game: MenuList)
  panel.png   576x160  the plain text block (yes / no, the controls, notes):
                       a NinePatchRect
  pause.png            the "PAUSE" header, as is

Everything comes from the 1440p set, scaled down by exactly 3 (box filter), so
one game pixel is a 3x3 block of the source: no smearing, no half pixels.
The pack is 4:3 and the game is 16:9: the background is cropped (a 1920x1080
band of the 1920x1440 picture, from y = CROP_Y), never stretched.

Wiping the words: the menu and the options screens share the same smear, with
different words in different places. Where the menu has a word and the options
screen doesn't, the options screen's pixel is the clean smear. Where both have
words, the hole is filled from around it (a normalized blur, growing until
there's enough of the smear around to go on), plus a little grain to match.

  python3 tools/import_psxui.py <the pack's folder (has fullres_1440p/)>
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "ui", "psx")
SKIN = "Skin01"
CROP_Y = 90          # the 16:9 band keeps the bright smear at the top
SCALE = 3
STREAK = 0.11        # the smear's slope (px up per px right), read off the art


def load(src, name, mode="RGBA"):
    return np.array(Image.open(os.path.join(src, "fullres_1440p", name + ".png")).convert(mode)).astype(np.float64)


def box(a, r, axis):
    """A box blur of radius r along one axis (edges clamped)."""
    if r < 1:
        return a
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    p = np.pad(a, pad, mode="edge")
    c = np.cumsum(p, axis=axis)
    n = a.shape[axis]
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
    lo = np.take(c, np.arange(0, n), axis=axis)
    return (hi - lo) / (2 * r + 1)


def blur(a, r):
    """Three box passes each way: close enough to a gaussian of sigma ~ r."""
    for _ in range(3):
        a = box(a, r, 0)
        a = box(a, r, 1)
    return a


def grow(mask, r):
    return blur(mask.astype(np.float64), r) > 1e-3


def luma(rgb):
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


def fill(img, hole):
    """The smear is long streaks rising gently to the right (STREAK px up per
    px across): along a streak the colour barely changes, across one it changes
    fast. So each hole pixel is filled along its streak: the image is sheared
    so the streaks run flat, every row is interpolated between the known
    pixels either side of the hole, and it's sheared back. (A round blur fill
    left word-shaped blobs where the smear runs from bright to dark.)"""
    h, w = hole.shape
    shift = np.round(STREAK * np.arange(w)).astype(int)
    shift -= shift.min()
    pad = int(shift.max())
    sh_img = np.zeros((h + pad, w, 3))
    sh_hole = np.ones((h + pad, w), bool)
    for x in range(w):
        sh_img[shift[x]:shift[x] + h, x] = img[:, x]
        sh_hole[shift[x]:shift[x] + h, x] = hole[:, x]
    xs = np.arange(w)
    for y in range(h + pad):
        miss = sh_hole[y]
        if not miss.any() or miss.all():
            continue
        for k in range(3):
            sh_img[y, miss, k] = np.interp(xs[miss], xs[~miss], sh_img[y, ~miss, k])
    out = img.copy()
    for x in range(w):
        out[:, x] = sh_img[shift[x]:shift[x] + h, x]
    # A light blur over the filled parts only, so neighbouring rows agree.
    soft = np.stack([blur(out[..., k], 2) for k in range(3)], -1)
    out[hole] = soft[hole]
    return out


def grain(img, hole, seed=7):
    """The smear has a fine grain; a blur is too smooth. Add noise of the same
    strength as the smear's own (measured off the clean parts)."""
    rng = np.random.default_rng(seed)
    l = luma(img)
    hf = l - blur(l, 2)
    sd = float(np.std(hf[~grow(hole, 6)]))
    n = rng.normal(0.0, sd, hole.shape)
    out = img.copy()
    out[hole] += n[hole][:, None]
    return out


def down(img):
    """Exactly /SCALE: each output pixel is the mean of a SCALE x SCALE block."""
    h, w = img.shape[0] // SCALE * SCALE, img.shape[1] // SCALE * SCALE
    a = img[:h, :w]
    return a.reshape(h // SCALE, SCALE, w // SCALE, SCALE, -1).mean(axis=(1, 3))


def save(a, path, alpha=False):
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGBA" if alpha else "RGB").save(path, optimize=True)
    print("wrote", os.path.relpath(path, os.path.join(HERE, "..")), a.shape[1], "x", a.shape[0])


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    menu = load(src, SKIN + "-Start-Screen-Menu", "RGB")
    opts = load(src, SKIN + "-Start-Screen-Options", "RGB")
    solo = load(src, SKIN + "-Selection_Solo_Start-Screen-Menu")
    # The menu's words: the selected-state layer covers every word plus its
    # glow, so it's a generous mask already; grow it a little more.
    words = grow(solo[..., 3] > 8, 4)
    # The options screen's words: anything that differs from the menu screen
    # outside the menu's words, plus anything bright inside them (the smear's
    # dark there; the options' letters are near white), grown over their soft
    # edges.
    differs = np.abs(menu - opts).sum(-1) > 18
    o_words = grow((differs & ~words) | (words & (luma(opts) > 70)), 5)
    bg = menu.copy()
    take = words & ~o_words
    bg[take] = opts[take]
    hole = words & o_words
    print("menu words %.1f%%: %.1f%% from the options screen, %.1f%% filled" % (
        100 * words.mean(), 100 * take.mean(), 100 * hole.mean()))
    bg = fill(bg, hole)
    bg = grain(bg, hole)
    band = bg[CROP_Y:CROP_Y + 1080]
    save(down(band), os.path.join(OUT, "bg.png"))
    panel = load(src, SKIN + "-Cropped_Text-Block")
    save(down(panel), os.path.join(OUT, "panel.png"), alpha=True)
    pause = load(src, "Cropped_Pause-Text")
    save(down(pause), os.path.join(OUT, "pause.png"), alpha=True)


if __name__ == "__main__":
    main()
