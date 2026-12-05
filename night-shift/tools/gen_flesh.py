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

Part 3 of the pass: the room interiors are painted as big forms first
(tools/flesh_forms.py: height fields, one key light, banded per material,
reflected light, cast shadows; tools/flesh_rooms.py: each room's anatomy and
its one focal feature). The valves and the swallowing door are sprite
sheets drawn the same way (valve.*, door_swallow.*, zone4_sprites.json).

Writes art/zone4/:
  room_D1..D6.png/_n/_s/.tres   the canvas, one slice per room
  room_D*.json                  where the slice sits (cx, cy), the room
                                rect's size, its big vessels (heartbeat)
  zone4_occluders.json          the traced edge, as world-space polylines
  flesh_tiles.*                 the zone 4 atlas: transparent (collision only)
  lining_D2/_D5.*               small tiling linings for the Tunnel's mass
                                and the Squeeze's folds
  valve.*, door_swallow.*       sprite sheets (6 and 8 frames), sized in
  zone4_sprites.json            zone4_sprites.json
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
import flesh_forms as ff  # noqa: E402  (part 3: forms and light)
import flesh_rooms as fr  # noqa: E402  (part 3: the rooms' anatomy)
import flesh_v1 as v1  # noqa: E402  (its value noise)

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "art", "zone4")
LEVEL = os.path.join(HERE, "scenes", "levels", "test_level.gd")
TILES = os.path.join(HERE, "art", "tiles", "tiles.png")
TILES_N = os.path.join(HERE, "art", "tiles", "tiles_n.png")
RES_DIR = "res://art/zone4/"
T = 16
PAD_L, PAD_R = 22, 30      # zone 4's rock margins in tiles (test_level._in_zone4)
LIT_BAND = 5.0             # how far the torch gets into the tissue past its edge (px)
ROOM_GAIN = 1.45           # the rooms' walls are painted brighter than the body round them:
                           # at zone 4's ambient they read as hollows, the body as mass

# ---------------------------------------------------------------- palette
# Texture values. On screen (x ~0.34, then the vignette) the deep tissue
# reads R ~10-50: dark wine folds, near-black only in the creases.
DEEP = [(26, 8, 18), (66, 20, 38), (90, 28, 48), (116, 38, 60), (138, 50, 70)]
LIP = [(60, 16, 32), (94, 26, 44), (124, 38, 54), (150, 58, 70), (176, 88, 96)]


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
        self.door_cell = int(re.search(r'\{"type": "swallow_door", "cell": Vector2i\((\d+), \d+\)', src).group(1))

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


def pick(stops, idx):
    return np.array(stops, np.float32)[np.clip(idx, 0, len(stops) - 1)]


def normals(h, strength):
    p = np.pad(h, 1, mode="edge")
    nx = -(p[1:-1, 2:] - p[1:-1, :-2]) * strength
    ny = (p[2:, 1:-1] - p[:-2, 1:-1]) * strength     # Y up (the game's convention)
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    return np.dstack([nx / ln, ny / ln, 1.0 / ln])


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


# ---------------------------------------------------------------- deep tissue
def deep_tissue(W, H, rng, open_vis):
    """The body where the rooms aren't: big forms first. Big soft lobes
    (stretched along the tubes: the body's layered round its hollows),
    lit in the deep palette's low-contrast bands, with a crease round each
    one; bruise purple a lobe at a time; a few faint vessels sinking in and
    out. -> rgb, height (canvas scale), spec."""
    p = ff.Paint(W, H)
    p.mat[:] = ff.M["deep"]
    ff.cushions(p, rng, 92.0, 16.0, 1.45, 0.82, mat=ff.M["deep"], bruised=0.2, hvar=(0.5, 1.25))
    ff.cushions(p, rng, 46.0, 5.0, 1.3, 0.9, hvar=(0.3, 1.0), bruised=0.0)       # medium: smaller lobes on the big ones
    p.mat[(p.mat != ff.M["bruise"])] = ff.M["deep"]
    p.set_base()
    for _ in range(max(3, W // 600)):
        pts = ff.wander(rng, rng.uniform(0, W), rng.uniform(30, H - 30),
                        rng.uniform(-0.5, 0.5) + (math.pi if rng.random() < 0.5 else 0.0),
                        rng.uniform(200, 420), turn=0.05, ylim=(10, H - 10))
        ff.vessel(p, rng, pts, rng.uniform(2.4, 3.4), 0.8, "vein", sink=0.5, record=False, flat=0.5)
    rgb, spec, _n = ff.render(p, shadow_steps=30)
    # (no wet lines this deep: they'd catch the eye where nothing happens)
    dim = p.wet
    rgb[dim] = rgb[dim] * 0.6
    return rgb, p.hgt / 8.0, spec * 0.45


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


def gauge37(level):
    """Where temperature.gd puts the 37 gauge (zone 4's last section, 45% in,
    30 px over the floor)."""
    d6 = level.rooms["D6"]
    return ((d6["x0"] + (d6["x1"] - d6["x0"]) * 0.45) * T, d6["floor"] * T - 30.0)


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

    # 5. Deep tissue.
    rgb, hgt, spec = deep_tissue(W, H, rng, open_vis)

    # 6. The rooms' back walls (tools/flesh_rooms.py), faded into the dark
    #    at their organic edges.
    props = fr.props_world(level)
    wall_rgb = np.zeros_like(rgb)
    wall_n = np.zeros((H, W, 3), np.float32)
    wall_n[...] = (0, 0, 1)
    wall_s = np.zeros_like(spec)
    late = np.zeros((H, W), bool)
    covered = np.zeros((H, W), bool)
    room_vessels = {}
    for rid, r in rooms.items():
        a, b = (r["x0"] - tx0) * T, (r["x1"] - tx0) * T
        top, bot = r["top"] * T, (r["floor"] + 1) * T
        m = 24
        A, B, TOP, BOT = max(0, a - m), min(W, b + m), max(0, top - m), min(H, bot + m)
        g = fr.G(B - A, BOT - TOP, a - A, top - TOP, b - a, bot - top, X0 + A, TOP, props=props,
                 door_x=level.door_cell * T + 8.0, valves=[c * T + 8.0 for c in level.valves],
                 gauge37=gauge37(level))
        p = fr.paint(rid, g, np.random.default_rng(ord(rid[1]) * 7919))
        prgb, ps, pn = ff.render(p, gain=ROOM_GAIN)
        sl = (slice(TOP, BOT), slice(A, B))
        take = ~covered[sl] | ((xx[sl] >= a) & (xx[sl] < b))
        wall_rgb[sl] = np.where(take[..., None], prgb, wall_rgb[sl])
        wall_n[sl] = np.where(take[..., None], pn, wall_n[sl])
        wall_s[sl] = np.where(take, ps, wall_s[sl])
        late[sl] = np.where(take, p.late, late[sl])
        covered[sl] |= take
        room_vessels[rid] = [{"kind": v["kind"], "pts": [(x + A - a, y + TOP - top, rr) for (x, y, rr) in v["pts"]]}
                             for v in p.vessels]
    late_rgb, late_n, late_s = wall_rgb.copy(), wall_n.copy(), wall_s.copy()
    # Banded, ragged shadow where the back wall turns away into the body.
    jit = (v1.noise(W, H, 14, rng, 2) - 0.5) * 10.0
    ao = smoothstep(0.0, 30.0, d_in + jit)
    fade = 0.3 + 0.7 * (np.round(ao * 4.0) / 4.0)
    wall_rgb = wall_rgb * fade[..., None] + C(DEEP[1]) * (1.0 - fade[..., None]) * 0.7
    rgb = np.where(open_vis[..., None], wall_rgb, rgb)
    hgt = np.where(open_vis, -(1.0 - ao) * 0.4, hgt)
    spec = np.where(open_vis, wall_s * (0.5 + 0.5 * ao), spec)
    # (the walls' own normals, flattened a little towards the edges)
    wn = wall_n.copy()
    wn[..., :2] *= (0.45 + 0.4 * ao)[..., None]
    wn /= np.linalg.norm(wn, axis=2, keepdims=True)

    # 7. The wet lip where the tissue's cut open: a rolled rim of lining,
    #    lit from above on floors, in shadow under ceilings.
    lip = (~open_vis) & (d_out <= 5)
    gy = np.gradient(gblur(open_vis.astype(np.float32), 1.5), axis=0)
    up_face = gy < -0.01               # open space above it: a floor
    dn_face = gy > 0.01                # open space below it: a ceiling
    li = np.where(up_face, 3, np.where(dn_face, 1, 2))
    li = np.where(d_out <= 2, li + np.where(dn_face, 0, 1), li)
    rgb = np.where(lip[..., None], pick(LIP, li), rgb)
    hgt = hgt + lip * np.sin(np.clip(d_out / 5.0, 0, 1) * math.pi) * 0.5
    spec = np.where(lip, 0.85, spec)
    glint = lip & up_face & (d_out == 1) & (v1.noise(W, H, 9, rng, 1) > 0.66)
    rgb[glint] = C(LIP[4])

    # 8. Where the flesh hasn't got to: the real tiles, darkened where the
    #    overgrowth's edge shades them, the overgrowth's own rolled edge.
    nrm = normals(hgt, 3.0)
    inner = open_vis & (d_in > 2)
    nrm = np.where(inner[..., None], wn, nrm) * 0.5 + 0.5
    near_flesh = (~flesh) & (distance_in(~flesh, 3) <= 2)
    flesh_edge = flesh & (distance_in(flesh, 4) <= 3)
    tiles_here = ~flesh
    rgb = np.where(tiles_here[..., None], tile_rgb * np.where(near_flesh, 0.5, 1.0)[..., None], rgb)
    nrm = np.where(tiles_here[..., None], tile_n, nrm)
    spec = np.where(tiles_here, 0.0, spec)
    rgb = np.where((flesh_edge & ~open_vis)[..., None], C(LIP[1]), rgb)
    rgb = np.where((flesh_edge & open_vis)[..., None], rgb * 0.7 + C(LIP[2]) * 0.3, rgb)
    # The things drawn over the last of the brick too: the pipe, the cable,
    # the doorway and the flesh feeling its way round it.
    lt = late & open_vis
    rgb = np.where(lt[..., None], late_rgb, rgb)
    nrm = np.where(lt[..., None], late_n * 0.5 + 0.5, nrm)
    spec = np.where(lt, late_s, spec)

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
        for v in z["vessels"].get(rid, []):
            pts = v["pts"]
            if len(pts) > 8 and pts[0][2] >= 1.8:
                pp = pts[::6] + [pts[-1]]
                vs.append({"kind": v["kind"], "r": float(pts[0][2]),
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
    """128 px tiling patches for the masses that move: the Tunnel's sagging
    mass (lining_D2: mucosa lobes, a vessel) and the Squeeze's closing folds
    (lining_D5: rugae). Painted like the walls, on a 3x3 of the same tile so
    the lobes, shadows and vessels run on across the seams."""
    S = 128

    def tiled(items):
        return [(x + ox, y + oy) + tuple(rest) for (x, y, *rest) in items for ox in (0, S, 2 * S) for oy in (0, S, 2 * S)]

    # The Tunnel's mass.
    rng = np.random.default_rng(21)
    p = ff.Paint(3 * S, 3 * S)
    p.mat[:] = ff.M["mucosa"]
    items, mats = [], []
    for j in range(4):
        for i in range(3):
            k = rng.uniform(0.7, 1.3)
            items.append((i * 43 + (j % 2) * 21 + rng.uniform(-8, 8), j * 32 + rng.uniform(-6, 6), 30 * k, 22 * k,
                          rng.uniform(8, 13), 0.7))
            mats.append(ff.M["bruise"] if rng.random() < 0.15 else None)
    ff.pillows(p, tiled(items), None, [m for m in mats for _ in range(9)])
    p.set_base()
    for oy in (0, S, 2 * S):
        xs = np.arange(-20.0, 3 * S + 20.0, 3.0)
        ys = 70 + oy + 9.0 * np.sin(xs / S * 2 * math.pi) + 4.0 * np.sin(xs / S * 6 * math.pi + 1.0)
        ff.stroke(p, np.stack([xs, ys], 1), 2.2, ff.M["vein"], 1.0, mode="add", flat=0.6)
    rgb, sp, nn = ff.render(p, gain=ROOM_GAIN)
    c = (slice(S, 2 * S), slice(S, 2 * S))
    write_canvas("lining_D2", rgb[c], nn[c] * 0.5 + 0.5, sp[c])

    # The Squeeze's folds: rugae running along them.
    rng = np.random.default_rng(22)
    p = ff.Paint(3 * S, 3 * S)
    p.mat[:] = ff.M["rugae"]
    p.set_base()
    xs = np.arange(-20.0, 3 * S + 20.0, 3.0)
    for oy in (0, S, 2 * S):
        for k in range(4):
            y0 = oy + (k + 0.5) * S / 4
            ys = y0 + 5.0 * np.sin(xs / S * 2 * math.pi * (1 + k % 2) + k) + 1.0 * np.sin(xs / S * 4 * math.pi + k * 2)
            rr = 7.0 + 1.5 * np.sin(xs / S * 4 * math.pi + k)
            ff.stroke(p, np.stack([xs, ys], 1), rr, ff.M["rugae"], 0.95, mode="base", lift=1.0, flat=0.6)
    rgb, sp, nn = ff.render(p, gain=ROOM_GAIN)
    write_canvas("lining_D5", rgb[c], nn[c] * 0.5 + 0.5, sp[c])


# ---------------------------------------------------------------- the moving parts
def _sheet(name, frames, shininess=0.5):
    """Frames side by side: diffuse (with alpha), normal, specular, .tres."""
    fw, fh = frames[0][0].shape[1], frames[0][0].shape[0]
    n = len(frames)
    rgba = np.zeros((fh, fw * n, 4), np.uint8)
    nrm = np.zeros((fh, fw * n, 4), np.uint8)
    spc = np.zeros((fh, fw * n, 4), np.uint8)
    for i, (rgb, a, nn, sp) in enumerate(frames):
        sl = slice(i * fw, (i + 1) * fw)
        rgba[:, sl, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        rgba[:, sl, 3] = np.where(a, 255, 0)
        nrm[:, sl, :3] = np.clip((nn * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
        nrm[:, sl, 3] = 255
        s8 = (np.round(np.clip(sp, 0, 1) * 8) / 8 * 255).astype(np.uint8)
        spc[:, sl, 0] = spc[:, sl, 1] = spc[:, sl, 2] = s8
        spc[:, sl, 3] = (np.clip(0.55 + sp * 0.45, 0, 1) * 255).astype(np.uint8)
    for suf, arr in (("", rgba), ("_n", nrm), ("_s", spc)):
        Image.fromarray(arr, "RGBA").save(os.path.join(OUT, name + suf + ".png"), optimize=True)
    res = RES_DIR + name
    with open(os.path.join(OUT, name + ".tres"), "w") as f:
        f.write('[gd_resource type="CanvasTexture" load_steps=4 format=3]\n\n'
                '[ext_resource type="Texture2D" path="%s.png" id="1_d"]\n'
                '[ext_resource type="Texture2D" path="%s_n.png" id="2_n"]\n'
                '[ext_resource type="Texture2D" path="%s_s.png" id="3_s"]\n\n'
                '[resource]\ndiffuse_texture = ExtResource("1_d")\n'
                'normal_texture = ExtResource("2_n")\n'
                'specular_texture = ExtResource("3_s")\n'
                'specular_color = Color(1, 0.9, 0.9, 1)\n'
                'specular_shininess = %.2f\n' % (res, res, res, shininess))
    print("wrote art/zone4/%s (%d frames of %dx%d)" % (name, n, fw, fh))


VALVE_W, VALVE_FRAMES = 64, 6
VALVE_ABOVE, VALVE_BELOW = 28, 20       # the sprite reaches this far into the ceiling / floor


def build_valves(level):
    """A sphincter seen side on: a fat lobe of ring muscle hangs from the
    ceiling, another rises from the floor; shut, they meet a little below
    the middle and pucker; open, the top one's drawn up and the bottom one
    flattens to a ridge you walk over. 6 frames, shut -> open
    (zone4_life picks one by how open it is)."""
    r = level.rooms["D4"]
    rh = (r["floor"] - r["top"] + 1) * T
    fh = rh + VALVE_ABOVE + VALVE_BELOW
    ceil, floor = VALVE_ABOVE, VALVE_ABOVE + rh
    meet = floor - rh * 0.42
    cx = VALVE_W / 2.0
    frames = []
    for i in range(VALVE_FRAMES):
        o = i / (VALVE_FRAMES - 1)
        oe = o * o * (3 - 2 * o)
        rng = np.random.default_rng(700 + i)
        p = ff.Paint(VALVE_W, fh)
        top_edge = meet - 1.0 + (ceil + 26.0 - meet) * oe
        bot_edge = meet + 1.0 + (floor - 3.0 - meet) * oe
        alpha = np.zeros((fh, VALVE_W), bool)
        # the lobes: a fat tongue each, wider where it grows out of the wall
        n = 24
        ys = np.linspace(-6.0, top_edge - 9.0, n)
        rr = 13.0 + 11.0 * (1 - np.linspace(0, 1, n)) ** 2
        alpha |= ff.stroke(p, np.stack([np.full(n, cx) + np.sin(np.linspace(0, 3, n)) * 1.5, ys], 1), rr,
                           ff.M["muscle"], 1.0, mode="max", flat=0.75)
        tip = ff.pillows(p, [(cx, top_edge - 9.0, 15.0, 9.5, 11.0, 0.5)], ff.M["muscle"]) > 0.3
        alpha |= tip
        ys2 = np.linspace(fh + 6.0, bot_edge + 8.0, n)
        rr2 = (13.0 + 11.0 * (1 - np.linspace(0, 1, n)) ** 2) * (1.0 - 0.55 * oe)
        alpha |= ff.stroke(p, np.stack([np.full(n, cx), ys2], 1), rr2, ff.M["muscle"], 1.0 - 0.6 * oe, mode="max", flat=0.75)
        alpha |= ff.pillows(p, [(cx, bot_edge + 8.0, 15.0 - 3 * oe, 9.0 - 5 * oe, 10.0 * (1 - 0.7 * oe), -0.4)], ff.M["muscle"]) > 0.3
        # a few soft creases round the lobes near their tips (the ring
        # muscle bunching), not stripes all the way up
        for (ey, sgn) in ((top_edge, -1), (bot_edge, 1)):
            for j in range(3):
                y = ey + sgn * (9.0 + j * rng.uniform(6.0, 9.0))
                if not (0 <= y < fh) or alpha[int(y)].sum() < 10:
                    continue
                xs = np.nonzero(alpha[int(y)])[0]
                cr = np.array([(xs[0] + 4, y - sgn * 1.5), (cx + rng.uniform(-2, 2), y), (xs[-1] - 4, y - sgn * 1.5)])
                p.ao[ff.stroke(p, cr, 1.1, ff.M["muscle"], 0.25, mode="add")] = 0.22
        # the lip: wet mucosa rolled round each tip, puckered when shut
        for (ey, sgn) in ((top_edge, -1), (bot_edge, 1)):
            arc = np.array([(cx + (k - 4) * 3.2, ey + sgn * (abs(k - 4) ** 1.6) * 0.55) for k in range(9)])
            alpha |= ff.stroke(p, arc, 3.2, ff.M["mucosa"], 1.0, mode="add")
            if oe < 0.5:
                for k in range(5):
                    a = (k - 2) * 0.35 + (math.pi / 2 if sgn < 0 else -math.pi / 2)
                    crease = np.array([(cx + math.cos(a) * rr_, ey - math.sin(a) * rr_ * 1.4) for rr_ in (14.0, 4.0)])
                    ff.stroke(p, crease, 1.0, ff.M["muscle"], 1.0, mode="add")
                    p.ao[ff.stroke(p, crease, 0.8, ff.M["muscle"], 0.2, mode="add")] = 0.25
        # thin where it's stretched over the opening, and the light comes
        # through it from the other side: the only pink
        p.thin[:] = 0
        for ey in (top_edge, bot_edge):
            band = (np.abs(p.yy + 0.5 - ey) < 2.5) & alpha & (np.abs(p.xx + 0.5 - cx) < 9)
            p.thin[band] = 0.45 if oe < 0.5 else 0.7
        # (nothing past the floor line: you walk on the canvas's floor; and
        # it grows out of the ceiling's tissue a little way up)
        alpha[: max(0, ceil - 10)] = False
        alpha[floor + 2:] = False
        rgb, sp, nn = ff.render(p, gain=ROOM_GAIN, shadow_steps=20)
        frames.append((rgb, alpha, nn, sp))
    _sheet("valve", frames, shininess=0.45)
    return {"w": VALVE_W, "h": fh, "above": VALVE_ABOVE, "frames": VALVE_FRAMES}


DOOR_W, DOOR_H, DOOR_FRAMES = 32, 52, 8


def build_door():
    """The doorway you came in by, swallowed: lips of flesh close over it from
    above, a beat later from below, and meet a third of the way down; the
    last frame is the puckered seam they leave. Frame 0 is empty (the open
    doorway is painted into the canvas). Matches zone4_life's timing."""
    w, h = 18.0, 40.0
    x = DOOR_W / 2.0
    y = DOOR_H - 4.0                    # the floor line in the frame
    meet = y - h * 0.34
    frames = []
    for i in range(DOOR_FRAMES):
        p = ff.Paint(DOOR_W, DOOR_H)
        alpha = np.zeros((DOOR_H, DOOR_W), bool)
        if i > 0:
            k = 1.0 if i == DOOR_FRAMES - 1 else (i / (DOOR_FRAMES - 2))
            tk = min(1.0, k * 1.3)
            bk = min(1.0, max(0.0, (k - 0.2) * 1.4))
            ease = lambda t: 1 - (1 - t) ** 2.5
            te = (y - h) + (meet - (y - h)) * ease(tk)
            be = y + (meet - y) * ease(bk)
            rng = np.random.default_rng(800 + i)
            inx = np.abs(p.xx + 0.5 - x) < w / 2 + 2
            if te > y - h:
                sheet = inx & (p.yy >= y - h - 2) & (p.yy < te)
                p.hgt[sheet] = 2.0 + 2.0 * np.clip((p.yy[sheet] - (y - h - 2)) / max(1.0, te - (y - h - 2)), 0, 1)
                p.mat[sheet] = ff.M["mucosa"]
                alpha |= sheet
                lip = np.array([(x - w / 2 - 2, te - 1.5), (x - 3, te + rng.uniform(-0.5, 0.8)), (x + 4, te), (x + w / 2 + 2, te - 1.5)])
                alpha |= ff.stroke(p, lip, 2.4, ff.M["mucosa"], 1.0, mode="max", lift=2.5)
            if be < y:
                sheet = inx & (p.yy >= be) & (p.yy < y)
                p.hgt[sheet] = 2.0 + 2.0 * np.clip((y - p.yy[sheet]) / max(1.0, y - be), 0, 1)
                p.mat[sheet] = ff.M["mucosa"]
                alpha |= sheet
                lip = np.array([(x - w / 2 - 2, be + 1.5), (x - 2, be + rng.uniform(-0.8, 0.5)), (x + 3, be), (x + w / 2 + 2, be + 1.5)])
                alpha |= ff.stroke(p, lip, 2.4, ff.M["mucosa"], 1.0, mode="max", lift=2.5)
            if i == DOOR_FRAMES - 1:      # the pucker
                for j in range(7):
                    a = j / 7 * 2 * math.pi
                    seg = np.array([(x + math.cos(a) * 2, meet + math.sin(a) * 1.2), (x + math.cos(a) * 9, meet + math.sin(a) * 5.4)])
                    p.ao[ff.stroke(p, seg, 0.9, ff.M["muscle"], 0.3, mode="add")] = 0.3
                p.wet[int(meet) - 2, int(x) - 3:int(x) + 2] = True
        rgb, sp, nn = ff.render(p, gain=ROOM_GAIN, shadow_steps=12)
        frames.append((rgb, alpha, nn, sp))
    _sheet("door_swallow", frames, shininess=0.45)
    return {"w": DOOR_W, "h": DOOR_H, "floor": DOOR_H - 4, "frames": DOOR_FRAMES}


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
    lv = Level(open(LEVEL).read())
    sprites = {"valve": build_valves(lv), "door": build_door()}
    with open(os.path.join(OUT, "zone4_sprites.json"), "w") as f:
        json.dump(sprites, f)
    build_linings()
