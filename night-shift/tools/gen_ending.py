#!/usr/bin/env python3
"""The ending's close-up (Build 0.5): him, grown into the wall.

Run from the project folder:   python3 tools/gen_ending.py

Every part is painted as a HEIGHT FIELD (in pixels of relief), an ALBEDO and
a SPECULAR map, and written as a CanvasTexture (diffuse + normal + specular)
like zone 4's walls. The ending lights it with nothing but the torch beam (a
PointLight2D), so the gore only exists where the light is, and the wet
highlights crawl as the beam moves.

The figure, in stage pixels (640 x 1120, 1:1 with the 640x360 screen):
  floor ~1040, knees ~880, belt ~705, shoulders ~440, chin ~402, top of head ~255.
  He stands with his back in the wall, facing us. His back is open: his ribs
  spread out sideways from his flanks and lock between the wall's ribs. The
  floor has grown over his boots. His left arm (screen right) goes into the
  wall at the elbow. His right arm (screen left) holds the torch, lifted on
  sinew strings like a puppet's.

Writes art/ending/ (each .png + _n + _s + .tres unless noted):
  wall            640x1120  wall + floor (the wall's ribs, vessels, folds)
  legs            trousers, belt, boots sunk in the floor's growth
  torso           SHEET, 8 breath frames: chest, torn polo, his opened ribs
  head            the head and neck (no eyes, no mouth)
  eyes            SHEET, 10 frames (gaze, terror, half-lid, blink, roll)
  jaw             SHEET, 6 frames (closed -> working -> wide)
  arm_upper, arm_fore   the torch arm (Bone2D parts, drawn along +x)
  hand            SHEET, 8 frames (grip, shaking, fingers opening, open)
  torch           the torch (drawn along +x, lens at the right)
  badge           SHEET, 6 frames (half sunk -> flesh closed over it)
  pool, splat_0..2, drop, lens_glow   blood + light (pool/splats: canvas)
  beam.png        the torch's cone (a light texture, apex at the left middle)
  layout.json     where every part sits on the stage, pivots, frame counts
Deterministic (fixed seeds). numpy + Pillow.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flesh_v1 as gf  # noqa: E402  (noise, vessels, tissue, the writer: Build 0.5's zone 4 library)

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "art", "ending")
gf.OUT = OUT
gf.RES_DIR = "res://art/ending/"
W, H = 640, 1120
LAYOUT = {"stage": [W, H], "px": 4, "parts": {}}

# ---------------------------------------------------------------- palette
SKIN = [(46, 30, 28), (92, 66, 58), (138, 104, 90), (172, 140, 122), (204, 178, 160)]
SKIN_SICK = (150, 138, 118)          # the pallor (grey-green under the brown)
HAIR = [(14, 11, 10), (30, 24, 21), (52, 42, 36), (78, 64, 54)]
POLO = [(10, 15, 18), (22, 31, 37), (34, 46, 54), (50, 66, 74), (70, 90, 98)]
HIVIS = [(70, 70, 30), (124, 122, 58), (176, 172, 102)]
TROUSER = [(8, 9, 11), (18, 20, 24), (30, 33, 38), (44, 48, 54)]
SHOE = [(6, 6, 7), (18, 18, 20), (40, 40, 44)]
BONE = [(96, 74, 58), (150, 128, 100), (206, 190, 158), (236, 226, 200)]
MUSCLE = [(34, 4, 10), (72, 10, 18), (112, 22, 28), (150, 40, 42), (182, 70, 66)]
FASCIA = (196, 172, 168)
FATC = (198, 168, 104)
# Blood is darker, more saturated and glossier than any of the flesh.
BLOOD = [(22, 0, 3), (58, 0, 6), (96, 2, 10), (132, 6, 16)]
BLOOD_SPEC = 1.0
METAL = [(14, 14, 16), (40, 42, 46), (92, 96, 104), (180, 186, 194), (240, 242, 246)]


def rng_for(seed):
    return np.random.default_rng(seed)


# ---------------------------------------------------------------- geometry
def grid(w, h, ox=0.0, oy=0.0):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return xx + ox, yy + oy


def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ell(xx, yy, cx, cy, rx, ry, rot=0.0):
    """Normalised distance to an ellipse's centre (1 on its edge)."""
    c, s = math.cos(rot), math.sin(rot)
    dx, dy = xx - cx, yy - cy
    u = (dx * c + dy * s) / rx
    v = (-dx * s + dy * c) / ry
    return np.sqrt(u * u + v * v)


def dome(d):
    """A rounded bump: 1 in the middle, 0 at the edge (d = 1)."""
    return np.sqrt(np.clip(1.0 - d * d, 0.0, 1.0))


def edge_aa(d, px=1.2, scale=1.0):
    """Anti-aliased inside mask for a normalised distance (scale: px per unit)."""
    return np.clip((1.0 - d) * scale / px + 0.5, 0.0, 1.0)


def seg(xx, yy, x0, y0, x1, y1):
    """Distance to a segment and the position along it (0..1)."""
    dx, dy = x1 - x0, y1 - y0
    L2 = max(1e-6, dx * dx + dy * dy)
    t = np.clip(((xx - x0) * dx + (yy - y0) * dy) / L2, 0.0, 1.0)
    px, py = x0 + t * dx, y0 + t * dy
    return np.sqrt((xx - px) ** 2 + (yy - py) ** 2), t


def capsule(xx, yy, x0, y0, x1, y1, r0, r1):
    """Normalised distance to a tapered capsule (1 on its surface)."""
    d, t = seg(xx, yy, x0, y0, x1, y1)
    r = r0 + (r1 - r0) * t
    return d / np.maximum(r, 1e-3), t, r


def bezier(p0, p1, p2, p3, n=40):
    out = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def tube(w, h, pts, r0, r1, ox=0.0, oy=0.0):
    """A tapered tube along a polyline -> (normalised distance, t along)."""
    xx, yy = grid(w, h, ox, oy)
    best = np.full((h, w), 9.0, np.float32)
    tt = np.zeros((h, w), np.float32)
    n = len(pts) - 1
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        ra = r0 + (r1 - r0) * (i / n)
        rb = r0 + (r1 - r0) * ((i + 1) / n)
        d, t = seg(xx, yy, x0, y0, x1, y1)
        r = ra + (rb - ra) * t
        dn = d / np.maximum(r, 1e-3)
        m = dn < best
        best = np.where(m, dn, best)
        tt = np.where(m, (i + t) / n, tt)
    return best, tt


def tube_in(cv, pts, r0, r1, margin=3.0):
    """tube() over only the polyline's bounding box (far faster on big canvases).
    -> (normalised distance, t along), full canvas size (9 / 0 outside)."""
    rmax = max(r0, r1) + margin
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0 = int(max(0, math.floor(min(xs) - rmax - cv.ox)))
    x1 = int(min(cv.w, math.ceil(max(xs) + rmax - cv.ox)))
    y0 = int(max(0, math.floor(min(ys) - rmax - cv.oy)))
    y1 = int(min(cv.h, math.ceil(max(ys) + rmax - cv.oy)))
    d = np.full((cv.h, cv.w), 9.0, np.float32)
    t = np.zeros((cv.h, cv.w), np.float32)
    if x1 > x0 and y1 > y0:
        dd, tt = tube(x1 - x0, y1 - y0, pts, r0, r1, cv.ox + x0, cv.oy + y0)
        d[y0:y1, x0:x1] = dd
        t[y0:y1, x0:x1] = tt
    return d, t


def poly_mask(w, h, pts, ox=0.0, oy=0.0, ss=3):
    img = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(img).polygon([((x - ox) * ss, (y - oy) * ss) for x, y in pts], fill=255)
    return np.asarray(img.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def lines_mask(w, h, polylines, width, ox=0.0, oy=0.0, ss=3):
    img = Image.new("L", (w * ss, h * ss), 0)
    dr = ImageDraw.Draw(img)
    for pts in polylines:
        dr.line([((x - ox) * ss, (y - oy) * ss) for x, y in pts], fill=255, width=max(1, int(round(width * ss))))
    return np.asarray(img.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def gblur(a, r):
    """Gaussian blur of a float field (no rescaling games)."""
    if r <= 0:
        return a
    k = int(math.ceil(r * 3.0))
    x = np.arange(-k, k + 1, dtype=np.float32)
    g = np.exp(-x * x / (2.0 * r * r))
    g /= g.sum()
    h, w = a.shape
    p = np.pad(a.astype(np.float32), k, mode="edge")
    tmp = np.zeros((h + 2 * k, w), np.float32)
    for i in range(2 * k + 1):
        tmp += g[i] * p[:, i:i + w]
    out = np.zeros((h, w), np.float32)
    for i in range(2 * k + 1):
        out += g[i] * tmp[i:i + h, :]
    return out


def pillow(mask, r):
    """A soft rounded height for a flat mask: 0 at the edge, 1 deep inside."""
    b = gblur(mask, r)
    return np.clip((b - 0.5) * 2.0, 0.0, 1.0) ** 0.6


def nz(w, h, cell, seed, octaves=3):
    return gf.noise(w, h, cell, rng_for(seed), octaves)


# ---------------------------------------------------------------- canvas
class Canvas:
    """RGB + height (px) + specular + alpha, painted back to front."""

    def __init__(self, w, h, ox=0.0, oy=0.0):
        self.w, self.h, self.ox, self.oy = w, h, ox, oy
        self.rgb = np.zeros((h, w, 3), np.float32)
        self.hgt = np.zeros((h, w), np.float32)
        self.spec = np.zeros((h, w), np.float32)
        self.a = np.zeros((h, w), np.float32)

    def grid(self):
        return grid(self.w, self.h, self.ox, self.oy)

    def put(self, m, rgb, hgt, spec, alpha=1.0):
        """Straight-alpha 'over': colour, height and gloss are what's painted,
        weighted by coverage (never blended with the transparent black)."""
        m = np.clip(m * alpha, 0.0, 1.0)
        rgb = np.asarray(rgb, np.float32)
        if rgb.ndim == 1:
            rgb = np.broadcast_to(rgb[None, None, :], self.rgb.shape)
        hgt = np.broadcast_to(np.asarray(hgt, np.float32), self.hgt.shape)
        spec = np.broadcast_to(np.asarray(spec, np.float32), self.spec.shape)
        a_old = self.a
        a_new = m + a_old * (1.0 - m)
        wo = a_old * (1.0 - m)
        inv = 1.0 / np.maximum(a_new, 1e-4)
        self.rgb = (rgb * m[..., None] + self.rgb * wo[..., None]) * inv[..., None]
        # Height: where nothing was painted, the new surface's height carries
        # right out (so the normal map has no cliff at the alpha edge).
        k = np.where(a_old < 1e-3, (m > 1e-3).astype(np.float32), m * inv)
        self.hgt = self.hgt * (1.0 - k) + hgt * k
        self.spec = (spec * m + self.spec * wo) * inv
        self.a = a_new

    def base(self, hgt):
        """Set the height everywhere before painting (frames that blend in)."""
        self.hgt = np.broadcast_to(np.asarray(hgt, np.float32), self.hgt.shape).copy()

    def tint(self, m, rgb, k):
        """Mix colour in where m (no shape change)."""
        m = np.clip(m * k, 0, 1)[..., None]
        self.rgb = self.rgb * (1 - m) + np.asarray(rgb, np.float32)[None, None, :] * m

    def bump(self, m, dh):
        self.hgt = self.hgt + m * dh

    def wet(self, m, s):
        self.spec = np.maximum(self.spec, m * s)


# ---------------------------------------------------------------- pixel bake
# Everything is drawn at stage resolution (above), then baked down to the
# game's pixel look: 1 texel = PX stage px, hard alpha, the colours snapped to
# a palette built from the worker's own sprite and zone 4's flesh, and a dark
# 1-texel outline on solid parts, like the worker has. The ending shows these
# at whole-number zooms on a low-res canvas, so it's the same chunky pixels
# as the game, just closer.
PX = 4
PALETTE = np.array([
    # outline, near-blacks
    (8, 8, 10), (16, 12, 14), (26, 21, 19),
    # skin (the worker's ramp + a highlight + the pallor he's got now)
    (204, 172, 146), (162, 128, 104), (134, 102, 82), (98, 72, 58), (78, 58, 46), (54, 40, 34),
    (176, 160, 140), (138, 122, 106), (100, 88, 80),
    # hair
    (62, 49, 41), (42, 33, 29),
    # the polo
    (84, 106, 114), (64, 84, 92), (48, 64, 72), (34, 46, 54), (26, 34, 40),
    # hi-vis, the badge
    (196, 194, 100), (176, 174, 78), (140, 140, 56), (96, 96, 40), (222, 222, 206), (196, 196, 180), (150, 150, 138),
    # trousers, boots
    (50, 50, 52), (42, 46, 52), (30, 33, 38), (21, 23, 27), (14, 15, 18),
    # flesh (zone 4's walls)
    (176, 84, 92), (150, 56, 66), (128, 38, 50), (110, 28, 42), (97, 24, 39), (83, 20, 37), (65, 16, 35), (44, 12, 26), (28, 8, 16),
    # vessels
    (84, 80, 132), (60, 58, 104), (40, 38, 74),
    # bone, rib, teeth
    (226, 212, 184), (196, 176, 146), (150, 128, 104), (104, 84, 70),
    # blood: darker, more saturated than the flesh
    (210, 26, 32), (164, 10, 20), (120, 4, 14), (78, 2, 10), (44, 0, 6),
    # eyes, lips, tongue
    (224, 212, 200), (180, 156, 150), (196, 96, 100), (98, 66, 40), (58, 36, 24), (132, 84, 92), (110, 26, 36),
    # the torch
    (236, 240, 248), (172, 178, 188), (110, 114, 124), (66, 70, 78), (36, 38, 44),
], np.float32)
OUTLINE = (8, 8, 10)
NO_OUTLINE = {"wall", "eyes", "jaw", "badge", "pool", "splat_0", "splat_1", "splat_2", "drop"}
# Big surfaces get the lone-pixel cleanup; parts where one pixel is the point
# (pupils, teeth, knuckles, the lens, splatter) don't.
DESPECKLE = {"wall", "torso", "legs", "head", "arm_upper", "arm_fore"}


def despeckle(rgb, solid, passes=2):
    """A texel whose colour none of its 4 neighbours share takes the colour
    most of them have (the noise palette-snapping leaves behind)."""
    for _ in range(passes):
        p = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        nb = [p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]]
        same = np.zeros(solid.shape, bool)
        for n in nb:
            same |= np.all(n == rgb, -1)
        best = nb[0].copy()
        best_n = np.zeros(solid.shape, np.int32)
        for n in nb:
            cnt = sum(np.all(m == n, -1).astype(np.int32) for m in nb)
            take = cnt > best_n
            best[take] = n[take]
            best_n = np.maximum(best_n, cnt)
        fix = ~same & solid & (best_n >= 2)
        rgb = np.where(fix[..., None], best, rgb)
    return rgb


def _lab(rgb):
    c = np.asarray(rgb, np.float32) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    x = c[..., 0] * 0.4124 + c[..., 1] * 0.3576 + c[..., 2] * 0.1805
    y = c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722
    z = c[..., 0] * 0.0193 + c[..., 1] * 0.1192 + c[..., 2] * 0.9505
    f = lambda t: np.where(t > 0.008856, np.cbrt(t), 7.787 * t + 16 / 116)
    fx, fy, fz = f(x / 0.9505), f(y), f(z / 1.089)
    return np.stack([116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)], -1)


_PAL_LAB = _lab(PALETTE)


def quantize(rgb):
    lab = _lab(rgb).reshape(-1, 1, 3)
    idx = ((lab - _PAL_LAB[None]) ** 2).sum(2).argmin(1)
    return PALETTE[idx].reshape(rgb.shape)


def _blocks(a, w4, h4):
    return a.reshape(h4, PX, w4, PX, *a.shape[2:])


def pixelize(cv, outline=True, clean=False):
    """Stage-res Canvas -> texel Canvas (1 texel = PX px)."""
    w4, h4 = -(-cv.w // PX), -(-cv.h // PX)
    def pad(a):
        out = np.zeros((h4 * PX, w4 * PX) + a.shape[2:], np.float32)
        out[:cv.h, :cv.w] = a
        if a.ndim == 2 and a is cv.hgt:         # carry the height into the pad
            out[cv.h:, :cv.w] = a[-1:, :]
            out[:, cv.w:] = out[:, cv.w - 1:cv.w]
        return out
    a = _blocks(pad(cv.a), w4, h4).mean((1, 3))
    wsum = np.maximum(a, 1e-4)
    al = _blocks(pad(cv.a), w4, h4)
    rgb = (_blocks(pad(cv.rgb), w4, h4) * al[..., None]).sum((1, 3)) / (al.sum((1, 3))[..., None] + 1e-4)
    spec = (_blocks(pad(cv.spec), w4, h4) * al).sum((1, 3)) / (al.sum((1, 3)) + 1e-4)
    hgt = _blocks(pad(cv.hgt), w4, h4).mean((1, 3)) / PX
    solid = a >= 0.5
    out = Canvas(w4, h4)
    out.rgb = quantize(rgb)
    if clean:
        out.rgb = despeckle(out.rgb, solid)
    out.hgt = hgt
    out.spec = spec * solid
    out.a = solid.astype(np.float32)
    if outline:
        p = np.pad(solid, 1)
        near = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        ring = near & ~solid
        out.rgb[ring] = OUTLINE
        out.a[ring] = 1.0
        out.spec[ring] = 0.0
    return out


def write(name, cv, shininess=0.7, strength=0.55, spec_color=(1.0, 0.95, 0.95), alpha=None):
    ol = name not in NO_OUTLINE
    cl = name in DESPECKLE
    if getattr(cv, "frames", None):
        px = [pixelize(f, ol, cl) for f in cv.frames]
        cv = sheet(px, raw=True)
    else:
        cv = pixelize(cv, ol, cl)
    gf.write_canvas(name, cv.rgb, cv.hgt, cv.spec, alpha=cv.a, shininess=shininess, strength=strength,
                    spec_color=spec_color)


def sheet(frames, raw=False):
    """Frames (Canvas each, same size) -> one Canvas laid out left to right
    (write() bakes each frame on its own, so nothing bleeds between them)."""
    w, h = frames[0].w, frames[0].h
    s = Canvas(w * len(frames), h)
    for i, f in enumerate(frames):
        s.rgb[:, i * w:(i + 1) * w] = f.rgb
        s.hgt[:, i * w:(i + 1) * w] = f.hgt
        s.spec[:, i * w:(i + 1) * w] = f.spec
        s.a[:, i * w:(i + 1) * w] = f.a
    if not raw:
        s.frames = frames
    return s


def place(name, x, y, w, h, frames=1, pivot=None, extra=None):
    d = {"pos": [x, y], "size": [w, h], "frames": frames}
    if pivot is not None:
        d["pivot"] = pivot
    if extra:
        d.update(extra)
    LAYOUT["parts"][name] = d


# ---------------------------------------------------------------- shared materials
def blood_paint(cv, m, seed, depth=1.2, dry=0.0):
    """Blood over whatever's there: very dark, saturated, a high gloss on top,
    a little thickness (it beads)."""
    w, h = cv.w, cv.h
    n = nz(w, h, 5, seed, 2)
    tone = np.clip(0.25 + n * 0.6 + gblur(m, 2.0) * 0.3 - dry * 0.3, 0, 1)
    col = gf.ramp(BLOOD, tone)
    k = np.clip(m, 0, 1)
    cv.rgb = cv.rgb * (1 - k[..., None]) + col * k[..., None]
    cv.hgt = cv.hgt + gblur(k, 1.2) * depth
    cv.spec = cv.spec * (1 - k) + k * BLOOD_SPEC * (1.0 - dry * 0.6)


def drips(w, h, seed, starts, length=(20, 60), width=(1.2, 2.6), ox=0.0, oy=0.0):
    """Runs of blood straight down from each start, a bead at the end."""
    r = rng_for(seed)
    lines, beads = [], []
    for (x, y) in starts:
        L = r.uniform(*length)
        wd = r.uniform(*width)
        pts = [(x, y)]
        cx = x
        for k in range(1, 12):
            cx += r.normal(0, 0.35)
            pts.append((cx, y + L * k / 11))
        lines.append((pts, wd))
        beads.append((cx, y + L, wd * 1.25))
    img = Image.new("L", (w * 3, h * 3), 0)
    dr = ImageDraw.Draw(img)
    for pts, wd in lines:
        dr.line([((px - ox) * 3, (py - oy) * 3) for px, py in pts], fill=255, width=max(1, int(wd * 3)))
    for bx, by, br in beads:
        dr.ellipse(((bx - ox - br) * 3, (by - oy - br * 1.2) * 3, (bx - ox + br) * 3, (by - oy + br * 1.3) * 3), fill=255)
    return np.asarray(img.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def tissue_fill(cv, m, seed, base=0.42, relief=3.0, wet=0.85, vessels=True, lift=0.0):
    """Wet living tissue (the wall's) over a mask."""
    w, h = cv.w, cv.h
    r = rng_for(seed)
    shade, hgt = gf.tissue(w, h, r, base=base)
    veins = gf.grow_vessels(w, h, r, [(r.uniform(0, w), r.uniform(0, h), r.uniform(0, 6.28)) for _ in range(5)], 2.2,
                            branch=0.02) if vessels else ()
    arts = gf.grow_vessels(w, h, r, [(r.uniform(0, w), r.uniform(0, h), r.uniform(0, 6.28)) for _ in range(3)], 1.6,
                           branch=0.02) if vessels else ()
    rgb, height, spec = gf.compose(shade, hgt, r, veins=veins, arteries=arts)
    cv.put(m, rgb, height * relief + lift, np.clip(spec * wet + 0.1, 0, 1))


# ---------------------------------------------------------------- the wall
WALL_RIBS = [384, 449, 514, 579, 644, 709]       # the wall's ribs (y at the middle)
HIS_RIBS = [478, 543, 608, 668]                   # his, between them


def wall_rib_y(y0, x):
    return y0 - 30.0 * ((x - 320.0) / 320.0) ** 2


def build_wall():
    cv = Canvas(W, H)
    r = rng_for(101)
    xx, yy = cv.grid()
    shade, hgt = gf.tissue(W, H, r, base=0.36, folds=0.14, fold_axis="x", fold_scale=46.0)
    veins = gf.grow_vessels(W, H, r, [(r.uniform(0, W), r.uniform(0, 900), r.uniform(0, 6.28)) for _ in range(16)], 3.4,
                            branch=0.016)
    arts = gf.grow_vessels(W, H, r, [(r.uniform(0, W), r.uniform(0, 900), r.uniform(0, 6.28)) for _ in range(10)], 2.6,
                           branch=0.018)
    base_rgb, _, _ = gf.compose(shade, hgt, rng_for(102))
    rgb, height, spec = gf.compose(shade, hgt, r, veins=veins, arteries=arts, bump_vessels=0.5)
    rgb = base_rgb * 0.4 + rgb * 0.6           # the vessels sit under the lining
    cv.put(np.ones((H, W), np.float32), rgb, height * 5.0, spec * 0.85)
    # The wall's ribs: bony arches under a stretched wet lining. The bone
    # shows through where the lining's thin; in places they sink back into
    # the wall altogether.
    for i, y0 in enumerate(WALL_RIBS):
        ry = wall_rib_y(y0, xx) + (nz(W, H, 60, 200 + i, 2) - 0.5) * 14.0
        thick = 7.0 + nz(W, H, 50, 205 + i, 2) * 6.0
        d = np.abs(yy - ry) / thick
        show = sstep(0.28, 0.5, nz(W, H, 90, 215 + i, 2))          # where it surfaces
        m = edge_aa(d, 1.0, 9.0) * show
        thin = np.clip((nz(W, H, 14, 220 + i, 3) - 0.48) * 3.0, 0, 1) * dome(d)
        lining = gf.ramp(gf.TISSUE, 0.48 + dome(d) * 0.32 + (nz(W, H, 5, 225 + i, 2) - 0.5) * 0.2)
        bone = gf.ramp(BONE, 0.3 + dome(d) * 0.5)
        col = lining * (1 - thin[..., None] * 0.7) + bone * thin[..., None] * 0.7
        cv.put(m, col, cv.hgt + dome(d) * thick * 0.8 * show, 0.7 + dome(d) * 0.3)
        # The muscle between ribs pulls into a dark crease above and below.
        crease = np.exp(-((np.abs(yy - ry) - thick - 2.0) ** 2) / 7.0) * show
        cv.rgb *= (1 - crease[..., None] * 0.5)
        cv.hgt -= crease * 2.5
    # Intercostal fibres (horizontal striations) between the ribs, behind him.
    fib = (np.sin(yy * 1.9 + nz(W, H, 12, 230, 2) * 9.0) * 0.5 + 0.5) * sstep(380, 420, yy) * (1 - sstep(700, 740, yy))
    cv.hgt += fib * 0.8
    cv.tint(fib * 0.6, MUSCLE[1], 0.35)
    # The floor: from 1000 down. Darker, wetter, lumpy, grown up into mounds.
    fy = 1006.0 + (nz(W, 1, 30, 240, 2)[0] - 0.5) * 18.0
    fm = sstep(fy[None, :] - 6.0, fy[None, :] + 6.0, yy)
    fshade, fh = gf.tissue(W, H, rng_for(241), base=0.3)
    frgb, fheight, fspec = gf.compose(fshade, fh, rng_for(242))
    cv.put(fm, frgb * 0.8, fheight * 6.0 + (yy - 1000) * 0.0, np.clip(fspec + 0.15, 0, 1))
    crease = np.exp(-((yy - fy[None, :]) ** 2) / 14.0)
    cv.rgb *= (1 - crease[..., None] * 0.7)
    # Old blood soaked into the floor (dark, still wet).
    fb = np.clip((nz(W, H, 26, 243, 3) - 0.5) * 3.0, 0, 1) * fm
    blood_paint(cv, fb * 0.8, 244, depth=0.6, dry=0.3)
    # Darker towards the top and the sides (it goes on further than the light).
    vig = np.clip(1.0 - (np.abs(xx - 320) / 330.0) ** 2.2 * 0.55, 0.3, 1) * np.clip(0.55 + yy / 900.0, 0.4, 1)
    cv.rgb *= vig[..., None]
    write("wall", cv, shininess=0.55)
    place("wall", 0, 0, W, H)


# ---------------------------------------------------------------- the legs
LEG_X0, LEG_Y0, LEG_W, LEG_H = 200, 690, 240, 400


def build_legs():
    cv = Canvas(LEG_W, LEG_H, LEG_X0, LEG_Y0)
    xx, yy = cv.grid()
    w, h = LEG_W, LEG_H
    # Two trouser legs (slightly apart, the weight on his left).
    legs = [
        [(262, 700), (318, 700), (314, 760), (300, 880), (300, 1000), (266, 1000), (264, 880), (258, 760)],
        [(322, 700), (378, 700), (384, 760), (380, 880), (372, 1002), (338, 1002), (336, 880), (326, 760)],
    ]
    for i, pts in enumerate(legs):
        m = poly_mask(w, h, pts, LEG_X0, LEG_Y0)
        ph = pillow(m, 9.0)
        # Fabric: a fine twill, wrinkles bunched at the knee and the ankle.
        twill = (np.sin((xx + yy) * 1.3) * 0.5 + 0.5) * 0.25
        knee = np.exp(-((yy - 880) ** 2) / 300.0)
        ankle = np.exp(-((yy - 975) ** 2) / 250.0)
        wr = np.sin(yy * 0.55 + nz(w, h, 14, 300 + i, 2) * 8.0) * (knee * 1.6 + ankle * 1.2 + 0.25)
        n = nz(w, h, 8, 310 + i, 3)
        tone = np.clip(0.25 + ph * 0.45 + wr * 0.12 + (n - 0.5) * 0.25 + twill * 0.2, 0, 1)
        cv.put(m, gf.ramp(TROUSER, tone), ph * 16.0 + wr * 1.6 + twill * 0.3, 0.12 + twill * 0.1)
    # The inner-leg shadow.
    gap = np.exp(-((xx - 320) ** 2) / 30.0) * sstep(720, 760, yy)
    cv.rgb *= (1 - gap[..., None] * 0.6)
    # Belt + buckle.
    belt = edge_aa(np.abs(yy - 706) / 7.0, 1.0, 7.0) * sstep(254, 260, xx) * (1 - sstep(380, 386, xx))
    cv.put(belt, gf.ramp(SHOE, 0.3 + dome(np.abs(yy - 706) / 7.0) * 0.5), cv.hgt + 15.0 + dome(np.abs(yy - 706) / 7.0) * 2.0, 0.35)
    buckle = edge_aa(np.maximum(np.abs(xx - 320) / 11.0, np.abs(yy - 706) / 8.0), 1.0, 8.0)
    hole = edge_aa(np.maximum(np.abs(xx - 320) / 6.0, np.abs(yy - 706) / 3.5), 1.0, 3.5)
    cv.put(buckle * (1 - hole), gf.ramp(METAL, 0.65 + (nz(w, h, 3, 320, 2) - 0.5) * 0.4), cv.hgt + 3.0, 1.0)
    # Boots (only the tops show; the rest is under the growth).
    for bx in (283, 355):
        d = ell(xx, yy, bx, 1006, 26, 18)
        m = edge_aa(d, 1.0, 18.0)
        cv.put(m, gf.ramp(SHOE, 0.2 + dome(d) * 0.6), dome(d) * 10.0 + 6.0, 0.5 + dome(d) * 0.4)
        # Laces + the scuffed toe cap catching the light.
        lace = (np.sin((yy - 990) * 1.6) > 0.6) * (np.abs(xx - bx) < 5) * m * (yy < 1000)
        cv.tint(lace.astype(np.float32), (60, 58, 54), 0.8)
    # The floor's growth: mounds of wall-flesh swallowing the boots, climbing
    # the trouser legs in tendrils.
    wob = (nz(w, h, 10, 330, 3) - 0.5) * 0.5
    mounds = np.zeros((h, w), np.float32)
    for bx, by, rx, ry in ((283, 1004, 48, 26), (357, 1006, 46, 25), (320, 1016, 40, 16), (248, 1022, 40, 14), (392, 1022, 40, 14)):
        d = ell(xx, yy, bx, by, rx, ry) + wob
        mounds = np.maximum(mounds, edge_aa(d, 1.2, ry))
    # (fades into the floor below, which is the wall layer's)
    mounds *= 1.0 - sstep(1030, 1060, yy)
    tm = np.zeros((h, w), np.float32)
    r = rng_for(331)
    tendrils = []
    for k in range(9):
        x0 = r.uniform(262, 378)
        top = r.uniform(800, 930)
        pts = [(x0, 1000)]
        x = x0
        for j in range(1, 10):
            x += r.normal(0, 2.4)
            pts.append((x, 1000 - (1000 - top) * j / 9))
        tendrils.append(pts)
    for pts in tendrils:
        d, t = tube(w, h, pts, 4.2, 0.8, LEG_X0, LEG_Y0)
        tm = np.maximum(tm, edge_aa(d, 1.0, 3.0))
    legs_a = cv.a.copy()
    grow = np.maximum(mounds, tm * legs_a)
    tissue_fill(cv, grow, 332, base=0.4, relief=4.0, lift=cv.hgt * (1 - mounds) + 8.0 + pillow(mounds, 6.0) * 8.0)
    # Where it meets the cloth: a raw red seam, and the hems soaked.
    seam = np.clip(gblur(grow, 1.5) - grow, 0, 1) * 3.0 * legs_a
    cv.tint(seam, MUSCLE[2], 0.8)
    soak = sstep(930, 990, yy) * legs_a * (1 - grow) * np.clip(nz(w, h, 9, 333, 2) * 1.6, 0, 1)
    blood_paint(cv, soak * 0.75, 334, depth=0.2, dry=0.2)
    write("legs", cv, shininess=0.6)
    place("legs", LEG_X0, LEG_Y0, LEG_W, LEG_H)


# ---------------------------------------------------------------- the torso
TX0, TY0, TW, TH = 40, 392, 560, 346
SHOULDER_R = (232, 452)      # his right (screen left): the puppet arm's root
SHOULDER_L = (408, 452)
ELBOW_L = (474, 574)          # where his left arm goes into the wall
BADGE_AT = (352, 492)         # the badge's middle (exhaled)
BREATH_FRAMES = 8


def half_width(y, b):
    """Half the width of his torso at y (b = breath 0..1)."""
    ys = [440, 452, 470, 492, 520, 560, 610, 660, 712]
    ws = [84, 90, 88, 79, 80, 76, 69, 64, 65]
    hw = float(np.interp(y, ys, ws))
    chest = math.exp(-((y - 505) ** 2) / 2400.0)
    return hw + b * 4.0 * chest


def shoulder_y(x, b):
    """The top of his shoulders at x: a slope from the neck out to the
    deltoid's round."""
    dx = abs(x - 320.0)
    if dx < 24:
        return 432.0 - b
    k = (dx - 24.0) / 66.0
    return 432.0 + 14.0 * k ** 1.3 + 10.0 * max(0.0, k - 0.75) ** 2 * 16.0 - b * 1.5


def torso_outline(b, rag=0.0, seed=0):
    left, right = [], []
    for y in np.linspace(456, 712, 40):
        hw = half_width(y, b)
        left.append((320 - hw, y))
        right.append((320 + hw, y))
    top = [(x, shoulder_y(x, b)) for x in np.linspace(320 - half_width(452, b), 320 + half_width(452, b), 30)]
    return top + right + list(reversed(left))


RIB_VAR = {(-1, 0): (6, -4, 0.0), (-1, 1): (-14, 6, 0.55), (-1, 2): (10, 0, 0.0), (-1, 3): (-26, 4, 0.0),
           (1, 0): (-8, 2, 0.0), (1, 1): (12, -3, 0.0), (1, 2): (-20, 5, 0.62), (1, 3): (4, 0, 0.0)}


def rib_curve(side, i, b):
    """One of his ribs, root at his flank, tip between the wall's ribs.
    RIB_VAR: (length change, droop, broken at t) per rib: no two the same."""
    dl, droop, _ = RIB_VAR[(side, i)]
    y = HIS_RIBS[i]
    hw = half_width(y, b)
    root = (320 + side * (hw - 10), y)
    spread = 1.0 + b * 0.05
    p1 = (320 + side * (hw + 46 * spread), y - 22 - b * 3 + droop * 0.5)
    p2 = (320 + side * (hw + (118 + dl * 0.6) * spread), y - 10 + b * 4 + droop)
    tip = (320 + side * (hw + (168 + dl) * spread - i * 6), y + 16 + b * 2 + droop)
    return bezier(root, p1, p2, tip, 36)


def torso_frame(b, fi):
    cv = Canvas(TW, TH, TX0, TY0)
    xx, yy = cv.grid()
    w, h = TW, TH
    # 1) The opened back: a raw cavity at each flank, behind everything.
    cav = np.zeros((h, w), np.float32)
    for side in (-1, 1):
        pts = []
        for y in np.linspace(466, 704, 20):
            pts.append((320 + side * (half_width(y, b) + 6), y))
        d, t = tube_in(cv, pts, 30, 12)
        cav = np.maximum(cav, edge_aa(d + (nz(w, h, 12, 400 + side, 3) - 0.5) * 0.7, 1.0, 20.0))
    mus = nz(w, h, 6, 405, 3)
    lumps = nz(w, h, 4, 409, 3)
    warp = nz(w, h, 14, 404, 2) * 14.0
    fibres = (np.sin((yy * 0.55 + xx * 0.3) + warp) * 0.5 + 0.5) * 0.5 + lumps * 0.5
    crev = np.clip((0.42 - lumps) * 4.0, 0, 1)
    col = gf.ramp(MUSCLE, np.clip(0.12 + fibres * 0.5 + (mus - 0.5) * 0.4 - crev * 0.3, 0, 1))
    fat = np.clip((nz(w, h, 5, 406, 3) - 0.66) * 4.0, 0, 1) * 0.7
    col = col * (1 - fat[..., None] * 0.6) + np.array(FATC, np.float32) * fat[..., None] * 0.6
    cv.put(cav, col, 4.0 + lumps * 4.0 - crev * 3.0 + pillow(cav, 5.0) * 6.0, 0.7 + fibres * 0.2)
    blood_paint(cv, cav * np.clip((nz(w, h, 11, 407, 2) - 0.35) * 2.5, 0, 1), 408, depth=1.0)
    # 2) Membranes: thin wet sheets stretched between his ribs, half see-through.
    for side in (-1, 1):
        for i in range(len(HIS_RIBS) - 1):
            a = rib_curve(side, i, b)[:27]
            c = rib_curve(side, i + 1, b)[:27]
            m = poly_mask(w, h, a + list(reversed(c)), TX0, TY0)
            holes = np.clip((nz(w, h, 16, 410 + i * 3 + side, 2) - 0.66) * 6.0, 0, 1)
            stretch = np.sin((xx - 320) * 0.08 * side + yy * 0.02) * 0.5 + 0.5
            mcol = gf.ramp(gf.TISSUE, 0.56 + stretch * 0.18) * 0.8 + np.array((200, 90, 100), np.float32) * 0.2
            cv.put(m * (1 - holes), mcol, cv.hgt + 3.0 + stretch * 0.6, 0.95, alpha=0.5)
            # Torn muscle near the root.
            root = m * np.clip(1.0 - np.abs(xx - (320 + side * half_width(HIS_RIBS[i], b))) / 50.0, 0, 1)
            cv.put(root, gf.ramp(MUSCLE, 0.3 + fibres * 0.4), cv.hgt + 2.0 + fibres, 0.85, alpha=0.9)
    # 3) His ribs, bent out sideways, the tips hooked between the wall's.
    for side in (-1, 1):
        for i in range(len(HIS_RIBS)):
            pts = rib_curve(side, i, b)
            brk = RIB_VAR[(side, i)][2]
            th = 6.5 + ((i * 7 + side * 3) % 5) * 0.4
            d, t = tube_in(cv, pts, th, 4.0)
            m = edge_aa(d, 1.0, 5.0)
            if brk > 0.0:
                # Snapped: a gap, jagged ends, the far piece hanging on gristle.
                jag = (nz(w, h, 2, 425 + i, 1) - 0.5) * 0.06
                m = m * (1.0 - (np.abs(t - brk + jag) < 0.035))
            rough = nz(w, h, 4, 420 + i + side * 7, 2)
            tone = 0.22 + dome(d) * 0.42 + (rough - 0.5) * 0.3 - t * 0.04
            col = gf.ramp(BONE, tone)
            # Cartilage tips: bluish pale, glossier.
            tipk = sstep(0.84, 0.96, t)[..., None]
            col = col * (1 - tipk) + np.array((168, 160, 176), np.float32) * tipk
            cv.put(m, col, 8.0 + dome(d) * 6.0, 0.8 + dome(d) * 0.2)
            # Shreds of pink tissue still on the bone.
            shred = m * np.clip((nz(w, h, 5, 427 + i * 2 + side, 3) - 0.5) * 4.0, 0, 1)
            cv.put(shred, gf.ramp(gf.TISSUE, 0.5 + rough * 0.25), cv.hgt + 0.8, 0.95, alpha=0.85)
            # Blood: thick near the root, coated along the underside, a drip
            # hanging off the lowest point.
            ys_curve = np.interp(xx, [p[0] for p in pts][::side], [p[1] for p in pts][::side])
            under = m * np.clip((d - 0.05) * 2.0, 0, 1) * (yy > ys_curve)
            rootb = m * (1 - sstep(0.2, 0.55, t + (rough - 0.5) * 0.3))
            blots = m * np.clip((nz(w, h, 7, 433 + i, 2) - 0.55) * 4.0, 0, 1)
            blood_paint(cv, np.clip(under * 0.85 + rootb + blots, 0, 1), 430 + i, depth=0.8)
            low = max(pts, key=lambda p: p[1])
            dm = drips(w, h, 440 + i + side, [(low[0], low[1] + 4)], length=(6, 22), width=(1.6, 2.4), ox=TX0, oy=TY0)
            blood_paint(cv, dm, 445 + i, depth=1.2)
    # 4) The wall's ribs pass in FRONT of every other tip (they're locked in).
    for side in (-1, 1):
        for i in range(len(HIS_RIBS)):
            if (i + (side > 0)) % 2:
                continue
            tip = rib_curve(side, i, b)[-1]
            seg_pts = []
            for k in range(13):
                x = tip[0] - 40 + k * 6.6
                seg_pts.append((x, wall_rib_y(WALL_RIBS[i + 1], x) + 2))
            d, t = tube_in(cv, seg_pts, 8.0, 8.0)
            fade = sstep(0.0, 0.3, t) * (1 - sstep(0.7, 1.0, t))
            m = edge_aa(d, 1.0, 8.0) * fade
            lin = gf.ramp(gf.TISSUE, 0.48 + dome(d) * 0.32 + (nz(w, h, 5, 455 + i, 2) - 0.5) * 0.2)
            cv.put(m, lin, cv.hgt * (1 - m) + (12.0 + dome(d) * 6.0) * m, 0.9)
            crease = np.exp(-((d - 1.15) ** 2) / 0.03) * fade
            cv.rgb *= (1 - crease[..., None] * 0.5)
    # 5) Strands: tissue strings from his ribs to the wall, sagging, wet.
    r = rng_for(450)
    strands = []
    for side in (-1, 1):
        for i in range(len(HIS_RIBS)):
            pts = rib_curve(side, i, b)
            for k in range(2):
                a = pts[int(r.uniform(10, 30))]
                ex = a[0] + side * r.uniform(30, 70)
                ey = wall_rib_y(WALL_RIBS[min(len(WALL_RIBS) - 1, i + k)], ex)
                sag = r.uniform(6, 16) + b * 3
                strands.append(bezier(a, (a[0] + side * 10, a[1] + sag), (ex - side * 10, ey + sag), (ex, ey), 16))
    for pts in strands:
        d, t = tube_in(cv, pts, 1.6, 1.0)
        m = edge_aa(d, 0.8, 1.4)
        cv.put(m, gf.ramp(gf.TISSUE, 0.75), cv.hgt + 14.0, 1.0, alpha=0.85)
    # 6) The shirt: the front of him, torn ragged at the flanks.
    body = poly_mask(w, h, torso_outline(b), TX0, TY0)
    rag = nz(w, h, 3, 460, 2) * 0.6 + nz(w, h, 9, 461, 2) * 0.4
    hwmap = np.array([half_width(y, b) for y in range(TY0, TY0 + TH)], np.float32)[:, None]
    inner = np.abs(xx - 320) / np.maximum(hwmap, 1.0)
    torn = sstep(0.80, 0.92, inner + (rag - 0.5) * 0.35)        # the torn-away rim
    skin_rim = body * torn
    shirt = body * (1 - torn)
    # (the skin between the shirt's tear and the opening: pale, veined, bloody)
    sk = gf.ramp(SKIN, 0.35 + pillow(body, 12.0) * 0.4)
    sk = sk * 0.6 + np.array(SKIN_SICK, np.float32) * 0.4
    cv.put(skin_rim, sk, 10.0 + pillow(body, 12.0) * 10.0, 0.6)
    blood_paint(cv, skin_rim * np.clip(inner * 1.6 - 1.0 + rag * 0.4, 0, 1), 462, depth=0.6)
    ph = pillow(body, 14.0)
    # Tension wrinkles: pulled out towards both flanks (his back's in the wall).
    ang = np.arctan2(yy - 560, (xx - 320) * 0.6)
    wr = np.sin(ang * 9.0 + (np.abs(xx - 320) * 0.06) + nz(w, h, 16, 463, 2) * 4.0) * sstep(0.45, 0.9, inner) * 0.9
    knit = (np.sin(xx * 2.1) * np.sin(yy * 2.1)) * 0.5 + 0.5
    n = nz(w, h, 10, 464, 3)
    tone = np.clip(0.22 + ph * 0.5 + wr * 0.14 + (n - 0.5) * 0.22 + knit * 0.06 + b * 0.04, 0, 1)
    cv.put(shirt, gf.ramp(POLO, tone), 12.0 + ph * (14.0 + b * 3.0) + wr * 1.8 + knit * 0.25, 0.1 + knit * 0.05)
    # Placket, two buttons, the collar.
    pl = shirt * (np.abs(xx - 320) < 5) * (yy < 500) * (yy > 434)
    cv.tint(pl.astype(np.float32), POLO[1], 0.6)
    for by in (452, 476):
        bd = ell(xx, yy, 320, by, 2.4, 2.4)
        cv.put(edge_aa(bd, 0.8, 2.4), (150, 154, 150), cv.hgt + 2.0 * dome(bd), 0.8)
    for side in (-1, 1):
        cp = [(320, 436), (320 + side * 30, 430 - b), (320 + side * 40, 446 - b), (320 + side * 10, 458)]
        m = poly_mask(w, h, cp, TX0, TY0)
        cv.put(m, gf.ramp(POLO, 0.35 + pillow(m, 2.0) * 0.4), cv.hgt + 3.0 + pillow(m, 2.0) * 2.0, 0.12)
    # The hi-vis stripe: retro-reflective, it flares white in the beam.
    hy = 470 - b * 1.5 + (xx - 320) * 0.03 + np.sin(xx * 0.05) * 1.2      # sags with the cloth
    hv = shirt * edge_aa(np.abs(yy - hy) / 3.4, 0.8, 3.4)
    hvn = nz(w, h, 2, 465, 1)
    grime = np.clip(nz(w, h, 7, 469, 3) * 1.4 - 0.3, 0, 1)
    hv = hv * np.clip(1.15 - grime * 0.9, 0, 1)
    cv.put(hv, gf.ramp(HIVIS, 0.25 + hvn * 0.35) * (0.72 - grime[..., None] * 0.3), cv.hgt + 0.4, 0.8)
    # Blood soaked in from the flanks, and run down the front from his mouth.
    soak = shirt * np.clip((inner - 0.55) * 2.4 + (nz(w, h, 14, 466, 3) - 0.5) * 1.2, 0, 1)
    cv.rgb = cv.rgb * (1 - soak[..., None] * 0.55) + np.array(BLOOD[1], np.float32) * soak[..., None] * 0.55
    cv.wet(soak, 0.85)
    front = drips(w, h, 467, [(312, 438), (318, 440), (326, 439), (333, 442)], length=(40, 120), width=(1.6, 3.2), ox=TX0, oy=TY0)
    blood_paint(cv, front * shirt, 468, depth=0.9)
    # 7) His left arm (screen right): out from the shoulder and into the wall
    # at the elbow, the wall closed round it like a collar.
    sx, sy = SHOULDER_L
    ex, ey = ELBOW_L
    d, t, rr = capsule(xx, yy, sx, sy + 4, ex, ey, 18.0, 14.0)
    arm = edge_aa(d, 1.0, 14.0)
    sleeve = arm * (t < 0.42)
    askin = arm * (t >= 0.42)
    cv.put(askin, gf.ramp(SKIN, 0.3 + dome(d) * 0.45) * 0.7 + np.array(SKIN_SICK, np.float32) * 0.3, 16.0 + dome(d) * 12.0, 0.55)
    cv.put(sleeve, gf.ramp(POLO, 0.25 + dome(d) * 0.45), 18.0 + dome(d) * 12.0, 0.1)
    veins = lines_mask(w, h, [bezier((ex - 30, ey - 50), (ex - 22, ey - 40), (ex - 12, ey - 26), (ex - 4, ey - 8), 10)], 1.4, TX0, TY0)
    cv.tint(veins * askin, (70, 66, 120), 0.6)
    # The wall: a mass that's grown over the elbow, ragged where it's still
    # creeping up his arm, tendrils ahead of it.
    edge_n = (nz(w, h, 5, 469, 3) - 0.5) * 0.45
    sd = ell(xx, yy, ex + 18, ey + 16, 44, 46, -0.6)
    hard = edge_aa(sd + edge_n, 1.0, 26.0)
    # Hard and ragged on his arm; soft where it's the wall again.
    swallow = np.where(arm > 0.5, hard, np.clip(1.4 - sd, 0, 1) * hard)
    creep = lines_mask(w, h, [bezier((ex - 6, ey - 4), (ex - 14, ey - 18), (ex - 26, ey - 30), (ex - 34 - k * 4, ey - 50 + k * 6), 12)
                              for k in range(3)], 2.2, TX0, TY0) * arm
    tissue_fill(cv, np.maximum(swallow, creep), 470, base=0.36, relief=3.0, lift=18.0 + pillow(hard, 8.0) * 6.0)
    seam = np.clip(gblur(swallow, 2.0) - swallow, 0, 1) * 2.5 * arm
    blood_paint(cv, np.clip(seam, 0, 1), 472, depth=0.8)
    # 8) The wall growing over his shoulders and the sides of his neck.
    over = np.zeros((h, w), np.float32)
    rr2 = rng_for(480)
    for side in (-1, 1):
        for k in range(6):
            x0 = 320 + side * rr2.uniform(28, 96)
            pts = [(x0 + side * rr2.uniform(20, 50), 392.0)]
            x = pts[0][0]
            for j in range(1, 8):
                x += side * rr2.uniform(-6, 2)
                pts.append((x, 392 + j * rr2.uniform(7, 11)))
            dd, tt = tube_in(cv, pts, 7.0, 1.5)
            over = np.maximum(over, edge_aa(dd, 1.0, 4.0))
    tissue_fill(cv, over, 481, base=0.5, relief=3.0, lift=26.0)
    return cv


def build_torso():
    frames = []
    for i in range(BREATH_FRAMES):
        b = 0.5 - 0.5 * math.cos(math.pi * i / (BREATH_FRAMES - 1))
        frames.append(torso_frame(b, i))
        print("  torso frame", i, "b=%.2f" % b)
    write("torso", sheet(frames), shininess=0.65)
    place("torso", TX0, TY0, TW, TH, BREATH_FRAMES, extra={"badge": list(BADGE_AT), "badge_breath": [0.0, -1.5]})


# ---------------------------------------------------------------- the head
HX0, HY0, HW, HH = 248, 240, 144, 220
EYE_L, EYE_R = (299.0, 324.0), (341.0, 324.0)      # screen left / right
MOUTH = (320.0, 376.0)
_SKIN = {}


def skin_field():
    """The face's skin over the whole head box, computed once, so the eyes'
    and the jaw's frames match the head exactly where they overlap."""
    if _SKIN:
        return _SKIN
    w, h = HW, HH
    xx, yy = grid(w, h, HX0, HY0)
    n1, n2, n3 = nz(w, h, 9, 500, 3), nz(w, h, 3, 501, 2), nz(w, h, 1.5, 502, 1)
    base = gf.ramp(SKIN, np.clip(0.48 + (n1 - 0.5) * 0.25, 0, 1))
    sick = np.array(SKIN_SICK, np.float32)
    rgb = base * 0.58 + sick * 0.42
    # Blood close under the skin: red round the eyes, the nose, the ears.
    red = np.zeros((h, w), np.float32)
    for (cx, cy, rx, ry, k) in ((EYE_L[0], EYE_L[1] + 3, 18, 12, 0.55), (EYE_R[0], EYE_R[1] + 3, 18, 12, 0.55),
                                 (320, 350, 12, 12, 0.5), (268, 332, 9, 16, 0.6), (372, 332, 9, 16, 0.6)):
        red = np.maximum(red, np.exp(-(ell(xx, yy, cx, cy, rx, ry) ** 2) * 2.0) * k)
    rgb = rgb * (1 - red[..., None] * 0.5) + np.array((150, 58, 58), np.float32) * red[..., None] * 0.5
    # Bruised hollows under the eyes.
    for (cx, cy) in (EYE_L, EYE_R):
        bag = np.exp(-(ell(xx, yy, cx, cy + 9, 13, 5) ** 2) * 1.5)
        rgb = rgb * (1 - bag[..., None] * 0.45) + np.array((78, 52, 66), np.float32) * bag[..., None] * 0.45
    # Veins at the temples.
    vs = [bezier((272, 296), (276, 306), (270, 314), (274, 326), 10), bezier((368, 294), (364, 306), (370, 316), (366, 328), 10),
          bezier((276, 300), (284, 296), (290, 290), (292, 280), 8), bezier((364, 300), (356, 294), (352, 288), (350, 278), 8)]
    vm = lines_mask(w, h, vs, 1.3, HX0, HY0)
    rgb = rgb * (1 - vm[..., None] * 0.45) + np.array((80, 82, 128), np.float32) * vm[..., None] * 0.45
    # Pores, fine.
    rgb *= (0.93 + n3[..., None] * 0.1)
    # Stubble on the jaw and the upper lip.
    stub_zone = np.clip(1.0 - ell(xx, yy, 320, 388, 40, 26), 0, 1) ** 0.5 * (yy > 362)
    stub_zone = np.maximum(stub_zone, (np.abs(yy - 366) < 4) * (np.abs(xx - 320) < 16) * 1.0)
    stub = (n3 > 0.6) * stub_zone
    rgb = rgb * (1 - stub[..., None] * 0.45) + np.array((34, 26, 24), np.float32) * stub[..., None] * 0.45
    # Sweat: shiny patches on the forehead, the nose, the upper lip.
    sweat = np.clip((n2 - 0.5) * 3.0, 0, 1) * 0.38 + 0.1
    _SKIN.update({"rgb": rgb, "n2": n2, "sweat": sweat})
    return _SKIN


def smax(a, b, k):
    """Smooth max: no crease where two shapes meet."""
    hh = np.clip(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
    return b * (1 - hh) + a * hh + k * hh * (1 - hh)


def socket(xx, yy):
    """How deep each eye socket is (px), so the eyeballs can sit in them."""
    s = np.zeros_like(xx)
    for (cx, cy) in (EYE_L, EYE_R):
        s += np.exp(-(ell(xx, yy, cx, cy + 1.0, 17.0, 12.0) ** 2) * 1.3) * 4.6
    return s


def face_height(xx, yy):
    """The face's relief in px: a skull that turns away at the sides, the
    brows arched over the eyes, deep sockets, a gaunt face (cheekbones, the
    hollows under them), the nose, the lips, the chin. Smooth everywhere: no
    straight ridge, no crease between shapes (they showed as seams)."""
    skull = dome(ell(xx, yy, 320, 316, 50, 64)) ** 0.75 * 27.0
    jaw = dome(ell(xx, yy, 320, 366, 39, 41)) ** 0.75 * 23.0
    hgt = smax(skull, jaw, 7.0)
    for (cx, cy), side in ((EYE_L, -1), (EYE_R, 1)):
        arc = cy - 10.5 + ((xx - cx) / 13.0) ** 2 * 2.6 - (xx - cx) * side * 0.06
        brow = np.exp(-((yy - arc) ** 2) / 12.0) * np.exp(-((xx - cx - side * 1.5) ** 2) / (2 * 12.0 ** 2))
        hgt += brow * 3.2
        hgt += np.exp(-(ell(xx, yy, 320 + side * 27, 339, 15, 8) ** 2) * 1.4) * 3.6     # cheekbone
        hgt -= np.exp(-(ell(xx, yy, 320 + side * 25, 362, 10, 12) ** 2) * 1.2) * 3.2    # the hollow
        hgt -= np.exp(-(ell(xx, yy, 320 + side * 45, 304, 8, 15) ** 2) * 1.2) * 3.0     # temple
        fold = seg(xx, yy, 320 + side * 11, 356, 320 + side * 19, 378)[0]
        hgt -= np.exp(-(fold ** 2) / 4.0) * 1.4
        hgt += dome(ell(xx, yy, 320 + side * 7.5, 355.5, 5.0, 4.0)) * 3.2              # nostril wings
    hgt += np.exp(-((xx - 320) ** 2 / 30.0 + (yy - 314) ** 2 / 36.0)) * 1.8             # between the brows
    hgt -= socket(xx, yy)
    nose_d, nt = seg(xx, yy, 320, 320, 320, 350)
    hgt += np.exp(-(nose_d ** 2) / (5.0 + nt * 9.0)) * (2.5 + nt * 6.5)
    hgt += dome(ell(xx, yy, 320, 351, 6.5, 5.5)) * 5.0
    hgt -= np.exp(-((xx - 320) ** 2 / 3.0 + (yy - 364) ** 2 / 14.0)) * 0.8               # philtrum
    hgt += np.exp(-(ell(xx, yy, 320, 371, 15, 4.0) ** 2) * 1.2) * 1.4                    # upper lip
    hgt += np.exp(-(ell(xx, yy, 320, 382, 13, 4.5) ** 2) * 1.2) * 1.6                    # lower lip
    hgt -= np.exp(-(ell(xx, yy, 320, 389, 12, 3.0) ** 2) * 1.2) * 1.2                    # under it
    hgt += np.exp(-(ell(xx, yy, 320, 397, 12, 7.0) ** 2) * 1.2) * 2.2                    # chin
    return hgt


def head_mask(xx, yy):
    m = np.maximum(edge_aa(ell(xx, yy, 320, 318, 50, 64), 1.0, 50.0), edge_aa(ell(xx, yy, 320, 364, 40, 42), 1.0, 40.0))
    for sx in (-1, 1):
        m = np.maximum(m, edge_aa(ell(xx, yy, 320 + sx * 51, 332, 7, 14), 1.0, 7.0))
    return m


def build_head():
    sk = skin_field()
    cv = Canvas(HW, HH, HX0, HY0)
    xx, yy = cv.grid()
    w, h = HW, HH
    # The neck, under the jaw: tendons, the wall's tendrils up its sides.
    d, t, rr = capsule(xx, yy, 320, 384, 320, 452, 25.0, 30.0)
    neck = edge_aa(d, 1.0, 25.0)
    tend = np.exp(-((np.abs(xx - 320) - 12) ** 2) / 10.0) * (yy > 396)
    ncol = sk["rgb"] * (0.72 + dome(d)[..., None] * 0.25)
    cv.put(neck, ncol, 8.0 + dome(d) * 12.0 + tend * 2.0, sk["sweat"] * 0.7)
    shade = np.exp(-((yy - 404) ** 2) / 50.0) * neck           # under the chin
    cv.rgb *= (1 - shade[..., None] * 0.6)
    # The head.
    hm = head_mask(xx, yy)
    fh = face_height(xx, yy)
    lightness = np.clip(0.7 + fh / 90.0, 0.6, 1.02)
    cv.put(hm, sk["rgb"] * lightness[..., None], 12.0 + fh, sk["sweat"])
    # Ears: rims, the dark inside, blood in the canal.
    for sx in (-1, 1):
        ed = ell(xx, yy, 320 + sx * 51, 332, 7, 14)
        inner = edge_aa(ell(xx, yy, 320 + sx * 50, 333, 3.5, 8), 1.0, 3.5)
        cv.tint(inner, (70, 30, 30), 0.7)
        cv.bump(inner, -2.0)
        ear_blood = drips(w, h, 505 + sx, [(320 + sx * 50, 338)], length=(30, 50), width=(1.4, 2.0), ox=HX0, oy=HY0)
        blood_paint(cv, ear_blood * np.maximum(hm, neck), 506 + sx, depth=0.8)
    # Hair: short, black, soaked flat; the wall's tissue has grown into the
    # crown and pulls up into the dark (the string, from above).
    hairline = 286.0 + 16.0 * (np.abs(xx - 320) / 50.0) ** 2 + (nz(w, h, 6, 510, 2) - 0.5) * 6.0
    hair = hm * sstep(-2.0, 2.0, hairline - yy) * (1 - edge_aa(ell(xx, yy, 320 + 0 * xx, 352, 40, 50), 1.0, 10.0) * (yy > 300))
    strands = np.sin(xx * 1.7 + nz(w, h, 8, 511, 2) * 12.0) * 0.5 + 0.5
    hcol = gf.ramp(HAIR, np.clip(0.2 + strands * 0.5 + (nz(w, h, 4, 512, 2) - 0.5) * 0.4, 0, 1))
    cv.put(hair, hcol, cv.hgt + 2.0 + strands * 1.2, 0.85 + strands * 0.15)
    crown = edge_aa(ell(xx, yy, 324, 258, 17, 11) + (nz(w, h, 4, 513, 3) - 0.5) * 0.9, 1.0, 9.0) * hm
    tissue_fill(cv, crown, 514, base=0.34, relief=3.0, lift=cv.hgt + 3.0)
    roots = lines_mask(w, h, [bezier((324, 262), (318 + k * 4, 272), (306 + k * 9, 280), (300 + k * 12, 290 + (k % 2) * 6), 10) for k in range(4)], 1.6, HX0, HY0) * hm
    cv.put(roots * 0.8, gf.ramp(gf.TISSUE, 0.45), cv.hgt + 1.0, 0.9)
    # Blood: from where it's grown in, down his forehead and temple; from his
    # nose onto his lip.
    run = drips(w, h, 515, [(312, 276), (331, 278), (300, 284)], length=(30, 70), width=(1.4, 2.6), ox=HX0, oy=HY0)
    blood_paint(cv, run * hm, 516, depth=0.8)
    nose = drips(w, h, 517, [(314, 358), (326, 358)], length=(12, 16), width=(1.8, 2.4), ox=HX0, oy=HY0)
    blood_paint(cv, nose * hm, 518, depth=0.8)
    # Nostrils.
    for sx in (-1, 1):
        nd = ell(xx, yy, 320 + sx * 6, 357, 3.0, 1.8)
        cv.tint(edge_aa(nd, 0.8, 1.8), (30, 10, 10), 0.85)
    write("head", cv, shininess=0.7)
    place("head", HX0, HY0, HW, HH)


# ---------------------------------------------------------------- the eyes
EX0, EY0, EW, EH = 280, 308, 80, 32       # on the 4 px grid (lines up with the head's texels)
EYE_FRAMES = [
    # (gaze x, gaze y, upper lid open, lower lid open, pupil, name)
    (0.0, 0.0, 1.0, 1.0, 2.8, "centre"),
    (-3.2, 0.3, 1.0, 1.0, 2.8, "left"),
    (3.2, 0.3, 1.0, 1.0, 2.8, "right"),
    (0.0, -2.2, 1.15, 0.9, 2.9, "up at the light"),
    (0.5, 2.0, 0.75, 1.0, 2.8, "down"),
    (0.0, 0.0, 1.45, 1.15, 3.6, "wide, terror"),
    (1.5, -0.8, 1.4, 1.1, 3.6, "wide, at you"),
    (0.0, 1.0, 0.45, 0.9, 3.0, "half shut"),
    (0.0, 0.0, 0.0, 0.0, 3.0, "shut"),
    (0.0, -4.5, 0.9, 1.0, 2.6, "rolled up"),
]


def eye_frame(gx, gy, up, lo, pupil, seed):
    sk = skin_field()
    cv = Canvas(EW, EH, EX0, EY0)
    xx, yy = cv.grid()
    w, h = EW, EH
    ix0, iy0 = EX0 - HX0, EY0 - HY0
    srgb = sk["rgb"][iy0:iy0 + h, ix0:ix0 + w]
    fh = face_height(xx, yy)
    sock = socket(xx, yy)
    cv.base(12.0 + fh)
    # Skin all over (it blends into the head at the edges).
    edge = np.clip(np.minimum(np.minimum(xx - EX0, EX0 + w - 1 - xx), np.minimum(yy - EY0, EY0 + h - 1 - yy)) / 4.0, 0, 1)
    cv.put(edge, srgb * np.clip(0.7 + fh / 90.0, 0.6, 1.02)[..., None], 12.0 + fh, sk["sweat"][iy0:iy0 + h, ix0:ix0 + w])
    for k, (cx, cy) in enumerate((EYE_L, EYE_R)):
        lx = (xx - cx) / 12.5
        inside = np.clip(1.0 - lx * lx, 0, 1)
        tilt = (xx - cx) * (0.06 if k == 0 else -0.06)              # inner corners sit lower
        y_top = cy - up * 6.0 * np.sqrt(inside) + tilt
        y_bot = cy + lo * 4.2 * np.sqrt(inside) + tilt * 0.5
        opening = sstep(-0.6, 0.6, yy - y_top) * sstep(-0.6, 0.6, y_bot - yy) * (inside > 0)
        # The eyeball: wet sclera, veins thick at the corners.
        bd = ell(xx, yy, cx, cy, 13.0, 13.0)
        ball = dome(bd)
        r = rng_for(seed * 10 + k)
        veins = gf.grow_vessels(w, h, r, [(cx - EX0 + s * 12, cy - EY0 + r.uniform(-2, 2), (0 if s < 0 else math.pi) + r.uniform(-0.4, 0.4))
                                          for s in (-1, 1) for _ in range(3)], 0.9, branch=0.06, max_len=7, min_r=0.35)
        vm, _ = gf.raster_vessels(w, h, veins)
        scl = np.array((214, 196, 186), np.float32) * (0.62 + ball[..., None] * 0.4)
        scl = scl * (1 - vm[..., None] * 0.7) + np.array((170, 30, 34), np.float32) * vm[..., None] * 0.7
        pink = np.exp(-(((xx - (cx + (8.5 if k == 0 else -8.5))) ** 2) + (yy - cy - 0.5) ** 2) / 6.0)
        scl = scl * (1 - pink[..., None] * 0.7) + np.array((190, 90, 96), np.float32) * pink[..., None] * 0.7
        # Iris + pupil.
        icx, icy = cx + gx, cy + gy
        idd = np.sqrt((xx - icx) ** 2 + (yy - icy) ** 2)
        ang = np.arctan2(yy - icy, xx - icx)
        streak = np.sin(ang * 23.0 + seed) * 0.5 + 0.5
        iris = gf.ramp([(26, 16, 12), (58, 36, 24), (98, 66, 40), (126, 92, 58)], np.clip(0.25 + streak * 0.35 + (idd / 5.2) * 0.25, 0, 1))
        limbus = sstep(4.2, 5.3, idd)
        iris = iris * (1 - limbus[..., None] * 0.6)
        im = sstep(5.6, 4.9, idd)
        pm = sstep(pupil + 0.5, pupil - 0.3, idd)
        eye = scl * (1 - im[..., None]) + iris * im[..., None]
        eye = eye * (1 - pm[..., None]) + np.array((6, 4, 4), np.float32) * pm[..., None]
        corneal = dome(np.clip(idd / 6.2, 0, 1)) * 1.2
        cv.put(opening, eye, 12.0 + fh + sock * 0.85 + ball * 2.5 + corneal, 1.0)
        # Waterline: a wet red rim along the lower lid.
        rim = np.exp(-((yy - y_bot - 0.6) ** 2) / 0.6) * (inside > 0.05) * (lo > 0)
        cv.put(rim * 0.9, (176, 70, 74), cv.hgt + 0.6, 1.0)
        # Lid edge shadow + lashes on the upper lid, the crease above.
        lash = np.exp(-((yy - y_top + 0.3) ** 2) / 0.5) * (inside > 0.02)
        cv.tint(lash, (18, 12, 12), 0.9)
        crease = np.exp(-((yy - (cy - 8.5 - (up - 1.0) * 2.5) - (xx - cx) ** 2 * 0.012) ** 2) / 1.6) * (inside > 0.1) * (up > 0.1)
        cv.tint(crease, (60, 40, 40), 0.5)
        cv.bump(crease, -1.0)
        shadow = np.exp(-((yy - y_top - 1.4) ** 2) / 1.5) * opening
        cv.rgb *= (1 - shadow[..., None] * 0.45)
        if up <= 0.01:
            # Shut: the lids meet, a line of lashes.
            line = np.exp(-((yy - cy - tilt * 0.75 - 0.5) ** 2) / 0.5) * (inside > 0.02)
            cv.tint(line, (24, 14, 14), 0.9)
    # Tears, red-tinged, from the inner corners.
    tears = drips(w, h, 530 + seed, [(EYE_L[0] + 8, EYE_L[1] + 4), (EYE_R[0] - 8, EYE_R[1] + 4)], length=(8, 14), width=(1.2, 1.5), ox=EX0, oy=EY0)
    cv.put(tears * 0.55, (150, 60, 64), cv.hgt + 0.8, 1.0)
    return cv


def build_eyes():
    frames = [eye_frame(gx, gy, up, lo, pu, i) for i, (gx, gy, up, lo, pu, _) in enumerate(EYE_FRAMES)]
    write("eyes", sheet(frames), shininess=0.7)
    place("eyes", EX0, EY0, EW, EH, len(frames), extra={"names": [f[5] for f in EYE_FRAMES]})


# ---------------------------------------------------------------- the jaw
JX0, JY0, JW, JH = 280, 360, 80, 68
JAW_FRAMES = [
    # (open 0..1, twist -1..1, name)
    (0.0, 0.0, "shut, trembling"),
    (0.14, 0.0, "lips apart"),
    (0.34, 0.15, "open a little"),
    (0.6, -0.1, "open"),
    (1.0, 0.0, "wide, strained"),
    (0.4, 1.0, "twisted, mouthing"),
]


def jaw_frame(op, tw, seed):
    sk = skin_field()
    cv = Canvas(JW, JH, JX0, JY0)
    xx, yy = cv.grid()
    w, h = JW, JH
    ix0, iy0 = JX0 - HX0, JY0 - HY0
    drop = op * 11.0
    mx, my = MOUTH
    # Below the mouth line, everything moves down with the jaw.
    below = sstep(my - 2, my + 3, yy)
    ys = yy - drop * below
    srgb = sk["rgb"][np.clip((ys - HY0).astype(int), 0, HH - 1), np.clip((xx - HX0).astype(int), 0, HW - 1)]
    fh = face_height(xx, ys)
    cv.base(12.0 + fh)
    mask = np.maximum(edge_aa(ell(xx, ys, 320, 364, 40, 42), 1.0, 40.0), edge_aa(ell(xx, yy, 320, 318, 50, 64), 1.0, 50.0))
    edge = np.clip(np.minimum(xx - JX0, JX0 + w - 1 - xx) / 4.0, 0, 1) * np.clip((yy - JY0) / 7.0, 0, 1)
    cv.put(mask * edge, srgb * np.clip(0.7 + fh / 90.0, 0.6, 1.02)[..., None], 12.0 + fh, sk["sweat"][iy0:iy0 + h, ix0:ix0 + w])
    # The jaw's shadow on the neck when it drops.
    # Mouth: corners pulled by the twist.
    cl = (mx - 16.0 - tw * 2.0, my + tw * 3.0)
    cr = (mx + 16.0 - tw * 1.0, my - tw * 2.0)
    u = np.clip((xx - cl[0]) / (cr[0] - cl[0]), 0, 1)
    mid_y = cl[1] + (cr[1] - cl[1]) * u
    span = np.sqrt(np.clip(1.0 - (u * 2 - 1) ** 2, 0, 1))
    in_x = (xx > cl[0]) & (xx < cr[0])
    gap_top = mid_y - span * (1.0 + op * 2.5)
    gap_bot = mid_y + span * (0.5 + op * 15.0)
    mouth = sstep(-0.5, 0.5, yy - gap_top) * sstep(-0.5, 0.5, gap_bot - yy) * in_x * (op > 0.05)
    # Lips: pale, bluish (no blood left in them), split, wet.
    up_lip = np.exp(-((yy - (gap_top - 2.2)) ** 2) / 4.0) * span * in_x
    lo_lip = np.exp(-((yy - (gap_bot + 2.4)) ** 2) / 5.0) * span * in_x
    lipcol = np.array((132, 84, 92), np.float32)
    cv.put(np.clip(up_lip * 1.4, 0, 1), lipcol, cv.hgt + up_lip * 2.0, 0.8)
    cv.put(np.clip(lo_lip * 1.4, 0, 1), lipcol * 1.05, cv.hgt + lo_lip * 2.6, 0.85)
    if op <= 0.05:
        line = np.exp(-((yy - mid_y) ** 2) / 0.7) * span * in_x
        cv.tint(line, (40, 18, 22), 0.85)
    # Inside: dark; teeth (upper first), the tongue, strings across the gap.
    inside = np.array((26, 4, 8), np.float32)
    cv.put(mouth, inside, cv.hgt - 6.0 * mouth, 0.6)
    teeth_u = mouth * sstep(-0.5, 0.5, (gap_top + 2.5 + op * 1.5) - yy) * (op > 0.18)
    tcol = np.array((186, 170, 136), np.float32) * (0.8 + 0.2 * (np.sin(xx * 1.5) > -0.6)[..., None])
    cv.put(teeth_u, tcol, cv.hgt + 1.5, 0.9)
    teeth_l = mouth * sstep(-0.5, 0.5, yy - (gap_bot - 2.0 - op * 1.0)) * (op > 0.4)
    cv.put(teeth_l, tcol * 0.85, cv.hgt + 1.5, 0.9)
    tongue = mouth * edge_aa(ell(xx, yy, mx + tw * 2, gap_bot - 4.0, 10, 4 + op * 3), 1.0, 4.0) * (op > 0.3)
    cv.put(tongue, (110, 26, 36), cv.hgt + 2.0, 1.0)
    if op > 0.2:
        r = rng_for(540 + seed)
        strings = []
        for _ in range(3):
            x = r.uniform(cl[0] + 5, cr[0] - 5)
            strings.append([(x, float(np.interp(x, [cl[0], cr[0]], [cl[1], cr[1]])) - 1.0 - op * 2.5), (x + r.normal(0, 1), float(np.interp(x, [cl[0], cr[0]], [cl[1], cr[1]])) + op * 14.0)])
        sm = lines_mask(w, h, strings, 0.9, JX0, JY0) * mouth
        cv.put(sm * 0.8, BLOOD[3], cv.hgt + 1.0, 1.0)
    # Blood: on the lips, in the teeth, out of the corner and down the chin.
    bl = np.clip(up_lip + lo_lip, 0, 1) * np.clip((nz(w, h, 4, 541, 2) - 0.35) * 3.0, 0, 1)
    blood_paint(cv, bl, 542, depth=0.5)
    nose = drips(w, h, 517, [(314, 358), (326, 358)], length=(12, 16), width=(1.8, 2.4), ox=JX0, oy=JY0)
    blood_paint(cv, nose * (yy < gap_top), 518, depth=0.8)
    corner = drips(w, h, 543, [(cl[0] + 2, cl[1] + 2 + op * 6)], length=(18 + drop, 30 + drop), width=(2.0, 3.0), ox=JX0, oy=JY0)
    blood_paint(cv, corner * mask, 544, depth=1.0)
    return cv


def build_jaw():
    frames = [jaw_frame(op, tw, i) for i, (op, tw, _) in enumerate(JAW_FRAMES)]
    write("jaw", sheet(frames), shininess=0.7)
    place("jaw", JX0, JY0, JW, JH, len(frames), extra={"names": [f[2] for f in JAW_FRAMES]})


# ---------------------------------------------------------------- the torch arm
# Bone2D parts, each drawn along +x from its pivot (left middle).
UPPER = (118, 40)       # shoulder -> elbow, 108 px of bone
FORE = (108, 34)        # elbow -> wrist, 100 px
HAND = (58, 50)         # wrist at (4, 25); the torch's axis through the fist at y 25
TORCH = (86, 22)        # grip centre (30, 11); lens at the right


def limb(cv, x0, x1, r0, r1, cy, sleeve_to=None, seed=0):
    xx, yy = cv.grid()
    w, h = cv.w, cv.h
    d, t, rr = capsule(xx, yy, x0, cy, x1, cy, r0, r1)
    m = edge_aa(d, 1.0, r1)
    sk = gf.ramp(SKIN, np.clip(0.3 + dome(d) * 0.45 + (nz(w, h, 4, seed, 2) - 0.5) * 0.15, 0, 1))
    sk = sk * 0.6 + np.array(SKIN_SICK, np.float32) * 0.4
    cv.put(m, sk, 6.0 + dome(d) * rr * 0.8, 0.12 + nz(w, h, 3, seed + 1, 2) * 0.2)
    # Veins up the inside, raised, blue-grey (he's cold, in here).
    vs = [bezier((x0 + 10, cy + 3), (x0 + 40, cy + 6), (x1 - 40, cy - 2), (x1 - 6, cy + 2), 14),
          bezier((x0 + 30, cy - 4), (x0 + 50, cy - 1), (x1 - 30, cy + 4), (x1 - 10, cy - 3), 14)]
    vm = lines_mask(w, h, vs, 1.5) * m
    cv.tint(vm, (84, 86, 130), 0.5)
    cv.bump(vm, 0.8)
    if sleeve_to is not None:
        sm = m * sstep(sleeve_to + 1, sleeve_to - 1, xx)
        sm = np.clip(sm * 1.15, 0, 1) * edge_aa(d, 1.0, r0) + (xx < sleeve_to) * edge_aa(capsule(xx, yy, x0, cy, x1, cy, r0 + 2, r1 + 2)[0], 1.0, r0)
        sm = np.clip(sm, 0, 1) * (xx < sleeve_to + 1)
        hem = np.exp(-((xx - sleeve_to + 2) ** 2) / 3.0)
        cv.put(sm, gf.ramp(POLO, 0.25 + dome(d) * 0.4 + hem * 0.15), 8.0 + dome(d) * (r0 + 2) * 0.8 + hem * 1.5, 0.1)
    return m, d


def build_arm():
    # Upper arm: the sleeve, the string through the skin above the elbow.
    cv = Canvas(*UPPER)
    m, d = limb(cv, 6, 108, 17, 14, 20, sleeve_to=50, seed=600)
    xx, yy = cv.grid()
    hole = edge_aa(ell(xx, yy, 92, 10, 4, 3), 1.0, 3.0)
    cv.put(hole, MUSCLE[1], cv.hgt - 2.0, 0.9)
    blood_paint(cv, drips(cv.w, cv.h, 601, [(92, 12)], length=(10, 18), width=(1.6, 2.2)) * m, 602)
    smear = m * np.clip((nz(cv.w, cv.h, 9, 603, 2) - 0.64) * 4.0, 0, 1) * (xx > 50)
    blood_paint(cv, smear * 0.7, 604, depth=0.3, dry=0.5)
    write("arm_upper", cv, shininess=0.6)
    place("arm_upper", 0, 0, UPPER[0], UPPER[1], pivot=[6, 20], extra={"bone": 102, "string_at": [92, 10]})
    # Forearm: the wrist pierced where the string's in.
    cv = Canvas(*FORE)
    m, d = limb(cv, 4, 104, 14, 10, 17, seed=610)
    xx, yy = cv.grid()
    hole = edge_aa(ell(xx, yy, 88, 8, 3.5, 2.5), 1.0, 2.5)
    cv.put(hole, MUSCLE[1], cv.hgt - 2.0, 0.9)
    run = drips(cv.w, cv.h, 611, [(88, 10), (60, 22), (34, 24)], length=(6, 14), width=(1.6, 2.4))
    blood_paint(cv, np.clip(run, 0, 1) * m, 612)
    smear = m * np.clip((nz(cv.w, cv.h, 9, 613, 2) - 0.62) * 4.0, 0, 1)
    blood_paint(cv, smear * 0.8, 614, depth=0.3, dry=0.4)
    write("arm_fore", cv, shininess=0.6)
    place("arm_fore", 0, 0, FORE[0], FORE[1], pivot=[4, 17], extra={"bone": 100, "string_at": [88, 8]})


# ---------------------------------------------------------------- the hand
HAND_FRAMES = [
    # (finger open 0..1 x4 (index..little), thumb open, name)
    ((0.0, 0.0, 0.0, 0.0), 0.0, "grip, white knuckles"),
    ((0.06, 0.0, 0.05, 0.1), 0.05, "shaking a"),
    ((0.0, 0.08, 0.0, 0.04), 0.0, "shaking b"),
    ((0.45, 0.1, 0.0, 0.1), 0.1, "the index lets go"),
    ((0.8, 0.55, 0.2, 0.2), 0.3, "two fingers"),
    ((1.0, 0.85, 0.65, 0.45), 0.5, "three, the thumb slipping"),
    ((1.0, 1.0, 0.95, 0.85), 0.8, "falling out of it"),
    ((1.0, 1.0, 1.0, 1.0), 1.0, "open"),
]


def hand_frame(fo, th, seed):
    cv = Canvas(*HAND)
    xx, yy = cv.grid()
    w, h = HAND
    cy = 25.0
    def skin(dd, k=0.0):
        sk = gf.ramp(SKIN, np.clip(0.3 + dome(dd) * 0.45 + k + (nz(w, h, 3, 620, 2) - 0.5) * 0.12, 0, 1))
        return sk * 0.6 + np.array(SKIN_SICK, np.float32) * 0.4
    # Back of the hand / palm (behind the fingers).
    pd = ell(xx, yy, 14, cy, 15, 13)
    pm = edge_aa(pd, 1.0, 13.0)
    cv.put(pm, skin(pd), 6.0 + dome(pd) * 9.0, 0.15)
    tendon = np.exp(-((yy - cy + 4) ** 2) / 2.0) * pm * (xx > 6)
    cv.bump(tendon, 0.7)
    # Fingers: each from its knuckle, wrapped down round the barrel (0) or
    # straightened out and up off it (1).
    total = 0.0
    for i, o in enumerate(fo):
        kx = 18.0 + i * 6.2
        ky = cy - 9.0 + i * 0.6
        grip = max(0.0, 1.0 - o)
        # Closed: down over the barrel to under it. Open: up and forwards.
        mid = (kx + 4 * grip + 6 * o, ky - 2 * grip - 8 * o + 1)
        tip = (kx + 2 * grip + 14 * o, ky + 22 * grip - 14 * o)
        r0, r1 = 3.4 - i * 0.2, 2.6 - i * 0.15
        dd, t = tube(w, h, bezier((kx, ky), mid, mid, tip, 10), r0, r1)
        fm = edge_aa(dd, 0.9, r1)
        white = 0.22 * grip * (1.0 - t) * (1 if seed == 0 else 0.5)         # knuckles blanched
        cv.put(fm, skin(dd, white), 14.0 + dome(dd) * 4.0, 0.2)
        nail = fm * (t > 0.82) * (dd < 0.7)
        cv.tint(nail, (156, 128, 124), 0.6)
        cv.bump(nail, 0.5)
        # Creases between the fingers.
        crease = np.exp(-((dd - 1.0) ** 2) / 0.04) * (t > 0.1)
        cv.rgb *= (1 - crease[..., None] * 0.4)
        total += o
    # The thumb, along the top of the barrel, sliding off as it opens.
    tx0, ty0 = 8.0, cy - 6.0
    ttip = (34.0 - th * 4.0, cy - 8.0 - th * 12.0)
    dd, t = tube(w, h, bezier((tx0, ty0), (16, ty0 - 2 - th * 4), (26, ty0 - 3 - th * 8), ttip, 10), 4.2, 3.0)
    tm = edge_aa(dd, 0.9, 3.0)
    cv.put(tm, skin(dd), 16.0 + dome(dd) * 4.0, 0.2)
    nail = tm * (t > 0.78) * (dd < 0.7)
    cv.tint(nail, (156, 128, 124), 0.6)
    # Blood on the hand, and in the creases.
    bl = cv.a * np.clip((nz(w, h, 7, 621, 2) - 0.64) * 3.0, 0, 1)
    blood_paint(cv, bl * 0.8, 622 + seed, depth=0.4, dry=0.3)
    return cv


def build_hand():
    frames = [hand_frame(fo, th, i) for i, (fo, th, _) in enumerate(HAND_FRAMES)]
    write("hand", sheet(frames), shininess=0.6)
    place("hand", 0, 0, HAND[0], HAND[1], len(frames), pivot=[4, 25],
          extra={"grip": [24, 25], "names": [f[2] for f in HAND_FRAMES]})


# ---------------------------------------------------------------- the torch
def build_torch():
    cv = Canvas(*TORCH)
    xx, yy = cv.grid()
    w, h = TORCH
    cy = 11.0
    # Body: black anodised tube, a knurled grip, the head flaring to the bezel.
    prof = np.interp(xx, [0, 4, 52, 62, 70, 86], [6.0, 7.0, 7.0, 8.5, 10.0, 10.0])
    d = np.abs(yy - cy) / prof
    m = edge_aa(d, 1.0, 7.0) * (xx < 84)
    tone = 0.2 + dome(d) * 0.35
    knurl = ((np.sin(xx * 2.6) * np.sin(yy * 2.6)) > 0.2) * (xx > 10) * (xx < 48)
    col = gf.ramp(METAL, np.clip(tone - knurl * 0.08, 0, 1))
    col = col * 0.45                                    # anodised black
    cv.put(m, col, 4.0 + dome(d) * 6.0 + knurl * 0.4, 0.55 + dome(d) * 0.3)
    # Chrome bezel + the lens (lit from inside: its glow is a separate sprite).
    bez = m * (xx > 74)
    cv.put(bez, gf.ramp(METAL, 0.55 + dome(d) * 0.45), 4.0 + dome(d) * 7.0, 1.0)
    lens = (xx > 82) * edge_aa(np.abs(yy - cy) / 8.5, 1.0, 8.5)
    cv.put(lens.astype(np.float32), (236, 244, 255), 8.0, 1.0)
    # Tail cap, the switch.
    cv.put(m * (xx < 4), gf.ramp(METAL, 0.4 + dome(d) * 0.3), 5.0 + dome(d) * 5.0, 0.8)
    sw = edge_aa(ell(xx, yy, 56, cy - 7, 3, 1.6), 1.0, 1.6)
    cv.put(sw, (60, 60, 64), cv.hgt + 1.0, 0.6)
    # His blood on it (a thumbprint, a smear).
    sm = m * np.clip((nz(w, h, 5, 630, 2) - 0.55) * 4.0, 0, 1) * (xx < 60)
    blood_paint(cv, sm * 0.8, 631, depth=0.3, dry=0.3)
    write("torch", cv, shininess=0.85, spec_color=(1.0, 1.0, 1.0))
    place("torch", 0, 0, w, h, pivot=[30, 11], extra={"lens": [84, 11]})


# ---------------------------------------------------------------- the badge
BADGE = (48, 32)
BADGE_GROW = [0.34, 0.5, 0.64, 0.78, 0.9, 1.0]


def badge_frame(g, seed):
    cv = Canvas(*BADGE)
    xx, yy = cv.grid()
    w, h = BADGE
    # A plastic name badge: white, rounded, the shop's stripe, a name in pen
    # that you can't read any more, the clip.
    d = np.maximum(np.abs(xx - 24) / 19.0, np.abs(yy - 16) / 10.0)
    m = edge_aa(d, 1.0, 10.0)
    cv.put(m, (206, 206, 196), 4.0 + dome(np.clip(d, 0, 1)) * 1.5, 0.75)
    stripe = m * (yy < 10)
    cv.tint(stripe, (36, 92, 104), 0.9)
    r = rng_for(640)
    scrib = []
    x = 10.0
    pts = []
    while x < 38:
        pts.append((x, 17.0 + r.uniform(-2.2, 2.2)))
        x += r.uniform(1.2, 2.4)
    scrib.append(pts)
    scrib.append([(12, 22), (20, 21.5), (26, 22.5)])
    sc = lines_mask(w, h, scrib, 0.9) * m
    cv.tint(sc, (30, 30, 50), 0.85)
    clip = edge_aa(np.maximum(np.abs(xx - 24) / 5.0, np.abs(yy - 4.5) / 2.5), 1.0, 2.5)
    cv.put(clip, gf.ramp(METAL, 0.7), cv.hgt + 1.5, 1.0)
    # Blood flecks on it.
    fl = m * (nz(w, h, 2, 641, 1) > 0.78)
    blood_paint(cv, fl * 0.8, 642, depth=0.2)
    # The flesh closing over it, from the bottom left (where it's sunk).
    grow_field = (1.0 - (xx / w) * 0.55 - (1.0 - yy / h) * 0.45) + (nz(w, h, 5, 643, 3) - 0.5) * 0.35
    cover = sstep(1.0 - g - 0.04, 1.0 - g + 0.04, grow_field)
    if g >= 1.0:
        cover = np.ones_like(cover)
    full = cover * np.maximum(m, edge_aa(np.maximum(np.abs(xx - 24) / 23.0, np.abs(yy - 15) / 14.0), 1.0, 4.0))
    sh = cv.hgt.copy()
    tissue_fill(cv, full, 644 + seed, base=0.4, relief=2.5, vessels=False, lift=sh + 2.0 + pillow(full, 3.0) * 3.0)
    edge = np.clip(gblur(full, 1.0) - full, 0, 1) * 3.0 * m
    blood_paint(cv, np.clip(edge, 0, 1), 650 + seed, depth=0.5)
    # Under the closed flesh you can still just see its outline.
    if g >= 1.0:
        ol = np.exp(-((d - 1.0) ** 2) / 0.004)
        cv.bump(ol, 0.8)
        cv.rgb *= (1 - ol[..., None] * 0.2)
    # Its edge blends into his chest.
    cv.a *= np.clip(np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / 2.0, 0, 1)
    return cv


def build_badge():
    """Placed by hand at texel size (12x8), not baked down: at that size the
    bake turned it to mush. A white plastic card, the shop's teal stripe, a
    name scribbled in pen; the flesh grows in over it from the edges, a wet
    rim on its front and blood in it, until it's gone (6 frames)."""
    tw, th = BADGE[0] // PX, BADGE[1] // PX                 # 12 x 8
    card = np.zeros((th, tw), bool)
    card[1:7, 1:11] = True
    edge = np.zeros((th, tw), bool)
    edge[1:7, 1] = edge[1:7, 10] = edge[1, 1:11] = edge[6, 1:11] = True
    r = rng_for(1390)
    yy, xx = np.mgrid[0:th, 0:tw].astype(np.float32)
    # How deep in from the flesh each texel is: the bottom-right corner sinks
    # first (it's half sunk already), with a ragged front.
    depth = np.minimum.reduce([xx + 0.6, tw - 1 - xx + 0.2, yy + 0.8, th - 1 - yy - 0.4])
    depth = depth - (xx / tw) * 0.9 - (yy / th) * 0.7 + r.uniform(-0.35, 0.35, (th, tw))
    fronts = [-1.5, 0.1, 0.9, 1.6, 2.4, 9.0]               # flesh covers depth < front
    frames = []
    for fi, front in enumerate(fronts):
        rgb = np.zeros((th, tw, 3), np.float32)
        a = np.ones((th, tw), np.float32)
        hgt = np.zeros((th, tw), np.float32)
        spec = np.full((th, tw), 0.5, np.float32)
        # Under it all: his chest's flesh (tissue reds).
        tissue = np.where(r.random((th, tw, 1)) < 0.2, np.array((110, 28, 42), np.float32), np.array((97, 24, 39), np.float32))
        rgb[:] = tissue
        hgt[:] = 1.0
        # The card.
        rgb[card] = (222, 222, 206)
        rgb[card & (yy >= 5)] = (196, 196, 180)              # its lower half, shaded
        rgb[2, 1:11] = (64, 84, 92)                          # the shop's stripe
        rgb[2, 1:3] = (48, 64, 72)
        for x in (2, 3, 4, 6, 7, 8, 9):                      # the name, in pen
            rgb[4, x] = (42, 46, 52)
        rgb[3, 3] = rgb[3, 7] = (42, 46, 52)
        rgb[edge] = (8, 8, 10)
        hgt[card] = 1.6
        spec[card] = 0.9
        # The flesh over it.
        cover = depth < front
        rim = (depth >= front) & (depth < front + 0.7) & card
        rgb[cover] = np.where(r.random((th, tw, 1)) < 0.2, np.array((128, 38, 50), np.float32), np.array((110, 28, 42), np.float32))[cover]
        rgb[cover & (r.random((th, tw)) < 0.07)] = (164, 10, 20)          # blood in it
        rgb[rim] = (176, 84, 92)                                          # the wet front
        hgt[cover] = 2.2
        hgt[rim] = 2.0
        spec[cover | rim] = 0.95
        cv = Canvas(tw, th)
        cv.rgb, cv.a, cv.hgt, cv.spec = rgb, a, hgt, spec
        frames.append(cv)
    s_ = sheet(frames, raw=True)
    gf.write_canvas("badge", s_.rgb, s_.hgt, s_.spec, alpha=s_.a, shininess=0.7, strength=0.55, spec_color=(1.0, 0.95, 0.95))
    place("badge", BADGE_AT[0] - BADGE[0] // 2, BADGE_AT[1] - BADGE[1] // 2, BADGE[0], BADGE[1], len(frames))


# ---------------------------------------------------------------- blood + light
def build_blood():
    # A pool: thick, nearly black in the middle, a glossy meniscus at the rim.
    w, h = 140, 40
    cv = Canvas(w, h)
    xx, yy = cv.grid()
    d = ell(xx, yy, 70, 20, 64, 16) + (nz(w, h, 9, 660, 3) - 0.5) * 0.45
    m = edge_aa(d, 1.0, 16.0)
    cv.put(m, (0, 0, 0), 0.0, 0.0)
    blood_paint(cv, m, 661, depth=2.5)
    rim = np.exp(-((d - 0.92) ** 2) / 0.004) * m
    cv.bump(rim, 0.8)
    write("pool", cv, shininess=0.95, spec_color=(1.0, 0.9, 0.9))
    place("pool", 0, 0, w, h)
    # Splats: a blob, streaks thrown out, satellite drops.
    for k in range(3):
        w, h = 56, 56
        cv = Canvas(w, h)
        xx, yy = cv.grid()
        r = rng_for(670 + k)
        m = edge_aa(ell(xx, yy, 28, 28, 9 + k, 7 + k, r.uniform(0, 3)) + (nz(w, h, 4, 671 + k, 2) - 0.5) * 0.6, 1.0, 7.0)
        streaks = []
        for _ in range(7):
            a = r.uniform(0, 6.28)
            L = r.uniform(10, 24)
            streaks.append([(28 + math.cos(a) * 6, 28 + math.sin(a) * 6), (28 + math.cos(a) * L, 28 + math.sin(a) * L)])
        sm = lines_mask(w, h, streaks, 2.2)
        drops = np.zeros((h, w), np.float32)
        for _ in range(12):
            a = r.uniform(0, 6.28)
            L = r.uniform(14, 26)
            drops = np.maximum(drops, edge_aa(ell(xx, yy, 28 + math.cos(a) * L, 28 + math.sin(a) * L, 1.6, 1.3), 1.0, 1.3))
        tot = np.clip(m + sm + drops, 0, 1)
        cv.put(tot, (0, 0, 0), 0.0, 0.0)
        blood_paint(cv, tot, 672 + k, depth=1.5)
        write("splat_%d" % k, cv, shininess=0.95, spec_color=(1.0, 0.9, 0.9))
        place("splat_%d" % k, 0, 0, w, h)
    # A drop (the particles' texture): a bead, lit from the top.
    w, h = 8, 12
    cv = Canvas(w, h)
    xx, yy = cv.grid()
    d = np.sqrt(((xx - 3.5) / 3.2) ** 2 + ((yy - 7.5) / 4.2) ** 2)
    d = np.minimum(d, np.sqrt(((xx - 3.5) / np.maximum(0.3, (yy - 1) * 0.5)) ** 2) + (yy < 1) * 2.0)
    m = edge_aa(d, 0.8, 3.0)
    cv.put(m, (0, 0, 0), 0.0, 0.0)
    blood_paint(cv, m, 680, depth=3.0)
    write("drop", cv, shininess=0.95, spec_color=(1.0, 0.9, 0.9))
    place("drop", 0, 0, w, h)


def build_beam():
    # The torch's cone as a light texture: apex at the left middle, 15 degrees
    # each side, a bright hot spot, a dimmer spill, the reflector's ring.
    w, h = 512, 256
    xx, yy = grid(w, h)
    dx, dy = xx, yy - 128.0
    dist = np.sqrt(dx * dx + dy * dy) + 1e-3
    ang = np.abs(np.arctan2(dy, dx))
    spot = np.clip(1.0 - (ang / 0.17) ** 2, 0, 1)
    spill = np.clip(1.0 - (ang / 0.30) ** 2, 0, 1) * 0.28
    ring = np.exp(-((ang - 0.15) ** 2) / 0.0006) * 0.18
    fall = np.clip(1.0 - dist / 512.0, 0, 1) ** 1.3 * sstep(0, 18, dist)
    v = np.clip((spot + spill + ring) * fall, 0, 1)
    img = (v * 255).astype(np.uint8)
    Image.fromarray(np.dstack([img, img, img, img]), "RGBA").save(os.path.join(OUT, "beam.png"))
    print("wrote art/ending/beam.png")
    # The lens glow (added on top, unlit).
    w = h = 64
    xx, yy = grid(w, h)
    d = np.sqrt((xx - 32) ** 2 + (yy - 32) ** 2)
    v = np.clip(np.exp(-(d / 7.0) ** 2) + np.exp(-(d / 20.0) ** 2) * 0.35, 0, 1)
    img = (v * 255).astype(np.uint8)
    Image.fromarray(np.dstack([img, img, img, img]), "RGBA").save(os.path.join(OUT, "lens_glow.png"))
    print("wrote art/ending/lens_glow.png")
    place("beam", 0, 0, 512, 256, pivot=[0, 128])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    parts = sys.argv[1:] or ["wall", "legs", "torso", "head", "eyes", "jaw", "arm", "hand", "torch", "badge", "blood", "beam"]
    for p in parts:
        globals()["build_" + p]()
    lp = os.path.join(OUT, "layout.json")
    old = json.load(open(lp)) if os.path.exists(lp) else {"parts": {}}
    old["stage"] = LAYOUT["stage"]
    old["px"] = LAYOUT["px"]
    old["parts"].update(LAYOUT["parts"])
    json.dump(old, open(lp, "w"), indent=1)
    print("wrote art/ending/layout.json")
