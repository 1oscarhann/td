#!/usr/bin/env python3
"""Zone 4 art (art pass 2): the inside of something alive, as ONE canvas.
Run from the project folder:

    python3 tools/gen_flesh.py

Zone 4 is one painted body. There is no outside.

  - The level's own layout (MAP and SECTIONS in scenes/levels/test_level.gd)
    is read, and all of zone 4, its rock margins included, is painted as one
    canvas, then cut into one slice per room (room_D1..D6), so the tissue
    runs on across the room joins.
  - Every solid cell is deep tissue: big, soft, low-contrast folds and a few
    faint vessels sinking in and out. Near-black only in the deepest
    crevices. (Zone 4's darkness multiplies everything by ~0.34, so these
    are painted ~2.5x brighter than they read on screen.)
  - No rectangles: where the flesh has taken over, the tile edges are
    rounded and pushed about (ceilings sag in lobes, the floor line sinks a
    pixel or two under your feet, corners are filleted), the cut tissue has
    a wet lip, and the back walls fade into the dark through banded,
    irregular shadow.
  - The Threshold is the one place with straight lines left: the last brick
    and the rock left of it are copied from the real tile atlas (the same
    tiles and variants the level would draw: F3 looks into that rock, so
    there's no seam), and the flesh grows over them from the right.
  - The zone 4 tiles are invisible (collision only). This canvas is
    everything you see, and its light occluders are traced along its own
    edge (zone4_occluders.json), a few pixels into the tissue: the torch
    lights the wet lip and stops, following the curves, not the tile grid.

Part 2 of the pass: the room interiors (the back walls) are still Build
0.5's painters (tools/flesh_v1.py) at the new room sizes. Part 3 repaints
them.

Writes art/zone4/:
  room_D1..D6.png/_n/_s/.tres   the canvas, one slice per room
  room_D*.json                  where the slice sits (cx, cy), the room
                                rect's size, its big vessels (heartbeat)
  zone4_occluders.json          the traced edge, as world-space polylines
  flesh_tiles.*                 the zone 4 atlas: transparent (collision only)
  lining_D2/_D5.*               small tiling linings for the Tunnel's mass
                                and the Squeeze's folds
Deterministic (fixed seeds). numpy + Pillow only.
"""
import json
import math
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flesh_v1 as v1  # noqa: E402  (part 2: Build 0.5's room interiors)

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "art", "zone4")
LEVEL = os.path.join(HERE, "scenes", "levels", "test_level.gd")
TILES = os.path.join(HERE, "art", "tiles", "tiles.png")
TILES_N = os.path.join(HERE, "art", "tiles", "tiles_n.png")
RES_DIR = "res://art/zone4/"
T = 16
PAD_L, PAD_R = 22, 30      # zone 4's rock margins in tiles (test_level._in_zone4)
LIT_BAND = 5.0             # how far the torch gets into the tissue past its edge (px)

# ---------------------------------------------------------------- palette
# Texture values. On screen (x ~0.34, then the vignette) the deep tissue
# reads R ~10-50: dark wine folds, near-black only in the creases.
DEEP = [(26, 8, 18), (66, 20, 38), (90, 28, 48), (116, 38, 60), (138, 50, 70)]
BRUISE = [(62, 28, 68), (80, 38, 84)]
LIP = [(70, 18, 36), (112, 30, 50), (150, 46, 62), (186, 74, 84), (218, 124, 126)]
DEEP_VEIN = [(40, 18, 46), (58, 30, 70), (82, 46, 92), (112, 72, 120)]


def C(c):
    return np.array(c, np.float32)


# ---------------------------------------------------------------- the level
OPEN_CHARS = ".,:;~"
WALL_FOR = {":": 1, ",": 3, ";": 17, "~": 23}           # TileSetBuilder WALL_*
MATERIALS = {1: [4, 7, 9, 11, 14], 2: [5, 7, 9, 12, 15], 3: [6, 8, 10, 13, 16],
             17: [18, 19, 20, 21, 22], 23: [24, 25, 26, 27, 28]}


class Level:
    """The bits of test_level.gd's tile picking the canvas needs to copy."""

    def __init__(self, src):
        a = src.index("const MAP := [")
        b = src.index("\n]", a)
        self.rows = re.findall(r'"([^"]*)"', src[a:b])
        self.W = max(len(r) for r in self.rows)
        self.H = len(self.rows)
        self.rooms = {}
        for m in re.finditer(r'\{"id": "(D\d)", "zone": 4, "x0": (\d+), "x1": (\d+), "floor": (\d+), "top": (\d+)', src):
            self.rooms[m.group(1)] = {"x0": int(m.group(2)), "x1": int(m.group(3)),
                                      "floor": int(m.group(4)), "top": int(m.group(5))}
        self.valves = [int(m.group(1)) for m in re.finditer(r'\{"type": "valve", "cell": Vector2i\((\d+), \d+\)', src)]

    def is_open(self, x, y):
        if y < 0 or y >= self.H or x < 0 or x >= len(self.rows[y]):
            return False
        return self.rows[y][x] not in "#%"

    def _background_for(self, row, x):
        for i in range(x - 1, -1, -1):
            if row[i] in OPEN_CHARS:
                return WALL_FOR.get(row[i], 2)
        return 2

    def material_at(self, x, y):
        ch = self.rows[y][x]
        if ch in OPEN_CHARS:
            return WALL_FOR.get(ch, 2)
        return self._background_for(self.rows[y], x)

    def solid_tile(self, x, y):
        if self.is_open(x, y - 1):
            return MATERIALS[self.material_at(x, y - 1)][0]
        if self.is_open(x, y + 1):
            return MATERIALS[self.material_at(x, y + 1)][1]
        for dx in (-1, 1):
            if self.is_open(x + dx, y):
                return MATERIALS[self.material_at(x + dx, y)][2]
        return 0

    def back_tile(self, x, y):
        ch = self.rows[y][x]
        wall = WALL_FOR.get(ch, 2) if ch in OPEN_CHARS else self._background_for(self.rows[y], x)
        if not self.is_open(x, y + 1):
            return MATERIALS[wall][3]
        if not self.is_open(x, y - 1):
            return MATERIALS[wall][4]
        return wall


def variant(x, y):
    """test_level._atlas: a stable pseudo-random variant row per cell."""
    h = abs((x * 73856093) ^ (y * 19349663)) % 10
    return 2 if h >= 8 else (1 if h >= 6 else 0)


# ---------------------------------------------------------------- helpers
def box1d(a, r, axis):
    if r <= 0:
        return a
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode="edge"), axis=axis, dtype=np.float64)
    n = a.shape[axis]
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
    lo = np.take(c, np.arange(0, n), axis=axis)
    return ((hi - lo) / (2 * r + 1)).astype(np.float32)


def gblur(a, sigma):
    """~Gaussian (three box passes)."""
    r = int(round((math.sqrt(4.0 * sigma * sigma + 1.0) - 1.0) / 2.0))
    a = a.astype(np.float32)
    for _ in range(3):
        a = box1d(box1d(a, r, 0), r, 1)
    return a


def distance_in(mask, steps):
    """Chessboard distance (px) from each True pixel to the nearest False, capped at `steps`."""
    d = np.zeros(mask.shape, np.float32)
    cur = Image.fromarray((mask * 255).astype(np.uint8), "L")
    for _ in range(steps):
        cur = cur.filter(ImageFilter.MinFilter(3))
        a = np.asarray(cur) > 0
        if not a.any():
            break
        d += a
    return d + mask


def one_piece(mask, seed_in, seed_out):
    """Keep only the True region connected to seed_in and the False region
    connected to seed_out (no islands either way)."""
    # (.copy() and np.array: floodfill on a fromarray image, read back
    # through asarray, silently does nothing in this Pillow.)
    im = Image.fromarray((mask * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(im, seed_in, 128)
    m = np.array(im) == 128
    im = Image.fromarray(((~m) * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(im, seed_out, 128)
    return ~(np.array(im) == 128)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def bands(v, edges):
    out = np.zeros(v.shape, np.int32)
    for e in edges:
        out += (v > e)
    return out


def pick(stops, idx):
    return np.array(stops, np.float32)[np.clip(idx, 0, len(stops) - 1)]


def clean(idx, passes=2):
    """No lone pixels: one that differs from all four neighbours takes theirs."""
    a = idx.copy()
    for _ in range(passes):
        p = np.pad(a, 1, mode="edge")
        up, dn, lf, rt = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
        lone = (a != up) & (a != dn) & (a != lf) & (a != rt)
        cand = np.where(up == dn, up, np.where(lf == rt, lf, np.where(up == lf, up, dn)))
        a = np.where(lone, cand, a)
    return a


def normals(h, strength):
    p = np.pad(h, 1, mode="edge")
    nx = -(p[1:-1, 2:] - p[1:-1, :-2]) * strength
    ny = (p[2:, 1:-1] - p[:-2, 1:-1]) * strength     # Y up (the game's convention)
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    return np.dstack([nx / ln, ny / ln, 1.0 / ln])


def lambert(h, strength, light=(-0.35, 0.7, 0.62)):
    n = normals(h, strength)
    l = np.array(light, np.float32)
    l /= np.linalg.norm(l)
    return np.clip(n[..., 0] * l[0] + n[..., 1] * l[1] + n[..., 2] * l[2], 0, 1)


# ---------------------------------------------------------------- writing
def write_canvas(name, rgb, nrm, spec, shininess=0.42, spec_color=(1, 0.9, 0.9)):
    """nrm: HxWx3 unit normals (or already encoded 0..1 when it comes from
    the tile atlas; see build())."""
    os.makedirs(OUT, exist_ok=True)
    h, w = spec.shape
    a8 = np.full((h, w), 255, np.uint8)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), a8]), "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)
    n8 = np.clip(nrm * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([n8, a8]), "RGBA").save(os.path.join(OUT, name + "_n.png"), optimize=True)
    s = np.clip(spec, 0, 1)
    s8 = (np.round(s * 8) / 8 * 255).astype(np.uint8)
    sh = (np.clip(0.55 + s * 0.45, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.dstack([s8, s8, s8, sh]), "RGBA").save(os.path.join(OUT, name + "_s.png"), optimize=True)
    res = RES_DIR + name
    with open(os.path.join(OUT, name + ".tres"), "w") as f:
        f.write('[gd_resource type="CanvasTexture" load_steps=4 format=3]\n\n'
                '[ext_resource type="Texture2D" path="%s.png" id="1_d"]\n'
                '[ext_resource type="Texture2D" path="%s_n.png" id="2_n"]\n'
                '[ext_resource type="Texture2D" path="%s_s.png" id="3_s"]\n\n'
                '[resource]\ndiffuse_texture = ExtResource("1_d")\n'
                'normal_texture = ExtResource("2_n")\n'
                'specular_texture = ExtResource("3_s")\n'
                'specular_color = Color(%.2f, %.2f, %.2f, 1)\n'
                'specular_shininess = %.2f\n' % (res, res, res, spec_color[0], spec_color[1], spec_color[2], shininess))
    print("wrote art/zone4/%s %dx%d" % (name, w, h))


# ---------------------------------------------------------------- vessels
def vessel_path(rng, x, y, a, length, r0, r1, wiggle=0.1, step=2.0):
    pts = []
    turn = 0.0
    n = int(length / step)
    for i in range(n):
        t = i / max(1, n - 1)
        turn = turn * 0.9 + rng.normal(0, wiggle) * 0.3
        a += turn
        x += math.cos(a) * step
        y += math.sin(a) * step
        pts.append((x, y, r0 + (r1 - r0) * t ** 0.8))
    return pts


def draw_vessels(rgb, height, spec, vessels, stops, show):
    """Tapered, flat-banded vessels: a dark wall, the body, a 1 px wet line
    along the upper side only. `show` (0..1 per px): where it's low the
    vessel has sunk under the tissue (only a faint trace, or nothing)."""
    h, w = height.shape
    body, core, hi = (Image.new("L", (w, h), 0) for _ in range(3))
    db, dc, dh = ImageDraw.Draw(body), ImageDraw.Draw(core), ImageDraw.Draw(hi)
    for pts in vessels:
        for i in range(1, len(pts)):
            x0, y0, r0 = pts[i - 1]
            x1, y1, r1 = pts[i]
            r = (r0 + r1) * 0.5
            db.line((x0, y0, x1, y1), fill=255, width=max(1, int(round(r * 2))))
            db.ellipse((x1 - r, y1 - r, x1 + r, y1 + r), fill=255)
            if r >= 1.5:
                dc.line((x0, y0 + r * 0.2, x1, y1 + r * 0.2), fill=255, width=max(1, int(round(r * 0.9))))
            if r >= 1.3:
                dh.line((x0, y0 - r * 0.6, x1, y1 - r * 0.6), fill=255, width=1)
    m = np.asarray(body) > 127
    c = np.asarray(core) > 127
    g = (np.asarray(hi) > 127) & m
    vis = m & (show > 0.45)
    trace = m & (show <= 0.45) & (show > 0.2)
    rgb[vis & ~c] = C(stops[0])
    rgb[vis & c] = C(stops[1])
    rgb[trace] = rgb[trace] * 0.82 + C(stops[0]) * 0.18
    rgb[g & vis & (show > 0.7)] = C(stops[3])
    rgb[g & vis & (show <= 0.7)] = C(stops[2])
    height += vis * 0.1 + (vis & c) * 0.05
    spec[vis] = np.maximum(spec[vis], 0.5)
    spec[g & vis] = 0.9


# ---------------------------------------------------------------- deep tissue
def deep_tissue(W, H, rng, open_vis):
    """The body where the rooms aren't: big soft folds, low contrast. The
    fold layers wrap the cavities (an organ's wall is layered round its
    hollow), bent about by big slow warps so they never read as contour
    lines; rounded ridges, thin creases between."""
    dist = gblur(distance_in(~open_vis, 200), 7.0)
    warp_a = v1.noise(W, H, 130, rng, 2)
    warp_b = v1.noise(W, H, 44, rng, 2)
    spacing = 24.0 + 18.0 * v1.noise(W, H, 260, rng, 2)      # layers thicken and thin
    phase = dist / spacing * 2.0 * math.pi + warp_a * 14.0 + warp_b * 3.0
    s = 0.5 + 0.5 * np.sin(phase)
    # Where a layer's height dies away it merges into the next: no two
    # creases run parallel for long.
    amp = smoothstep(0.15, 0.75, v1.noise(W, H, 70, rng, 3))
    hgt = gblur((s ** 0.6) * (0.25 + 0.75 * amp), 1.2)
    shade = lambert(hgt, 7.0)
    crease = (s < 0.07) & (amp > 0.45)
    idx = clean(bands(shade, [0.42, 0.6, 0.76]) + 1)        # 1..4
    idx = np.where(crease, 0, idx)
    idx = clean(idx)
    rgb = pick(DEEP, idx)
    broad = v1.noise(W, H, 220, rng, 2) > 0.58                 # bruise purple in broad regions
    rgb[broad & (idx == 1)] = C(BRUISE[0])
    rgb[broad & (idx == 2)] = C(BRUISE[1])
    spec = (0.14 + 0.12 * (idx >= 3)).astype(np.float32)
    return rgb, hgt * 0.6, spec


# ---------------------------------------------------------------- part 2's interiors
def _no_membranes(*_a, **_k):
    return []


v1.membranes = _no_membranes          # the pale "cotton" blobs are gone


def _d1_flesh(w, h, rng, info):
    shade, hgt = v1.tissue(w, h, rng, base=0.5)
    vs = v1.grow_vessels(w, h, rng, [(w + 5, rng.uniform(10, h - 10), math.pi) for _ in range(3)], 2.2, branch=0.02)
    rgb, height, spec = v1.compose(shade, hgt, rng, veins=vs[:2], arteries=vs[2:])
    return rgb, height, spec, vs


def _painter(fn):
    def run(w, h, rng, info):
        rgb, height, spec, vessels, _mems = fn(w, h, rng)
        return rgb, height, spec, vessels
    return run


def interiors(level):
    def valves(w, h, rng, info):
        xs = [(c - info["tx"]) * T + 8.0 - info["A"] for c in level.valves]
        rgb, height, spec, vessels, _m = v1.room_valves(w, h, rng, xs)
        return rgb, height, spec, vessels
    return {"D1": _d1_flesh, "D2": _painter(v1.room_throat), "D3": _painter(v1.room_ribs),
            "D4": valves, "D5": _painter(v1.room_squeeze), "D6": _painter(v1.room_warm)}


# ---------------------------------------------------------------- tracing the edge
def trace_loops(mask):
    """Closed loops of pixel-corner points around each True region."""
    p = np.pad(mask, 1)
    a, b = p[:-1, 1:-1], p[1:, 1:-1]          # above / below each horizontal crack
    c, d = p[1:-1, :-1], p[1:-1, 1:]          # left / right of each vertical crack
    nxt = {}

    def add(s, e):
        nxt.setdefault(s, []).append(e)
    for y, x in zip(*np.nonzero(b & ~a)):
        add((int(x), int(y)), (int(x) + 1, int(y)))
    for y, x in zip(*np.nonzero(a & ~b)):
        add((int(x) + 1, int(y)), (int(x), int(y)))
    for y, x in zip(*np.nonzero(d & ~c)):
        add((int(x), int(y) + 1), (int(x), int(y)))
    for y, x in zip(*np.nonzero(c & ~d)):
        add((int(x), int(y)), (int(x), int(y) + 1))
    loops = []
    while nxt:
        start = next(iter(nxt))
        cur, loop = start, [start]
        while True:
            outs = nxt[cur]
            e = outs.pop()
            if not outs:
                del nxt[cur]
            cur = e
            if cur == start or cur not in nxt:
                break
            loop.append(cur)
        if len(loop) > 8:
            loops.append(loop)
    return loops


def _dp(pts, eps):
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        i, j = stack.pop()
        if j <= i + 1:
            continue
        (x0, y0), (x1, y1) = pts[i], pts[j]
        dx, dy = x1 - x0, y1 - y0
        ln = math.hypot(dx, dy) or 1.0
        best, bk = -1.0, -1
        for k in range(i + 1, j):
            px, py = pts[k]
            dd = abs(dy * (px - x0) - dx * (py - y0)) / ln
            if dd > best:
                best, bk = dd, k
        if best > eps:
            keep[bk] = True
            stack += [(i, bk), (bk, j)]
    return [pt for pt, k in zip(pts, keep) if k]


def simplify_loop(loop, eps=1.1):
    n = len(loop)
    far = max(range(n), key=lambda k: (loop[k][0] - loop[0][0]) ** 2 + (loop[k][1] - loop[0][1]) ** 2)
    a = _dp(loop[:far + 1], eps)
    b = _dp(loop[far:] + [loop[0]], eps)
    return a[:-1] + b[:-1]


# ---------------------------------------------------------------- the whole zone
def build():
    level = Level(open(LEVEL).read())
    rooms = level.rooms
    d1, d2, d6 = rooms["D1"], rooms["D2"], rooms["D6"]
    tx0 = d1["x0"] - PAD_L
    tx1 = min(d6["x1"] + PAD_R, level.W)
    X0, W, H = tx0 * T, (tx1 - tx0) * T, level.H * T
    rng = np.random.default_rng(4040)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    # 1. The open cells, from the level itself.
    open_t = np.array([[level.is_open(tx0 + i, j) for i in range(tx1 - tx0)] for j in range(level.H)])
    O = np.repeat(np.repeat(open_t, T, 0), T, 1)

    # 2. How far the flesh has got: everything from the Throat on; across
    #    the Threshold from the right, ragged; never into the rock margin
    #    (that's what F3 sees, and real tiles cover it up to the canvas start).
    creep_v = (xx - ((d1["x0"] + 10) * T - X0)) / 150.0 + (v1.noise(W, H, 70, rng, 2) - 0.5) * 1.4
    flesh = creep_v > 0.0
    flesh[:, (d2["x0"] - tx0) * T:] = True
    flesh[:, :(d1["x0"] - tx0) * T] = False
    flesh = one_piece(flesh, (W - 1, H // 2), (0, H // 2))

    # 3. Organic edges where the flesh is. Ceilings sag in lobes.
    Oc = O.copy()
    for rid, r in rooms.items():
        a, b = (r["x0"] - tx0) * T, (r["x1"] - tx0) * T
        top = r["top"] * T
        room_h = (r["floor"] - r["top"] + 1) * T
        lr = np.random.default_rng(ord(rid[1]) * 31)
        sag = np.zeros(b - a, np.float32)
        xs = np.arange(b - a, dtype=np.float32)
        for _ in range(max(2, (b - a) // 70)):
            cx = lr.uniform(0, b - a)
            wid = lr.uniform(22, 70)
            dep = lr.uniform(0.5, 1.0) * min(22.0, max(5.0, room_h * 0.09))
            sag = np.maximum(sag, dep * np.exp(-((xs - cx) / wid) ** 2))
        for x in range(b - a):
            s = int(round(sag[x]))
            if s > 0:
                Oc[top:top + s, a + x] = False
    Oo = (gblur(Oc.astype(np.float32), 5.0) + (v1.noise(W, H, 40, rng, 2) - 0.5) * 0.34) > 0.5
    # The floor: never below your feet's line (they'd float), 0-2 px above
    # it in places (they sink in; the canvas is behind them).
    for rid, r in rooms.items():
        a, b = (r["x0"] - tx0) * T, (r["x1"] - tx0) * T
        fs = (r["floor"] + 1) * T
        f = v1.noise(b - a, 2, 34, np.random.default_rng(ord(rid[1]) * 77), 2)[0]
        for x in range(b - a):
            X = a + x
            if not (O[fs - 10, max(0, X - 10)] and O[fs - 10, min(W - 1, X + 10)]):
                continue
            vf = fs - int(round(f[x] * 2.4))
            Oo[fs - 10:fs + 8, X] = False
            Oo[fs - 10:vf, X] = True
    open_vis = np.where(flesh, Oo, O)
    d_in = distance_in(open_vis, 40)
    d_out = distance_in(~open_vis, 16)

    # 4. The tile atlas copied where the flesh isn't yet (rock, and the
    #    Threshold's brick: floor, ceiling, sides and back wall).
    atlas = np.asarray(Image.open(TILES).convert("RGBA"), np.float32)
    atlas_n = np.asarray(Image.open(TILES_N).convert("RGB"), np.float32) / 255.0
    tile_rgb = np.zeros((H, W, 3), np.float32)
    tile_n = np.zeros((H, W, 3), np.float32)
    tile_n[...] = (0.5, 0.5, 1.0)
    for j in range(level.H):
        for i in range((d2["x0"] - tx0)):
            x = tx0 + i
            col = level.solid_tile(x, j) if not level.is_open(x, j) else level.back_tile(x, j)
            v = variant(x, j)
            src = atlas[v * T:(v + 1) * T, col * T:(col + 1) * T]
            al = src[..., 3:4] / 255.0
            tile_rgb[j * T:(j + 1) * T, i * T:(i + 1) * T] = src[..., :3] * al
            tile_n[j * T:(j + 1) * T, i * T:(i + 1) * T] = atlas_n[v * T:(v + 1) * T, col * T:(col + 1) * T]

    # 5. Deep tissue, and a few faint vessels through it, sinking and surfacing.
    rgb, hgt, spec = deep_tissue(W, H, rng, open_vis)
    deepv = []
    for _ in range(max(3, W // 420)):
        deepv.append(vessel_path(rng, rng.uniform(0, W), rng.uniform(30, H - 30),
                                 rng.uniform(-0.5, 0.5) + (math.pi if rng.random() < 0.5 else 0.0),
                                 rng.uniform(160, 360), rng.uniform(2.0, 3.0), 0.7, wiggle=0.12))
    show = v1.noise(W, H, 60, rng, 2)
    draw_vessels(rgb, hgt, spec, deepv, DEEP_VEIN, np.clip((show - 0.25) * 2.0, 0, 1))

    # 6. The rooms' back walls (part 2: Build 0.5's painters), faded into the
    #    dark at their organic edges.
    painters = interiors(level)
    wall_rgb = np.zeros_like(rgb)
    wall_h = np.zeros_like(hgt)
    wall_s = np.zeros_like(spec)
    covered = np.zeros((H, W), bool)
    room_vessels = {}
    for rid, r in rooms.items():
        a, b = (r["x0"] - tx0) * T, (r["x1"] - tx0) * T
        top, bot = r["top"] * T, (r["floor"] + 1) * T
        m = 24
        A, B, TOP, BOT = max(0, a - m), min(W, b + m), max(0, top - m), min(H, bot + m)
        w, h = B - A, BOT - TOP
        prng = np.random.default_rng(ord(rid[1]) * 7919)
        prgb, ph, ps, vessels = painters[rid](w, h, prng, {"tx": tx0, "A": A})
        ph = (ph - ph.min()) / max(1e-6, float(ph.max() - ph.min()))
        sl = (slice(TOP, BOT), slice(A, B))
        take = ~covered[sl] | ((xx[sl] >= a) & (xx[sl] < b))
        wall_rgb[sl] = np.where(take[..., None], prgb * 0.92, wall_rgb[sl])
        wall_h[sl] = np.where(take, ph, wall_h[sl])
        wall_s[sl] = np.where(take, ps, wall_s[sl])
        covered[sl] |= take
        room_vessels[rid] = [[(p[0] + A - a, p[1] + TOP - top, p[2]) for p in pts] for pts in vessels]
    # Banded, ragged shadow where the back wall turns away into the body.
    jit = (v1.noise(W, H, 14, rng, 2) - 0.5) * 10.0
    ao = smoothstep(0.0, 30.0, d_in + jit)
    fade = 0.3 + 0.7 * (np.round(ao * 4.0) / 4.0)
    wall_rgb = wall_rgb * fade[..., None] + C(DEEP[1]) * (1.0 - fade[..., None]) * 0.7
    rgb = np.where(open_vis[..., None], wall_rgb, rgb)
    hgt = np.where(open_vis, wall_h * (0.4 + 0.6 * ao) - (1.0 - ao) * 0.4, hgt)
    spec = np.where(open_vis, wall_s * (0.5 + 0.5 * ao), spec)

    # 7. The wet lip where the tissue's cut open: a rolled rim of lining,
    #    lit from above on floors, in shadow under ceilings.
    lip = (~open_vis) & (d_out <= 5)
    gy = np.gradient(gblur(open_vis.astype(np.float32), 1.5), axis=0)
    up_face = gy < -0.01               # open space above it: a floor
    dn_face = gy > 0.01                # open space below it: a ceiling
    li = np.where(up_face, 3, np.where(dn_face, 1, 2))
    li = np.where(d_out <= 2, li + np.where(dn_face, 0, 1), li)
    rgb = np.where(lip[..., None], pick(LIP, li), rgb)
    hgt = hgt + lip * np.sin(np.clip(d_out / 5.0, 0, 1) * math.pi) * 0.35
    spec = np.where(lip, 0.85, spec)
    glint = lip & up_face & (d_out == 1) & (v1.noise(W, H, 9, rng, 1) > 0.66)
    rgb[glint] = C(LIP[4])

    # 8. Where the flesh hasn't got to: the real tiles, darkened where the
    #    overgrowth's edge shades them, the overgrowth's own rolled edge.
    nrm = normals(hgt, 3.0) * 0.5 + 0.5
    near_flesh = (~flesh) & (distance_in(~flesh, 3) <= 2)
    flesh_edge = flesh & (distance_in(flesh, 4) <= 3)
    tiles_here = ~flesh
    rgb = np.where(tiles_here[..., None], tile_rgb * np.where(near_flesh, 0.5, 1.0)[..., None], rgb)
    nrm = np.where(tiles_here[..., None], tile_n, nrm)
    spec = np.where(tiles_here, 0.0, spec)
    rgb = np.where((flesh_edge & ~open_vis)[..., None], C(LIP[1]), rgb)
    rgb = np.where((flesh_edge & open_vis)[..., None], rgb * 0.7 + C(LIP[2]) * 0.3, rgb)

    return {"rgb": rgb, "nrm": nrm, "s": spec, "open": open_vis, "X0": X0, "W": W, "H": H,
            "tx0": tx0, "rooms": rooms, "vessels": room_vessels}


def write_rooms(z):
    rooms, X0, W, tx0 = z["rooms"], z["X0"], z["W"], z["tx0"]
    for rid, r in rooms.items():
        a = (r["x0"] - tx0) * T if rid != "D1" else 0
        b = (r["x1"] - tx0) * T if rid != "D6" else W
        sl = (slice(None), slice(a, b))
        write_canvas("room_" + rid, z["rgb"][sl], z["nrm"][sl], z["s"][sl])
        vs = []
        for pts in z["vessels"].get(rid, []):
            if pts and pts[0][2] >= 1.6:
                pp = pts[::6] + [pts[-1]]
                vs.append({"kind": "vessel", "r": float(pts[0][2]),
                           "pts": [[round(p[0], 1), round(p[1], 1), round(p[2], 2)] for p in pp]})
        data = {"w": (r["x1"] - r["x0"]) * T, "h": (r["floor"] - r["top"] + 1) * T,
                "cx": X0 + a, "cy": 0, "vessels": vs, "membranes": []}
        with open(os.path.join(OUT, "room_%s.json" % rid), "w") as f:
            json.dump(data, f)


def write_occluders(z):
    """The edge the torch stops at: the open space grown LIT_BAND px into the
    tissue (so the wet lip catches the light), traced and simplified, cut
    into short world-space polylines (each its own occluder, so lights only
    process the bits near them)."""
    grown = gblur(z["open"].astype(np.float32), LIT_BAND * 0.8) > 0.08
    grown |= z["open"]
    chunks = []
    for loop in trace_loops(grown):
        pts = simplify_loop(loop)
        pts = pts + [pts[0]]
        for i in range(0, len(pts) - 1, 40):
            seg = pts[i:i + 41]
            chunks.append([v for p in seg for v in (p[0] + z["X0"], p[1])])
    with open(os.path.join(OUT, "zone4_occluders.json"), "w") as f:
        json.dump({"chunks": chunks}, f)
    print("wrote art/zone4/zone4_occluders.json (%d polylines, %d points)" % (len(chunks), sum(len(c) // 2 for c in chunks)))


def build_tiles():
    """Invisible: collision only (zone4.gd's canvas draws everything)."""
    Image.fromarray(np.zeros((3 * T, 7 * T, 4), np.uint8), "RGBA").save(os.path.join(OUT, "flesh_tiles.png"))
    with open(os.path.join(OUT, "flesh_tiles.tres"), "w") as f:
        f.write('[gd_resource type="CanvasTexture" load_steps=2 format=3]\n\n'
                '[ext_resource type="Texture2D" path="%sflesh_tiles.png" id="1_d"]\n\n'
                '[resource]\ndiffuse_texture = ExtResource("1_d")\n' % RES_DIR)
    print("wrote art/zone4/flesh_tiles (transparent)")


def build_linings():
    """128 px tiling patches for the masses that move (part 2: Build 0.5's
    tissue, the same as the walls they hang in front of)."""
    for name, base, seed in (("lining_D2", 0.55, 21), ("lining_D5", 0.46, 22)):
        rng = np.random.default_rng(seed)
        shade, hgt = v1.tissue(128, 128, rng, base=base, folds=0.3, fold_axis="x", fold_scale=16.0, wrap_x=True, wrap_y=True)
        rgb, height, spec = v1.compose(shade, hgt, rng)
        hn = (height - height.min()) / max(1e-6, float(height.max() - height.min()))
        v1.write_canvas(name, rgb, hn, spec, shininess=0.42, wrap=True)


def remove_old():
    for f in os.listdir(OUT):
        if f.startswith(("far_folds", "mid_folds")) or "_cap.png" in f or f.startswith(("flesh_tiles_n", "flesh_tiles_s")):
            os.remove(os.path.join(OUT, f))
            print("removed art/zone4/" + f)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    remove_old()
    build_tiles()
    z = build()
    write_rooms(z)
    write_occluders(z)
    build_linings()
