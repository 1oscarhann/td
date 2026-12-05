"""Zone 4's rooms, painted (art pass 2, part 3). Used by tools/gen_flesh.py.

Each painter gets its room's frame (G: the canvas piece's size, the room's
rect in it) and paints, big forms first:
  1. the wall: the far side of a tube seen from inside (concave: its top
     turns away from the light, its bottom into it) and a few big soft lobes
  2. the room's anatomy, as shapes with a real cross-section
  3. medium detail: fibres, drapes, creases, the focal feature
  4. fine: vessels (tapered, few, sinking and surfacing), wet lines,
     the hand-placed highlights on the swallowed things
then flesh_forms.render() lights it in bands.

  D1 the Threshold  mucosa creeping over the brick; the pipe dives into a
                    lump and comes out an artery; the cable turns into a
                    nerve; the doorway you came through, tendrils round it
  D2 the Throat     C-shaped cartilage rings bowing with the tube, mucosa
                    sagging between, the striated muscle band along the
                    floor; focal: a fire extinguisher from the shop, its
                    hose gone into the wall and come out a vein
  D3 the Ribs       thick bone bands, striated muscle between, tissue over
                    the bone in places; focal: the huge cracked rib arch;
                    the swallowed door
  D4 the Valves     long muscle bundles gathered into each valve like a
                    drawstring; the swallowed ladder
  D5 the Squeeze    rugae: dark wet folds that meander, split and merge;
                    the crisps and the can
  D6 the Warm Room  four trunk vessels and their branches; focal: the 37
                    gauge (a prop) half sunk in a swelling the vessels
                    gather to; the fuse box
"""
import math

import numpy as np

from flesh_forms import (M, Paint, Sprite, cushions, dome, lips, pillows, place, rect, rot,
                         smooth_noise1, stroke, vessel, wander)

GLYPHS = {"F": ["###", "#..", "##.", "#..", "#.."], "U": ["#.#", "#.#", "#.#", "#.#", "###"],
          "S": [".##", "#..", ".#.", "..#", "##."], "E": ["###", "#..", "##.", "#..", "###"]}


class G:
    """A room's frame in its piece of the canvas (px)."""

    def __init__(self, w, h, ox, oy, rw, rh, wx, wy, **extra):
        self.w, self.h, self.ox, self.oy, self.rw, self.rh = w, h, ox, oy, rw, rh
        self.fy = oy + rh          # the floor line
        self.wx, self.wy = wx, wy  # this piece's top-left in the world
        self.__dict__.update(extra)

    def fx(self, f):
        return self.ox + self.rw * f

    def local(self, pts):
        pts = np.asarray(pts, np.float32).copy()
        pts[:, 0] -= self.wx
        pts[:, 1] -= self.wy
        return pts


def wall(p, g, rng, mat, depth=0.07, cush=None, extra=None):
    """The far wall of the tube: a little concave (dark under the ceiling,
    lit low down), packed with big cushions of tissue (cush: spacing,
    height, sx, sy), each with a crease all round it."""
    cy = g.oy + g.rh * 0.56
    half = max(40.0, g.rh * 0.62)
    t = np.clip((p.yy - cy) / half, -1.7, 1.7)
    p.hgt[:] = t * t * g.rh * depth
    p.mat[:] = M[mat]
    if cush:
        sp, hh, sx, sy = cush
        cushions(p, rng, sp, hh, sx, sy)
    if extra:
        extra()
    p.set_base()


def fibres(p, a_pts, b_pts, rng, spacing=4.0, radius=1.7, slant=0.1, mat="muscle", amp=0.8):
    """Striated muscle between two curves: fibres from one to the other,
    every `spacing` px along them, slanting (slant: how far along the second
    curve each fibre lands, as a fraction of its length)."""
    a_pts, b_pts = np.asarray(a_pts, np.float32), np.asarray(b_pts, np.float32)
    la = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(a_pts, axis=0).T))])
    lb = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(b_pts, axis=0).T))])
    n = int(la[-1] / spacing)
    for i in range(n):
        s = (i + rng.uniform(-0.2, 0.2)) / max(1, n)
        s2 = np.clip(s + slant + rng.normal(0, 0.006), 0, 1)
        pa = np.array([np.interp(s * la[-1], la, a_pts[:, 0]), np.interp(s * la[-1], la, a_pts[:, 1])])
        pb = np.array([np.interp(s2 * lb[-1], lb, b_pts[:, 0]), np.interp(s2 * lb[-1], lb, b_pts[:, 1])])
        mid = (pa + pb) / 2 + rng.normal(0, 1.0, 2)
        pts = np.array([pa, mid, pb])
        stroke(p, pts, radius * rng.uniform(0.85, 1.15), M[mat], amp, mode="base")


# ---------------------------------------------------------------- swallowed things (pixel art)
def sprite_extinguisher(tilt=-16.0):
    """A fire extinguisher off the shop wall: red body, black cap and lever,
    a white label. Its hose is painted as a vessel (it goes into the wall)."""
    s = Sprite(34, 44)
    cx, cy = 17.0, 24.0
    for col, x0, x1 in (((150, 40, 32), -5, -3), ((118, 26, 22), -3, 2), ((84, 16, 16), 2, 4), ((56, 10, 12), 4, 5)):
        s.poly(rot(rect(x0, -12, x1, 15), cx, cy, tilt), col, height=4, spec=0.75)
    s.poly(rot([(-5, -12), (-3, -14), (3, -14), (5, -12)], cx, cy, tilt), (110, 24, 20), height=4, spec=0.75)
    s.poly(rot(rect(-2, -18, 2, -14), cx, cy, tilt), (34, 32, 32), height=5, spec=0.6)      # the cap
    s.line(rot([(-2, -18), (2, -18)], cx, cy, tilt), (70, 68, 66))
    s.line(rot([(2, -18), (9, -20)], cx, cy, tilt), (40, 38, 38), width=2, height=5)        # the lever
    s.line(rot([(2, -19), (9, -21)], cx, cy, tilt), (84, 82, 80))
    s.poly(rot(rect(-5, -4, 5, 4), cx, cy, tilt), (150, 142, 124), height=4, spec=0.3)     # the label
    s.poly(rot(rect(-5, -4, -3, 4), cx, cy, tilt), (172, 164, 144), height=4, spec=0.3)
    s.line(rot([(-3, -1), (3, -1)], cx, cy, tilt), (100, 30, 26))
    s.line(rot([(-3, 1), (2, 1)], cx, cy, tilt), (70, 64, 56))
    s.line(rot([(-4, -11), (-4, 13)], cx, cy, tilt), (178, 70, 58), spec=0.95)              # where the light catches it
    return s


def sprite_door(tilt=9.0):
    """A wooden door, sinking (24x44 before the tilt)."""
    s = Sprite(40, 56)
    cx, cy = 20.0, 28.0
    s.poly(rot(rect(-12, -22, 12, 22), cx, cy, tilt), (78, 56, 40), height=3, spec=0.15)
    s.poly(rot(rect(-12, -22, -10, 22), cx, cy, tilt), (104, 78, 54), height=3, spec=0.15)     # lit edge
    s.poly(rot(rect(10, -22, 12, 22), cx, cy, tilt), (50, 36, 26), height=3, spec=0.1)         # shadow edge
    s.poly(rot(rect(-12, -22, 12, -20), cx, cy, tilt), (96, 70, 50), height=3, spec=0.15)
    for (x0, y0, x1, y1) in ((-8, -18, 8, -5), (-8, -1, 8, 16)):                             # panels
        s.poly(rot(rect(x0, y0, x1, y1), cx, cy, tilt), (66, 46, 32), height=2, spec=0.15)
        s.line(rot([(x0, y0), (x1, y0)], cx, cy, tilt), (44, 30, 22))                        # shadow in the recess
        s.line(rot([(x0, y0), (x0, y1)], cx, cy, tilt), (48, 34, 24))
        s.line(rot([(x0, y1), (x1, y1)], cx, cy, tilt), (98, 72, 50))                        # its lit lip
        s.line(rot([(x1, y0), (x1, y1)], cx, cy, tilt), (90, 66, 46))
    for (x, y, c) in ((6, 1, (150, 136, 92)), (7, 1, (110, 98, 66)), (6, 2, (96, 84, 56)), (7, 2, (70, 60, 40))):
        q = rot([(x, y)], cx, cy, tilt)[0]
        s.px(q[0], q[1], c, 0.9)
    return s


def sprite_ladder(tilt=-28.0):
    s = Sprite(48, 62)
    cx, cy = 24.0, 31.0
    for x in (-5, 5):
        s.poly(rot(rect(x - 1, -27, x + 1, 27), cx, cy, tilt), (70, 70, 68), height=3, spec=0.8)
        s.line(rot([(x - 1, -27), (x - 1, 27)], cx, cy, tilt), (112, 112, 106), height=3, spec=0.9)
    for k in range(6):
        y = -22 + k * 9
        s.line(rot([(-4, y), (4, y)], cx, cy, tilt), (84, 84, 80), width=1, height=3, spec=0.8)
        s.line(rot([(-4, y - 1), (4, y - 1)], cx, cy, tilt), (118, 118, 112), width=1, height=3, spec=0.9)
    return s


def sprite_crisps():
    s = Sprite(26, 20)
    s.poly(rot(rect(-5, -7, 5, 6), 8, 10, -12), (176, 138, 40), height=3, spec=0.7)      # the bag
    s.poly(rot(rect(-5, -3, 5, 0), 8, 10, -12), (150, 36, 28), height=3, spec=0.6)       # its red band
    s.poly(rot(rect(-5, -7, -3, 6), 8, 10, -12), (204, 172, 70), height=3, spec=0.9)     # lit side, foil
    for i in range(5):                                                                    # crimped top
        q = rot([(-5 + i * 2.5, -8 + (i % 2))], 8, 10, -12)[0]
        s.px(q[0], q[1], (196, 160, 60), 0.8)
    s.poly(rect(16, 6, 21, 16), (96, 100, 106), height=4, spec=0.9)                     # the can
    s.poly(rect(16, 6, 17, 16), (150, 154, 158), height=4, spec=1.0)
    s.poly(rect(20, 6, 21, 16), (52, 56, 62), height=4, spec=0.8)
    s.line([(16, 6), (20, 6)], (170, 172, 174))
    s.line([(17, 10), (19, 10)], (120, 34, 30))                                          # its label
    s.px(19, 12, (60, 64, 70))                                                            # a dent
    return s


def sprite_fusebox():
    s = Sprite(26, 32)
    s.poly(rect(1, 1, 24, 30), (84, 86, 88), height=4, spec=0.8)
    s.line([(1, 1), (24, 1)], (128, 130, 130))
    s.line([(1, 1), (1, 30)], (118, 120, 120))
    s.line([(24, 2), (24, 30)], (44, 46, 50))
    s.line([(2, 30), (24, 30)], (40, 42, 46))
    s.poly(rect(4, 4, 21, 27), (68, 70, 72), height=4, spec=0.7)                         # the door
    s.line([(4, 27), (21, 27)], (104, 106, 106))
    s.line([(21, 4), (21, 27)], (100, 102, 102))
    s.poly(rect(3, 6, 22, 13), (176, 152, 40), height=4, spec=0.6)                       # the label
    x = 4
    for ch in "FUSES":
        for j, row in enumerate(GLYPHS[ch]):
            for i, c in enumerate(row):
                if c == "#":
                    s.px(x + i, 7 + j, (22, 20, 16))
        x += 4
    s.px(18, 20, (40, 40, 42))                                                           # the latch
    s.px(18, 21, (128, 128, 124))
    return s


# ---------------------------------------------------------------- the shared props (D1 -> D2)
def props_world(level, T=16):
    """The pipe that becomes an artery and the cable that becomes a nerve,
    in world px (D1 and D2 both draw them, so they run on across the join)."""
    d1, d2 = level.rooms["D1"], level.rooms["D2"]
    x0, x1 = d1["x0"] * T, d1["x1"] * T
    top1, floor1 = d1["top"] * T, (d1["floor"] + 1) * T
    top2 = d2["top"] * T
    x2e = d2["x1"] * T
    y = top1 + 16.0
    x_turn = x1 - 70.0
    pipe = np.array([(x0 + 30.0, y), (x_turn, y)], np.float32)
    art = []
    x = x_turn + 12.0
    while x < x0 + (x2e - x0) * 0.62:
        k = np.clip((x - x1) / 260.0, 0, 1)
        k = k * k * (3 - 2 * k)
        art.append((x, y + 4.0 + math.sin(x * 0.021) * 5.0 - (y - top2 - 40.0) * k))
        x += 3.0
    cy = floor1 - 26.0
    cable = np.array([(x0 + 50.0, cy), (x1 - 40.0, cy)], np.float32)
    nerve = []
    x = x1 - 40.0
    while x < x1 + (x2e - x1) * 0.6:
        k = np.clip((x - x1) / 80.0, 0, 1)
        nerve.append((x, cy + math.sin(x * 0.05) * 3.0 - 10.0 * k))
        x += 3.0
    return {"pipe": pipe, "x_turn": x_turn, "artery": np.array(art, np.float32),
            "cable": cable, "nerve": np.array(nerve, np.float32)}


def draw_props(p, g, rng, under=None):
    pr = g.props
    # The artery and the nerve (one seed, so both pieces sink in the same places).
    took = vessel(p, np.random.default_rng(91), g.local(pr["artery"]), 3.4, 2.2, "artery", sink=0.3,
                  amp_cell=80.0, under=under)
    nv = g.local(pr["nerve"])
    took |= stroke(p, nv, 1.1, M["nerve"], 0.9, mode="add")
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pr["nerve"], axis=0).T))])
    for k in range(1, int(along[-1] / 58.0) + 1):          # its knots (ganglia)
        i = int(np.searchsorted(along, k * 58.0 - 20.0))
        if i < len(nv):
            took |= dome(p, nv[i][0], nv[i][1], 2.6, 2.0, 2.2, M["nerve"], mode="add")
    return took


# ---------------------------------------------------------------- D1 the Threshold
def paint_d1(p, g, rng):
    wall(p, g, rng, "mucosa", cush=(60, 7.0, 1.5, 0.8))
    # Tendrils reaching left over the last of the brick.
    for k in range(3):
        pts = wander(rng, p.w + 5, rng.uniform(g.oy + 15, g.fy - 10), math.pi, rng.uniform(220, 360),
                     turn=0.07, pull=math.pi, ylim=(g.oy + 8, g.fy - 6))
        vessel(p, rng, pts, rng.uniform(2.0, 2.8), 0.7, "vein" if k % 2 else "artery", sink=0.25)
    pr = g.props
    # The pipe, along the ceiling, into a lump of flesh at x_turn.
    pipe = g.local(pr["pipe"])
    p.late |= stroke(p, pipe, 2.6, M["metal"], 1.0, mode="base", lift=2.0)
    xt = pr["x_turn"] - g.wx
    py = pipe[0][1]
    lump = pillows(p, [(xt + 9, py + 1, 14, 11, 10.0, 0.6), (xt + 20, py - 3, 10, 9, 8.0, 0.4)], M["mucosa"]) > 0.5
    lip_ring = stroke(p, np.array([(xt - 1, py - 6), (xt - 3, py), (xt - 1, py + 6)]), 2.4, M["mucosa"], 1.0, mode="add")
    p.late |= lump | lip_ring
    # The cable, straight and grey, then the nerve.
    p.late |= stroke(p, g.local(pr["cable"]), 1.2, M["rubber"], 1.0, mode="base", lift=1.0)
    p.late |= draw_props(p, g, rng)
    # The doorway you came through: a brick frame, dark inside, the flesh
    # already feeling round it (the runtime closes it: door_swallow).
    dx = g.door_x - g.wx
    fy = g.fy
    hw, dh = 9, 40
    frame = (np.abs(p.xx + 0.5 - dx) < hw + 3) & (p.yy >= fy - dh - 3) & (p.yy < fy)
    hole = (np.abs(p.xx + 0.5 - dx) < hw) & (p.yy >= fy - dh) & (p.yy < fy)
    edge_l = frame & ~hole & (p.xx + 0.5 < dx - hw)
    edge_t = frame & ~hole & (p.yy < fy - dh)
    p.over[frame] = (72, 56, 46)
    p.over[edge_l | edge_t] = (96, 76, 60)
    p.over[frame & ~hole & (p.xx + 0.5 > dx + hw)] = (52, 40, 34)
    p.over[hole] = (12, 8, 9)
    p.over[hole & (p.yy < fy - dh + 3)] = (6, 4, 5)
    p.over[hole & (p.xx + 0.5 > dx + hw - 3)] = (8, 5, 6)
    p.over_a |= frame
    p.over_spec[frame] = 0.1
    p.hgt[frame & ~hole] += 3.0
    p.hgt[hole] -= 4.0
    p.late |= frame
    # Tendrils up the frame and over the lintel, a tongue of flesh along the floor.
    for side in (-1, 1):
        x = dx + side * (hw + 2.5)
        pts = [(x + rng.uniform(-1, 1), fy - 1 - i * 3.0) for i in range(int(rng.uniform(9, 15)))]
        p.late |= stroke(p, np.array(pts), np.linspace(2.4, 0.8, len(pts)), M["mucosa"], 1.0, mode="add")
    lintel = np.array([(dx + hw + 6, fy - dh - 2), (dx + 2, fy - dh - 4), (dx - 6, fy - dh - 2.5), (dx - hw - 3, fy - dh + 4)])
    p.late |= stroke(p, lintel, np.array([2.0, 1.6, 1.2, 0.8]), M["vein"], 1.0, mode="add")
    creep = np.array([(dx + hw + 48, fy - 2), (dx + hw + 22, fy - 2.5), (dx + hw + 4, fy - 1.5)])
    p.late |= stroke(p, creep, np.array([3.6, 2.6, 1.4]), M["mucosa"], 1.0, mode="add")


# ---------------------------------------------------------------- D2 the Throat
def paint_d2(p, g, rng):
    # The rings' places first: the mucosa between them bulges and hangs.
    rings_at = []
    x = -rng.uniform(10, 40)
    while x < p.w + 60:
        x += rng.uniform(64, 104)
        rings_at.append((x, rng.uniform(16, 32), rng.uniform(8.0, 12.5)))

    def bulges():
        items = []
        for (xa, ba, ra), (xb, bb, rb) in zip(rings_at, rings_at[1:]):
            gap = (xb + bb * 0.7) - (xa + ba * 0.7)
            mx = (xa + ba * 0.7 + xb + bb * 0.7) / 2
            y = g.oy - 10
            while y < g.fy - 30:
                ry = rng.uniform(30, 52)
                items.append((mx + rng.uniform(-4, 4), y + ry * 0.7, gap * 0.56, ry, rng.uniform(9, 13), 0.9))
                y += ry * rng.uniform(1.2, 1.5)
        pillows(p, items)
    wall(p, g, rng, "mucosa", extra=bulges)

    # The striated muscle band along the floor, under the rings' open ends:
    # bundles, each with its own lit edge.
    y = g.fy - 30.0
    while y < g.fy + 6:
        x = -rng.uniform(0, 120)
        while x < p.w + 10:
            ln = rng.uniform(70, 170)
            xs = np.arange(x, x + ln, 5.0)
            ys = y + 2.0 * np.sin((xs - x) / ln * np.pi) * rng.choice([-1, 1]) + smooth_noise1(rng, len(xs), 18, -1.0, 1.0)
            rr = rng.uniform(2.3, 3.0) * (0.35 + 0.65 * np.sin(np.linspace(0.1, np.pi - 0.1, len(xs))) ** 0.5)
            stroke(p, np.stack([xs, ys], 1), rr, M["muscle"], 0.85, mode="base")
            x += ln * rng.uniform(0.55, 0.8)
        y += rng.uniform(5.0, 6.0)

    # The rings: C-shaped, open at the floor, bowing with the tube.
    rings = np.zeros((p.h, p.w), bool)
    for x0, bow, rb in rings_at:
        top = g.oy - 22.0
        bot = g.fy - rng.uniform(24, 40)
        n = 56
        t = np.linspace(0, 1, n)
        xs = x0 + bow * np.sin(np.pi * t * 0.96) + rng.uniform(-6, 6) * t
        ys = top + (bot - top) * t
        radii = rb * smooth_noise1(rng, n, 12, 0.75, 1.2) * (0.35 + 0.65 * np.sin(np.pi * np.clip(t * 0.92 + 0.08, 0, 1)) ** 0.45)
        pts = np.stack([xs, ys], 1)
        rings |= stroke(p, pts, radii, M["cartilage"], 0.7, mode="base", lift=1.0, flat=0.9)
        # Tissue grown over the cartilage in places: lumps on one side.
        for _ in range(int(rng.integers(0, 3))):
            a = int(rng.integers(4, n - 12))
            k = slice(a, a + int(rng.integers(5, 10)))
            side = rng.choice([-1.0, 1.0])
            cov = pts[k] + np.stack([radii[k] * 0.45 * side, np.zeros_like(radii[k])], 1)
            stroke(p, cov, radii[k] * 0.85, M["mucosa"], 0.9, mode="base", lift=3.0, flat=0.85)

    # A few vessels, going under the rings.
    for k in range(3):
        right = k % 2 == 1
        pts = wander(rng, p.w + 10 if right else -10, rng.uniform(g.oy + 30, g.fy - 60), math.pi if right else 0.0,
                     rng.uniform(500, 1000), turn=0.05, pull=math.pi if right else 0.0, ylim=(g.oy + 20, g.fy - 45))
        vessel(p, rng, pts, rng.uniform(2.2, 3.0), 0.9, "artery" if k == 1 else "vein", under=rings)
    draw_props(p, g, rng, under=rings)

    # Focal: a fire extinguisher from the shop, swallowed by the path, leaning
    # out of the wall; its hose runs into the tissue and comes out a vein.
    ex = g.fx(0.36)
    ey = g.fy - 42
    swell = pillows(p, [(ex + 2, ey + 10, 34, 26, 12.0, 0.6), (ex + 26, ey + 22, 20, 16, 8.0, 0.4)], M["mucosa"]) > 0.5
    place(p, sprite_extinguisher(), ex - 17, ey - 24, lift=8.0)
    lips(p, ex - 1, ey + 19, 10, rng, depth=4.0, thick=4.0)
    hose = np.array([(ex + 9.5, ey - 22), (ex + 15, ey - 20), (ex + 19, ey - 12), (ex + 18, ey - 2), (ex + 22, ey + 6)])
    stroke(p, hose, 1.6, M["rubber"], 1.0, mode="add")
    vein = wander(rng, ex + 22, ey + 6, 0.35, 160, turn=0.04, ylim=(g.oy + 20, g.fy - 12))
    vessel(p, rng, vein, 1.6, 2.6, "vein", sink=0.15, record=False)


# ---------------------------------------------------------------- D3 the Ribs
def rib_curve(rng, x0, top, bot, sweep, n=64):
    """A rib: from up in the dark, bowing forward, down into the floor."""
    t = np.linspace(0, 1, n)
    c = (x0 + sweep * 1.25, top + (bot - top) * 0.3)
    xs = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * c[0] + t * t * (x0 + sweep)
    ys = (1 - t) ** 2 * top + 2 * (1 - t) * t * c[1] + t * t * bot
    return np.stack([xs, ys], 1), t


def paint_d3(p, g, rng):
    arch_x = g.fx(0.45)
    door_x = g.fx(0.82)
    xs0 = []
    x = -rng.uniform(30, 70)
    while x < p.w + 80:
        x += rng.uniform(120, 165)
        if abs(x + 40 - arch_x) > 190 and abs(x + 45 - door_x) > 40:
            xs0.append(x)
    curves = []
    for x0 in xs0:
        pts, t = rib_curve(rng, x0, g.oy - 30, g.fy + 16, rng.uniform(50, 90))
        rb = rng.uniform(14.0, 20.0)
        radii = rb * smooth_noise1(rng, len(t), 16, 0.72, 1.2)
        curves.append((pts, radii))

    def spaces():                # the intercostal spaces bulge
        items = []
        for (pa, ra), (pb, rb) in zip(curves, curves[1:]):
            for f in (0.25, 0.55, 0.85):
                i = int(f * (len(pa) - 1))
                cx = (pa[i][0] + pb[i][0]) / 2
                items.append((cx, pa[i][1], (pb[i][0] - pa[i][0]) * 0.5, g.rh * 0.22, rng.uniform(7, 10), 0.8))
        pillows(p, items)
    wall(p, g, rng, "muscle", cush=(64, 8.0, 1.0, 1.1), extra=spaces)
    # Striated muscle between the ribs: fat bundles slanting down and forward.
    for (pa, ra), (pb, rb) in zip(curves, curves[1:]):
        if pb[len(pb) // 2][0] - pa[len(pa) // 2][0] > 230:
            continue
        a_edge = pa + np.stack([ra * 0.5, np.zeros_like(ra)], 1)
        b_edge = pb - np.stack([rb * 0.5, np.zeros_like(rb)], 1)
        fibres(p, a_edge, b_edge, rng, spacing=7.0, radius=2.9, slant=0.06, amp=0.9)
    # The ribs: thick bone bands, round in section, tissue grown over in places.
    bone = np.zeros((p.h, p.w), bool)
    for pts, radii in curves:
        n = len(pts)
        bone |= stroke(p, pts, radii, M["bone"], 1.0, mode="base", lift=5.0, flat=0.9)
        for _ in range(int(rng.integers(1, 3))):
            a = int(rng.integers(6, n - 14))
            k = slice(a, a + int(rng.integers(6, 12)))
            side = rng.choice([-1.0, 1.0])
            cov = pts[k] + np.stack([radii[k] * 0.5 * side, np.zeros_like(radii[k])], 1)
            stroke(p, cov, radii[k] * 0.75 * smooth_noise1(rng, len(cov), 3, 0.8, 1.1), M["muscle"], 0.9,
                   mode="base", lift=9.0, flat=0.9)
        # The vessels in the groove under each rib, in and out of sight.
        if rng.random() < 0.4:
            groove = pts + np.stack([radii * 0.8, radii * 0.15], 1)
            vessel(p, rng, groove[6:-6], 2.2, 1.4, "artery" if rng.random() < 0.5 else "vein", sink=0.45)

    # Focal: one huge rib arching right over the path, cracked, healing wrong.
    span = 124.0
    a = np.linspace(0, np.pi, 110)
    ax = arch_x - np.cos(a) * span
    ay = g.fy + 12 - np.sin(a) ** 0.8 * (g.rh - 30)
    ar = 22.0 + 4.0 * np.sin(a * 3.0 + 0.6) + 2.5 * np.sin(a * 7.0 + 1.0)
    crack = int(len(a) * 0.63)
    arch = stroke(p, np.stack([ax[:crack], ay[:crack]], 1), ar[:crack], M["bone"], 1.0, mode="base", lift=8.0, flat=0.95)
    # (the far piece knitted back on wrong: a step down and out)
    arch |= stroke(p, np.stack([ax[crack + 3:], ay[crack + 3:]], 1) + np.array([3.0, 4.0]), ar[crack + 3:] * 0.94,
                   M["bone"], 1.0, mode="base", lift=6.0, flat=0.95)
    for k in range(5):           # muscle knitting across the break
        q0 = np.array([ax[crack - 4], ay[crack - 4]]) + rng.normal(0, 6, 2)
        q1 = np.array([ax[crack + 6], ay[crack + 6]]) + rng.normal(0, 6, 2)
        stroke(p, np.array([q0, (q0 + q1) / 2 + rng.normal(0, 2, 2), q1]), 2.6, M["muscle"], 1.0, mode="base", lift=22.0)
    foot = int(len(a) * 0.22)    # and climbing its left foot: a sleeve of muscle, thinning out
    sleeve = np.stack([ax[:foot], ay[:foot]], 1) + np.array([5.0, 0.0])
    stroke(p, sleeve, ar[:foot] * np.linspace(0.95, 0.45, foot) * smooth_noise1(rng, foot, 6, 0.85, 1.1),
           M["muscle"], 1.0, mode="base", lift=14.0, flat=0.9)
    vessel(p, rng, np.stack([ax[12:80] + 10, ay[12:80] + 12], 1), 2.8, 1.2, "vein", sink=0.4, record=False)

    for k in range(2):
        pts = wander(rng, -10 if k == 0 else p.w + 10, rng.uniform(g.oy + 40, g.fy - 70), 0.0 if k == 0 else math.pi,
                     rng.uniform(600, 900), turn=0.05, pull=0.0 if k == 0 else math.pi, ylim=(g.oy + 30, g.fy - 60))
        vessel(p, rng, pts, 2.8, 1.0, "artery" if k == 0 else "vein", under=bone | arch)

    # The swallowed door (by the path, near the end).
    dy = g.fy - 54
    place(p, sprite_door(), door_x - 20, dy - 28, lift=4.0)
    lips(p, door_x + 2, dy + 10, 16, rng, depth=8.0, thick=6.0)
    vessel(p, rng, wander(rng, door_x + 26, dy - 20, math.pi * 0.85, 46, turn=0.05), 1.8, 0.8, "vein", sink=0.0, record=False)


# ---------------------------------------------------------------- D4 the Valves
def paint_d4(p, g, rng):
    """Long soft folds along the tube between the valves; at each valve the
    back of its ring of muscle, a fat band with its fibres running round
    it, and the wall wrinkled in towards it like a drawn purse."""
    vx = [x - g.wx for x in g.valves]
    mid = g.fy - g.rh * 0.42

    wall(p, g, rng, "muscle", cush=(46, 8.0, 2.4, 0.62))
    # (the folds run along the tube; at each valve they're gathered into
    # the back of its ring of muscle)
    rings = np.zeros((p.h, p.w), bool)
    for x in vx:
        n = 40
        t = np.linspace(0, 1, n)
        bow = rng.uniform(6, 12)
        xs = x + bow * np.sin(np.pi * t) - bow * 0.5
        ys = g.oy - 20 + (g.rh + 40) * t
        rr = rng.uniform(13, 17) * smooth_noise1(rng, n, 10, 0.85, 1.15)
        pts = np.stack([xs, ys], 1)
        rings |= stroke(p, pts, rr, M["muscle"], 1.0, mode="base", lift=3.0, flat=0.9)
        # its fibres run round the tube: short bundles across the band
        for yk in np.arange(g.oy - 16, g.fy + 16, 5.5):
            xk = np.interp(yk, ys, xs)
            rk = np.interp(yk, ys, rr)
            fy = yk + rng.uniform(-1, 1)
            stroke(p, np.array([(xk - rk * 0.85, fy + 1.5), (xk, fy), (xk + rk * 0.85, fy + 1.5)]), 2.0, M["muscle"], 1.0,
                   mode="base", lift=3.0 + rk * 0.8)
    for k in range(3):
        pts = wander(rng, -10 if k % 2 == 0 else p.w + 10, rng.uniform(g.oy + 30, g.fy - 40), 0.0 if k % 2 == 0 else math.pi,
                     rng.uniform(500, 900), turn=0.05, pull=0.0 if k % 2 == 0 else math.pi, ylim=(g.oy + 20, g.fy - 40))
        vessel(p, rng, pts, 2.6, 1.0, "vein" if k != 1 else "artery", under=rings)
    # The swallowed ladder.
    lx, ly = g.fx(0.88), g.fy - 40
    place(p, sprite_ladder(), lx - 24, ly - 31, lift=4.0)
    lips(p, lx - 2, ly + 14, 18, rng, depth=8.0, thick=6.0)


# ---------------------------------------------------------------- D5 the Squeeze
def paint_d5(p, g, rng):
    """Rugae: fat soft folds running along the tube side by side, a fold
    now and then bridging across to the next."""
    wall(p, g, rng, "rugae", depth=0.1, cush=(40, 4.0, 1.8, 0.7))
    xs = np.arange(-20.0, p.w + 20.0, 3.0)
    lanes = []
    for k in range(5):
        y = g.oy + (k + 0.5) / 5 * g.rh
        ys = y + smooth_noise1(rng, len(xs), 40, -6.0, 6.0) + smooth_noise1(rng, len(xs), 9, -1.2, 1.2)
        rr = rng.uniform(6.0, 8.5) * smooth_noise1(rng, len(xs), 22, 0.55, 1.15)
        stroke(p, np.stack([xs, ys], 1), rr, M["rugae"], 0.95, mode="base", lift=1.0, flat=0.6)
        lanes.append(ys)
    for _ in range(int(p.w / 110)):            # bridges from one fold to the next
        k = int(rng.integers(0, len(lanes) - 1))
        i = int(rng.integers(0, len(xs) - 30))
        j = i + int(rng.integers(10, 24)) * (1 if rng.random() < 0.5 else 1)
        pts = np.array([(xs[i], lanes[k][i]), ((xs[i] + xs[j]) / 2 + rng.uniform(-4, 4), (lanes[k][i] + lanes[k + 1][j]) / 2),
                        (xs[j], lanes[k + 1][j])])
        stroke(p, pts, np.array([4.5, 3.4, 4.5]), M["rugae"], 0.95, mode="base", lift=1.0, flat=0.6)
    pts = wander(rng, -10, rng.uniform(g.oy + 15, g.fy - 15), 0.0, p.w + 40, turn=0.04, pull=0.0, ylim=(g.oy + 8, g.fy - 8))
    vessel(p, rng, pts, 2.0, 1.2, "vein", sink=0.5)
    # The crisps and the can.
    cx, cy = g.fx(0.7), g.fy - 22
    place(p, sprite_crisps(), cx - 13, cy - 10, lift=4.0)
    lips(p, cx, cy + 5, 13, rng, depth=5.0, thick=4.0, mat="rugae")


# ---------------------------------------------------------------- D6 the Warm Room
def paint_d6(p, g, rng):
    wall(p, g, rng, "mucosa", cush=(84, 15.0, 1.15, 0.85))
    trunks = [
        ("vein", (g.fx(0.05), g.oy - 20), 1.25, 11.0, 520),
        ("artery", (p.w + 10, g.oy + g.rh * 0.35), math.pi + 0.15, 9.0, 600),
        ("vein", (g.fx(0.8), g.fy + 18), -1.9, 8.0, 420),
        ("artery", (g.fx(0.42), g.oy - 20), 1.45, 10.0, 460),
    ]
    paths = []
    for kind, (x, y), ang, r, ln in trunks:
        pts = wander(rng, x, y, ang, ln, turn=0.05, ylim=(g.oy + 10, g.fy - 10))
        paths.append((kind, pts, r))
    tm = np.zeros((p.h, p.w), bool)
    for kind, pts, r in paths:
        tm |= vessel(p, rng, pts, r, 3.0, kind, sink=0.22, amp_cell=110.0, flat=0.55)
    for kind, pts, r in paths:                 # branches go under the trunks
        for _ in range(int(rng.integers(1, 3))):
            i = int(rng.integers(len(pts) // 5, len(pts) * 3 // 4))
            seg = pts[min(i + 1, len(pts) - 1)] - pts[i]
            ang = math.atan2(seg[1], seg[0]) + rng.choice([-1, 1]) * rng.uniform(0.45, 0.8)
            br = wander(rng, pts[i][0], pts[i][1], ang, rng.uniform(160, 280), turn=0.035, ylim=(g.oy + 6, g.fy - 6))
            rr = r * (1.0 - i / len(pts) * 0.6) * 0.62
            vessel(p, rng, br[3:], rr, 1.4, kind, sink=0.3, under=tm, flat=0.55)
    # Focal: the last gauge (the 37, a prop: scenes/props/gauge.gd) half sunk
    # in a swelling of the wall, the vessels gathering to it.
    gx, gy = g.gauge37[0] - g.wx, g.gauge37[1] - g.wy
    pillows(p, [(gx, gy + 6, 40, 30, 16.0, 0.7), (gx - 30, gy + 20, 24, 18, 10.0, 0.5), (gx + 32, gy + 16, 22, 18, 9.0, 0.5)],
            M["mucosa"])
    for ang in (-2.4, -1.4, -0.4):
        pts = wander(rng, gx + math.cos(ang) * 120, gy + math.sin(ang) * 90, ang + math.pi, 105, turn=0.03)
        vessel(p, rng, pts, 1.4, 3.4, "artery" if ang > -1.0 else "vein", sink=0.1, record=False)
    # The fuse box, going under.
    fx, fy = g.fx(0.62), g.fy - 60
    place(p, sprite_fusebox(), fx - 13, fy - 16, lift=5.0)
    lips(p, fx, fy + 8, 14, rng, depth=6.0, thick=6.0)
    vessel(p, rng, wander(rng, fx - 24, fy - 18, 0.55, 48, turn=0.04), 2.2, 1.0, "vein", sink=0.0, record=False)


PAINTERS = {"D1": paint_d1, "D2": paint_d2, "D3": paint_d3, "D4": paint_d4, "D5": paint_d5, "D6": paint_d6}


def paint(rid, g, rng):
    p = Paint(g.w, g.h)
    PAINTERS[rid](p, g, rng)
    return p
