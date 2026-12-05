"""Art pass 2, part 3: forms and light for zone 4's paintings.

Big forms first. Every shape is a height field in pixels:
  - tubes with a real rounded cross-section (ribs, rings, vessels, folds,
    muscle fibres): stroke()
  - soft domes (lobes, sagging mucosa): dome()
  - the back wall of a tube seen from inside: concave (its top faces down,
    away from the light; its bottom faces up into it)
one key light (upper left, in front) lights them, and each material
quantises the light into its own five bands:
  core shadow, shadow, mid, lit, highlight
plus reflected light (the shadow side's lower edge picks up the floor's
bounce, tinted bruise) and cast shadows (marched through the height field).
No noise on big surfaces: what breaks them up is placed shapes (medium) and
hand-placed highlights and wet lines (fine). The specular map does the
shine, so the painted highlight band is small.
numpy + Pillow only.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

LIGHT = np.array([-0.42, 0.62, 0.66], np.float32)          # upper left, in front (Y up)
LIGHT /= np.linalg.norm(LIGHT)
BOUNCE = np.array([0.55, -0.62, 0.45], np.float32)          # from below right (the floor's bounce)
BOUNCE /= np.linalg.norm(BOUNCE)
EDGES = [0.30, 0.52, 0.74, 0.93]                            # band thresholds on N.L


class Mat:
    """Five bands, darkest to lightest, the reflected light, how wet."""

    def __init__(self, name, core, shadow, mid, lit, hi, refl, spec):
        self.name = name
        self.bands = np.array([core, shadow, mid, lit, hi], np.float32)
        self.refl = np.array(refl, np.float32)
        self.spec = spec


# Texture values: zone 4's darkness multiplies them by ~0.34 on screen. Wine,
# maroon and bruise purple; bone is a dirty yellow; no bright pink here (that's
# THIN, for tissue stretched thin with light behind it).
MATS = [
    Mat("mucosa", (40, 10, 24), (66, 18, 34), (92, 26, 44), (118, 36, 54), (146, 52, 66), (70, 30, 62), 0.62),
    Mat("cartilage", (58, 24, 36), (82, 36, 46), (104, 50, 58), (124, 66, 70), (146, 86, 84), (76, 40, 66), 0.55),
    Mat("bone", (56, 40, 28), (84, 62, 40), (110, 86, 52), (134, 106, 62), (158, 130, 82), (84, 60, 60), 0.3),
    Mat("muscle", (46, 10, 22), (68, 16, 28), (90, 24, 36), (112, 34, 44), (134, 48, 54), (66, 24, 48), 0.42),
    Mat("rugae", (34, 8, 22), (58, 14, 32), (84, 22, 42), (110, 32, 52), (140, 50, 66), (64, 28, 64), 0.78),
    Mat("vein", (24, 12, 34), (34, 20, 48), (46, 28, 60), (60, 38, 74), (82, 58, 98), (44, 26, 62), 0.86),
    Mat("artery", (36, 6, 14), (54, 10, 20), (72, 16, 26), (90, 24, 34), (118, 44, 54), (58, 18, 40), 0.86),
    Mat("deep", (22, 6, 14), (38, 11, 24), (52, 16, 30), (64, 21, 36), (76, 27, 42), (42, 18, 42), 0.3),
    Mat("bruise", (28, 12, 32), (42, 20, 46), (56, 26, 58), (70, 34, 70), (88, 48, 84), (46, 28, 64), 0.4),
    Mat("nerve", (52, 36, 36), (70, 50, 48), (88, 66, 60), (106, 82, 72), (126, 100, 88), (66, 44, 56), 0.35),
    Mat("fat", (80, 58, 34), (110, 84, 46), (136, 108, 60), (156, 128, 74), (176, 150, 96), (100, 76, 70), 0.55),
    Mat("metal", (26, 28, 32), (48, 50, 54), (76, 78, 80), (108, 110, 110), (150, 150, 146), (60, 54, 62), 0.9),
    Mat("rubber", (10, 10, 12), (18, 18, 20), (26, 26, 28), (38, 38, 40), (60, 60, 62), (26, 22, 30), 0.5),
]
M = {m.name: i for i, m in enumerate(MATS)}
THIN = np.array([(132, 50, 64), (168, 82, 92), (196, 118, 120)], np.float32)   # thin + backlit


class Paint:
    """One room's painting in progress: a height field (px), a material per
    pixel, a few overrides (flat pixel art, thin backlit tissue)."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.hgt = np.zeros((h, w), np.float32)
        self.mat = np.zeros((h, w), np.int32)
        self.ao = np.zeros((h, w), np.float32)                 # extra darkening (crevices, sinking)
        self.over = np.zeros((h, w, 3), np.float32)            # flat colour overrides
        self.over_a = np.zeros((h, w), bool)
        self.over_spec = np.zeros((h, w), np.float32)
        self.thin = np.zeros((h, w), np.float32)               # 0..1 thin, lit from behind
        self.spec_add = np.zeros((h, w), np.float32)
        self.wet = np.zeros((h, w), bool)                      # 1 px wet lines (hand-placed)
        self.vessels = []                                      # [{"kind", "pts": [(x, y, r)]}]
        self.late = np.zeros((h, w), bool)                     # drawn over the copied tiles too
        self.base = np.zeros((h, w), np.float32)               # the wall alone (things sit on it)
        self.yy, self.xx = np.mgrid[0:h, 0:w].astype(np.float32)

    def set_base(self):
        self.base = self.hgt.copy()


# ---------------------------------------------------------------- shapes
def _seg_geom(xx, yy, x0, y0, x1, y1):
    dx, dy = x1 - x0, y1 - y0
    ll = dx * dx + dy * dy
    u = np.clip(((xx - x0) * dx + (yy - y0) * dy) / max(ll, 1e-6), 0.0, 1.0)
    px, py = x0 + u * dx, y0 + u * dy
    return u, np.hypot(xx - px, yy - py), math.sqrt(ll)


def stroke(p, pts, radii, mat, amps=1.0, mode="max", lift=0.0, flat=1.0, min_show=0.6, sink_ao=0.0):
    """A tube along pts (a polyline) with a radius and a height scale (amps)
    per point. Its cross-section is round (flat < 1 squashes it):
      mode "base": it sits on the wall (p.base + lift + profile) and shows
                   where it's higher than what's there (ribs cover fibres)
      mode "max":  the same on a flat lift
      mode "add":  it lies on whatever's under it (vessels over ribs)
    Where amps fall under ~0.15 it has sunk into the tissue: only a faint
    darker trace (sink_ao) is left. Returns the mask it took."""
    pts = np.asarray(pts, np.float32)
    n = len(pts)
    radii = np.broadcast_to(np.asarray(radii, np.float32), (n,))
    amps = np.broadcast_to(np.asarray(amps, np.float32), (n,))
    if n < 2:
        return np.zeros((p.h, p.w), bool)
    rm = float(radii.max()) + 2.0
    bx0 = int(max(0, math.floor(pts[:, 0].min() - rm)))
    bx1 = int(min(p.w, math.ceil(pts[:, 0].max() + rm) + 1))
    by0 = int(max(0, math.floor(pts[:, 1].min() - rm)))
    by1 = int(min(p.h, math.ceil(pts[:, 1].max() + rm) + 1))
    took = np.zeros((p.h, p.w), bool)
    if bx1 <= bx0 or by1 <= by0:
        return took
    # The whole tube's profile first (max over its segments: no notches at
    # the joins), then onto the painting once.
    B = (slice(by0, by1), slice(bx0, bx1))
    prof_t = np.zeros((by1 - by0, bx1 - bx0), np.float32)
    sunk_t = np.zeros_like(prof_t)
    for i in range(n - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        r0, r1 = float(radii[i]), float(radii[i + 1])
        a0, a1 = float(amps[i]), float(amps[i + 1])
        rs = max(r0, r1) + 1.0
        sx0 = int(max(bx0, math.floor(min(x0, x1) - rs)))
        sx1 = int(min(bx1, math.ceil(max(x0, x1) + rs) + 1))
        sy0 = int(max(by0, math.floor(min(y0, y1) - rs)))
        sy1 = int(min(by1, math.ceil(max(y0, y1) + rs) + 1))
        if sx1 <= sx0 or sy1 <= sy0:
            continue
        ls = (slice(sy0 - by0, sy1 - by0), slice(sx0 - bx0, sx1 - bx0))
        xx = p.xx[sy0:sy1, sx0:sx1] + 0.5
        yy = p.yy[sy0:sy1, sx0:sx1] + 0.5
        u, d, _ = _seg_geom(xx, yy, x0, y0, x1, y1)
        r = r0 + (r1 - r0) * u
        a = a0 + (a1 - a0) * u
        inside = d < r
        prof = np.sqrt(np.clip(1.0 - (d / np.maximum(r, 1e-3)) ** 2, 0.0, 1.0)) * r * flat
        shown = inside & (a > 0.15)
        prof_t[ls] = np.maximum(prof_t[ls], np.where(shown, prof * a, 0.0))
        sunk = inside & (a <= 0.15) & (a > 0.02)
        sunk_t[ls] = np.maximum(sunk_t[ls], np.where(sunk, 1.0 - d / np.maximum(r, 1e-3), 0.0))
    if mode == "add":
        take = prof_t > min_show * 0.5
        p.hgt[B] = np.where(take, p.hgt[B] + prof_t, p.hgt[B])
    else:
        cand = (p.base[B] if mode == "base" else 0.0) + lift + prof_t
        take = (prof_t > 0.05) & (cand > p.hgt[B])
        p.hgt[B] = np.where(take, cand, p.hgt[B])
    p.mat[B] = np.where(take, mat, p.mat[B])
    p.over_a[B] &= ~take
    took[B] = take
    if sink_ao > 0:
        p.ao[B] = np.where((sunk_t > 0) & ~take, np.maximum(p.ao[B], sink_ao * sunk_t), p.ao[B])
    return took


def dome(p, cx, cy, rx, ry, height, mat=None, sag=0.0, mode="max", angle=0.0, soft=False):
    """A dome (a lobe, a bulge of mucosa). sag > 0 drops its fullest part
    towards its bottom (it hangs). soft: a bell, no edge (a swelling of the
    wall), not a round-edged lump."""
    r = max(rx, ry) * 1.2 + 2
    bx0, bx1 = int(max(0, cx - r)), int(min(p.w, cx + r + 1))
    by0, by1 = int(max(0, cy - r)), int(min(p.h, cy + r + 1))
    if bx1 <= bx0 or by1 <= by0:
        return np.zeros((p.h, p.w), bool)
    sl = (slice(by0, by1), slice(bx0, bx1))
    xx, yy = p.xx[sl] + 0.5 - cx, p.yy[sl] + 0.5 - cy
    ca, sa = math.cos(angle), math.sin(angle)
    u, v = xx * ca + yy * sa, -xx * sa + yy * ca
    v = v - sag * ry * (1.0 - (u / rx) ** 2).clip(0, 1) * 0.35
    q = (u / rx) ** 2 + (v / ry) ** 2
    prof = (np.clip(1.0 - q, 0, 1) ** 2 if soft else np.sqrt(np.clip(1.0 - q, 0, 1))) * height
    inside = q < 1.0
    took = np.zeros((p.h, p.w), bool)
    if mode == "add":
        p.hgt[sl] = p.hgt[sl] + prof
        take = inside & (prof > 0.8)
    else:
        take = inside & (prof > p.hgt[sl])
        p.hgt[sl] = np.where(take, prof, p.hgt[sl])
    if mat is not None:
        p.mat[sl] = np.where(take, mat, p.mat[sl])
    p.over_a[sl] &= ~take
    took[sl] = take
    return took


def cushions(p, rng, spacing, height, sx=1.0, sy=1.0, jitter=0.4, sag=0.7, hvar=(0.6, 1.2), mat=None,
             bruised=0.12):
    """Big forms: the wall packed with soft lobes, round masses on a
    jittered grid, overlapping (where two meet there's a curved crease).
    sx, sy stretch them; sag drops each one's fullest part (it hangs).
    About `bruised` of them are bruise purple, the whole lobe."""
    items, mats = [], []
    rows = np.arange(-spacing * sy, p.h + spacing * sy * 2, spacing * sy * 0.8)
    for j, y in enumerate(rows):
        off = (j % 2) * 0.5 * spacing * sx
        for x in np.arange(-spacing * sx + off, p.w + spacing * sx * 2, spacing * sx):
            k = rng.uniform(0.6, 1.4)
            items.append((x + rng.uniform(-jitter, jitter) * spacing * sx,
                          y + rng.uniform(-jitter, jitter) * spacing * sy,
                          spacing * sx * 0.68 * k, spacing * sy * 0.62 * k,
                          height * rng.uniform(*hvar), sag * rng.uniform(0.5, 1.2)))
            mats.append(M["bruise"] if rng.random() < bruised else mat)
    return pillows(p, items, None, mats)


def pillows(p, items, mat=None, mats=None):
    """Round masses side by side (cx, cy, rx, ry, height, sag[, angle]):
    where two meet, the higher wins and there's a crease. Added to the
    height field. mat: all of them; mats: one each (None: leave it)."""
    acc = np.zeros((p.h, p.w), np.float32)
    who = np.full((p.h, p.w), -1, np.int32)
    for k, it in enumerate(items):
        cx, cy, rx, ry, hh, sag = it[:6]
        ang = it[6] if len(it) > 6 else 0.0
        r = max(rx, ry) * 1.3 + 2
        bx0, bx1 = int(max(0, cx - r)), int(min(p.w, cx + r + 1))
        by0, by1 = int(max(0, cy - r)), int(min(p.h, cy + r + 1))
        if bx1 <= bx0 or by1 <= by0:
            continue
        sl = (slice(by0, by1), slice(bx0, bx1))
        dx = p.xx[sl] + 0.5 - cx
        dy = p.yy[sl] + 0.5 - cy
        ca, sa = math.cos(ang), math.sin(ang)
        u = (dx * ca + dy * sa) / rx
        v = (-dx * sa + dy * ca) / ry
        v = v - sag * 0.35 * np.clip(1.0 - u * u, 0, 1)
        q = u * u + v * v
        prof = np.sqrt(np.clip(1.0 - q, 0, 1)) * hh
        win = prof > acc[sl]
        acc[sl] = np.where(win, prof, acc[sl])
        who[sl] = np.where(win & (prof > 0.3), k, who[sl])
    p.hgt += acc
    if mat is not None:
        p.mat[acc > 0.5] = mat
    if mats is not None:
        for k, m in enumerate(mats):
            if m is not None:
                p.mat[who == k] = m
    return acc


def wander(rng, x, y, ang, length, step=3.0, turn=0.08, pull=None, ylim=None):
    """A path that wanders: (x, y) points every `step` px. pull: an angle it
    keeps coming back to; ylim: (top, bottom) it turns away from."""
    pts = [(x, y)]
    da = 0.0
    for _ in range(int(length / step)):
        da = da * 0.85 + rng.normal(0, turn)
        ang += da
        if pull is not None:
            ang += (pull - ang) * 0.04
        if ylim is not None:
            s = math.sin(ang)
            if y < ylim[0] and s < 0.25:
                ang += 0.12 if math.cos(ang) > 0 else -0.12
            elif y > ylim[1] and s > -0.25:
                ang -= 0.12 if math.cos(ang) > 0 else -0.12
        x += math.cos(ang) * step
        y += math.sin(ang) * step
        pts.append((x, y))
    return np.array(pts, np.float32)


def smooth_noise1(rng, n, cell, lo=0.0, hi=1.0):
    """1D value noise (cosine-interpolated): n samples, a new value every `cell`."""
    k = int(n / cell) + 3
    v = rng.uniform(lo, hi, k)
    t = np.arange(n) / cell
    i = t.astype(int)
    f = t - i
    f = (1 - np.cos(f * math.pi)) * 0.5
    return v[i] * (1 - f) + v[i + 1] * f


# ---------------------------------------------------------------- light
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


def blur(a, r):
    a = a.astype(np.float32)
    for _ in range(3):
        a = box1d(box1d(a, r, 0), r, 1)
    return a


def normals(h):
    """Unit normals (Y up) of a height field in px."""
    p = np.pad(h, 1, mode="edge")
    nx = -(p[1:-1, 2:] - p[1:-1, :-2]) * 0.5
    ny = (p[2:, 1:-1] - p[:-2, 1:-1]) * 0.5
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    return np.dstack([nx / ln, ny / ln, 1.0 / ln])


def cast_shadow(h, steps=40):
    """Pixels the height field shadows from the key light (marched towards
    it a pixel at a time)."""
    lx, ly, lz = LIGHT
    d2 = np.array([lx, -ly], np.float32)
    d2 /= np.linalg.norm(d2)
    slope = lz / math.hypot(lx, ly) * 1.4
    H, W = h.shape
    out = np.zeros((H, W), bool)
    for t in range(2, steps + 1):
        ox, oy = int(round(d2[0] * t)), int(round(d2[1] * t))
        src = np.full((H, W), -1e9, np.float32)
        ys, xs = slice(max(0, -oy), min(H, H - oy)), slice(max(0, -ox), min(W, W - ox))
        yd, xd = slice(max(0, oy), min(H, H + oy)), slice(max(0, ox), min(W, W + ox))
        src[ys, xs] = h[yd, xd]
        out |= src > h + t * slope + 1.0
    return out


def clean(a, passes=2):
    """No lone pixels: one that differs from all four neighbours takes theirs."""
    a = a.copy()
    for _ in range(passes):
        p = np.pad(a, 1, mode="edge")
        up, dn, lf, rt = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
        lone = (a != up) & (a != dn) & (a != lf) & (a != rt)
        cand = np.where(up == dn, up, np.where(lf == rt, lf, np.where(up == lf, up, dn)))
        a = np.where(lone, cand, a)
    return a


def render(p, cavity=0.06, shadow_steps=40, gain=1.0):
    """Light the painting. -> rgb (float), spec (0..1), normals (unit, Y up).
    gain: how much brighter than the palette it's painted (zone 4's dark
    multiplies it by ~0.34 on screen)."""
    h = p.hgt
    n = normals(h)
    d = n[..., 0] * LIGHT[0] + n[..., 1] * LIGHT[1] + n[..., 2] * LIGHT[2]
    # (Reflected light is a local thing: the underside of a form, so it's
    # judged on the forms alone, not the room's big curve.)
    nl = normals(h - blur(h, 10))
    b = nl[..., 0] * BOUNCE[0] + nl[..., 1] * BOUNCE[1] + nl[..., 2] * BOUNCE[2]
    cav = np.clip(blur(h, 3) - h, 0, None) * cavity            # crevices go dark
    v = d - cav - p.ao
    idx = np.digitize(v, EDGES)
    cast = cast_shadow(h, shadow_steps)
    idx = np.where(cast, np.minimum(idx, 1), idx)
    # Reflected light: the underside of a form, in shadow, facing the floor.
    steep = np.hypot(n[..., 0], n[..., 1]) > 0.55
    refl = (idx <= 1) & (b > 0.45) & steep & ~cast & (cav < 0.15)
    key = idx + 8 * p.mat + np.where(refl, 1000, 0)
    key = clean(key, 2)
    idx, mat, refl = key % 8, (key % 1000) // 8, key >= 1000
    rgb = np.zeros((p.h, p.w, 3), np.float32)
    spec = np.zeros((p.h, p.w), np.float32)
    for k, m in enumerate(MATS):
        sel = mat == k
        if not sel.any():
            continue
        rgb[sel] = m.bands[np.clip(idx[sel], 0, 4)]
        rr = sel & refl
        rgb[rr] = m.refl
        spec[sel] = m.spec * (0.55 + 0.15 * idx[sel])
    # Thin tissue with light behind it: the only bright pink.
    t = p.thin
    tb = np.digitize(t, [0.35, 0.6, 0.85])
    for k in (1, 2, 3):
        sel = tb == k
        rgb[sel] = rgb[sel] * 0.35 + THIN[k - 1] * 0.65
    # Hand-placed wet lines.
    rgb[p.wet] = rgb[p.wet] * 0.45 + np.array((168, 128, 140), np.float32) * 0.55
    spec[p.wet] = 1.0
    spec = np.clip(spec + p.spec_add - np.clip(cav, 0, 0.5), 0, 1)
    rgb = np.clip(rgb * gain, 0, 255)
    rgb[p.over_a] = p.over[p.over_a]
    spec[p.over_a] = p.over_spec[p.over_a]
    return rgb, spec, n


# ---------------------------------------------------------------- vessels
def vessel(p, rng, pts, r0, r1, kind, sink=0.35, hi_side=-1, record=True, amp_cell=60.0, under=None, flat=0.6):
    """A tapered vessel, laid over what's under it, sinking under the tissue
    and surfacing again along its length (where the noise dips under `sink`,
    and wherever it crosses `under`: it goes beneath that). A 1 px wet line
    on one side only (the light's side: hi_side -1 = up)."""
    pts = np.asarray(pts, np.float32)
    n = len(pts)
    t = np.linspace(0, 1, n)
    radii = r0 + (r1 - r0) * t ** 0.8
    seg = np.hypot(*(np.diff(pts, axis=0)).T)
    along = np.concatenate([[0], np.cumsum(seg)])
    amp = smooth_noise1(rng, int(along[-1]) + 2, amp_cell)[along.astype(int)]
    amps = np.clip((amp - sink) / 0.25, 0, 1) * 0.9 + 0.1
    amps[: max(1, n // 12)] = np.maximum(amps[: max(1, n // 12)], 0.6)
    amps = np.where(amp < sink - 0.05, 0.05, amps)
    if under is not None:
        xi = np.clip(pts[:, 0].astype(int), 0, p.w - 1)
        yi = np.clip(pts[:, 1].astype(int), 0, p.h - 1)
        hid = under[yi, xi]
        # (a pixel or two either side too, so it dives in, not stops at the edge)
        hid = hid | np.roll(hid, 1) | np.roll(hid, -1)
        amps = np.where(hid, 0.05, amps)
    took = stroke(p, pts, radii, M[kind], amps, mode="add", sink_ao=0.12, flat=flat)
    # The wet line: one unbroken pixel line, offset to the lit side, only
    # where the vessel's showing and fat enough to carry one.
    im = Image.new("L", (p.w, p.h), 0)
    dr = ImageDraw.Draw(im)
    run = []
    for i in range(n):
        ok = i < n - 1 and amps[i] >= 0.5 and radii[i] >= 2.0
        if ok:
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            dx, dy = x1 - x0, y1 - y0
            ln = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / ln, dx / ln
            # (the lit side: up and to the left)
            if nx * -0.56 + ny * -0.83 < 0:
                nx, ny = -nx, -ny
            off = radii[i] * 0.62
            run.append((float(x0 + nx * off), float(y0 + ny * off)))
        elif len(run) > 1:
            dr.line(run, fill=255, width=1)
            run = []
        else:
            run = []
    p.wet |= (np.asarray(im) > 0) & took
    if record:
        p.vessels.append({"kind": kind, "pts": [(float(x), float(y), float(r)) for (x, y), r, a in zip(pts, radii, amps) if a > 0.3]})
    return took


# ---------------------------------------------------------------- pixel art (swallowed things)
class Sprite:
    """A little hand-drawn object: RGBA, a height (px) and a specular map."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.hgt = Image.new("L", (w, h), 0)
        self.dh = ImageDraw.Draw(self.hgt)
        self.sp = Image.new("L", (w, h), 0)
        self.ds = ImageDraw.Draw(self.sp)

    def poly(self, pts, col, height=4, spec=0.2):
        pts = [tuple(map(float, q)) for q in pts]
        self.d.polygon(pts, fill=tuple(col) + (255,))
        self.dh.polygon(pts, fill=int(height * 16))
        self.ds.polygon(pts, fill=int(spec * 255))

    def line(self, pts, col, width=1, height=None, spec=None):
        pts = [tuple(map(float, q)) for q in pts]
        self.d.line(pts, fill=tuple(col) + (255,), width=width)
        if height is not None:
            self.dh.line(pts, fill=int(height * 16), width=width)
        if spec is not None:
            self.ds.line(pts, fill=int(spec * 255), width=width)

    def px(self, x, y, col, spec=None):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((int(x), int(y)), tuple(col) + (255,))
            if spec is not None:
                self.sp.putpixel((int(x), int(y)), int(spec * 255))

    def ellipse(self, box, col, height=4, spec=0.2):
        self.d.ellipse(box, fill=tuple(col) + (255,))
        self.dh.ellipse(box, fill=int(height * 16))
        self.ds.ellipse(box, fill=int(spec * 255))

    def arrays(self):
        a = np.asarray(self.im, np.float32)
        return a[..., :3], a[..., 3] > 127, np.asarray(self.hgt, np.float32) / 16.0, np.asarray(self.sp, np.float32) / 255.0


def rot(pts, cx, cy, deg):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def place(p, spr, x, y, lift=6.0):
    """Put a sprite in the painting at (x, y) (its top-left): its pixels as
    flat colour, its height on top of the wall's."""
    rgb, a, hgt, sp = spr.arrays()
    x, y = int(x), int(y)
    ys, xs = slice(max(0, y), min(p.h, y + spr.h)), slice(max(0, x), min(p.w, x + spr.w))
    ly, lx = slice(ys.start - y, ys.stop - y), slice(xs.start - x, xs.stop - x)
    m = a[ly, lx]
    p.over[ys, xs] = np.where(m[..., None], rgb[ly, lx], p.over[ys, xs])
    p.over_a[ys, xs] |= m
    p.over_spec[ys, xs] = np.where(m, sp[ly, lx], p.over_spec[ys, xs])
    p.hgt[ys, xs] = np.where(m, np.maximum(p.hgt[ys, xs], lift) + hgt[ly, lx], p.hgt[ys, xs])
    return m


def lips(p, cx, cy, half_w, rng, depth=10.0, thick=6.0, mat="mucosa", n=None):
    """Tissue grown up over the lower part of something sinking into the wall:
    a rolled lip, ragged, swallowing everything under its edge. Clears the
    sprite's pixels it covers."""
    n = n or max(6, int(half_w / 2))
    xs = np.linspace(cx - half_w - thick, cx + half_w + thick, n)
    edge = cy + rng.normal(0, 1.2, n).cumsum() * 0.4 - depth * np.sin(np.linspace(0.15, math.pi - 0.15, n)) * 0.35
    pts = np.stack([xs, edge], 1)
    radii = thick * (0.7 + 0.3 * np.sin(np.linspace(0, math.pi, n)))
    took = stroke(p, pts, radii, M[mat], 1.0, mode="max", lift=float(p.hgt[int(np.clip(cy, 0, p.h - 1)), int(np.clip(cx, 0, p.w - 1))]))
    below = np.zeros_like(took)
    for x, e in zip(xs.astype(int), edge):
        if 0 <= x < p.w:
            below[int(max(0, e)):, max(0, x - 2):min(p.w, x + 3)] = True
    below &= p.yy < cy + depth + 30
    covered = (took | below) & p.over_a
    # Under the lip: the swallowed part is gone (tissue over it).
    p.over_a &= ~covered
    p.mat = np.where(covered, M[mat], p.mat)
    p.hgt = np.where(covered & ~took, p.hgt - 1.0, p.hgt)
    return took
