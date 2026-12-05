"""Art pass 2, part 4: the ending's drawings, at native resolution.

1 texel = 1 screen pixel. Each shot is its own drawing at its own framing
(legs, body, face, badge), not one picture zoomed.

A drawing is a height field (px of relief), a material per pixel and a few
hand-placed pixels. Unlike zone 4's walls the light is NOT baked in: the
ending is lit by the torch alone at runtime, through the normal map, in 3-4
flat bands (the light() shader in warm_ending.gd). So the albedo is flat
per material, with a darker tone in the creases and folds (cavity) and the
details placed by hand; the normal map carries the forms.
numpy + Pillow only.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

import flesh_forms as ff


class EMat:
    """Albedo: creases (dark), base, edges catching (light); how wet."""

    def __init__(self, name, dark, base, light, spec):
        self.name = name
        self.tones = np.array([dark, base, light], np.float32)
        self.spec = spec


# Albedo values, lit at runtime by a cold white torch (the beam's bands go
# up to ~1.2x) over a near-black ambient.
EMATS = [
    EMat("none", (0, 0, 0), (0, 0, 0), (0, 0, 0), 0.0),
    EMat("tissue", (62, 16, 30), (100, 30, 46), (128, 46, 60), 0.7),        # the wall's
    EMat("deep", (36, 10, 20), (60, 18, 32), (80, 26, 40), 0.5),
    EMat("membrane", (120, 52, 62), (160, 84, 92), (188, 118, 120), 0.95),   # thin: the only pink
    EMat("muscle", (78, 14, 22), (124, 28, 34), (156, 50, 52), 0.75),
    EMat("bone", (132, 110, 80), (190, 170, 132), (218, 204, 170), 0.35),
    EMat("oldbone", (90, 70, 46), (128, 104, 68), (156, 130, 88), 0.3),      # the wall's ribs
    EMat("fat", (150, 120, 62), (194, 162, 94), (214, 188, 122), 0.6),
    EMat("vein", (36, 24, 56), (56, 40, 82), (78, 60, 108), 0.9),
    EMat("artery", (64, 10, 20), (98, 20, 32), (126, 36, 46), 0.9),
    EMat("blood", (46, 2, 8), (88, 6, 14), (122, 14, 22), 1.0),
    EMat("skin", (112, 82, 74), (164, 128, 112), (190, 160, 144), 0.35),
    EMat("skin_raw", (104, 52, 54), (146, 80, 78), (170, 106, 100), 0.6),   # scraped, bruised
    EMat("bruise", (60, 40, 62), (88, 62, 88), (110, 84, 106), 0.4),
    EMat("lip", (98, 48, 52), (134, 72, 74), (156, 96, 94), 0.7),
    EMat("hair", (18, 14, 12), (36, 28, 24), (58, 46, 38), 0.45),
    EMat("polo", (30, 42, 48), (52, 74, 82), (74, 98, 106), 0.15),           # the shop's work polo
    EMat("trouser", (22, 23, 28), (40, 42, 50), (58, 62, 70), 0.15),
    EMat("boot", (10, 10, 10), (24, 22, 22), (46, 44, 42), 0.5),
    EMat("metal", (36, 38, 42), (86, 90, 96), (148, 152, 158), 0.95),
    EMat("rubber", (12, 12, 14), (24, 24, 26), (40, 40, 42), 0.4),
    EMat("card", (164, 164, 152), (212, 212, 198), (232, 232, 220), 0.6),
    EMat("eye", (150, 132, 118), (204, 192, 176), (222, 214, 200), 1.0),
    EMat("teeth", (150, 136, 100), (196, 182, 146), (214, 204, 172), 0.8),
    EMat("mouth", (22, 4, 6), (40, 8, 12), (58, 14, 18), 0.9),
    EMat("nail", (130, 104, 96), (176, 146, 134), (196, 170, 158), 0.5),
]
E = {m.name: i for i, m in enumerate(EMATS)}


class Layer:
    """A drawing in progress (opaque, or a sprite with alpha)."""

    def __init__(self, w, h, opaque=True):
        self.p = ff.Paint(w, h)
        self.w, self.h = w, h
        self.alpha = np.full((h, w), opaque, bool)
        self.over = np.zeros((h, w, 3), np.float32)       # hand-placed pixels
        self.over_a = np.zeros((h, w), bool)
        self.over_spec = np.full((h, w), -1.0, np.float32)
        self.tone = np.full((h, w), -1, np.int32)         # forced tone (0 dark, 1 base, 2 light), -1 auto
        self.spec_mul = np.ones((h, w), np.float32)

    @property
    def hgt(self):
        return self.p.hgt

    @property
    def mat(self):
        return self.p.mat

    @property
    def yy(self):
        return self.p.yy

    @property
    def xx(self):
        return self.p.xx

    def put(self, mask, col, spec=None):
        self.over[mask] = col
        self.over_a |= mask
        if spec is not None:
            self.over_spec[mask] = spec

    def px(self, x, y, col, spec=None):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.over[int(y), int(x)] = col
            self.over_a[int(y), int(x)] = True
            if spec is not None:
                self.over_spec[int(y), int(x)] = spec


# ---------------------------------------------------------------- masks
def poly_mask(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([tuple(map(float, q)) for q in pts], fill=255)
    return np.asarray(im) > 127


def lines_mask(w, h, pts, width):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).line([tuple(map(float, q)) for q in pts], fill=255, width=int(width), joint="curve")
    return np.asarray(im) > 127


def ell_mask(L, cx, cy, rx, ry, angle=0.0):
    dx, dy = L.xx + 0.5 - cx, L.yy + 0.5 - cy
    ca, sa = math.cos(angle), math.sin(angle)
    u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
    return u * u + v * v < 1.0


def bez(p0, p1, p2, p3, n=24):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = (np.asarray(q, np.float32) for q in (p0, p1, p2, p3))
    return ((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + (t ** 3) * p3


def rotp(pts, cx, cy, deg):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    pts = np.asarray(pts, np.float32)
    x, y = pts[:, 0] - cx, pts[:, 1] - cy
    return np.stack([cx + x * ca - y * sa, cy + x * sa + y * ca], 1)


# ---------------------------------------------------------------- forms
def blob_pts(r, cx, cy, rx, ry, angle=0.0, rough=0.22, n=28):
    """A ragged round outline (an overgrowth's edge)."""
    a = np.linspace(0, math.tau, n, endpoint=False)
    k = 1.0 + ff.smooth_noise1(r, n + 4, 3.0, -rough, rough)[:n]
    u, v = np.cos(a) * rx * k, np.sin(a) * ry * k
    ca, sa = math.cos(angle), math.sin(angle)
    return np.stack([cx + u * ca - v * sa, cy + u * sa + v * ca], 1)


def rim_ring(mask, width=1):
    """The outermost `width` px of a mask."""
    m = mask.astype(np.float32)
    inner = ff.blur(m, width) > 0.999
    return mask & ~inner


def slab(L, mask, mat, height, edge=4.0, lift=0.0, mode="max", sag=0.0):
    """A shape with a rounded edge: flat-topped in the middle, rolling off
    over `edge` px at its rim. mode "max" (shows where higher), "over"
    (always on top: lift + profile, whatever's under), "add"."""
    m = mask.astype(np.float32)
    r = max(1, int(round(edge * 0.6)))
    b = ff.blur(m, r)
    prof = np.sqrt(np.clip((b - 0.5) * 2.0, 0.0, 1.0)) * height
    if sag:
        ys = np.where(mask.any(1))[0]
        if len(ys):
            t = np.clip((L.yy - ys[0]) / max(1, ys[-1] - ys[0]), 0, 1)
            prof = prof * (1.0 - sag + sag * np.sin(t * math.pi) ** 0.5)
    cand = lift + prof
    if mode == "add":
        take = mask & (prof > 0.05)
        L.p.hgt[take] += prof[take]
    elif mode == "over":
        take = mask
        L.p.hgt[take] = cand[take]
    else:
        take = mask & (cand > L.p.hgt)
        L.p.hgt[take] = cand[take]
    L.p.mat[take] = mat
    L.over_a &= ~take
    return take


def tube(L, pts, radii, mat, amps=1.0, mode="max", lift=0.0, flat=1.0):
    return ff.stroke(L.p, pts, radii, mat, amps, mode=mode, lift=lift, flat=flat, min_show=0.3)


def dome(L, cx, cy, rx, ry, h, mat, angle=0.0, sag=0.0, mode="max", lift=0.0):
    """A round lump (mode "over": on top of whatever's there, lifted)."""
    m = ell_mask(L, cx, cy, rx, ry, angle)
    dx, dy = L.xx + 0.5 - cx, L.yy + 0.5 - cy
    ca, sa = math.cos(angle), math.sin(angle)
    u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
    v = v - sag * 0.35 * np.clip(1.0 - u * u, 0, 1)
    q = u * u + v * v
    prof = np.sqrt(np.clip(1.0 - q, 0, 1)) * h
    m = q < 1.0
    if mode == "over":
        take = m
        L.p.hgt[take] = np.maximum(L.p.hgt[take], lift) + prof[take]
    elif mode == "add":
        take = m & (prof > 0.3)
        L.p.hgt[take] += prof[take]
    else:
        cand = lift + prof
        take = m & (cand > L.p.hgt)
        L.p.hgt[take] = cand[take]
    if mat is not None:
        L.p.mat[take] = mat
    L.over_a &= ~take
    return take


def fold(L, pts, depth, width, mat=None):
    """A crease pressed into the surface (cloth folds, skin creases)."""
    pts = np.asarray(pts, np.float32)
    m = np.zeros((L.h, L.w), np.float32)
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        dx, dy = x1 - x0, y1 - y0
        ll = dx * dx + dy * dy
        u = np.clip(((L.xx + 0.5 - x0) * dx + (L.yy + 0.5 - y0) * dy) / max(ll, 1e-6), 0, 1)
        d = np.hypot(L.xx + 0.5 - (x0 + u * dx), L.yy + 0.5 - (y0 + u * dy))
        # (tapered at both ends of the whole crease)
        tt = (i + u) / max(1, len(pts) - 1)
        taper = np.clip(np.sin(np.clip(tt, 0, 1) * math.pi), 0, 1) ** 0.6
        m = np.maximum(m, np.clip(1.0 - d / width, 0, 1) * taper)
    L.p.hgt -= m * depth
    if mat is not None:
        L.p.mat[m > 0.3] = mat
    return m > 0.3


# ---------------------------------------------------------------- render
def albedo(L, cav_r=3, cav=(0.7, 2.2), rim=None, clean=True, soft=("tissue", "deep")):
    """-> rgb (float), normals encoded 0..1 (Y up), spec 0..1, alpha (bool).
    Flat per material: creases go to the dark tone (and deeper ones darker
    still), the rest is the base; `rim` (px): ridges standing that far above
    their surroundings take the light tone (the edge of a fold catching)."""
    h = L.p.hgt
    c = ff.blur(h, cav_r) - h
    # (the wall's own lobes only darken in their deepest creases: no paving)
    k = np.ones((L.h, L.w), np.float32)
    for nm in soft:
        k[L.p.mat == E[nm]] = 2.2
    tone = np.ones((L.h, L.w), np.int32)
    tone[c > cav[0] * k] = 0
    deep = c > cav[1] * k
    if rim is not None:
        tone[(h - ff.blur(h, cav_r + 1)) > rim] = 2
    tone = np.where(L.tone >= 0, L.tone, tone)
    key = tone + 4 * L.p.mat
    if clean:
        key = ff.clean(key, 2)
    tone, mat = key % 4, key // 4
    rgb = np.zeros((L.h, L.w, 3), np.float32)
    spec = np.zeros((L.h, L.w), np.float32)
    for k, m in enumerate(EMATS):
        sel = mat == k
        if not sel.any():
            continue
        rgb[sel] = m.tones[np.clip(tone[sel], 0, 2)]
        spec[sel] = m.spec
    rgb[deep] *= 0.72
    spec[deep] *= 0.6
    rgb[L.over_a] = L.over[L.over_a]
    has = L.over_spec >= 0
    spec[has] = L.over_spec[has]
    spec *= L.spec_mul
    n = ff.normals(h)
    return rgb, n * 0.5 + 0.5, np.clip(spec, 0, 1), L.alpha.copy()


# ---------------------------------------------------------------- writing
OUT = None
RES_DIR = "res://art/ending/"


def write(name, rgb, nrm01, spec, alpha, shininess=0.6, spec_color=(1.0, 0.96, 0.94)):
    """name.png / _n / _s / .tres (a CanvasTexture)."""
    os.makedirs(OUT, exist_ok=True)
    h, w = spec.shape
    a8 = np.where(alpha, 255, 0).astype(np.uint8)
    rgb8 = np.clip(rgb, 0, 255).astype(np.uint8)
    rgb8[~alpha] = 0
    Image.fromarray(np.dstack([rgb8, a8]), "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)
    n8 = np.clip(nrm01 * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([n8, a8]), "RGBA").save(os.path.join(OUT, name + "_n.png"), optimize=True)
    s = np.clip(spec, 0, 1)
    s8 = (np.round(s * 8) / 8 * 255).astype(np.uint8)
    sh = np.minimum((np.clip(0.5 + s * 0.5, 0, 1) * 255).astype(np.uint8), a8)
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
                'specular_shininess = %.2f\n'
                'texture_filter = 1\n' % (res, res, res, spec_color[0], spec_color[1], spec_color[2], shininess))
    print("wrote art/ending/%s %dx%d" % (name, w, h))


def write_layer(name, L, **kw):
    rgb, n, s, a = albedo(L, **{k: v for k, v in kw.items() if k in ("cav_r", "cav", "rim", "clean")})
    write(name, rgb, n, s, a, **{k: v for k, v in kw.items() if k in ("shininess", "spec_color")})
    return rgb, n, s, a


def write_sheet(name, frames, shininess=0.6, spec_color=(1.0, 0.96, 0.94)):
    """frames: [(rgb, n, s, a)] side by side."""
    rgb = np.concatenate([f[0] for f in frames], 1)
    n = np.concatenate([f[1] for f in frames], 1)
    s = np.concatenate([f[2] for f in frames], 1)
    a = np.concatenate([f[3] for f in frames], 1)
    write(name, rgb, n, s, a, shininess, spec_color)


# ---------------------------------------------------------------- preview
def preview(rgb, nrm01, spec, alpha, lights, ambient=(0.11, 0.05, 0.056)):
    """What the engine's banded torch light will roughly do (for looking at
    the drawings without the game). lights: [(x, y, z, radius, energy)]."""
    h, w = spec.shape
    n = nrm01 * 2.0 - 1.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    out = rgb * np.array(ambient, np.float32)
    for (lx, ly, lz, rad, en) in lights:
        dx, dy = lx - xx, -(ly - yy)
        d = np.sqrt(dx * dx + dy * dy + lz * lz)
        ldir = np.dstack([dx / d, dy / d, lz / d])
        ndl = np.clip((n * ldir).sum(2), 0, 1)
        att = np.clip(1.0 - np.hypot(lx - xx, ly - yy) / rad, 0, 1)
        lum = ndl * att * en
        q = np.where(lum < 0.08, 0.0, np.where(lum < 0.3, 0.32, np.where(lum < 0.62, 0.66, 1.0)))
        hv = ldir + np.array([0, 0, 1.0])
        hv /= np.linalg.norm(hv, axis=2, keepdims=True)
        sp = np.clip((n * hv).sum(2), 0, 1) ** 24 * spec
        out += rgb * q[..., None] + np.where((sp * att * en > 0.35)[..., None], np.array([200, 200, 210], np.float32), 0)
    out = np.clip(out, 0, 255)
    out[~alpha] = 0
    return out
