#!/usr/bin/env python3
"""The ending's close-up (art pass 2, part 4): him, grown into the wall,
drawn at native resolution. Run from the project folder:

    python3 tools/gen_ending.py

1 texel = 1 screen pixel; the camera never zooms. Instead it CUTS between
drawings framed differently (each one its own picture at its own scale, so
there's one pixel density all the way through):

  legs    6-9.8 s   the floor's grown up his legs, his boots half swallowed,
                    blood pooling round them; the beam on his feet, climbing
  body    9.8-14 s  all of him (~300 px), the beam climbing to his face;
          20-22.5   again: his hand opens, the torch drops, rolls, rests
  face    14-20 s   his head (~200 px): "its", "warm down here"
  badge   22.5-25   his badge (~120 px wide, the name readable), the flesh
                    closing over it

The wall grows OVER him: flesh in front of his shoulders, his sides and his
legs; his left shoulder's further in than his right; his head's tilted and
sagging; his chest is open, the ribs splayed, the wall's tissue knitting in.

Lit by the torch alone at runtime (warm_ending.gd's light() shader: 3-4 flat
bands off the normal map, no dither), so these are albedo (flat per material,
creases darker), normal and specular maps. See tools/ending_paint.py.

Writes art/ending/ (each .png + _n + _s + .tres unless noted):
  legs              640x360   the legs shot
  pool_legs         SHEET 4   the blood pool round his boots, spreading
  pool_body         SHEET 4   the same pool at body-shot scale
  body              SHEET 5   the body shot, 5 breaths (640x360 each)
  body_cap          flesh over his right shoulder, over the arm's root
  arm_upper, arm_fore, torch   the torch arm (drawn along +x), the torch
  hand              SHEET 6   gripping, shaking, the fingers opening, open
  face              640x360   the face shot: wall, shoulders, neck, his head
                              (tilted, sagging, eyes and mouth at frame 0)
  eyes              SHEET 6   centre, up at the light, looking for a way out,
                              wide, half shut, shut (crops of the face)
  jaw               SHEET 4   shut, lips apart, open, wide (crops of the face)
  badge_shot        640x360   his chest, the badge on it
  badge_cover       SHEET 5   the flesh closing over the badge (crops)
  drop, lens_glow   (beam.png, the cone light, is Build 0.5's, kept)
  layout.json       where every part sits in its shot, pivots, frame counts,
                    the light targets and the drips
Deterministic (fixed seeds). numpy + Pillow.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ending_paint as ep  # noqa: E402
import flesh_forms as ff  # noqa: E402
from ending_paint import E  # noqa: E402

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.environ.get("ENDING_OUT", os.path.join(HERE, "art", "ending"))
ep.OUT = OUT
W, H = 640, 360
LAYOUT = {"screen": [W, H], "px": 1, "shots": {}, "parts": {}}
BADGE_NAME = "SAM"                  # (a placeholder: he's never named in the game)


def place(name, x, y, w, h, frames=1, **extra):
    d = {"pos": [int(x), int(y)], "size": [int(w), int(h)], "frames": int(frames)}
    d.update(extra)
    LAYOUT["parts"][name] = d


def rng(seed):
    return np.random.default_rng(seed)


# ---------------------------------------------------------------- shared bits
def vessel(L, r, pts, r0, r1, kind="vein", sink=0.3, amp_cell=40.0):
    """A tapered vessel lying on the surface, sinking under and coming back."""
    pts = np.asarray(pts, np.float32)
    n = len(pts)
    t = np.linspace(0, 1, n)
    radii = r0 + (r1 - r0) * t ** 0.8
    seg = np.hypot(*(np.diff(pts, axis=0)).T)
    along = np.concatenate([[0], np.cumsum(seg)])
    amp = ff.smooth_noise1(r, int(along[-1]) + 2, amp_cell)[along.astype(int)]
    amps = np.clip((amp - sink) / 0.25, 0, 1) * 0.9 + 0.1
    amps[: max(1, n // 10)] = np.maximum(amps[: max(1, n // 10)], 0.7)
    return ep.tube(L, pts, radii, E[kind], amps, mode="add", flat=0.7)


def wall(L, r, spacing=44.0, height=10.0, ribs=(), rib_r=7.0, vessels=4, sx=1.3, sy=0.8):
    """The wall behind: big soft lobes of tissue, the wall's own ribs across
    it (bowing, sinking in and out), a few vessels."""
    L.p.mat[:] = E["tissue"]
    ff.cushions(L.p, r, spacing, height, sx, sy, jitter=0.35, sag=0.8, hvar=(0.5, 1.2), mat=E["tissue"], bruised=0.0)
    ff.cushions(L.p, r, spacing * 0.45, height * 0.3, 1.2, 0.9, jitter=0.4, hvar=(0.3, 1.0), mat=None, bruised=0.0)
    L.p.mat[L.p.mat < 1] = E["tissue"]
    for (y0, bow, tilt) in ribs:
        xs = np.linspace(-20, L.w + 20, 60)
        ys = y0 + bow * (1 - ((xs - L.w / 2) / (L.w / 2)) ** 2) + tilt * (xs - L.w / 2) / L.w
        amps = np.clip(ff.smooth_noise1(r, 60, 9, 0.2, 1.4), 0.12, 1.0)
        rr = rib_r * ff.smooth_noise1(r, 60, 12, 0.75, 1.2)
        ep.tube(L, np.stack([xs, ys], 1), rr, E["bone"], amps, mode="add", flat=0.8)
    for _ in range(vessels):
        x = r.uniform(0, L.w)
        pts = ff.wander(r, x, r.uniform(0, L.h), r.uniform(0, math.tau), r.uniform(120, 260), step=4, turn=0.06)
        vessel(L, r, pts, r.uniform(2.0, 3.2), 0.8, "vein" if r.random() < 0.6 else "artery")


def blood_run(L, r, x, y, length, width=1.6, wiggle=0.6):
    """A run of blood down a surface: a thin wet line, beading at the end."""
    pts = [(x, y)]
    for i in range(int(length)):
        x += r.normal(0, wiggle) * 0.3
        y += 1.0
        pts.append((x, y))
    pts = np.asarray(pts, np.float32)
    w = np.linspace(width, width * 0.6, len(pts))
    ep.tube(L, pts, w, E["blood"], 1.0, mode="add", flat=0.5)
    ep.dome(L, x, y + 1, width * 1.2, width * 1.5, 1.2, E["blood"], mode="add")


# ---------------------------------------------------------------- the body shot
# Him, in body-shot px. He stands with his back in the wall, facing us.
B_FLOOR = 334
B_HEAD = (329.0, 63.0)        # the head's middle
B_TILT = 14.0                 # towards his left (screen right), sagging
B_SHOULDER_R = (289.0, 104.0) # his right (screen left): the torch arm's root
B_SHOULDER_L = (357.0, 111.0) # his left: deeper in the wall, lower
B_BADGE = (346.0, 128.0)


def torso_poly(b):
    """His torso (the polo), breath b 0..1 (a px wider, the shoulders up)."""
    e = b * 1.2
    return [(281 - e, 108 - e), (288, 100 - e), (304, 96 - e), (318, 95 - e), (334, 97 - e), (350, 103 - e),
            (361 + e, 109 - e), (363 + e, 122), (356 + e, 146), (352, 170), (354, 188), (288, 188), (290, 170),
            (285 - e, 146), (280 - e, 122)]


def overgrowth(L, r, items, lift=20.0):
    """The wall's flesh over him: ragged sheets with a rolled, wet edge."""
    p = L.p
    for (cx, cy, rx, ry, hh, ang) in items:
        m = ep.poly_mask(L.w, L.h, ep.blob_pts(r, cx, cy, rx, ry, ang, rough=0.25))
        under = float(np.median(p.hgt[m])) if m.any() else 0.0
        took = ep.slab(L, m, E["tissue"], hh, edge=min(rx, ry) * 0.9, lift=max(lift, under + 3.0), mode="over")
        rim = ep.rim_ring(took, 1)
        L.tone[rim & (L.yy < cy)] = 2                 # the upper edge catches (wet, rolled)
        L.tone[took & ~rim] = -1


def paint_body(b, seed=7):
    r = rng(seed)
    L = ep.Layer(W, H)
    p = L.p
    # --- the wall: tall hanging lobes, a few vessels
    p.mat[:] = E["tissue"]
    ff.cushions(p, r, 62.0, 13.0, 0.75, 1.5, jitter=0.35, sag=1.0, hvar=(0.5, 1.2), mat=E["tissue"], bruised=0.0)
    ff.cushions(p, r, 30.0, 3.0, 1.0, 1.2, jitter=0.4, hvar=(0.3, 1.0), mat=None, bruised=0.0)
    p.hgt = ff.blur(p.hgt, 2)        # rounded lobes: hard creases catch the bands as spiky leaves
    p.mat[p.mat < 1] = E["tissue"]
    for _ in range(5):
        pts = ff.wander(r, r.uniform(0, W), r.uniform(0, H), r.uniform(0, math.tau), r.uniform(140, 260), step=4, turn=0.06)
        vessel(L, r, pts, r.uniform(2.0, 3.2), 0.8, "vein" if r.random() < 0.6 else "artery")
    # The wall's ribs: in from the edges, round, and into his sides (his ribs
    # are locked into them).
    # They come up OUT of the wall (sunk at the far end), arch, and go in
    # under the flesh at his flanks; the wall's grown back over them in
    # collars, so they're never one clean stick.
    collars = []
    for side in (-1, 1):
        for i, (y0, y1) in enumerate([(70, 116), (150, 146), (236, 180)]):
            x0 = 320 + side * (215 - i * 12)
            x1 = 320 + side * (40 + i * 2)
            n = 36
            pts = ep.bez((x0, y0), (x0 - side * 50, y0 - 34 + i * 6), (x1 + side * 46, y1 - 26), (x1, y1), n)
            u = np.linspace(0.0, 1.0, n)
            amps = np.clip(u / 0.3, 0.0, 1.0) ** 0.7 * (0.85 + 0.15 * ff.smooth_noise1(r, n, 6, 0.6, 1.0))
            rad = (6.5 - 2.5 * u) * (1.0 - 0.12 * i)
            ep.tube(L, pts, rad, E["oldbone"], amps, mode="add", flat=0.7)
            for cu in (0.38 + r.uniform(-0.05, 0.05), 0.7 + r.uniform(-0.05, 0.05)):
                k = int(cu * (n - 1))
                ang = math.degrees(math.atan2(pts[k + 1][1] - pts[k][1], pts[k + 1][0] - pts[k][0])) + 90
                collars.append((pts[k][0], pts[k][1], rad[k] * 1.1 + 2.0, rad[k] * 2.2 + 3.0, 9.0, ang))
    overgrowth(L, r, collars, lift=6.0)
    # The floor: a low swell of tissue the boots are sunk in.
    fl = p.yy > B_FLOOR - 2 + 3 * np.sin(p.xx / 37.0) + 2 * np.sin(p.xx / 13.0 + 1.0)
    ep.slab(L, fl, E["tissue"], 8.0, edge=6.0, mode="over", lift=4.0)
    ff.pillows(p, [(x, B_FLOOR + 12 + r.uniform(-3, 4), r.uniform(20, 34), r.uniform(8, 12), r.uniform(4, 7), 0.6)
                   for x in np.arange(-10, W + 30, 28)], None, None)
    base = p.hgt.copy()
    body = np.zeros((H, W), bool)
    # --- legs (straight; he can't move them)
    for (hx, kx, ax, wt, wk, wa) in [(305, 303, 301, 13.0, 10.0, 7.5), (336, 339, 342, 12.5, 9.6, 7.2)]:
        pts = np.array([(hx, 186), (kx, 262), (ax, 318)], np.float32)
        body |= ep.tube(L, pts, [wt, wk, wa], E["trouser"], 1.0, mode="over", lift=20.0, flat=0.5)
        ep.fold(L, [(kx - 7, 254), (kx, 260), (kx + 6, 256)], 1.4, 1.8)
        ep.fold(L, [(ax - 5, 298), (ax + 4, 304)], 1.0, 1.6)
        ep.fold(L, [(hx - 8, 214), (hx + 2, 224)], 1.0, 1.8)
        body |= ep.dome(L, ax + 3, 326, 13, 9, 6.0, E["boot"], mode="over", lift=20.0)
    ep.fold(L, [(320, 192), (320, 212)], 2.0, 2.0)
    # --- the torso (the polo)
    tm = ep.poly_mask(W, H, torso_poly(b))
    ep.slab(L, tm, E["polo"], 12.0 + b * 1.5, edge=12.0, lift=20.0, mode="over")
    body |= tm
    belt = tm & (p.yy >= 181) & (p.yy < 188)
    p.mat[belt] = E["rubber"]
    L.put(belt & (np.abs(p.xx - 321) < 4) & (p.yy >= 182) & (p.yy < 187), (120, 116, 100), 0.9)
    for (pts, d) in [([(283, 130), (296, 146), (300, 168)], 1.4), ([(360, 128), (348, 150), (344, 172)], 1.6),
                     ([(352, 106), (344, 118)], 1.0), ([(292, 104), (300, 114)], 1.0)]:
        ep.fold(L, pts, d, 2.2)
    # --- neck, head: tilted, sagging onto his left shoulder
    body |= ep.tube(L, [(324, 101), (326, 90), (329, 80)], [7.0, 6.6, 6.6], E["skin"], 1.0, mode="over", lift=30.0, flat=0.6)
    ep.tube(L, [(331, 99), (337, 88), (337, 80)], 2.0, E["skin"], 0.5, mode="add")       # a tendon, stretched
    hx, hy = B_HEAD
    a = math.radians(B_TILT)
    body |= ep.dome(L, hx, hy, 13.5, 19.0, 9.0, E["skin"], angle=a, mode="over", lift=32.0)

    def hp(u, v):          # head-local (u right, v down) -> shot px
        return hx + u * math.cos(a) - v * math.sin(a), hy + u * math.sin(a) + v * math.cos(a)
    hl = (p.xx - hx) * math.sin(a) * -1 + (p.yy - hy) * math.cos(a)            # v in head space
    hair = ep.ell_mask(L, *hp(0, -5), 14.6, 16.0, a) & (hl < -6 + 2.5 * np.sin((p.xx - hx) / 3.0))
    p.mat[hair] = E["hair"]
    p.hgt[hair] += 1.5
    for side in (-1, 1):
        ex, ey = hp(side * 5.5, 0.5 + (1.0 if side > 0 else 0.0))   # (his left eye's lower)
        sock = ep.ell_mask(L, ex, ey, 2.8, 2.0, a)
        p.hgt[sock] -= 2.0
        L.tone[sock] = 0
        L.px(round(ex) - 1, round(ey), (206, 194, 178), 1.0)
        L.px(round(ex), round(ey), (206, 194, 178), 1.0)
        L.px(round(ex) - (1 if side < 0 else 0), round(ey) - 1, (24, 20, 20), 0.9)   # looking up, at the light
    nx, ny = hp(0.3, 6.5)
    ep.tube(L, [hp(0, 2), (nx, ny)], [1.4, 2.4], E["skin"], 1.0, mode="add")
    mx, my = hp(1.0, 12.0)
    mouth = ep.ell_mask(L, mx, my, 3.4, 2.2, a)
    p.mat[mouth] = E["mouth"]
    p.hgt[mouth] -= 2.0
    blood_run(L, r, mx + 1, my + 2, 12, 1.1)
    blood_run(L, r, nx + 0.5, ny + 1, 4, 0.8)
    # --- his left arm (screen right): pulled back into the wall at the elbow
    larm = ep.tube(L, [(358, 114), (366, 136), (372, 156)], [7.2, 6.4, 5.8], E["polo"], 1.0, mode="over", lift=22.0, flat=0.6)
    body |= larm
    p.mat[larm & (p.yy > 128)] = E["skin"]
    # --- the chest, torn open
    op_pts = [(317, 99), (323, 99), (334 + 2 * b, 110), (341 + 2 * b, 130), (335, 152), (325, 172), (318, 172),
              (306, 152), (300 - 2 * b, 130), (306 - 2 * b, 110)]
    op = ep.poly_mask(W, H, op_pts)
    p.hgt[op] = 14.0
    p.mat[op] = E["deep"]
    lip = ep.rim_ring(op, 2) & tm
    p.mat[lip] = E["polo"]
    p.hgt[lip] = 24.0
    L.tone[ep.rim_ring(op, 1) & tm] = 2
    # Inside: the wall's tissue has grown in. Wet lobes, membrane.
    for (cx, cy, rx, ry, hh) in [(320, 118, 8, 9, 5), (314, 140, 8, 9, 6), (327, 147, 7, 8, 5), (322, 162, 6, 6, 4)]:
        ep.dome(L, cx, cy, rx, ry, hh, E["tissue"], mode="over", lift=14.0)
    p.mat[op & (r.random((H, W)) < 0.0)] = E["tissue"]
    # His ribs: snapped at the sternum and bent out through the tear, splayed,
    # each its own angle; one broken short.
    spread = 1.0 + 0.12 * b
    ribs = [(-1, 106, 20, -18), (-1, 118, 25, -26), (-1, 131, 27, -34), (-1, 145, 22, -44),
            (1, 108, 19, -16), (1, 121, 11, -24), (1, 133, 26, -36), (1, 147, 21, -48)]
    for (side, y0, ln, ang) in ribs:
        x0 = float(np.interp(y0, [99, 110, 130, 152, 172], [320, 306, 300, 306, 318] if side < 0 else [320, 334, 341, 335, 325]))
        x0 -= side * 2.0
        aa = math.radians(ang * spread)
        dx, dy = side * math.cos(aa), math.sin(aa)
        L1 = ln * spread
        pts = ep.bez((x0, y0), (x0 + dx * L1 * 0.4, y0 + dy * L1 * 0.15 + 2), (x0 + dx * L1 * 0.8, y0 + dy * L1 * 0.6),
                     (x0 + dx * L1, y0 + dy * L1), 12)
        rr = np.linspace(2.8, 1.4, 12)
        ep.tube(L, pts, rr, E["bone"], 1.0, mode="over", lift=34.0, flat=0.9)
        ep.tube(L, pts[1:7] + np.array([0, 2.0]), rr[1:7] * 0.8, E["muscle"], 0.7, mode="max", lift=33.0)
        # membrane from the rib back into the hole
        m = pts[4]
        ep.tube(L, [(m[0], m[1]), (m[0] - side * 5, m[1] + 3), (x0 - side * 6, y0 + 5)], [1.1, 0.9, 1.0],
                E["membrane"], 0.6, mode="max", lift=22.0)
    # Blood: out of the hole, down the polo, into the belt.
    for x0 in (309, 314, 321, 329, 334):
        blood_run(L, r, x0 + r.uniform(-1, 1), 164 + r.uniform(0, 6), r.uniform(10, 30), r.uniform(1.0, 1.7))
    # --- the badge on his left chest, its corner already sunk
    bx, by = B_BADGE
    card = ep.poly_mask(W, H, [(bx - 7, by - 3), (bx + 7, by - 4), (bx + 7, by + 3), (bx - 7, by + 4)])
    p.hgt[card] = 25.0
    L.put(card, (212, 212, 198), 0.6)
    L.put(card & (p.yy < by - 1), (52, 104, 112), 0.5)
    L.put(card & (np.abs(p.yy - by - 1) < 0.6) & (np.abs(p.xx - bx + 1) < 4), (34, 38, 48), 0.3)
    # --- where the wall meets him: a wet lip all round his outline
    grown = ff.blur(body.astype(np.float32), 3) > 0.02
    gap = (p.yy > 196) & (p.yy < 330) & (np.abs(p.xx - 321) < 7) & ~body
    grown &= ~gap
    ring = grown & ~body
    p.hgt[gap] = base[gap] - 4.0
    L.tone[gap] = 0
    p.hgt[ring] = np.maximum(p.hgt[ring], base[ring] + 6.0)
    p.mat[ring] = E["tissue"]
    p.hgt = np.where(ring, ff.blur(p.hgt, 1), p.hgt)
    L.tone[ep.rim_ring(grown, 1) & (p.yy < 300)] = 2
    # --- the wall grows OVER him
    overgrowth(L, r, [
        (374, 106, 24, 15, 9.0, 0.35), (380, 132, 14, 22, 7.0, 0.1),     # his left shoulder, deep in it
        (277, 100, 13, 7, 5.0, -0.25), (270, 118, 8, 14, 5.0, 0.0),      # his right: a thin sheet
        (276, 156, 9, 20, 6.0, 0.1), (366, 170, 10, 20, 6.0, -0.15),     # his sides
        (283, 186, 9, 7, 4.0, 0.0), (360, 192, 9, 8, 4.0, 0.0),
        (346, 62, 7, 15, 5.0, 0.35), (344, 88, 7, 6, 4.0, 0.0),          # the side of his head, his neck
        (352, 132, 5, 4, 3.0, 0.0),                                       # the badge's corner
        (296, 318, 9, 12, 4.0, 0.05), (348, 306, 9, 22, 4.0, -0.05),     # up his legs
        (373, 160, 13, 11, 7.0, 0.0), (386, 150, 12, 16, 6.0, 0.2),     # his left elbow, gone in
    ])
    for pts in [[(392, 96), (370, 86), (346, 78)], [(400, 120), (380, 118), (366, 124)], [(256, 128), (272, 124), (282, 128)],
                [(258, 168), (272, 170), (282, 176)], [(392, 180), (376, 182), (360, 178)], [(356, 46), (346, 50), (340, 58)],
                [(286, 324), (290, 300), (300, 282)], [(356, 328), (354, 300), (346, 270)]]:
        ep.tube(L, ep.bez(pts[0], pts[1], pts[1], pts[2], 10), np.linspace(2.2, 1.0, 10), E["tissue"], 1.0,
                mode="over", lift=27.0)
    # Blood on the floor round his boots (the pool sprite grows over it).
    pool = ep.ell_mask(L, 322, B_FLOOR + 6, 46, 5)
    p.mat[pool & (p.mat == E["tissue"])] = E["blood"]
    return L


# ---------------------------------------------------------------- the legs shot
# Knees to the floor, ~3.3x the body shot.
G_FLOOR = 296
G_LEGS = [  # hip (off the top), knee, ankle; radii
    ((252, -20), (248, 62), (244, 236), (54, 44, 34)),
    ((390, -20), (395, 66), (401, 232), (52, 42, 33)),
]


def boot(L, r, cx, top, w, h):
    """A work boot, front on: toe cap, laces up the tongue, the sole."""
    p = L.p
    m = ep.poly_mask(L.w, L.h, [(cx - w * 0.42, top), (cx + w * 0.42, top), (cx + w * 0.55, top + h * 0.55),
                                (cx + w * 0.5, top + h), (cx - w * 0.5, top + h), (cx - w * 0.55, top + h * 0.55)])
    took = ep.slab(L, m, E["boot"], 14.0, edge=14.0, lift=44.0, mode="over")
    ep.dome(L, cx, top + h * 0.72, w * 0.42, h * 0.3, 6.0, E["boot"], mode="add")            # the toe cap
    for k in range(5):                                                                        # laces
        y = top + 6 + k * 6
        ep.tube(L, [(cx - 7, y), (cx + 7, y + 2)], 1.3, E["rubber"], 1.0, mode="add")
        L.put(ep.ell_mask(L, cx - 9, y, 1.6, 1.6) | ep.ell_mask(L, cx + 9, y + 2, 1.6, 1.6), (90, 88, 80), 0.8)
    ep.fold(L, [(cx - w * 0.4, top + h * 0.5), (cx - w * 0.2, top + h * 0.45)], 1.5, 2.5)
    return took


def paint_legs(seed=11):
    r = rng(seed)
    L = ep.Layer(W, H)
    p = L.p
    # The wall behind, low down, and the floor: a big swell of tissue.
    p.mat[:] = E["tissue"]
    ff.cushions(p, r, 120.0, 22.0, 0.9, 1.3, jitter=0.35, sag=1.0, hvar=(0.5, 1.2), mat=E["tissue"], bruised=0.0)
    ff.cushions(p, r, 52.0, 5.0, 1.0, 1.2, jitter=0.4, hvar=(0.3, 1.0), mat=None, bruised=0.0)
    p.mat[p.mat < 1] = E["tissue"]
    fl = p.yy > G_FLOOR - 40 + 8 * np.sin(p.xx / 70.0) + 5 * np.sin(p.xx / 23.0 + 2.0)
    ep.slab(L, fl, E["tissue"], 16.0, edge=24.0, mode="over", lift=10.0)
    ff.pillows(p, [(x, G_FLOOR + 30 + r.uniform(-10, 10), r.uniform(50, 90), r.uniform(22, 34), r.uniform(8, 14), 0.6)
                   for x in np.arange(-30, W + 60, 70)], None, None)
    for _ in range(4):
        pts = ff.wander(r, r.uniform(0, W), r.uniform(0, 200), r.uniform(0, math.tau), r.uniform(200, 400), step=5, turn=0.015)
        vessel(L, r, pts, r.uniform(4.0, 6.5), 1.5, "vein" if r.random() < 0.6 else "artery", amp_cell=70)
    base = p.hgt.copy()
    body = np.zeros((H, W), bool)
    # --- his legs
    for (hip, knee, ank, (rt, rk, ra)) in G_LEGS:
        body |= ep.tube(L, [hip, knee, ank], [rt, rk, ra], E["trouser"], 1.0, mode="over", lift=40.0, flat=0.5)
        kx, ky = knee
        ax, ay = ank
        for dy, w_ in ((-14, 0.7), (-2, 1.0), (10, 0.8)):                      # the knee bunches
            ep.fold(L, [(kx - rk * w_, ky + dy + 4), (kx, ky + dy), (kx + rk * w_ * 0.9, ky + dy + 5)], 2.2, 3.0)
        ep.fold(L, [(kx + 6, ky + 30), (ax + 4, ay - 70)], 1.8, 3.0)           # the shin's crease
        for dy in (-34, -20, -8):                                              # stacked over the boot
            ep.fold(L, [(ax - ra * 0.9, ay + dy), (ax - 4, ay + dy + 5), (ax + ra * 0.9, ay + dy - 1)], 1.8, 2.6)
        body |= boot(L, r, ax + 4, ay - 4, 112, 70)
        # the trouser hem, bunched over the boot's top
        body |= ep.tube(L, [(ax - ra, ay - 2), (ax, ay + 4), (ax + ra, ay - 2)], [9, 10, 9], E["trouser"], 1.0, mode="over",
                        lift=56.0, flat=0.5)
    p.hgt[(p.yy > 0) & (np.abs(p.xx - 321) < 30) & ~body & (p.yy < 250)] -= 6.0
    # Blood soaked into the trousers from above, run down the shins.
    for (x, y, ln) in [(242, 60, 120), (268, 90, 90), (372, 70, 140), (398, 110, 80)]:
        blood_run(L, r, x, y, ln, 2.6, 0.8)
    # --- the floor's grown up his legs: ragged sheets, a wet lip, tendrils
    grown = ff.blur(body.astype(np.float32), 5) > 0.02
    ring = grown & ~body & (p.yy > 150) & (p.yy < G_FLOOR - 40)
    p.hgt[ring] = np.maximum(p.hgt[ring], base[ring] + 10.0)
    sheets = [(214, 286, 30, 16, 5.0, 0.2), (300, 290, 26, 14, 5.0, -0.2),          # over his right boot
              (352, 284, 26, 16, 5.0, -0.2), (448, 282, 30, 18, 5.0, 0.2),          # his left
              (428, 150, 22, 70, 6.0, -0.08), (436, 250, 22, 30, 6.0, 0.1)]         # up the outside of his left leg
    # The floor rising over his boots: a thick rolled lip of tissue across them.
    xs = np.linspace(-10, W + 10, 120)
    lip_y = G_FLOOR - 18 + 6 * np.sin(xs / 19.0) + 4 * np.sin(xs / 7.0 + 1.0) - 10 * np.exp(-((xs - 401) / 40) ** 2)
    below = p.yy > np.interp(p.xx, xs, lip_y)
    took = ep.slab(L, below, E["tissue"], 10.0, edge=10.0, lift=58.0, mode="over")
    p.hgt[took] -= (30.0 * (1.0 - np.exp(-((p.xx - 322) / 190.0) ** 2)))[took]      # (lower out to the sides)
    L.tone[ep.rim_ring(took, 1) & (p.yy < G_FLOOR - 4)] = 2
    near = (np.abs(xs - 322) < 170)
    ep.tube(L, np.stack([xs[near], lip_y[near] + 4], 1), 7.0, E["tissue"], 1.0, mode="over", lift=60.0, flat=0.8)
    overgrowth(L, r, sheets, lift=60.0)
    for pts in [[(196, 296), (206, 230), (262, 214), (276, 176)], [(296, 300), (292, 256), (232, 232), (226, 196)],
                [(356, 296), (362, 230), (420, 170), (414, 110)], [(452, 296), (450, 230), (380, 176), (370, 132)],
                [(440, 130), (414, 104), (392, 80), (398, 40)]]:
        ep.tube(L, ep.bez(*pts, 24), np.linspace(5.0, 2.0, 24), E["tissue"], 1.0, mode="over", lift=62.0, flat=0.8)
    for pts in [[(400, 240), (396, 200), (402, 160), (394, 120)], [(248, 290), (250, 260), (244, 236)]]:
        vessel(L, r, np.asarray(ep.bez(*([pts[0]] + pts[1:] + [pts[-1]])[:4], 20)) + np.array([28, 0]), 3.0, 1.2, "vein", sink=0.1)
    # Membrane strung between the legs, low down.
    for y0 in (232, 258):
        ep.tube(L, ep.bez((276, y0), (304, y0 + 12), (338, y0 + 12), (366, y0 - 4), 16), np.linspace(2.2, 1.6, 16),
                E["membrane"], 0.8, mode="over", lift=40.0)
    return L


def build_legs():
    L = paint_legs()
    fr = ep.albedo(L, cav_r=4, cav=(1.0, 3.2), rim=1.6)
    ep.write("legs", *fr, shininess=0.55)
    place("legs", 0, 0, W, H, 1)
    return fr


def pool_sheet(name, w, h, cx, cy, rx0, ry0, grow, seed):
    """A blood pool spreading, 4 frames: thick, near black in the middle, a
    wet bright rim."""
    r = rng(seed)
    frames = []
    for fi in range(4):
        L = sprite_layer(w, h)
        k = 1.0 + grow * fi / 3.0
        m = ep.poly_mask(w, h, ep.blob_pts(r if fi == 0 else rng(seed), cx, cy, rx0 * k, ry0 * k, 0.0, rough=0.18, n=36))
        took = ep.slab(L, m, E["blood"], 1.5, edge=3.0, lift=0.5, mode="over")
        L.tone[took] = 0
        L.tone[ep.rim_ring(took, 1) & (L.yy < cy)] = 2
        frames.append(finish_sprite(L))
    ep.write_sheet(name, frames, shininess=0.8)
    return frames


# ---------------------------------------------------------------- the face shot
# His head ~200 px tall, tilted towards his left (screen right) and sagging.
# Painted whole for every eye/jaw state; the eyes and the jaw sheets are
# crops of it, so they sit on the background exactly.
F_C = (316.0, 158.0)
F_TILT = 13.0
F_S = 1.16                     # local units -> px
EYE_FRAMES = ["centre", "at the light", "looking for a way out", "wide", "half shut", "shut"]
JAW_FRAMES = ["shut", "lips apart", "open", "wide"]
JAW_DROP = [0.0, 3.0, 9.0, 17.0]


def f_uv(L):
    a = math.radians(F_TILT)
    dx, dy = (L.xx + 0.5 - F_C[0]) / F_S, (L.yy + 0.5 - F_C[1]) / F_S
    return dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)


def f_xy(u, v):
    a = math.radians(F_TILT)
    return F_C[0] + (u * math.cos(a) - v * math.sin(a)) * F_S, F_C[1] + (u * math.sin(a) + v * math.cos(a)) * F_S


def box_of(pts_uv, pad=6):
    xy = np.array([f_xy(u, v) for u, v in pts_uv])
    x0, y0 = np.floor(xy.min(0)) - pad
    x1, y1 = np.ceil(xy.max(0)) + pad
    return int(x0), int(y0), int(x1 - x0), int(y1 - y0)


EYE_BOX = box_of([(-48, -22), (50, -22), (-48, 16), (50, 16)])
JAW_BOX = box_of([(-44, 36), (48, 36), (-44, 128), (48, 128)])


def soft(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def paint_face(eye=0, jaw=0, seed=21):
    r = rng(seed)
    L = ep.Layer(W, H)
    p = L.p
    U, V = f_uv(L)
    # --- the wall round him
    p.mat[:] = E["tissue"]
    ff.cushions(p, r, 96.0, 18.0, 0.8, 1.4, jitter=0.35, sag=1.0, hvar=(0.5, 1.2), mat=E["tissue"], bruised=0.0)
    ff.cushions(p, r, 40.0, 4.0, 1.0, 1.2, jitter=0.4, hvar=(0.3, 1.0), mat=None, bruised=0.0)
    p.hgt = ff.blur(p.hgt, 2)        # rounded lobes: hard creases catch the bands as spiky leaves
    p.mat[p.mat < 1] = E["tissue"]
    for _ in range(4):
        pts = ff.wander(r, r.uniform(0, W), r.uniform(0, H), r.uniform(0, math.tau), r.uniform(200, 380), step=5, turn=0.015)
        vessel(L, r, pts, r.uniform(3.5, 5.5), 1.2, "vein" if r.random() < 0.6 else "artery", amp_cell=70)
    base = p.hgt.copy()
    # --- shoulders, the polo's collar
    for (cx, cy, rx, ry, ang) in [(150, 372, 150, 60, 0.12), (490, 384, 150, 56, -0.08)]:
        m = ep.ell_mask(L, cx, cy, rx, ry, ang)
        ep.slab(L, m, E["polo"], 22.0, edge=30.0, lift=30.0, mode="over")
    collar = ep.poly_mask(W, H, [(230, 360), (262, 318), (300, 352), (346, 316), (384, 360)])
    ep.slab(L, collar, E["polo"], 6.0, edge=6.0, lift=52.0, mode="over")
    # --- the neck: stretched on his left (screen right) where the head sags
    neck = ep.tube(L, [(300, 380), (300, 320), f_xy(-4, 92)], [52, 46, 42], E["skin"], 1.0, mode="over", lift=40.0, flat=0.25)
    ep.tube(L, [f_xy(-50, 40), (282, 300), (296, 352)], [14, 13, 12], E["skin"], 0.22, mode="add")  # the tendon (soft: not a finger)
    ep.tube(L, [f_xy(46, 54), (352, 290), (330, 350)], [8, 9, 8], E["skin"], 0.7, mode="add")        # stretched
    ep.dome(L, 298, 326, 9, 7, 3.0, E["skin"], mode="add")                                            # his Adam's apple
    # --- the head
    d = JAW_DROP[jaw]
    Vs = V - d * soft(38, 64, V)                 # the lower face, dropped with the jaw
    hw = np.where(Vs < 26, 66.0 * np.sqrt(np.clip(1 - ((Vs + 4) / 98.0) ** 2, 0, 1)),
                  58.0 - 32.0 * np.clip((Vs - 26) / 70.0, 0, 1) ** 1.25)
    hw = np.where(Vs > 86, hw * np.sqrt(np.clip(1 - ((Vs - 86) / 14.0) ** 2, 0, 1)), hw)       # the chin rounds off
    head = (np.abs(U) < hw) & (Vs > -103) & (Vs < 100)
    hgt = 34.0 * np.sqrt(np.clip(1 - (U / np.maximum(hw, 1)) ** 2, 0, 1)) * (0.75 + 0.25 * np.clip(1 - (Vs / 100) ** 2, 0, 1))

    def bump(u0, v0, ru, rv, h, vv=None):
        vv = Vs if vv is None else vv
        q = ((U - u0) / ru) ** 2 + ((vv - v0) / rv) ** 2
        return np.clip(1 - q, 0, 1) ** 1.5 * h
    hgt += bump(0, -28, 52, 9, 5)                                    # the brow
    for s_, dv in ((-1, 0.0), (1, 4.0)):                             # (his left eye's lower)
        hgt -= bump(s_ * 27, -6 + dv, 17, 12, 9)                     # the sockets
        hgt += bump(s_ * 38, 18 + dv * 0.5, 18, 12, 5)               # cheekbones
    hgt += bump(1, 4, 8, 30, 9, V) + bump(2, 30, 11, 9, 7, V)        # the nose, its tip
    hgt += bump(2, 52, 30, 18, 4) + bump(3, 84, 20, 12, 5)           # the muzzle, the chin
    L.p.hgt[head] = 60.0 + hgt[head]
    L.p.mat[head] = E["skin"]
    L.over_a &= ~head
    for s_ in (-1, 1):                                                # nostrils
        m = (((U - (2 + s_ * 8)) / 4.0) ** 2 + ((V - 34) / 2.6) ** 2) < 1
        p.hgt[m] -= 4.0
        L.tone[m] = 0
    # the ear on his right (screen left); the other's gone into the wall
    ear = (((U + 66) / 10.0) ** 2 + ((V - 8) / 22.0) ** 2 < 1) & ~head
    p.hgt[ear] = 70.0
    p.mat[ear] = E["skin"]
    ep.fold(L, [f_xy(-70, -6), f_xy(-73, 8), f_xy(-70, 22)], 2.0, 2.0)
    # hair: matted, wet, a ragged line; a few strands stuck to his forehead
    hl = -44 + 7 * np.sin(U / 9.0) + 5 * np.abs(np.sin(U / 4.0 + 1.0)) - 4 + 0.002 * U * U
    hair = (head | (((U / 70.0) ** 2 + ((V + 20) / 88.0) ** 2) < 1)) & (Vs < hl)
    p.mat[hair] = E["hair"]
    p.hgt[hair] = np.maximum(p.hgt[hair], 70.0 + 20.0 * np.sqrt(np.clip(1 - (U[hair] / 70.0) ** 2, 0, 1)))
    for k in range(10):
        u0 = -60 + k * 13 + r.uniform(-3, 3)
        ep.fold(L, [f_xy(u0, -100), f_xy(u0 + r.uniform(-6, 6), -70), f_xy(u0 + r.uniform(-8, 8), hl.mean())], 1.6, 1.4)
    for (u0, v0, u1, v1) in [(-18, -46, -24, -36), (-4, -46, -2, -37), (12, -44, 17, -36)]:
        ep.tube(L, [f_xy(u0, v0), f_xy((u0 + u1) / 2 + 2, (v0 + v1) / 2), f_xy(u1, v1)], [1.6, 1.4, 1.0], E["hair"], 1.0,
                mode="over", lift=float(p.hgt[int(F_C[1] - 30), int(F_C[0])]) + 1)
    # eyebrows: drawn up in the middle (terror), his left one swollen lower
    for s_, dv in ((-1, 0.0), (1, 3.0)):
        pts = [f_xy(s_ * 10, -26 + dv), f_xy(s_ * 24, -32 + dv), f_xy(s_ * 42, -27 + dv)]
        ep.tube(L, pts, [2.8, 3.0, 2.2], E["hair"], 1.0, mode="add")
    # bruise round his left eye, a cut on his right cheekbone
    bpts = ep.blob_pts(rng(66), 32, 2, 22, 17, 0.3, rough=0.3)
    br = ep.poly_mask(W, H, [f_xy(u_, v_) for u_, v_ in bpts]) & (p.mat == E["skin"])
    p.mat[br] = E["bruise"]
    hgt_br = ff.blur(br.astype(np.float32), 4) * 4.0
    p.hgt += hgt_br                                                  # swollen
    br2 = ep.poly_mask(W, H, [f_xy(u_, v_) for u_, v_ in ep.blob_pts(rng(67), 30, 6, 13, 9, 0.2, rough=0.3)]) & br
    L.tone[br2] = 0
    cut = ep.lines_mask(W, H, [f_xy(-48, 10), f_xy(-38, 16), f_xy(-30, 18)], 2)
    p.mat[cut & head] = E["skin_raw"]
    p.hgt[cut & head] -= 1.0
    blood_run(L, r, *f_xy(-36, 18), 30, 1.6)
    # --- the eyes (EYE_FRAMES)
    draw_eyes(L, U, V, eye, r)
    # --- the mouth and jaw (JAW_FRAMES)
    draw_mouth(L, U, V, Vs, jaw, d)
    # blood: out of his nose, over his lip, down his chin and neck
    for s_ in (-1, 1):
        x0, y0 = f_xy(2 + s_ * 8, 37)
        blood_run(L, rng(60 + s_), x0, y0, 12 + d * 0.3, 2.0, 0.4)
    for k, (u0, ln) in enumerate([(-6, 40), (6, 64), (14, 30)]):
        x0, y0 = f_xy(u0, 64 + d)
        blood_run(L, rng(70 + k), x0, y0, ln, 2.2, 0.6)
    # --- the wall over the side of his head, into his hair, round his neck
    og = [(84, -14, 34, 60, 9.0, 0.25), (80, 50, 26, 34, 8.0, 0.2), (52, -86, 34, 20, 6.0, 0.5), (110, 20, 30, 50, 8.0, 0.1)]
    overgrowth(L, rng(80), [(f_xy(u_, v_)[0], f_xy(u_, v_)[1], rx * F_S, ry * F_S, hh, ang) for (u_, v_, rx, ry, hh, ang) in og]
               + [(400, 306, 40, 30, 7.0, -0.3), (204, 310, 30, 34, 6.0, 0.3)], lift=96.0)
    for pts in [[f_xy(96, -60), f_xy(60, -70), f_xy(30, -76)], [f_xy(100, 10), f_xy(76, 14), f_xy(60, 20)],
                [(440, 250), (400, 262), (360, 282)], [(180, 250), (220, 268), (256, 290)], [f_xy(-90, -40), f_xy(-74, -60), f_xy(-50, -82)]]:
        ep.tube(L, ep.bez(pts[0], pts[1], pts[1], pts[2], 14), np.linspace(4.0, 1.8, 14), E["tissue"], 1.0, mode="over", lift=104.0)
    return L


def draw_eyes(L, U, V, k, r):
    """One eye state: the opening (lids), the white (bloodshot, wet), the iris,
    the pupil. k: EYE_FRAMES."""
    p = L.p
    # where each looks (iris offset in u, v), how open (upper, lower lid)
    look = [(0, 0), (-4, 3), (6, -1), (0, 0), (0, 2), (0, 0)][k]
    up = [1.0, 0.9, 0.95, 1.35, 0.45, 0.0][k]
    lo = [1.0, 1.0, 1.0, 1.2, 0.9, 0.0][k]
    iris_r = 5.6 if k != 3 else 4.6
    for s_, dv, sw in ((-1, 0.0, 1.0), (1, 4.0, 0.92)):
        cu, cv = s_ * 27, -5 + dv
        hu = 13.0 * (1.05 if k == 3 else 1.0)
        t = np.clip(1 - ((U - cu) / hu) ** 2, 0, 1)
        top = cv - 7.0 * up * sw * np.sqrt(t)
        bot = cv + 5.0 * lo * np.sqrt(t)
        opening = (np.abs(U - cu) < hu) & (V > top) & (V < bot)
        lids = (np.abs(U - cu) < hu + 2) & (np.abs(V - cv) < 10) & ~opening
        # the lids: a fold over the eye, a crease under
        ep.fold(L, [f_xy(cu - hu, cv - 2), f_xy(cu, cv - 7 * max(up, 0.3) - 4), f_xy(cu + hu, cv - 2)], 1.6, 2.0)
        if k == 5:
            ep.fold(L, [f_xy(cu - hu, cv), f_xy(cu, cv + 1.5), f_xy(cu + hu, cv)], 1.8, 1.5)
            continue
        p.hgt[opening] = p.hgt[opening] - 2.0
        p.mat[opening] = E["eye"]
        L.tone[opening & (V < top + 2)] = 0                     # the lid's shadow on the eyeball
        # bloodshot
        for _ in range(3):
            a0 = r.uniform(0, math.tau)
            pts = [f_xy(cu + math.cos(a0) * hu * 0.9, cv + math.sin(a0) * 3), f_xy(cu + math.cos(a0) * hu * 0.5, cv + math.sin(a0) * 1.5)]
            m = ep.lines_mask(W, H, pts, 1) & opening
            L.put(m, (150, 60, 62), 0.9)
        iu, iv = cu + look[0], cv + look[1]
        iris = (((U - iu) / iris_r) ** 2 + ((V - iv) / iris_r) ** 2 < 1) & opening
        L.put(iris, (64, 84, 92), 0.9)
        L.put(iris & (V < iv - iris_r * 0.4), (44, 58, 64), 0.9)
        pup = (((U - iu) / 2.4) ** 2 + ((V - iv) / 2.4) ** 2 < 1) & opening
        L.put(pup, (10, 8, 8), 1.0)
        # the wet highlight: two pixels, the same side on both eyes
        hx, hy = f_xy(iu - 2.2, iv - 2.4)
        L.px(round(hx), round(hy), (236, 232, 226), 1.0)
        L.px(round(hx) + 1, round(hy), (236, 232, 226), 1.0)
        # the wet line along the lower lid
        m = (np.abs(V - bot + 0.8) < 0.7) & (np.abs(U - cu) < hu * 0.8)
        L.put(m, (176, 110, 108), 1.0)
        L.tone[lids & (p.mat == E["skin"]) & (V > cv) & (V < cv + 9)] = 0


def draw_mouth(L, U, V, Vs, jaw, d):
    """The lips, the teeth, the dark inside; the lower lip drops with d."""
    p = L.p
    cu = 3.0
    # upper lip at v ~47, the lower one at 52 + d
    ulip = (np.abs(U - cu) < 22 - 0.02 * (V - 46) ** 2 * 6) & (V > 44) & (V < 49.5)
    lip_lo = 52.0 + d
    llip = (np.abs(U - cu) < 20) & (V > lip_lo) & (V < lip_lo + 6) & (np.abs(U - cu) < 20 - 0.15 * (V - lip_lo - 3) ** 2)
    p.mat[ulip] = E["lip"]
    p.mat[llip] = E["lip"]
    p.hgt[llip] += 2.0
    if jaw == 0:
        # shut, the line between the lips pressed tight, bent down (afraid)
        m = (np.abs(V - (49.5 + 0.01 * (U - cu) ** 2)) < 0.8) & (np.abs(U - cu) < 21)
        p.hgt[m] -= 2.0
        L.tone[m] = 0
        return
    hole = (np.abs(U - cu) < (18 + d * 0.3) * np.sqrt(np.clip(1 - ((V - (49 + lip_lo) / 2) / ((lip_lo - 49) / 2 + 0.6)) ** 2, 0, 1))) \
        & (V > 48.5) & (V < lip_lo + 0.5)
    p.mat[hole] = E["mouth"]
    p.hgt[hole] -= 6.0
    L.tone[hole] = 1
    # teeth: the top row under the upper lip, the bottom one on the lower lip
    if jaw >= 1:
        t1 = hole & (V < 49 + min(4.0, d * 0.6)) & (np.abs(U - cu) < 13)
        L.put(t1, (196, 182, 146), 0.8)
        for g in (-8, -3, 2, 7):
            L.put(t1 & (np.abs(U - cu - g) < 0.5), (130, 116, 88), 0.5)
    if jaw >= 2:
        t2 = hole & (V > lip_lo - 3) & (np.abs(U - cu) < 11)
        L.put(t2, (178, 162, 124), 0.8)
        tongue = hole & (V > lip_lo - 7) & (V < lip_lo - 3) & (np.abs(U - cu) < 9)
        L.put(tongue, (112, 42, 48), 0.9)
    # a string of spit/blood across the opening
    if jaw >= 2:
        m = ep.lines_mask(W, H, [f_xy(cu - 6, 49), f_xy(cu - 4, (49 + lip_lo) / 2 + 2), f_xy(cu - 1, lip_lo)], 1) & hole
        L.put(m, (150, 40, 46), 1.0)


def build_face():
    full = ep.albedo(paint_face(0, 0), cav_r=4, cav=(1.0, 3.0), rim=1.5)
    ep.write("face", *full, shininess=0.6)
    place("face", 0, 0, W, H, 1)

    def crop(fr, box):
        x, y, w, h = box
        return tuple(a[y:y + h, x:x + w] for a in fr)
    eyes = [crop(ep.albedo(paint_face(k, 0), cav_r=4, cav=(1.0, 3.0), rim=1.5), EYE_BOX) for k in range(6)]
    ep.write_sheet("eyes", eyes, shininess=0.8)
    place("eyes", EYE_BOX[0], EYE_BOX[1], EYE_BOX[2], EYE_BOX[3], 6, names=EYE_FRAMES)
    jaws = [crop(ep.albedo(paint_face(0, j), cav_r=4, cav=(1.0, 3.0), rim=1.5), JAW_BOX) for j in range(4)]
    ep.write_sheet("jaw", jaws, shininess=0.7)
    place("jaw", JAW_BOX[0], JAW_BOX[1], JAW_BOX[2], JAW_BOX[3], 4, names=JAW_FRAMES)
    return full, eyes, jaws


# ---------------------------------------------------------------- the badge shot
# His left chest, close: the badge ~124 px wide, the name readable; the
# flesh closing over it (5 frames, crops of the same painting).
CARD = (262, 138, 124, 48)    # x, y, w, h (upright: the text stays crisp)
BADGE_BOX = (CARD[0] - 30, CARD[1] - 30, CARD[2] + 60, CARD[3] + 60)
FONT5 = {   # 5x7, the shop's printing
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    " ": ["00000"] * 7,
}


def text5(img, x, y, txt, col):
    for ch in txt:
        g = FONT5.get(ch, FONT5[" "])
        for j, row in enumerate(g):
            for i, c in enumerate(row):
                if c == "1":
                    img.putpixel((x + i, y + j), col)
        x += 6


def card_image():
    """The badge, upright, RGBA: white plastic, the shop's teal stripe with
    NIGHT SHIFT on it, NAME: and his name in pen, a barcode, a clip."""
    w, h = CARD[2], CARD[3]
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=4, fill=(214, 214, 200, 255), outline=(150, 150, 140, 255))
    d.rectangle((1, 5, w - 2, 16), fill=(46, 104, 112, 255))
    d.line((1, 17, w - 2, 17), fill=(30, 70, 76, 255))
    text5(im, 30, 7, "NIGHT SHIFT", (232, 236, 228, 255))
    text5(im, 8, 26, "NAME:", (120, 122, 118, 255))
    # his name in ballpoint, a bit uneven
    ink = (34, 40, 66, 255)
    S = [(52, 24), (47, 23), (44, 26), (46, 30), (51, 32), (53, 36), (49, 40), (43, 38)]
    A = [(57, 40), (62, 23), (67, 40)]
    M = [(72, 41), (73, 24), (79, 33), (85, 23), (86, 41)]
    for pts in (S, A, M):
        d.line(pts, fill=ink, width=2, joint="curve")
    d.line((59, 33, 66, 33), fill=ink, width=1)
    for i, x in enumerate(range(94, 117, 2)):                         # a barcode
        if (i * 7) % 3 != 1:
            d.line((x, 27, x, 40), fill=(40, 40, 44, 255), width=1)
    d.rectangle((w // 2 - 8, -1, w // 2 + 7, 3), fill=(120, 124, 130, 255))      # the clip's slot
    return im


def paint_badge(cover=0, seed=91):
    r = rng(seed)
    L = ep.Layer(W, H)
    p = L.p
    # --- the polo, filling most of the frame; its folds
    p.mat[:] = E["polo"]
    p.hgt[:] = 40.0
    for (pts, dd, w_) in [([(170, 0), (200, 120), (190, 360)], 3.0, 6.0), ([(420, 0), (470, 140), (520, 360)], 3.5, 7.0),
                          ([(230, 230), (320, 260), (420, 236)], 2.5, 6.0), ([(250, 300), (330, 330), (430, 310)], 2.5, 6.0),
                          ([(560, 40), (540, 180), (600, 330)], 3.0, 7.0), ([(200, 60), (250, 100)], 2.0, 5.0)]:
        ep.fold(L, pts, dd, w_)
    p.hgt += ff.blur(r.normal(0, 1.0, (H, W)).astype(np.float32), 12) * 30.0           # big soft drape
    # --- the opening down his chest (the left of the frame), the ribs out of it
    op = p.xx < 128 + 18 * np.sin(p.yy / 40.0) + 10 * np.sin(p.yy / 13.0)
    p.mat[op] = E["deep"]
    p.hgt[op] = 10.0
    lip = ep.rim_ring(~op, 3)
    p.mat[lip] = E["polo"]
    p.hgt[lip] = 46.0
    L.tone[ep.rim_ring(~op, 1)] = 2
    for (cx, cy, rx, ry, hh) in [(60, 70, 50, 40, 14), (80, 190, 46, 46, 16), (40, 300, 50, 40, 14)]:
        ep.dome(L, cx, cy, rx, ry, hh, E["tissue"], mode="over", lift=12.0)
    ribs = []
    for (y0, ang, ln) in [(40, -16, 150), (150, -26, 170), (270, -38, 140)]:
        aa = math.radians(ang)
        x0 = 120.0
        pts = ep.bez((x0 - 40, y0 + 20), (x0, y0 - 4), (x0 + ln * 0.55 * math.cos(aa), y0 + ln * 0.55 * math.sin(aa) - 16),
                     (x0 + ln * math.cos(aa), y0 + ln * math.sin(aa) + 8), 30)
        ribs.append(pts)
    # Between the ribs: the wall's tissue, knitting them together (a web, not
    # sticks in a hole).
    for ra, rb in ((ribs[0], ribs[1]), (ribs[1], ribs[2])):
        ka, kb = int(14 + r.integers(0, 6)), int(12 + r.integers(0, 6))
        poly = [tuple(q) for q in ra[:ka]] + [tuple(q) for q in rb[:kb][::-1]]
        web = ep.poly_mask(W, H, poly)
        took = ep.slab(L, web, E["membrane"], 6.0, edge=8.0, lift=40.0, mode="over")
        L.tone[ep.rim_ring(took, 1)] = 0
        for _ in range(3):                                  # strands where the web gives out
            k = int(r.integers(ka - 3, ka + 4))
            k = min(k, len(ra) - 1)
            j = min(int(k * kb / ka), len(rb) - 1)
            mid = (ra[k] + rb[j]) * 0.5 + r.normal(0, 4, 2)
            ep.tube(L, [tuple(ra[k]), tuple(mid), tuple(rb[j])], [1.4, 0.8, 1.4], E["membrane"], 0.7, mode="max", lift=42.0)
    for pts in ribs:
        rr = np.linspace(10.0, 5.5, 30) * (1.0 + 0.12 * np.sin(np.linspace(0, 7.0, 30)))
        rr[-3:] *= np.array([1.15, 1.25, 1.1])                 # the broken end, knuckled
        ep.tube(L, pts, rr, E["bone"], 1.0, mode="over", lift=48.0, flat=0.9)
        ep.tube(L, pts[2:16] + np.array([0, 6.0]), rr[2:16] * 0.7, E["muscle"], 0.8, mode="max", lift=46.0)
        L.tone[ep.rim_ring(ep.lines_mask(W, H, pts[:18], 3), 1)] = 2
        for k in (8, 16):
            m = pts[k]
            ep.tube(L, ep.bez((m[0], m[1]), (m[0] - 20, m[1] + 14), (m[0] - 40, m[1] + 20), (60, m[1] + 30), 12),
                    np.linspace(3.0, 2.0, 12), E["membrane"], 0.8, mode="max", lift=44.0)
    # --- the badge: the card on the polo, raised a little
    cx0, cy0, cw, ch = CARD
    card = np.asarray(card_image())
    a = card[..., 3] > 127
    sl = (slice(cy0, cy0 + ch), slice(cx0, cx0 + cw))
    L.put(np.pad(a, ((cy0, H - cy0 - ch), (cx0, W - cx0 - cw))), 0)   # (placeholder, replaced below)
    L.over[sl][a] = card[..., :3][a]
    L.over_spec[sl][a] = 0.6
    hc = np.where(a, 48.0, 0.0)
    p.hgt[sl] = np.where(a, np.maximum(p.hgt[sl], 0) * 0 + 52.0, p.hgt[sl])
    L.over_spec[sl][a & (card[..., 0] < 100)] = 0.3                   # ink, print: not glossy
    # blood on the polo and on the card
    for (x, y, ln, w_) in [(240, 120, 60, 3.0), (300, 200, 90, 3.6), (398, 160, 70, 3.0), (210, 260, 80, 3.4)]:
        blood_run(L, r, x, y, ln, w_, 0.8)
    for (x, y) in [(274, 148), (352, 176), (366, 150)]:
        m = ep.ell_mask(L, x, y, 2.4, 2.0)
        L.put(m, (96, 8, 16), 1.0)
    # --- the wall's flesh: over his side (the right of the frame), reaching
    over = p.xx > 520 + 20 * np.sin(p.yy / 30.0) + 12 * np.sin(p.yy / 9.0)
    took = ep.slab(L, over, E["tissue"], 14.0, edge=16.0, lift=56.0, mode="over")
    L.tone[ep.rim_ring(took, 1)] = 2
    # Feelers off it, reaching for the badge: tapering to nothing, never straight.
    for ti, pts in enumerate([[(540, 120), (480, 150), (420, 170), (398, 184)], [(540, 250), (470, 240), (420, 214), (394, 196)],
                              [(560, 40), (500, 70), (440, 110), (398, 142)], [(548, 300), (500, 290), (470, 268), (452, 250)]]):
        n = 40
        q = ep.bez(*pts, n)
        d = np.gradient(q, axis=0)
        nrm = np.stack([-d[:, 1], d[:, 0]], 1) / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-6)
        u = np.linspace(0, 1, n)
        q = q + nrm * (np.sin(u * (7.0 + ti) + ti) * 5.0 * u)[:, None]
        ep.tube(L, q, np.linspace(7.5, 1.0, n) ** 1.0, E["tissue"], 1.0, mode="over", lift=60.0, flat=0.6)
        ep.tube(L, q[2:n - 8], np.linspace(1.6, 0.6, n - 10), E["vein"], 0.4, mode="max", lift=61.0)
    # --- the flesh closing over the badge: a front from its lower right corner
    fronts = [0.18, 0.4, 0.62, 0.84, 1.15][cover]
    u = ((p.xx - (cx0 + cw + 6)) / (cw + 12)) * -1.0              # 0 at the right edge .. 1 at the left
    v = ((p.yy - (cy0 + ch + 6)) / (ch + 12)) * -1.0
    rag = ff.blur(rng(95).normal(0, 1, (H, W)).astype(np.float32), 2)
    rag = rag / (rag.std() + 1e-6)
    depth = (u * 0.65 + v * 0.35) + rag * 0.09
    inbox = (p.xx >= BADGE_BOX[0] + 18) & (p.xx < BADGE_BOX[0] + BADGE_BOX[2] - 18) & \
            (p.yy >= BADGE_BOX[1] + 18) & (p.yy < BADGE_BOX[1] + BADGE_BOX[3] - 18)
    cm = np.pad(a, ((cy0, H - cy0 - ch), (cx0, W - cx0 - cw))).astype(np.float32)
    lumpy = ff.blur(rng(97).normal(0, 1, (H, W)).astype(np.float32), 4)
    near_card = (ff.blur(cm, 5) + lumpy / (lumpy.std() + 1e-6) * 0.08) > 0.12
    fl = inbox & near_card & (depth < fronts)
    took = ep.slab(L, fl, E["tissue"], 7.0, edge=5.0, lift=52.0, mode="over")
    lr = rng(98)
    for _ in range(14):                                      # it bulges as it comes
        x_ = lr.uniform(cx0, cx0 + cw)
        y_ = lr.uniform(cy0, cy0 + ch)
        rr_ = lr.uniform(6, 12)
        m = ep.ell_mask(L, x_, y_, rr_, rr_ * 0.8) & took
        p.hgt[m] += (np.sqrt(np.clip(1 - ((p.xx[m] - x_) ** 2 + (p.yy[m] - y_) ** 2) / rr_ ** 2, 0, 1)) * 4.0)
    rim = ep.rim_ring(took, 2) & inbox
    L.tone[took] = -1
    L.tone[rim] = 2
    L.spec_mul[took] = 1.3
    # blood in it
    br_ = rng(96)
    for _ in range(5):
        m = ep.ell_mask(L, br_.uniform(cx0, cx0 + cw), br_.uniform(cy0, cy0 + ch), 2.2, 1.8) & took
        L.put(m, (110, 8, 18), 1.0)
    return L


def build_badge():
    full = ep.albedo(paint_badge(0), cav_r=4, cav=(1.2, 3.2), rim=1.6)
    ep.write("badge_shot", *full, shininess=0.6)
    place("badge_shot", 0, 0, W, H, 1)
    x, y, w, h = BADGE_BOX
    frames = []
    for c in range(5):
        fr = ep.albedo(paint_badge(c), cav_r=4, cav=(1.2, 3.2), rim=1.6)
        frames.append(tuple(a_[y:y + h, x:x + w] for a_ in fr))
    ep.write_sheet("badge_cover", frames, shininess=0.7)
    place("badge_cover", x, y, w, h, 5, badge_name=BADGE_NAME)
    return full, frames


# ---------------------------------------------------------------- the torch arm (body-shot px)
UPPER_LEN = 40.0              # shoulder -> elbow
FORE_LEN = 38.0               # elbow -> wrist
GRIP = 7.0                    # wrist -> the grip's middle
LENS = 24.0                   # grip -> lens (along the torch)


def sprite_layer(w, h):
    L = ep.Layer(w, h, opaque=False)
    L.p.mat[:] = E["none"]
    return L


def finish_sprite(L):
    L.alpha = L.p.mat != E["none"]
    L.alpha |= L.over_a
    return ep.albedo(L, cav_r=2, cav=(0.5, 1.6), rim=0.8)


def build_arm():
    r = rng(31)
    # Upper arm: the polo's sleeve, then his arm. Drawn along +x from the pivot.
    L = sprite_layer(50, 18)
    ep.tube(L, [(4, 9), (24, 9.5), (46, 9)], [6.8, 6.0, 5.0], E["skin"], 1.0, flat=0.6)
    sl = ep.tube(L, [(3, 9), (13, 9.2), (19, 9.4)], [7.6, 7.4, 7.2], E["polo"], 1.0, mode="over", lift=2.0, flat=0.6)
    ep.fold(L, [(8, 4), (12, 9), (10, 14)], 1.0, 1.5)
    L.tone[ep.rim_ring(sl, 1) & (L.xx > 16)] = 0
    blood_run(L, r, 30, 11, 4, 0.9)
    up = finish_sprite(L)
    ep.write("arm_upper", *up)
    place("arm_upper", 0, 0, 50, 18, 1, pivot=[4, 9], bone=UPPER_LEN)
    # Forearm.
    L = sprite_layer(44, 14)
    ep.tube(L, [(3, 7), (22, 7), (41, 7)], [5.2, 4.6, 3.8], E["skin"], 1.0, flat=0.6)
    for x in (14, 26):
        blood_run(L, r, x, 8, 3, 0.8)
    fo = finish_sprite(L)
    ep.write("arm_fore", *fo)
    place("arm_fore", 0, 0, 44, 14, 1, pivot=[3, 7], bone=FORE_LEN)
    # The torch: a black rubber body, a metal head; lens at the right.
    L = sprite_layer(36, 12)
    ep.tube(L, [(2, 6), (24, 6)], [3.4, 3.6], E["rubber"], 1.0, flat=0.8)
    ep.tube(L, [(23, 6), (33, 6)], [4.6, 5.0], E["metal"], 1.0, mode="over", lift=1.0, flat=0.8)
    for x in range(5, 20, 3):
        ep.fold(L, [(x, 3), (x, 9)], 0.6, 0.8)
    L.put((L.xx >= 33) & (L.xx < 35) & (np.abs(L.yy - 6) < 4), (226, 232, 236), 1.0)    # the lens
    to = finish_sprite(L)
    ep.write("torch", *to)
    place("torch", 0, 0, 36, 12, 1, pivot=[10, 6], lens=[34, 6])
    # The hand, 6 frames: gripping (two shakes), the fingers opening one by
    # one, open. Drawn along +x from the wrist (pivot 2, 11); the torch goes
    # under the fingers at GRIP.
    frames = []
    for fi in range(6):
        L = sprite_layer(24, 22)
        # palm and the back of the hand
        ep.tube(L, [(2, 11), (7, 11)], [4.4, 5.0], E["skin"], 1.0, flat=0.7)
        ep.dome(L, 8.5, 11, 4.8, 5.4, 3.0, E["skin"], mode="max", lift=1.0)
        open_ = [0, 0, 1, 2, 3, 4][fi]              # fingers off the torch
        for k in range(4):                          # index .. little
            y = 7.2 + k * 2.3
            if k < open_ or fi == 5:
                # straightened out past the torch, spread
                ang = (-0.25 + k * 0.17) * (1.4 if fi == 5 else 1.0)
                L_ = 9.0 - k * 0.8
                pts = [(10, y), (10 + math.cos(ang) * L_ * 0.55, y + math.sin(ang) * L_ * 0.55 - 1),
                       (10 + math.cos(ang) * L_, y + math.sin(ang) * L_ - 1.5)]
                ep.tube(L, pts, [1.4, 1.2, 1.0], E["skin"], 1.0, mode="over", lift=4.0)
            else:
                # curled round the torch (a knuckle over it, the tip under)
                shake = 0.5 if (fi == 1 and k % 2) else 0.0
                ep.tube(L, [(10, y + shake), (13.5, y + shake), (13.5, y + 1.6 + shake)], [1.5, 1.4, 1.2], E["skin"], 1.0,
                        mode="over", lift=4.0)
                L.tone[(np.abs(L.xx - 13.5) < 0.8) & (np.abs(L.yy - y - shake) < 0.8)] = 2
                if k < 3:                            # the crease to the next finger
                    L.tone[(L.xx >= 9) & (L.xx <= 14) & (np.abs(L.yy - (y + 1.6 + shake)) < 0.5)] = 0
        # the thumb, over the torch (it lets go last)
        if fi < 5:
            ep.tube(L, [(7, 15), (11, 16), (14, 14.5)], [1.6, 1.4, 1.2], E["skin"], 1.0, mode="over", lift=5.0)
        else:
            ep.tube(L, [(7, 15), (10, 18), (12, 20)], [1.6, 1.4, 1.2], E["skin"], 1.0, mode="over", lift=5.0)
        blood_run(L, rng(40 + fi), 6, 13, 3, 0.7)
        frames.append(finish_sprite(L))
    ep.write_sheet("hand", frames)
    place("hand", 0, 0, 24, 22, 6, pivot=[2, 11], grip=[GRIP + 2, 11])
    return up, fo, to, frames


def body_cap():
    """The wall's flesh over his right shoulder, drawn over the torch arm's root."""
    r = rng(33)
    L = sprite_layer(40, 30)
    m = ep.poly_mask(40, 30, ep.blob_pts(r, 18, 12, 15, 9, -0.25, rough=0.25))
    took = ep.slab(L, m, E["tissue"], 5.0, edge=6.0, lift=1.0, mode="over")
    L.tone[ep.rim_ring(took, 1) & (L.yy < 12)] = 2
    ep.tube(L, ep.bez((2, 22), (8, 16), (12, 12), (16, 8), 8), np.linspace(2.0, 1.0, 8), E["tissue"], 1.0, mode="over", lift=4.0)
    cap = finish_sprite(L)
    ep.write("body_cap", *cap)
    place("body_cap", B_SHOULDER_R[0] - 22, B_SHOULDER_R[1] - 15, 40, 30)
    return cap


def build_body():
    frames = []
    for i in range(5):
        L = paint_body(i / 4.0)
        frames.append(ep.albedo(L, cav_r=3, cav=(0.8, 2.6), rim=1.2))
    ep.write_sheet("body", frames, shininess=0.55)
    place("body", 0, 0, W, H, 5)
    return frames


# ---------------------------------------------------------------- light, drops
def build_fx():
    # A drop of blood (the drips): 2x4 px, a bright wet top.
    d = np.zeros((4, 2, 3), np.float64)
    d[:, :] = (96, 6, 14)
    d[0, 0] = (150, 40, 46)
    d[3, :] = (60, 2, 8)
    dn = np.zeros((4, 2, 3))
    dn[..., 2] = 1.0
    dn[:, 0, 0] = -0.5                       # round: the left column faces left
    dn[:, 1, 0] = 0.5
    dn /= np.linalg.norm(dn, axis=2, keepdims=True)
    ep.write("drop", d, dn * 0.5 + 0.5, np.full((4, 2), 0.9), np.ones((4, 2), bool), shininess=0.95, spec_color=(1.0, 0.9, 0.9))
    # The lens: a hard white core and two flat rings (no soft gradient).
    n = 25
    yy, xx = np.mgrid[0:n, 0:n] - n // 2
    rr = np.hypot(xx, yy)
    g = np.zeros((n, n, 4), np.uint8)
    g[..., :3] = 255
    g[..., 3] = np.where(rr <= 2.2, 255, np.where(rr <= 5.5, 120, np.where(rr <= 11.5, 40, 0))).astype(np.uint8)
    Image.fromarray(g, "RGBA").save(os.path.join(OUT, "lens_glow.png"))
    print("wrote art/ending/drop, lens_glow")


def remove_old():
    """Build 0.5's 4x close-up parts that the 1x shots replaced."""
    for nm in ("badge", "head", "pool", "splat_0", "splat_1", "splat_2", "torso", "wall"):
        for suf in (".png", "_n.png", "_s.png", ".tres"):
            for ext in ("", ".import"):
                fp = os.path.join(OUT, nm + suf + ext)
                if os.path.exists(fp):
                    os.remove(fp)


def main():
    os.makedirs(OUT, exist_ok=True)
    remove_old()
    build_legs()
    pool_sheet("pool_legs", 420, 80, 210, 40, 120, 18, 0.6, 51)
    place("pool_legs", 320 - 210, G_FLOOR - 26, 420, 80, 4)
    pool_sheet("pool_body", 130, 20, 65, 10, 36, 4, 0.6, 52)
    place("pool_body", 322 - 65, B_FLOOR + 6 - 10, 130, 20, 4)
    build_body()
    build_arm()
    body_cap()
    build_face()
    build_badge()
    build_fx()
    # Drips (x, y, half width, half height, count): where the painted blood
    # runs end, so the particles carry on what the paint started.
    mx, my = f_xy(3, 52)
    LAYOUT["shots"] = {
        "legs": {"feet": [322, G_FLOOR - 30], "knees": [322, 70], "floor": G_FLOOR,
                 "drips": [[242, 182, 2, 1, 4], [268, 182, 2, 1, 3], [372, 212, 2, 1, 4], [398, 192, 2, 1, 3]]},
        "body": {"shoulder": list(B_SHOULDER_R), "upper": UPPER_LEN, "fore": FORE_LEN, "grip": GRIP, "lens": LENS,
                 "face": list(B_HEAD), "badge": list(B_BADGE), "belt": [320, 184], "feet": [322, B_FLOOR - 8],
                 "floor": B_FLOOR, "drips": [[321, 194, 12, 1, 6], [276, 176, 3, 2, 3], [368, 178, 3, 2, 3]]},
        "face": {"face": [F_C[0], F_C[1] + 10], "mouth": [mx, my], "drips": [[mx, my + 4, 3, 1, 5]]},
        "badge": {"card": [CARD[0] + CARD[2] / 2, CARD[1] + CARD[3] / 2], "card_size": [CARD[2], CARD[3]],
                  "drips": [[300, 292, 3, 1, 4], [398, 232, 3, 1, 3], [240, 182, 2, 1, 3]]},
    }
    with open(os.path.join(OUT, "layout.json"), "w") as f:
        json.dump(LAYOUT, f, indent=1)
    print("wrote art/ending/layout.json")


if __name__ == "__main__":
    main()
