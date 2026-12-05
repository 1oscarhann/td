#!/usr/bin/env python3
"""Build 0.5's zone 4 painters, kept as a library (art pass 2 replaced the
generator with tools/gen_flesh.py). gen_ending.py uses its helpers, and the
room interiors below are reused at the new room sizes until art pass 2
part 3 repaints them. Running it on its own still writes the old art.

    python3 tools/flesh_v1.py

Reference: endoscopy footage. Glossy pink-red linings with fine capillary
networks; big blue-purple veins and bright red arteries branching across the
walls; wine/maroon darks, bruise-purple shadows, pale pink where the tissue is
stretched thin, a little yellowish fat. No flat pure red anywhere.

Everything is WET: every texture gets a normal map (_n) and a specular map
(_s), and a CanvasTexture (.tres) that carries all three, so the torch's
PointLight2D drags glossy highlights across the surfaces as the beam moves.

Writes art/zone4/:
  flesh_tiles.*            16x16 atlas: wall, floor, ceiling, side, low edge,
                           high edge, deep tissue (rock); 3 variants each
  room_D1..D6.*            one painted back wall per room (its own anatomy)
  room_D*_cap.png          the fine capillaries: shown only in torchlight
  room_D*.json             vessel paths (for the heartbeat bulges) and the
                           thin membranes (for the backlit glow)
  far_folds.* / mid_folds.*   parallax layers (dark folds far off)
  curtain.*                a hanging flesh curtain for the near foreground
Deterministic (fixed seeds). numpy + Pillow.
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "art", "zone4")
RES_DIR = "res://art/zone4/"      # (gen_ending.py points both at art/ending)
T = 16

# ---------------------------------------------------------------- the palette
# (r, g, b) stops. Tissue: shadow -> highlight.
TISSUE = [(26, 8, 22), (46, 12, 30), (74, 16, 32), (110, 28, 42), (146, 48, 58),
          (178, 82, 88), (208, 124, 128), (228, 164, 164)]
BRUISE = (52, 24, 60)          # the shadows lean purple
FAT = (206, 178, 112)
BONE = [(118, 98, 78), (176, 156, 120), (222, 208, 172), (238, 230, 204)]
VEIN = [(30, 26, 58), (58, 50, 104), (88, 80, 148), (126, 118, 182)]
ARTERY = [(84, 10, 20), (150, 22, 34), (198, 46, 52), (232, 96, 92)]
CAP = [(120, 20, 40), (150, 40, 70), (110, 50, 120)]
BRICK = [(52, 40, 36), (78, 60, 52), (98, 78, 66), (120, 100, 86)]
MORTAR = (40, 36, 34)


def ramp(stops, t):
    """t: array 0..1 -> rgb array along the stops."""
    t = np.clip(t, 0.0, 1.0) * (len(stops) - 1)
    i = np.clip(np.floor(t).astype(int), 0, len(stops) - 2)
    f = (t - i)[..., None]
    a = np.array(stops, dtype=np.float32)[i]
    b = np.array(stops, dtype=np.float32)[i + 1]
    return a * (1 - f) + b * f


# ---------------------------------------------------------------- noise
def noise(w, h, cell, rng, octaves=4, wrap_x=False, wrap_y=False, persistence=0.5):
    """Smooth value noise (fbm), 0..1. wrap_x/y: tiles seamlessly."""
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    c = float(cell)
    for _ in range(octaves):
        gw = max(2, int(math.ceil(w / c)) + 1)
        gh = max(2, int(math.ceil(h / c)) + 1)
        g = rng.random((gh, gw)).astype(np.float32)
        if wrap_x:
            g[:, -1] = g[:, 0]
        if wrap_y:
            g[-1, :] = g[0, :]
        img = Image.fromarray((g * 255).astype(np.uint8), "L").resize(
            (int((gw - 1) * c) + 1, int((gh - 1) * c) + 1), Image.BICUBIC)
        a = np.asarray(img, np.float32)[:h, :w] / 255.0
        if a.shape != (h, w):
            a = np.pad(a, ((0, h - a.shape[0]), (0, w - a.shape[1])), mode="edge")
        out += a * amp
        total += amp
        amp *= persistence
        c = max(1.0, c / 2.0)
    return out / total


def blur(a, r):
    if r <= 0:
        return a
    img = Image.fromarray(np.clip(a * 255.0 / max(1e-6, a.max()), 0, 255).astype(np.uint8), "L")
    b = np.asarray(img.filter(ImageFilter.GaussianBlur(r)), np.float32) / 255.0
    return b * max(1e-6, a.max())


# ---------------------------------------------------------------- vessels
def grow_vessels(w, h, rng, starts, r0, branch=0.012, wiggle=0.25, min_r=0.6, max_len=900, bias=None):
    """Branching vessels: [(points [(x,y)], radius)]. starts: [(x, y, angle)]."""
    out = []
    stack = [(x, y, a, r0) for x, y, a in starts]
    while stack:
        x, y, a, r = stack.pop()
        pts = [(x, y, r)]
        for _ in range(max_len):
            a += rng.normal(0.0, wiggle) * 0.35
            if bias is not None:
                a += (bias - a) * 0.02
            x += math.cos(a) * 2.0
            y += math.sin(a) * 2.0
            if not (-20 < x < w + 20 and -20 < y < h + 20):
                break
            pts.append((x, y, r))
            r *= 0.996
            if r < min_r:
                break
            if rng.random() < branch and r > min_r * 1.6:
                side = 1 if rng.random() < 0.5 else -1
                stack.append((x, y, a + side * rng.uniform(0.5, 1.1), r * rng.uniform(0.55, 0.75)))
                r *= 0.85
        if len(pts) > 4:
            out.append(pts)
    return out


def raster_vessels(w, h, vessels, scale=1.0):
    """-> (mask 0..1, core 0..1: 1 along the middle, falling to the walls).
    Each vessel tapers (its points carry their own radius)."""
    outer = Image.new("L", (w, h), 0)
    core = Image.new("L", (w, h), 0)
    do, dc = ImageDraw.Draw(outer), ImageDraw.Draw(core)
    for pts in vessels:
        for i in range(1, len(pts)):
            x0, y0, r0 = pts[i - 1]
            x1, y1, r1 = pts[i]
            r = (r0 + r1) * 0.5 * scale
            do.line((x0, y0, x1, y1), fill=255, width=max(1, int(round(r * 2.0))))
            do.ellipse((x1 - r, y1 - r, x1 + r, y1 + r), fill=255)
            if r > 1.2:
                rc = r * 0.45
                dc.line((x0, y0, x1, y1), fill=255, width=max(1, int(round(rc * 2.0))))
    m = np.asarray(outer, np.float32) / 255.0
    c = blur(np.asarray(core, np.float32) / 255.0, 0.7)
    return m, np.clip(c, 0, 1)


# ---------------------------------------------------------------- writing
def write_canvas(name, rgb, height, spec, alpha=None, shininess=0.75, strength=3.0, wrap=False, spec_color=(1, 0.92, 0.9)):
    """name.png / name_n.png / name_s.png / name.tres (CanvasTexture)."""
    os.makedirs(os.path.dirname(os.path.join(OUT, name)), exist_ok=True)
    h, w = height.shape
    rgb8 = np.clip(rgb, 0, 255).astype(np.uint8)
    a8 = np.full((h, w), 255, np.uint8) if alpha is None else np.clip(alpha * 255, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([rgb8, a8]), "RGBA").save(os.path.join(OUT, name + ".png"))
    if wrap:
        hx1, hx0 = np.roll(height, -1, 1), np.roll(height, 1, 1)
        hy1, hy0 = np.roll(height, -1, 0), np.roll(height, 1, 0)
    else:
        p = np.pad(height, 1, mode="edge")
        hx1, hx0 = p[1:-1, 2:], p[1:-1, :-2]
        hy1, hy0 = p[2:, 1:-1], p[:-2, 1:-1]
    nx = -(hx1 - hx0) * strength
    ny = (hy1 - hy0) * strength                      # Y up (the game's convention)
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    n = np.dstack([(nx / ln * 0.5 + 0.5), (ny / ln * 0.5 + 0.5), (1.0 / ln * 0.5 + 0.5)])
    n8 = np.clip(n * 255, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([n8, a8]), "RGBA").save(os.path.join(OUT, name + "_n.png"))
    # RGB: how much it reflects. Alpha: how tight the highlight is (Godot uses
    # it as the shininess exponent): wet ridges tighter, crevices broader.
    s = np.clip(spec, 0, 1)
    s8 = (s * 255).astype(np.uint8)
    sh = (np.clip(0.55 + s * 0.45, 0, 1) * 255).astype(np.uint8)
    sh = np.minimum(sh, a8)
    Image.fromarray(np.dstack([s8, s8, s8, sh]), "RGBA").save(os.path.join(OUT, name + "_s.png"))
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
    print("wrote %s%s %dx%d" % (RES_DIR.replace("res://", ""), name, w, h))


def write_rgba(name, rgba):
    Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
    print("wrote art/zone4/%s %dx%d" % (name, rgba.shape[1], rgba.shape[0]))


# ---------------------------------------------------------------- tissue base
def tissue(w, h, rng, base=0.45, folds=0.0, fold_axis="x", fold_scale=24.0, wrap_x=False, wrap_y=False):
    """A wet mucosa: soft lumps, fine wrinkles, a lighter sheen on raised bits.
    -> (shade 0..1, height 0..1)."""
    big = noise(w, h, 28, rng, 3, wrap_x, wrap_y)
    mid = noise(w, h, 9, rng, 3, wrap_x, wrap_y)
    fine = noise(w, h, 3, rng, 2, wrap_x, wrap_y)
    hgt = big * 0.55 + mid * 0.3 + fine * 0.15
    if folds > 0.0:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        warp = noise(w, h, 20, rng, 2, wrap_x, wrap_y) * 10.0
        coord = (yy if fold_axis == "x" else xx) + warp
        f = 0.5 + 0.5 * np.sin(coord / fold_scale * 2.0 * math.pi)
        hgt = hgt * (1.0 - folds) + (f ** 1.6) * folds
    shade = base + (hgt - 0.5) * 0.9
    return shade, hgt


def compose(shade, hgt, rng, veins=(), arteries=(), caps_density=0.0, fat=None, extra_rgb=None, extra_mask=None,
            bump_vessels=0.35):
    """Colour a tissue field, lay vessels in, and make the specular map."""
    h, w = shade.shape
    rgb = ramp(TISSUE, shade)
    # Shadows lean bruise-purple.
    low = np.clip((0.42 - shade) / 0.42, 0, 1)[..., None]
    rgb = rgb * (1 - low * 0.35) + np.array(BRUISE, np.float32) * low * 0.35
    if fat is not None:
        rgb = rgb * (1 - fat[..., None] * 0.7) + np.array(FAT, np.float32) * fat[..., None] * 0.7
    if extra_mask is not None:
        rgb = rgb * (1 - extra_mask[..., None]) + extra_rgb * extra_mask[..., None]
    height = hgt.copy()
    for vs, stops in ((veins, VEIN), (arteries, ARTERY)):
        if not vs:
            continue
        m, core = raster_vessels(w, h, vs)
        # Under the lining: the edges sink into the tissue colour, a dark wall
        # line, the body of the vessel, a wet highlight along the top.
        soft = blur(m, 0.9)
        tone = np.clip(0.22 + core * 0.75, 0, 1)
        col = ramp(stops, tone)
        k = np.clip(soft * 1.15, 0, 1) * 0.92
        rgb = rgb * (1 - k[..., None]) + col * k[..., None]
        wall = np.clip(soft - m * 0.85, 0, 1) * 0.6
        rgb = rgb * (1 - wall[..., None] * 0.5)
        height = height + (soft * 0.6 + core * 0.4) * bump_vessels
    spec = np.clip(0.55 + (height - height.mean()) * 1.2 + noise(w, h, 4, rng, 2) * 0.25, 0.25, 1.0)
    return rgb, height, spec


def capillaries(w, h, rng, density=60, color_jitter=True):
    """Fine capillary networks (1 px), transparent elsewhere: the torch-only layer."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    n = int(w * h / 4000 * density / 60) + 6
    for _ in range(n):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        a = rng.uniform(0, 2 * math.pi)
        col = CAP[rng.integers(0, len(CAP))]
        for seg in range(rng.integers(10, 40)):
            a += rng.normal(0, 0.6)
            nx_, ny_ = x + math.cos(a) * 3, y + math.sin(a) * 3
            dr.line((x, y, nx_, ny_), fill=col + (int(rng.uniform(150, 230)),), width=1)
            if rng.random() < 0.15:
                b = a + rng.choice([-1, 1]) * rng.uniform(0.6, 1.3)
                bx, by = x, y
                for _k in range(rng.integers(3, 9)):
                    b += rng.normal(0, 0.5)
                    ex, ey = bx + math.cos(b) * 2.5, by + math.sin(b) * 2.5
                    dr.line((bx, by, ex, ey), fill=col + (int(rng.uniform(110, 190)),), width=1)
                    bx, by = ex, ey
            x, y = nx_, ny_
    return np.asarray(img, np.float32)


def membranes(w, h, rng, n, rmin, rmax, ymin=0.15, ymax=0.85):
    out = []
    for _ in range(n):
        out.append({"x": float(rng.uniform(0.08, 0.92) * w), "y": float(rng.uniform(ymin, ymax) * h),
                    "rx": float(rng.uniform(rmin, rmax)), "ry": float(rng.uniform(rmin, rmax) * 0.7)})
    return out


def apply_membranes(rgb, spec, mems):
    """Where the tissue's stretched thin: pale pink, a darker red behind."""
    h, w = spec.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    wob = noise(w, h, 8, np.random.default_rng(int(w * 31 + h)), 2)
    for m in mems:
        d = ((xx - m["x"]) / m["rx"]) ** 2 + ((yy - m["y"]) / m["ry"]) ** 2
        d = d * (0.75 + wob * 0.5)                         # ragged, not an oval
        k = np.clip(1.0 - d, 0, 1) ** 0.6
        thin = np.array((220, 146, 150), np.float32)
        ring = np.clip(1.0 - np.abs(d - 0.85) * 5.0, 0, 1) * 0.35          # the taut rim
        rgb[:] = rgb * (1 - k[..., None] * 0.45) + thin * k[..., None] * 0.45
        rgb[:] = rgb * (1 - ring[..., None]) + np.array(TISSUE[3], np.float32) * ring[..., None]
        spec[:] = np.maximum(spec, k * 0.9)


def vessel_json(vs, kind, step=6):
    out = []
    for pts in vs:
        if pts[0][2] < 1.6:
            continue                                   # (only the big ones pulse visibly)
        pp = pts[::step] + [pts[-1]]
        out.append({"kind": kind, "r": float(pts[0][2]), "pts": [[round(p[0], 1), round(p[1], 1), round(p[2], 2)] for p in pp]})
    return out


# ---------------------------------------------------------------- the rooms
ROOMS = {  # id: (w tiles, h tiles) of the open area (from the level layout)
    "D1": (26, 5), "D2": (84, 4), "D3": (76, 16), "D4": (66, 6), "D5": (84, 5), "D6": (46, 11),
}


def room_threshold(w, h, rng):
    """The last brick, being swallowed: flesh creeps in from the right."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Brick
    row = (yy // 8).astype(int)
    off = (row % 2) * 8
    bx = ((xx + off) % 16)
    by = yy % 8
    mortar = ((bx < 1) | (by < 1)).astype(np.float32)
    bn = noise(w, h, 6, rng, 2)
    btone = 0.35 + bn * 0.5
    brick_rgb = ramp(BRICK, btone)
    brick_rgb = brick_rgb * (1 - mortar[..., None]) + np.array(MORTAR, np.float32) * mortar[..., None]
    brick_h = (1 - mortar) * 0.6 + bn * 0.2
    # Flesh coverage: thick on the right, tendrils crawling left along the mortar.
    cov = np.clip((xx / w - 0.35) * 2.2 + (noise(w, h, 14, rng, 3) - 0.5) * 1.2, 0, 1)
    tendr = np.clip(mortar * (noise(w, h, 5, rng, 2) > 0.55) * np.clip((xx / w - 0.05) * 3, 0, 1), 0, 1)
    tendr = blur(tendr, 0.8)
    cov = np.clip(cov + tendr * 0.9, 0, 1)
    shade, hgt = tissue(w, h, rng, base=0.5)
    vs = grow_vessels(w, h, rng, [(w + 5, rng.uniform(10, h - 10), math.pi) for _ in range(3)], 2.2, branch=0.02)
    frgb, fh, fspec = compose(shade, hgt, rng, veins=vs[:2], arteries=vs[2:])
    rgb = brick_rgb * (1 - cov[..., None]) + frgb * cov[..., None]
    height = brick_h * (1 - cov) + (fh + 0.25) * cov
    spec = 0.12 * (1 - cov) + fspec * cov            # brick: damp; flesh: glossy
    mems = []
    return rgb, height, spec, vs, mems


def room_throat(w, h, rng):
    """A windpipe from inside: cartilage rings ridging across it, pink mucosa
    with fine lengthwise folds between them."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    shade, hgt = tissue(w, h, rng, base=0.55, folds=0.18, fold_axis="x", fold_scale=9.0)
    spacing = 26.0
    warp = noise(w, h, 16, rng, 2) * 6.0
    # Rings bow a little (we see them curve round the tube).
    curve = ((yy / h - 0.5) ** 2) * 10.0
    ph = ((xx + warp + curve) % spacing) / spacing
    ring = np.clip(1.0 - np.abs(ph - 0.5) * 2.0 / 0.42, 0, 1) ** 0.9
    ring = ring * (0.75 + 0.25 * noise(w, h, 7, rng, 2))
    ring_rgb = ramp(BONE, 0.45 + ring * 0.4 + noise(w, h, 5, rng, 2) * 0.15)
    ring_rgb = ring_rgb * 0.62 + np.array(TISSUE[5], np.float32) * 0.38    # under the lining
    vs = grow_vessels(w, h, rng, [(-5, h * f, 0.0) for f in (0.25, 0.7)], 1.8, branch=0.03, wiggle=0.15, bias=0.0, max_len=700)
    ar = grow_vessels(w, h, rng, [(-5, h * 0.5, 0.0)], 2.0, branch=0.025, wiggle=0.15, bias=0.0, max_len=700)
    rgb, height, spec = compose(shade, hgt * 0.7 + ring * 0.6, rng, veins=vs, arteries=ar, extra_rgb=ring_rgb, extra_mask=ring * 0.85)
    spec = np.maximum(spec, ring * 0.95)
    mems = membranes(w, h, rng, 3, 14, 22)
    apply_membranes(rgb, spec, mems)
    return rgb, height, spec, vs + ar, mems


def room_ribs(w, h, rng):
    """A huge ribbed cavern: rib bones under thin tissue (white-yellow where
    they show), striated muscle between, arteries along the top."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    shade, hgt = tissue(w, h, rng, base=0.42)
    # Muscle fibres: fine diagonal striation.
    fib = 0.5 + 0.5 * np.sin((xx * 0.6 + yy * 0.9 + noise(w, h, 12, rng, 2) * 12.0) * 0.9)
    shade = shade * 0.8 + fib * 0.12
    hgt = hgt * 0.8 + fib * 0.1
    bone = np.zeros((h, w), np.float32)
    n_ribs = 6
    for i in range(n_ribs):
        cx = (i + 0.6) * w / n_ribs + rng.uniform(-10, 10)
        # A rib arcs from the top, bowing out, down to near the floor.
        t = yy / h
        # A rib bows out across the wall: up high it leans one way, it curves
        # through the middle and sweeps back near the floor.
        x_of = cx + np.sin(t * math.pi * 0.9) * 46.0 - (t ** 2) * 30.0
        thick = 16.0 - 7.0 * np.abs(t - 0.4)
        d = np.abs(xx - x_of) / thick
        rib = np.clip(1.0 - d, 0, 1) ** 0.8 * (t < 0.92) * (t > 0.02)
        bone = np.maximum(bone, rib)
    cover = noise(w, h, 10, rng, 3)
    bone = bone * np.clip(0.75 + (cover - 0.5) * 1.0, 0.55, 1.0)            # tissue over it in places
    bone_rgb = ramp(BONE, 0.3 + bone * 0.6 + noise(w, h, 6, rng, 2) * 0.1)
    # Thin tissue over it: it shows through pinkish at the edges, white on the crown.
    over = np.array(TISSUE[6], np.float32)
    k = np.clip(bone * 1.2 - 0.15, 0, 1)
    bone_rgb = bone_rgb * k[..., None] + over * (1 - k[..., None])
    ar = grow_vessels(w, h, rng, [(-5, 14 + i * 9, 0.05) for i in range(3)], 3.2, branch=0.03, wiggle=0.12, bias=0.05, max_len=600)
    vs = grow_vessels(w, h, rng, [(rng.uniform(0, w), -5, math.pi / 2) for _ in range(5)], 2.2, branch=0.02, wiggle=0.2, bias=math.pi / 2)
    rgb, height, spec = compose(shade, hgt + bone * 0.8, rng, veins=vs, arteries=ar, extra_rgb=bone_rgb, extra_mask=np.clip(bone * 1.3, 0, 1) * 0.9)
    spec = np.maximum(spec, bone * 0.8)
    mems = membranes(w, h, rng, 4, 22, 34, 0.3, 0.75)
    apply_membranes(rgb, spec, mems)
    return rgb, height, spec, ar + vs, mems


def room_valves(w, h, rng, valve_xs):
    """Smooth muscle, folds radiating from each valve."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    shade, hgt = tissue(w, h, rng, base=0.5)
    rad = np.zeros((h, w), np.float32)
    for vx in valve_xs:
        ang = np.arctan2(yy - h * 0.55, xx - vx)
        dist = np.sqrt((xx - vx) ** 2 + ((yy - h * 0.55) * 1.6) ** 2)
        folds = (0.5 + 0.5 * np.cos(ang * 14.0)) * np.clip(1.0 - dist / 90.0, 0, 1)
        rad = np.maximum(rad, folds)
    vs = grow_vessels(w, h, rng, [(-5, h * f, 0.0) for f in (0.2, 0.8)], 1.8, branch=0.03, wiggle=0.2, bias=0.0)
    rgb, height, spec = compose(shade - rad * 0.15, hgt + rad * 0.5, rng, veins=vs)
    mems = membranes(w, h, rng, 2, 14, 22)
    apply_membranes(rgb, spec, mems)
    return rgb, height, spec, vs, mems


def room_squeeze(w, h, rng):
    """The inside of a stomach: deep soft folds (rugae), dark between."""
    shade, hgt = tissue(w, h, rng, base=0.5)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    wx = noise(w, h, 22, rng, 2) * 26.0
    wy = noise(w, h, 18, rng, 2) * 14.0
    n = noise(w + 64, h + 64, 11, rng, 3)
    sx = np.clip((xx + wx).astype(int), 0, w + 63)
    sy = np.clip((yy + wy).astype(int), 0, h + 63)
    ridge = 1.0 - np.abs(n[sy, sx] - 0.5) * 2.0                      # meandering ridges
    rugae = np.clip((ridge - 0.45) / 0.55, 0, 1) ** 0.7
    hgt = hgt * 0.35 + rugae * 0.75
    shade = 0.32 + rugae * 0.42 + (shade - 0.5) * 0.3
    deep = np.clip(0.2 - rugae, 0, 1) * 2.0
    shade = shade - deep * 0.3
    vs = grow_vessels(w, h, rng, [(-5, h * 0.4, 0.0)], 1.6, branch=0.03, wiggle=0.2, bias=0.0)
    rgb, height, spec = compose(shade, hgt, rng, veins=vs)
    spec = np.clip(spec + 0.15, 0, 1)                  # mucus everywhere
    mems = []
    return rgb, height, spec, vs, mems


def room_warm(w, h, rng):
    """The most veiny room by far."""
    shade, hgt = tissue(w, h, rng, base=0.5)
    vs = grow_vessels(w, h, rng, [(rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, 2 * math.pi)) for _ in range(14)],
                      2.6, branch=0.04, wiggle=0.3, max_len=400)
    ar = grow_vessels(w, h, rng, [(rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, 2 * math.pi)) for _ in range(9)],
                      2.8, branch=0.04, wiggle=0.3, max_len=400)
    fat = np.clip(noise(w, h, 18, rng, 2) - 0.72, 0, 1) * 2.5
    rgb, height, spec = compose(shade, hgt, rng, veins=vs, arteries=ar, fat=fat)
    mems = membranes(w, h, rng, 3, 18, 28)
    apply_membranes(rgb, spec, mems)
    return rgb, height, spec, vs + ar, mems


def build_rooms():
    valve_cols = [10, 21, 32, 44, 55]
    makers = {
        "D1": room_threshold, "D2": room_throat, "D3": room_ribs,
        "D4": lambda w, h, r: room_valves(w, h, r, [(c + 0.5) * T for c in valve_cols]),
        "D5": room_squeeze, "D6": room_warm,
    }
    for rid, (tw, th) in ROOMS.items():
        rng = np.random.default_rng(abs(hash(rid)) % (2 ** 32) if False else (ord(rid[1]) * 7919))
        w, h = tw * T, th * T
        rgb, height, spec, vessels, mems = makers[rid](w, h, rng)
        hn = (height - height.min()) / max(1e-6, height.max() - height.min())
        write_canvas("room_" + rid, rgb, hn, spec, shininess=0.42)
        cap = capillaries(w, h, rng, density=40 if rid == "D1" else (120 if rid == "D6" else 70))
        if rid == "D1":
            cap[..., 3] *= np.clip((np.mgrid[0:h, 0:w][1] / w - 0.3) * 2.0, 0, 1)
        write_rgba("room_%s_cap" % rid, cap)
        data = {"w": w, "h": h, "vessels": vessel_json(vessels, "vessel"), "membranes": mems}
        with open(os.path.join(OUT, "room_%s.json" % rid), "w") as f:
            json.dump(data, f)


# ---------------------------------------------------------------- the tiles
def build_tiles():
    """Columns: 0 wall, 1 floor, 2 ceiling, 3 side, 4 low edge, 5 high edge,
    6 deep tissue (rock). Rows: 3 variants. Each tile tiles on its own."""
    cols, rows = 7, 3
    W, H = cols * T, rows * T
    rgb = np.zeros((H, W, 3), np.float32)
    height = np.zeros((H, W), np.float32)
    spec = np.zeros((H, W), np.float32)
    for v in range(rows):
        rng = np.random.default_rng(1000 + v)
        for c in range(cols):
            shade, hgt = tissue(T, T, rng, base=[0.5, 0.48, 0.42, 0.45, 0.47, 0.44, 0.3][c], wrap_x=True, wrap_y=True)
            yy, xx = np.mgrid[0:T, 0:T].astype(np.float32)
            if c == 1:                       # floor: a glossy wet ridge you walk on, slick below
                top = np.clip(1.0 - yy / 3.0, 0, 1)
                shade = shade + top * 0.25
                hgt = hgt + top * 0.5
            if c == 2:                       # ceiling: hanging lumps, drips forming
                bot = np.clip((yy - 11) / 5.0, 0, 1) * (0.5 + 0.5 * np.sin(xx * 1.3 + v))
                hgt = hgt + bot * 0.4
                shade = shade - bot * 0.1
            if c == 6:
                shade = shade * 0.7
            r, hh, s = compose(shade, hgt, rng)
            if c == 1:
                s = np.maximum(s, np.clip(1.0 - yy / 4.0, 0, 1))
            rgb[v * T:(v + 1) * T, c * T:(c + 1) * T] = r
            height[v * T:(v + 1) * T, c * T:(c + 1) * T] = hh
            spec[v * T:(v + 1) * T, c * T:(c + 1) * T] = s
    hn = (height - height.min()) / max(1e-6, height.max() - height.min())
    write_canvas("flesh_tiles", rgb, hn, spec, shininess=0.42)


# ---------------------------------------------------------------- parallax
def build_parallax():
    for name, w, h, base, seed in (("far_folds", 512, 360, 0.22, 11), ("mid_folds", 512, 360, 0.32, 12)):
        rng = np.random.default_rng(seed)
        shade, hgt = tissue(w, h, rng, base=base, folds=0.6, fold_axis="y", fold_scale=60.0 if name == "far_folds" else 34.0,
                            wrap_x=True, wrap_y=False)
        rgb = ramp(TISSUE, shade) * 0.8 + np.array(BRUISE, np.float32) * 0.2
        spec = np.clip(0.3 + hgt * 0.5, 0, 1)
        hn = (hgt - hgt.min()) / max(1e-6, hgt.max() - hgt.min())
        write_canvas(name, rgb, hn, spec, shininess=0.35, wrap=True)
    # A hanging curtain of flesh for the near foreground: ragged lower edge.
    rng = np.random.default_rng(13)
    w, h = 96, 300
    shade, hgt = tissue(w, h, rng, base=0.38)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = h * 0.72 + noise(w, h, 10, rng, 2)[0] * 70.0
    side = np.minimum(xx, w - 1 - xx) + (noise(w, h, 9, rng, 2) - 0.5) * 30.0
    holes = np.clip((noise(w, h, 7, rng, 3) - 0.62) * 6.0, 0, 1)      # torn thin places
    alpha = np.clip((edge[None, :] - yy) / 18.0, 0, 1) * np.clip(side / 26.0, 0, 1) * (1.0 - holes) * 0.85
    rgb, height, spec = compose(shade, hgt, rng)
    hn = (height - height.min()) / max(1e-6, height.max() - height.min())
    write_canvas("curtain", rgb, hn, spec, alpha=alpha, shininess=0.4)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build_tiles()
    build_rooms()
    build_parallax()
