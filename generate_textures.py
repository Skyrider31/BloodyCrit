#!/usr/bin/env python3
"""
BloodyCrit - Ballistic Camera-Lens / Glass-Pane Fluid & Optical Light Generator
Generates 24 directional 512x512 32-bit RGBA .tga textures:
  - Textures/splatter_1.tga .. splatter_8.tga (translucent arterial blood on glass)
  - Textures/poison_1.tga   .. poison_8.tga   (translucent glowing acid-lime liquid on glass)
  - Textures/light_1.tga    .. light_8.tga    (additive optical lens flares & sparks for casters)

All textures are oriented along the canonical +X flight axis (left -> right) so Engine.lua
rotates each splatter radially outward from screen center (atan2(y, x)), creating true 3D
perspective from the target onto the glass pane / camera lens.
"""

import math
import os
import numpy as np
from PIL import Image, ImageFilter

SIZE = 512
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Textures")


def value_noise_2d(x: np.ndarray, y: np.ndarray, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    perm = rng.permutation(256).astype(np.int32)
    perm = np.concatenate([perm, perm])
    vals = rng.random(256, dtype=np.float32)

    xi = np.floor(x).astype(np.int32) & 255
    yi = np.floor(y).astype(np.int32) & 255
    xf = x - np.floor(x)
    yf = y - np.floor(y)

    u = xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0)
    v = yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0)

    aa = vals[perm[perm[xi] + yi] & 255]
    ba = vals[perm[perm[xi + 1] + yi] & 255]
    ab = vals[perm[perm[xi] + yi + 1] & 255]
    bb = vals[perm[perm[xi + 1] + yi + 1] & 255]

    x1 = aa + u * (ba - aa)
    x2 = ab + u * (bb - ab)
    return (x1 + v * (x2 - x1)).astype(np.float32)


def fbm_2d(x: np.ndarray, y: np.ndarray, seed: int, octaves: int = 4) -> np.ndarray:
    total = np.zeros_like(x, dtype=np.float32)
    amp = 1.0
    freq = 1.0
    norm = 0.0
    for i in range(octaves):
        total += amp * value_noise_2d(x * freq, y * freq, seed + i * 41)
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return total / norm


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class GlassLensCanvas:
    """
    Simulates real oblique liquid droplets & fine sprays hitting a glass pane along +X.
    Supports two optical focus layers (sharp glass mist + subtle camera-lens bokeh drops)
    and physically inspired meniscus translucency + caustic refraction.
    """

    def __init__(self, seed: int, size: int = SIZE):
        self.size = size
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        lin = np.linspace(-1.0, 1.0, size, dtype=np.float32)
        self.X, self.Y = np.meshgrid(lin, lin)
        self.R = np.sqrt(self.X * self.X + self.Y * self.Y)

        # Gentle organic domain warp for realistic irregular liquid contact lines on glass
        self.warp_x = (fbm_2d(self.X * 4.5 + 3.1, self.Y * 4.5 - 1.7, seed + 11, 4) - 0.5) * 2.0
        self.warp_y = (fbm_2d(self.X * 4.5 - 4.3, self.Y * 4.5 + 2.9, seed + 23, 4) - 0.5) * 2.0
        self.micro_n = fbm_2d(self.X * 14.0 + 7.2, self.Y * 14.0 - 5.1, seed + 37, 3)

        # Separate crisp film/droplet layer and soft-bokeh lens-foreground layer
        self.sharp_field = np.zeros((size, size), dtype=np.float32)
        self.bokeh_field = np.zeros((size, size), dtype=np.float32)

    def add_oblique_drop(
        self,
        cx: float,
        cy: float,
        r_long: float,
        r_short: float,
        angle: float,
        weight: float = 1.0,
        warp: float = 0.022,
        taper: float = 0.35,
        bokeh: bool = False,
    ) -> None:
        """
        Adds an asymmetric oblique liquid droplet (comet / teardrop flattened on glass along angle).
        taper > 0 makes the leading edge (+u) plumper and trailing tail (-u) narrower like real impact.
        """
        if math.hypot(cx, cy) > 0.85:
            return
        wx = self.X - cx + self.warp_x * warp
        wy = self.Y - cy + self.warp_y * warp
        ca, sa = math.cos(angle), math.sin(angle)
        u = wx * ca + wy * sa
        v = -wx * sa + wy * ca

        # Asymmetric teardrop profile: narrower tail behind (-u), rounded heavy head ahead (+u)
        un = u / max(r_long, 1e-4)
        width_mod = np.clip(1.0 + taper * np.tanh(un * 1.4), 0.35, 1.45)
        vn = v / np.maximum(r_short * width_mod, 1e-4)

        d2 = un * un + vn * vn
        contrib = weight * np.exp(-d2 * 1.35)
        if bokeh:
            self.bokeh_field = np.maximum(self.bokeh_field, contrib)
        else:
            # Blend naturally with slight coalescence
            self.sharp_field = np.maximum(self.sharp_field, contrib) + 0.16 * np.minimum(self.sharp_field, contrib)

    def add_hairline_streak(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        r0: float,
        r1: float,
        weight: float = 1.0,
        curve: float = 0.0,
        warp: float = 0.014,
        steps: int = 16,
    ) -> None:
        """Adds a razor-thin oblique liquid streak along a slightly curved flight path."""
        mx = 0.5 * (x0 + x1) - (y1 - y0) * curve
        my = 0.5 * (y0 + y1) + (x1 - x0) * curve
        wx = self.X + self.warp_x * warp
        wy = self.Y + self.warp_y * warp

        ts = np.linspace(0.0, 1.0, steps, dtype=np.float32)
        px = (1 - ts) ** 2 * x0 + 2 * (1 - ts) * ts * mx + ts ** 2 * x1
        py = (1 - ts) ** 2 * y0 + 2 * (1 - ts) * ts * my + ts ** 2 * y1
        rad = r0 * (1 - ts) + r1 * ts

        min_d2 = np.full((self.size, self.size), 1e6, dtype=np.float32)
        for i in range(steps - 1):
            ax, ay = float(px[i]), float(py[i])
            bx, by = float(px[i + 1]), float(py[i + 1])
            abx, aby = bx - ax, by - ay
            len2 = abx * abx + aby * aby + 1e-8
            t_seg = np.clip(((wx - ax) * abx + (wy - ay) * aby) / len2, 0.0, 1.0)
            sx = ax + t_seg * abx
            sy = ay + t_seg * aby
            rs = float(rad[i]) + t_seg * float(rad[i + 1] - rad[i])
            d2 = ((wx - sx) ** 2 + (wy - sy) ** 2) / np.maximum(rs * rs, 1e-6)
            min_d2 = np.minimum(min_d2, d2)

        contrib = weight * np.exp(-min_d2 * 1.4)
        self.sharp_field = np.maximum(self.sharp_field, contrib) + 0.14 * np.minimum(self.sharp_field, contrib)

    def add_ballistic_cone(
        self,
        ox: float,
        oy: float,
        spread_rad: float,
        count: int,
        dist_range=(0.06, 1.15),
        size_range=(0.007, 0.044),
        elong_range=(1.4, 3.8),
        bokeh_chance: float = 0.18,
    ) -> None:
        """Sprays chaotic oblique drops forward along +X (angle centered at 0)."""
        for _ in range(count):
            ang = float(self.rng.normal(0.0, spread_rad * 0.48))
            ang = max(-spread_rad, min(spread_rad, ang))
            # Power-law distance distribution: denser near impact, tapering fine spray far out
            u = float(self.rng.random())
            dist = dist_range[0] + (dist_range[1] - dist_range[0]) * (u ** 0.78)
            cx = ox + math.cos(ang) * dist
            cy = oy + math.sin(ang) * dist
            if math.hypot(cx, cy) > 0.84:
                continue

            # Natural power-law droplet size (many tiny drops, few medium ones)
            sz_u = float(self.rng.random()) ** 1.9
            r_short = size_range[0] + (size_range[1] - size_range[0]) * sz_u
            # Farther droplets are slightly smaller & more elongated
            r_short *= max(0.45, 1.1 - dist * 0.42)
            elong = float(self.rng.uniform(elong_range[0], elong_range[1])) * (0.85 + 0.35 * dist)
            r_long = r_short * elong
            is_bokeh = (float(self.rng.random()) < bokeh_chance) and (r_short > 0.015)

            self.add_oblique_drop(
                cx,
                cy,
                r_long,
                r_short,
                angle=ang + float(self.rng.uniform(-0.08, 0.08)),
                weight=float(self.rng.uniform(0.85, 1.38)),
                warp=0.012 if not is_bokeh else 0.018,
                taper=float(self.rng.uniform(0.25, 0.50)),
                bokeh=is_bokeh,
            )

    def add_micro_aerosol(self, ox: float, oy: float, spread_rad: float, count: int, max_dist: float = 1.22) -> None:
        """Fine realistic aerosol micro-mist (1-3px specks) flying along +X."""
        for _ in range(count):
            ang = float(self.rng.normal(0.0, spread_rad * 0.52))
            dist = 0.04 + (max_dist - 0.04) * (float(self.rng.random()) ** 0.7)
            cx = ox + math.cos(ang) * dist
            cy = oy + math.sin(ang) * dist
            if math.hypot(cx, cy) > 0.85:
                continue
            r = float(self.rng.uniform(0.0045, 0.0115))
            elong = float(self.rng.uniform(1.1, 2.3))
            self.add_oblique_drop(
                cx, cy, r * elong, r, angle=ang,
                weight=float(self.rng.uniform(0.75, 1.25)),
                warp=0.003, taper=0.2, bokeh=False,
            )

    def _shade_layer(self, field: np.ndarray, is_poison: bool, is_bokeh: bool) -> np.ndarray:
        """
        Real glass-window liquid optics:
        - Translucent interior film (world shows through!)
        - Denser meniscus rim & caustic refraction on far edge
        - Crisp specular wet catch-light on near edge
        """
        circle_mask = 1.0 - smoothstep(0.80, 0.92, self.R)
        f = field * circle_mask
        thr = 0.38 if not is_bokeh else 0.34

        # Subtle organic edge variation
        edge_f = f + (self.micro_n - 0.5) * (0.025 if not is_bokeh else 0.018)

        # Anti-aliased silhouette (softer optical transition for out-of-focus bokeh drops!)
        aa_w = 0.032 if not is_bokeh else 0.075
        sil_alpha = smoothstep(thr - aa_w, thr + aa_w, edge_f)

        # Liquid dome height (meniscus rises steeply at edge, flattens across drop interior)
        inside = np.clip((edge_f - (thr - 0.01)) / 0.95, 0.0, 1.0)
        dome = np.power(inside, 0.42) * (0.94 + 0.10 * self.micro_n)

        # Surface normals from fluid dome
        gy, gx = np.gradient(dome)
        bump = 24.0 if not is_bokeh else 16.0
        nx = -gx * bump
        ny = -gy * bump
        nz = np.ones_like(nx, dtype=np.float32)
        nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
        nx /= nlen
        ny /= nlen
        nz /= nlen

        slope = np.clip(np.sqrt(nx * nx + ny * ny), 0.0, 1.0)

        # Top-left studio/sky light + opposite-side refractive caustic through the liquid drop!
        lx, ly, lz = -0.52, -0.64, 0.565
        ndotl = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
        # Refractive caustic glows on the OPPOSITE side of the drop where light exits glass!
        caustic_dir = np.clip(-(nx * lx + ny * ly) + 0.25 * nz, 0.0, 1.0)
        caustic = np.power(caustic_dir, 2.2) * smoothstep(0.18, 0.72, slope)

        # Blinn-Phong crisp wet specular catch-light on glass drop surface
        hx, hy, hz = lx, ly, lz + 1.0
        hlen = math.sqrt(hx * hx + hy * hy + hz * hz)
        ndoth = np.clip((nx * hx + ny * hy + nz * hz) / hlen, 0.0, 1.0)
        spec_pow = 42.0 if not is_bokeh else 16.0
        specular = np.power(ndoth, spec_pow) * (0.72 if not is_bokeh else 0.36) * smoothstep(0.08, 0.50, slope)

        # Meniscus band (rim of each droplet on glass is optically denser & catch-lit!)
        meniscus = smoothstep(0.02, 0.16, inside) * (1.0 - smoothstep(0.20, 0.62, inside))

        if is_poison:
            # TRANSLUCENT FLUORESCENT ACID-LIME ON GLASS
            # Thin glassy interior lets the game scene shine right through (alpha 0.22..0.46),
            # while curved meniscus rim & caustic refraction glow vivid acid-lime (#84CC16 -> #D9FF4D)!
            c_interior = np.array([118.0, 212.0,  18.0], dtype=np.float32)  # translucent acid-lime film
            c_meniscus = np.array([172.0, 248.0,  26.0], dtype=np.float32)  # bright refractive lime rim
            c_shadow   = np.array([ 48.0, 112.0,   8.0], dtype=np.float32)  # subtle optical depth crease
            c_caustic  = np.array([228.0, 255.0,  96.0], dtype=np.float32)  # glowing yellow-lime caustic
            c_spec     = np.array([252.0, 255.0, 232.0], dtype=np.float32)  # crisp glass specular glint

            rim_w = np.clip(meniscus * 0.85 + slope * 0.45, 0.0, 1.0)[..., None]
            col = c_interior * (1.0 - rim_w) + c_meniscus * rim_w

            # Subtle dark shadow on light-facing outer meniscus edge (real water-drop optics)
            near_shadow = np.clip(ndotl * slope * 0.65, 0.0, 0.55)[..., None]
            col = col * (1.0 - near_shadow * 0.55) + c_shadow * (near_shadow * 0.55)

            # Add refractive caustic glow on far side + glass specular catch-light
            col = col + (caustic[..., None] * 0.52) * c_caustic + specular[..., None] * c_spec

            # True glass-pane translucency:
            # Thin interior film = 0.26..0.44 alpha; curved meniscus & micro-drops = 0.70..0.92 alpha!
            # Small droplets (high slope everywhere) naturally get higher optical visibility
            optical_alpha = np.clip(
                0.24 + 0.34 * inside + 0.48 * meniscus + 0.36 * slope + 0.45 * specular + 0.25 * caustic,
                0.0,
                0.95,
            )
            if is_bokeh:
                optical_alpha *= 0.68
            alpha = sil_alpha * optical_alpha
        else:
            # TRANSLUCENT REAL ARTERIAL BLOOD ON GLASS (The Witcher 3 / Battlefield style)
            # Thin wet films are rich translucent crimson (#9A0D16, alpha 0.34..0.62);
            # Thick pooled hemoglobin & meniscus edges deepen to dark arterial burgundy (#380307, alpha 0.78..0.94)
            c_thin   = np.array([162.0,  15.0,  22.0], dtype=np.float32)  # translucent wet crimson film
            c_mid    = np.array([108.0,   8.0,  14.0], dtype=np.float32)  # arterial blood body
            c_deep   = np.array([ 46.0,   3.0,   6.0], dtype=np.float32)  # thick venous/coagulated core
            c_caustic = np.array([198.0,  26.0,  34.0], dtype=np.float32) # backlit crimson translucency
            c_spec   = np.array([255.0, 210.0, 212.0], dtype=np.float32)  # wet glass reflection

            t_thick = np.clip(inside * (0.85 + 0.25 * self.micro_n), 0.0, 1.0)
            w1 = smoothstep(0.0, 0.42, t_thick)[..., None]
            w2 = smoothstep(0.38, 0.88, t_thick)[..., None]
            col = c_thin * (1.0 - w1) + c_mid * w1
            col = col * (1.0 - w2) + c_deep * w2

            # Meniscus slightly denser crimson rim + backlit red refractive glow + wet glass specular
            col = col * (0.82 + 0.26 * ndotl[..., None])
            col = col + (caustic[..., None] * 0.35) * c_caustic + (specular[..., None] * 0.72) * c_spec

            # Real optical blood translucency on glass
            optical_alpha = np.clip(
                0.34 + 0.44 * inside + 0.34 * meniscus + 0.24 * slope + 0.30 * specular,
                0.0,
                0.96,
            )
            if is_bokeh:
                optical_alpha *= 0.62
            alpha = sil_alpha * optical_alpha

        rgba = np.zeros((self.size, self.size, 4), dtype=np.float32)
        rgba[..., :3] = np.clip(col / 255.0, 0.0, 1.0)
        rgba[..., 3] = np.clip(alpha, 0.0, 1.0)
        return rgba

    def render(self, is_poison: bool) -> Image.Image:
        sharp = self._shade_layer(self.sharp_field, is_poison=is_poison, is_bokeh=False)
        bokeh = self._shade_layer(self.bokeh_field, is_poison=is_poison, is_bokeh=True)

        # Apply subtle real camera-lens defocus to the bokeh layer (premultiplied blur!)
        ba = bokeh[..., 3:4]
        bokeh_pre = np.concatenate([bokeh[..., :3] * ba, ba], axis=2)
        bokeh_img = Image.fromarray(np.clip(bokeh_pre * 255.0, 0, 255).astype(np.uint8), mode="RGBA")
        bokeh_img = bokeh_img.filter(ImageFilter.GaussianBlur(radius=2.6))
        b_arr = np.array(bokeh_img, dtype=np.float32) / 255.0

        # Apply tiny optical softness (0.55px) to sharp layer so it feels photographic on glass, never aliased
        sa = sharp[..., 3:4]
        sharp_pre = np.concatenate([sharp[..., :3] * sa, sa], axis=2)
        sharp_img = Image.fromarray(np.clip(sharp_pre * 255.0, 0, 255).astype(np.uint8), mode="RGBA")
        sharp_img = sharp_img.filter(ImageFilter.GaussianBlur(radius=0.55))
        s_arr = np.array(sharp_img, dtype=np.float32) / 255.0

        # Premultiplied Porter-Duff "sharp over bokeh"
        out_pre_rgb = s_arr[..., :3] + b_arr[..., :3] * (1.0 - s_arr[..., 3:4])
        out_a = s_arr[..., 3] + b_arr[..., 3] * (1.0 - s_arr[..., 3])

        # Unpremultiply + clean RGB bleed for zero bilinear halos in WoW
        unpre_rgb = np.clip(out_pre_rgb / np.maximum(out_a[..., None], 1e-4), 0.0, 1.0)
        bleed = (
            np.array([140.0 / 255.0, 224.0 / 255.0, 20.0 / 255.0], dtype=np.float32)
            if is_poison
            else np.array([96.0 / 255.0, 8.0 / 255.0, 14.0 / 255.0], dtype=np.float32)
        )
        vis = smoothstep(0.0, 0.05, out_a)[..., None]
        final_rgb = bleed * (1.0 - vis) + unpre_rgb * vis

        out = np.zeros((self.size, self.size, 4), dtype=np.uint8)
        out[..., :3] = np.clip(final_rgb * 255.0, 0, 255).astype(np.uint8)
        out[..., 3] = np.clip(out_a * 255.0, 0, 255).astype(np.uint8)
        return Image.fromarray(out, mode="RGBA")


# ---------------------------------------------------------------------------
# 8 Radically Distinct Oblique Glass-Impact Archetypes (all aligned along +X)
# ---------------------------------------------------------------------------
def build_archetype(idx: int, seed: int, is_poison: bool) -> Image.Image:
    c = GlassLensCanvas(seed=seed)
    sz_mul = 0.88 if is_poison else 1.00
    # Slight vertical sign variation between blood & poison so Hybrid mode never looks like recolors
    flip_y = -1.0 if (is_poison and idx % 2 == 1) else 1.0

    if idx == 1:
        # 1. Sweeping Curved Whip-Arc (dramatic concave blade cast-off arc across glass)
        for t in np.linspace(0.04, 0.96, 18):
            tf = float(t)
            bx = -0.66 + 1.32 * tf
            by = flip_y * (0.42 * (tf - 0.5) ** 2 * 4.0 - 0.24) + float(c.rng.uniform(-0.025, 0.025))
            slope_y = flip_y * (0.42 * 8.0 * (tf - 0.5))
            ang = math.atan2(slope_y, 1.32)
            r_s = (0.011 + 0.022 * (1.0 - abs(tf - 0.35))) * sz_mul * float(c.rng.uniform(0.75, 1.25))
            c.add_oblique_drop(
                bx, by, r_s * float(c.rng.uniform(2.2, 3.8)), r_s,
                angle=ang, weight=float(c.rng.uniform(0.95, 1.30)),
                warp=0.015, taper=0.45, bokeh=(float(c.rng.random()) < 0.16),
            )
            # Fine droplets spun tangentially off the outer curve
            if float(c.rng.random()) < 0.72:
                off_d = float(c.rng.uniform(0.05, 0.22))
                c.add_oblique_drop(
                    bx + math.cos(ang) * off_d * 0.6,
                    by + flip_y * off_d,
                    r_s * 1.4, r_s * 0.65, angle=ang + flip_y * 0.22,
                    weight=float(c.rng.uniform(0.80, 1.15)), warp=0.008, taper=0.35,
                )
        c.add_micro_aerosol(-0.30, flip_y * -0.10, spread_rad=0.65, count=90, max_dist=1.05)

    elif idx == 2:
        # 2. Asymmetric Oblique Torn Burst (sharp glancing crest breaking forward into staggered wet teardrops)
        # Compact torn leading crest
        c.add_oblique_drop(-0.36, -0.06 * flip_y, 0.14 * sz_mul, 0.058 * sz_mul, angle=0.18 * flip_y, weight=1.30, warp=0.042, taper=0.45)
        c.add_oblique_drop(-0.22,  0.05 * flip_y, 0.11 * sz_mul, 0.044 * sz_mul, angle=-0.10 * flip_y, weight=1.22, warp=0.036, taper=0.42)
        # Dynamic staggered wave of crisp glossy teardrops flung forward along +X
        wave_drops = [
            (-0.08, -0.18, 0.030, 2.8, -0.22),
            ( 0.02,  0.14, 0.034, 2.6,  0.18),
            ( 0.12, -0.04, 0.036, 3.0, -0.05),
            ( 0.20, -0.26, 0.022, 3.1, -0.28),
            ( 0.24,  0.22, 0.025, 2.7,  0.24),
            ( 0.32,  0.04, 0.028, 3.2,  0.04),
            ( 0.42, -0.14, 0.020, 3.3, -0.16),
            ( 0.48,  0.12, 0.018, 3.0,  0.14),
            ( 0.56, -0.02, 0.016, 2.9, -0.02),
            (-0.14,  0.24, 0.020, 2.4,  0.30),
            ( 0.06, -0.32, 0.018, 2.6, -0.35),
            ( 0.36,  0.30, 0.017, 2.5,  0.32),
        ]
        for cx, cy, rs, elong, ang in wave_drops:
            jx = cx + float(c.rng.uniform(-0.03, 0.03))
            jy = flip_y * cy + float(c.rng.uniform(-0.03, 0.03))
            c.add_oblique_drop(jx, jy, rs * elong * sz_mul, rs * sz_mul, angle=ang * flip_y, weight=float(c.rng.uniform(1.05, 1.32)), warp=0.016, taper=0.50, bokeh=False)
        # Crisp light satellite droplets (no heavy haze)
        c.add_ballistic_cone(-0.34, 0.0, spread_rad=0.52, count=24, dist_range=(0.14, 1.05), size_range=(0.007 * sz_mul, 0.019 * sz_mul), elong_range=(1.6, 3.2), bokeh_chance=0.04)

    elif idx == 3:
        # 3. Heavy Glancing Wet Smear / Skid on Glass (grazing 15-deg impact ribbon + leading splash)
        # Elongated irregular translucent smear pressed flat on glass
        for step_t, rl, rs, y_off in [
            (-0.44, 0.15, 0.055,  0.00),
            (-0.22, 0.20, 0.068,  0.02),
            ( 0.04, 0.22, 0.058,  0.04),
            ( 0.28, 0.16, 0.040,  0.05),
            ( 0.46, 0.10, 0.024,  0.04),
        ]:
            c.add_oblique_drop(
                step_t, flip_y * (y_off + float(c.rng.uniform(-0.015, 0.015))),
                rl * sz_mul, rs * sz_mul, angle=flip_y * 0.08,
                weight=float(c.rng.uniform(1.05, 1.28)), warp=0.036, taper=0.38, bokeh=False,
            )
        # Small spray bursting ahead of the smear tip
        c.add_ballistic_cone(0.18, flip_y * 0.04, spread_rad=0.55, count=26, dist_range=(0.06, 0.62), size_range=(0.007 * sz_mul, 0.024 * sz_mul), elong_range=(1.6, 3.4), bokeh_chance=0.18)
        c.add_micro_aerosol(0.0, flip_y * 0.02, spread_rad=0.42, count=85, max_dist=0.88)

    elif idx == 4:
        # 4. Sinuous S-Curve Liquid Flick (dynamic S-wave breaking into crisp glossy beads & stretched droplets)
        for t in np.linspace(0.04, 0.96, 16):
            tf = float(t)
            bx = -0.62 + 1.24 * tf
            by = flip_y * (0.28 * math.sin((tf - 0.5) * math.pi * 1.65)) + float(c.rng.uniform(-0.02, 0.02))
            slope_y = flip_y * (0.28 * math.pi * 1.65 * math.cos((tf - 0.5) * math.pi * 1.65))
            ang = math.atan2(slope_y, 1.24)
            # Thicker pooled entry tail on left, breaking into distinct crisp beads toward right
            if tf < 0.38:
                r_s = (0.036 - 0.022 * tf) * sz_mul
                elong = 2.8
            else:
                # Skip a couple beats for realistic liquid breakup
                if int(round(tf * 15)) % 4 == 2:
                    continue
                r_s = (0.024 - 0.010 * tf) * sz_mul * float(c.rng.uniform(0.8, 1.25))
                elong = float(c.rng.uniform(2.0, 3.4))
            c.add_oblique_drop(
                bx, by, r_s * elong, r_s,
                angle=ang, weight=float(c.rng.uniform(1.05, 1.34)),
                warp=0.018, taper=0.46, bokeh=False,
            )
            # Tangential flung droplets peeling off the bends
            if float(c.rng.random()) < 0.68:
                side = 1.0 if (tf < 0.5) else -1.0
                off_d = float(c.rng.uniform(0.06, 0.24))
                c.add_oblique_drop(
                    bx + math.cos(ang) * off_d * 0.6,
                    by + flip_y * side * off_d,
                    r_s * 1.6, r_s * 0.62, angle=ang + flip_y * side * 0.24,
                    weight=float(c.rng.uniform(0.95, 1.25)), warp=0.010, taper=0.42, bokeh=False,
                )
        c.add_micro_aerosol(-0.22, 0.0, spread_rad=0.62, count=55, max_dist=0.92)

    elif idx == 5:
        # 5. Crisp High-Velocity Asymmetric Fan Spray (tight pinched entry fanning into glossy teardrops)
        ox, oy = -0.58, -0.04 * flip_y
        # Small sharp entry splatter
        c.add_oblique_drop(ox + 0.06, oy, 0.095 * sz_mul, 0.038 * sz_mul, angle=0.04 * flip_y, weight=1.28, warp=0.024, taper=0.48)
        # Clean fanned rays of separated crisp teardrops (no parallel tracks, no fog!)
        fan_angles = [-0.46, -0.32, -0.20, -0.09, 0.02, 0.13, 0.25, 0.39]
        for k, base_ang in enumerate(fan_angles):
            ang = flip_y * (base_ang + float(c.rng.uniform(-0.04, 0.04)))
            # 2 to 4 crisp staggered droplets along each fan ray
            n_drops = 3 if (k % 2 == 0) else 2
            for j in range(n_drops):
                dist = 0.22 + j * float(c.rng.uniform(0.24, 0.34)) + float(c.rng.uniform(-0.05, 0.07))
                dx = ox + math.cos(ang) * dist
                dy = oy + math.sin(ang) * dist
                if math.hypot(dx, dy) > 0.80:
                    continue
                r_s = float(c.rng.uniform(0.015, 0.030)) * (1.12 - 0.42 * dist) * sz_mul
                elong = float(c.rng.uniform(2.2, 3.8))
                c.add_oblique_drop(
                    dx, dy, r_s * elong, r_s,
                    angle=ang, weight=float(c.rng.uniform(1.04, 1.32)),
                    warp=0.014, taper=0.52, bokeh=False,
                )
        # Light crisp trailing micro-droplets between rays
        c.add_ballistic_cone(ox, oy, spread_rad=0.48, count=26, dist_range=(0.14, 1.15), size_range=(0.007 * sz_mul, 0.018 * sz_mul), elong_range=(1.7, 3.4), bokeh_chance=0.04)
        c.add_micro_aerosol(ox, oy, spread_rad=0.52, count=50, max_dist=1.18)

    elif idx == 6:
        # 6. Flat Translucent Pressed Impact Pool + Forward Ejected Crown (ragged organic glass slap)
        c.add_oblique_drop(-0.18, 0.02 * flip_y, 0.24 * sz_mul, 0.17 * sz_mul, angle=0.12 * flip_y, weight=1.34, warp=0.068, taper=0.28, bokeh=False)
        c.add_oblique_drop(-0.04, -0.10 * flip_y, 0.15 * sz_mul, 0.11 * sz_mul, angle=-0.35 * flip_y, weight=1.18, warp=0.055, taper=0.32, bokeh=False)
        c.add_oblique_drop(-0.02,  0.14 * flip_y, 0.14 * sz_mul, 0.095 * sz_mul, angle=0.40 * flip_y, weight=1.14, warp=0.050, taper=0.35, bokeh=False)
        # Asymmetric crown of flung oblique teardrops bursting out toward +X
        for ang in (-0.95, -0.55, -0.20, 0.18, 0.52, 0.88):
            dist = float(c.rng.uniform(0.26, 0.56))
            dx = -0.10 + math.cos(ang) * dist
            dy = math.sin(ang) * dist
            r_s = float(c.rng.uniform(0.016, 0.036)) * sz_mul
            c.add_oblique_drop(dx, dy, r_s * float(c.rng.uniform(1.8, 3.0)), r_s, angle=ang, weight=1.22, warp=0.020, taper=0.45, bokeh=(float(c.rng.random()) < 0.22))
        c.add_micro_aerosol(-0.14, 0.0, spread_rad=1.05, count=95, max_dist=0.82)

    elif idx == 7:
        # 7. Clean Sparse Windshield Teardrop Streaks (minimalist, high-clarity glossy drops, zero clutter!)
        drops = [
            (-0.48, -0.22, 0.034, 3.4, -0.12, False),
            (-0.20,  0.28, 0.038, 2.8,  0.16, False),
            ( 0.06, -0.34, 0.028, 3.2, -0.18, False),
            ( 0.14,  0.02, 0.042, 3.1,  0.04, False),
            ( 0.42,  0.24, 0.026, 2.9,  0.14, False),
            ( 0.46, -0.18, 0.024, 3.5, -0.10, False),
            (-0.34,  0.06, 0.022, 2.6,  0.06, True),
            ( 0.26,  0.42, 0.030, 2.2,  0.24, True),
            (-0.12, -0.14, 0.020, 3.0, -0.08, False),
            ( 0.54,  0.04, 0.018, 2.8,  0.02, False),
        ]
        for cx, cy, rs, elong, ang, bk in drops:
            jx = cx + float(c.rng.uniform(-0.05, 0.05))
            jy = flip_y * cy + float(c.rng.uniform(-0.05, 0.05))
            c.add_oblique_drop(jx, jy, rs * elong * sz_mul, rs * sz_mul, angle=ang * flip_y, weight=float(c.rng.uniform(1.08, 1.32)), warp=0.016, taper=0.52, bokeh=bk)
        # Only a few crisp trailing beads behind the main streaks
        for _ in range(18):
            cx = float(c.rng.uniform(-0.55, 0.58))
            cy = float(c.rng.uniform(-0.48, 0.48))
            r = float(c.rng.uniform(0.007, 0.014)) * sz_mul
            c.add_oblique_drop(cx, cy, r * 2.1, r, angle=float(c.rng.uniform(-0.2, 0.2)), weight=1.08, warp=0.006, taper=0.35)

    else:
        # 8. Long Sweeping Stretched Smear on Glass (long organic glancing wet streak spanning the frame)
        # Main long continuous-to-tapering wet smear along a slight natural curve (-0.72 -> +0.42)
        for t in np.linspace(0.0, 1.0, 15):
            tf = float(t)
            sx = -0.72 + 1.18 * tf
            sy = flip_y * (0.09 * math.sin(tf * math.pi * 1.15) - 0.03) + float(c.rng.uniform(-0.014, 0.014))
            slope_y = flip_y * (0.09 * math.pi * 1.15 * math.cos(tf * math.pi * 1.15))
            ang = math.atan2(slope_y, 1.18)
            # Heavier grazing impact near entry, stretching thinner & flatter across glass
            thickness_profile = (1.18 - 0.72 * tf) * (0.85 + 0.30 * math.sin(tf * 9.0))
            r_s = 0.044 * thickness_profile * sz_mul
            r_l = 0.135 * (1.05 - 0.35 * tf) * sz_mul
            c.add_oblique_drop(
                sx, sy, r_l, r_s, angle=ang,
                weight=float(c.rng.uniform(1.06, 1.30)),
                warp=0.034, taper=0.40, bokeh=False,
            )

        # Stretched leading droplets detaching cleanly ahead of the long smear (+0.44 -> +0.76)
        for dx, dy, rs, elong, ang in [
            (0.46,  0.04, 0.024, 3.6,  0.06),
            (0.60, -0.04, 0.018, 3.8, -0.06),
            (0.71,  0.02, 0.013, 3.2,  0.02),
            (0.52,  0.14, 0.015, 3.1,  0.16),
            (0.36, -0.15, 0.017, 2.9, -0.18),
        ]:
            c.add_oblique_drop(
                dx, flip_y * dy, rs * elong * sz_mul, rs * sz_mul,
                angle=flip_y * ang, weight=float(c.rng.uniform(1.05, 1.30)),
                warp=0.014, taper=0.52, bokeh=False,
            )

        # Delicate asymmetrical fine spatter sheared off along the smear
        for _ in range(28):
            tf = float(c.rng.uniform(0.08, 0.98))
            sx = -0.68 + 1.38 * tf
            side = 1.0 if float(c.rng.random()) < 0.6 else -1.0
            sy = flip_y * (0.06 * math.sin(tf * math.pi) + side * float(c.rng.uniform(0.06, 0.24)))
            if math.hypot(sx, sy) > 0.82:
                continue
            r = float(c.rng.uniform(0.006, 0.015)) * sz_mul
            c.add_oblique_drop(
                sx, sy, r * float(c.rng.uniform(2.0, 3.6)), r,
                angle=flip_y * (side * float(c.rng.uniform(0.04, 0.20))),
                weight=float(c.rng.uniform(0.92, 1.22)), warp=0.008, taper=0.45, bokeh=False,
            )
        c.add_micro_aerosol(-0.40, 0.0, spread_rad=0.28, count=48, max_dist=1.18)

    return c.render(is_poison=is_poison)


# ---------------------------------------------------------------------------
# Optical Camera-Lens Light Flare & Spark Generator (for ADD blend + tinting)
# Pure luminous neutral-white RGB with physically shaped additive alpha so
# WoW Texture:SetBlendMode("ADD") + SetVertexColor(r, g, b) renders true light!
# ---------------------------------------------------------------------------
class OpticalLightCanvas:
    def __init__(self, seed: int, size: int = SIZE):
        self.size = size
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        lin = np.linspace(-1.0, 1.0, size, dtype=np.float32)
        self.X, self.Y = np.meshgrid(lin, lin)
        self.R = np.sqrt(self.X * self.X + self.Y * self.Y)
        self.intensity = np.zeros((size, size), dtype=np.float32)
        self.core_hot = np.zeros((size, size), dtype=np.float32)

    def add_star_point(self, cx: float, cy: float, radius: float, brightness: float = 1.0, halo_scale: float = 3.2) -> None:
        if math.hypot(cx, cy) > 0.84:
            return
        dx = self.X - cx
        dy = self.Y - cy
        d2 = dx * dx + dy * dy
        # Crisp hot pinpoint core + soft inverse-quadratic optical glow
        core = np.exp(-d2 / max(radius * radius, 1e-6))
        halo = 1.0 / (1.0 + d2 / max((radius * halo_scale) ** 2, 1e-5))
        halo = np.power(halo, 1.8) * 0.42
        self.intensity += brightness * (core + halo)
        self.core_hot += brightness * core

    def add_anamorphic_streak(
        self,
        cx: float,
        cy: float,
        length: float,
        thickness: float,
        angle: float = 0.0,
        brightness: float = 1.0,
        asymmetry: float = 0.0,
    ) -> None:
        """Crisp camera-lens anamorphic diffraction streak with silky falloff."""
        dx = self.X - cx
        dy = self.Y - cy
        ca, sa = math.cos(angle), math.sin(angle)
        u = dx * ca + dy * sa
        v = -dx * sa + dy * ca

        # Optional forward stretch along +u (asymmetry > 0 makes +X tail longer)
        len_eff = np.where(u >= 0, length * (1.0 + asymmetry), length * max(0.25, 1.0 - asymmetry * 0.65))
        un = u / np.maximum(len_eff, 1e-4)
        vn = v / max(thickness, 1e-4)

        # Smooth longitudinal taper + razor-crisp transverse diffraction core + soft sheath
        along = np.exp(-np.power(np.abs(un), 1.55) * 2.2)
        across_core = np.exp(-(vn * vn) * 2.4)
        across_glow = 1.0 / (1.0 + (vn * 0.42) ** 2)
        contrib = brightness * along * (0.85 * across_core + 0.28 * across_glow)
        self.intensity += contrib
        self.core_hot += brightness * along * across_core

    def add_spark(
        self,
        cx: float,
        cy: float,
        length: float,
        width: float,
        angle: float,
        brightness: float = 1.0,
    ) -> None:
        if math.hypot(cx, cy) > 0.84:
            return
        dx = self.X - cx
        dy = self.Y - cy
        ca, sa = math.cos(angle), math.sin(angle)
        u = (dx * ca + dy * sa) / max(length, 1e-4)
        v = (-dx * sa + dy * ca) / max(width, 1e-4)
        d2 = u * u + v * v
        core = np.exp(-d2 * 1.8)
        glow = np.exp(-d2 * 0.42) * 0.34
        self.intensity += brightness * (core + glow)
        self.core_hot += brightness * core * 0.85

    def add_lens_ring(
        self,
        cx: float,
        cy: float,
        radius: float,
        ring_width: float,
        brightness: float = 0.65,
        crescent_angle: float = 0.0,
        crescent_bias: float = 0.55,
    ) -> None:
        """Translucent hollow optical lens-flare ghost ring / bokeh orb with crescent bias."""
        dx = self.X - cx
        dy = self.Y - cy
        r = np.sqrt(dx * dx + dy * dy) + 1e-6
        ang = np.arctan2(dy, dx)
        # Soft translucent interior fill + bright crisp refractive rim
        rim = np.exp(-((r - radius) / max(ring_width, 1e-4)) ** 2 * 1.6)
        fill = (1.0 - smoothstep(radius - ring_width * 0.5, radius + ring_width * 0.8, r)) * 0.18
        dir_mod = 1.0 - crescent_bias * 0.5 + crescent_bias * 0.5 * np.cos(ang - crescent_angle)
        contrib = brightness * (rim * dir_mod + fill * (0.65 + 0.35 * dir_mod))
        self.intensity += contrib
        self.core_hot += brightness * rim * dir_mod * 0.55

    def add_spark_cone(
        self,
        ox: float,
        oy: float,
        spread_rad: float,
        count: int,
        dist_range=(0.06, 1.15),
        size_range=(0.004, 0.014),
        elong_range=(2.2, 6.5),
    ) -> None:
        for _ in range(count):
            ang = float(self.rng.normal(0.0, spread_rad * 0.5))
            ang = max(-spread_rad, min(spread_rad, ang))
            u = float(self.rng.random())
            dist = dist_range[0] + (dist_range[1] - dist_range[0]) * (u ** 0.82)
            cx = ox + math.cos(ang) * dist
            cy = oy + math.sin(ang) * dist
            if math.hypot(cx, cy) > 0.83:
                continue
            w = size_range[0] + (size_range[1] - size_range[0]) * (float(self.rng.random()) ** 1.8)
            w *= max(0.45, 1.1 - dist * 0.40)
            elong = float(self.rng.uniform(elong_range[0], elong_range[1]))
            bright = float(self.rng.uniform(0.55, 1.35)) * max(0.4, 1.15 - dist * 0.45)
            self.add_spark(cx, cy, w * elong, w, ang + float(self.rng.uniform(-0.08, 0.08)), brightness=bright)

    def render(self) -> Image.Image:
        # Strict circular safe mask so arbitrary radial SetRotation never clips
        circle_mask = 1.0 - smoothstep(0.76, 0.91, self.R)
        val = self.intensity * circle_mask
        hot = self.core_hot * circle_mask

        # Tone-mapped smooth optical alpha (preserves delicate halos while keeping crisp bright cores)
        alpha = 1.0 - np.exp(-val * 1.15)
        alpha = np.clip(alpha, 0.0, 1.0)
        # Clean zero cutoff on imperceptible tail (< 0.008) so borders stay strictly 0
        alpha = np.where(alpha < 0.008, 0.0, alpha)

        # Pure luminous white RGB (slightly crisper bright core -> lets SetVertexColor tint cleanly!)
        # Keeping RGB = 255 everywhere means additive RGB = alpha * VertexColor with zero color muddying.
        out = np.zeros((self.size, self.size, 4), dtype=np.uint8)
        core_lift = np.clip(hot * 0.35, 0.0, 1.0)
        out[..., 0] = np.clip((0.96 + 0.04 * core_lift) * 255.0, 0, 255).astype(np.uint8)
        out[..., 1] = np.clip((0.97 + 0.03 * core_lift) * 255.0, 0, 255).astype(np.uint8)
        out[..., 2] = 255
        out[..., 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
        return Image.fromarray(out, mode="RGBA")


def build_light_archetype(idx: int, seed: int) -> Image.Image:
    c = OpticalLightCanvas(seed=seed)

    if idx == 1:
        # 1. Anamorphic Lens Flare & Pinpoint Sparks (sleek cinema flash along +X)
        cx, cy = -0.22, 0.0
        c.add_star_point(cx, cy, radius=0.042, brightness=1.65, halo_scale=3.8)
        c.add_anamorphic_streak(cx, cy, length=0.58, thickness=0.016, angle=0.0, brightness=1.45, asymmetry=0.45)
        c.add_anamorphic_streak(cx, cy, length=0.22, thickness=0.010, angle=math.pi * 0.5, brightness=0.72, asymmetry=0.0)
        c.add_anamorphic_streak(cx, cy, length=0.18, thickness=0.008, angle=0.48, brightness=0.45, asymmetry=0.2)
        c.add_anamorphic_streak(cx, cy, length=0.18, thickness=0.008, angle=-0.48, brightness=0.45, asymmetry=0.2)
        c.add_spark_cone(cx, cy, spread_rad=0.48, count=36, dist_range=(0.10, 0.96), size_range=(0.004, 0.012), elong_range=(2.6, 6.2))

    elif idx == 2:
        # 2. High-Velocity Kinetic Spark Shower (fine directional burst of glowing sparks along +X)
        ox, oy = -0.52, 0.0
        c.add_star_point(ox + 0.06, oy, radius=0.028, brightness=1.15, halo_scale=3.0)
        c.add_spark_cone(ox, oy, spread_rad=0.56, count=68, dist_range=(0.06, 1.24), size_range=(0.004, 0.013), elong_range=(2.5, 7.0))
        # A few crisp pinpoint sparkles scattered in the spray
        for _ in range(28):
            ang = float(c.rng.normal(0.0, 0.34))
            dist = float(c.rng.uniform(0.14, 1.15))
            px, py = ox + math.cos(ang) * dist, oy + math.sin(ang) * dist
            c.add_star_point(px, py, radius=float(c.rng.uniform(0.006, 0.013)), brightness=float(c.rng.uniform(0.6, 1.2)), halo_scale=2.2)

    elif idx == 3:
        # 3. Sweeping Curved Starlight Ribbon (arc of luminous motes & fine streak glints)
        for t in np.linspace(0.05, 0.95, 22):
            tf = float(t)
            bx = -0.64 + 1.28 * tf
            by = 0.36 * (tf - 0.5) ** 2 * 4.0 - 0.22 + float(c.rng.uniform(-0.025, 0.025))
            slope_y = 0.36 * 8.0 * (tf - 0.5)
            ang = math.atan2(slope_y, 1.28)
            w = (0.006 + 0.010 * (1.0 - abs(tf - 0.4))) * float(c.rng.uniform(0.7, 1.3))
            c.add_spark(bx, by, w * float(c.rng.uniform(3.2, 6.5)), w, ang, brightness=float(c.rng.uniform(0.75, 1.45)))
            if float(c.rng.random()) < 0.55:
                off = float(c.rng.uniform(0.04, 0.18)) * (1.0 if float(c.rng.random()) < 0.5 else -1.0)
                c.add_star_point(bx, by + off, radius=float(c.rng.uniform(0.006, 0.015)), brightness=float(c.rng.uniform(0.5, 1.1)), halo_scale=2.4)
        c.add_star_point(-0.20, -0.18, radius=0.032, brightness=1.25, halo_scale=3.4)

    elif idx == 4:
        # 4. Translucent Optical Lens-Flare Ghost Rings & Crescent Glints
        c.add_lens_ring(-0.18, -0.02, radius=0.26, ring_width=0.026, brightness=0.88, crescent_angle=0.25, crescent_bias=0.72)
        c.add_lens_ring( 0.24,  0.04, radius=0.14, ring_width=0.018, brightness=0.74, crescent_angle=-0.20, crescent_bias=0.65)
        c.add_lens_ring( 0.48,  0.06, radius=0.075, ring_width=0.012, brightness=0.62, crescent_angle=0.10, crescent_bias=0.55)
        # Hot focal glint on the main ring edge + subtle flare streak
        c.add_star_point(-0.42, -0.04, radius=0.034, brightness=1.50, halo_scale=3.6)
        c.add_anamorphic_streak(-0.42, -0.04, length=0.42, thickness=0.012, angle=0.08, brightness=0.95, asymmetry=0.50)
        for _ in range(22):
            px = float(c.rng.uniform(-0.55, 0.62))
            py = float(c.rng.uniform(-0.42, 0.42))
            c.add_star_point(px, py, radius=float(c.rng.uniform(0.005, 0.012)), brightness=float(c.rng.uniform(0.45, 1.05)), halo_scale=2.2)

    elif idx == 5:
        # 5. Crisp 6-Point Optical Aperture Starburst + Twinkling Dust
        cx, cy = -0.10, 0.0
        c.add_star_point(cx, cy, radius=0.048, brightness=1.75, halo_scale=4.0)
        for ang, ln, th, br in [
            (0.0,             0.56, 0.015, 1.35),
            (math.pi / 3.0,   0.32, 0.010, 0.80),
            (-math.pi / 3.0,  0.32, 0.010, 0.80),
            (math.pi * 0.5,   0.22, 0.008, 0.55),
        ]:
            c.add_anamorphic_streak(cx, cy, length=ln, thickness=th, angle=ang, brightness=br, asymmetry=(0.35 if ang == 0.0 else 0.0))
        c.add_lens_ring(cx, cy, radius=0.18, ring_width=0.022, brightness=0.45, crescent_angle=0.0, crescent_bias=0.35)
        c.add_spark_cone(cx - 0.12, cy, spread_rad=0.72, count=34, dist_range=(0.12, 0.78), size_range=(0.004, 0.011), elong_range=(2.0, 4.8))

    elif idx == 6:
        # 6. Long Sweeping Optical Light Streak (sleek stretched energy lash + trailing sparks)
        c.add_anamorphic_streak(-0.18, 0.0, length=0.66, thickness=0.018, angle=0.05, brightness=1.45, asymmetry=0.30)
        c.add_anamorphic_streak( 0.14, 0.02, length=0.48, thickness=0.011, angle=-0.04, brightness=1.05, asymmetry=0.35)
        c.add_star_point(-0.48, -0.02, radius=0.036, brightness=1.55, halo_scale=3.4)
        for _ in range(44):
            tf = float(c.rng.uniform(0.0, 1.0))
            sx = -0.66 + 1.36 * tf
            sy = float(c.rng.normal(0.0, 0.09 + 0.08 * tf))
            w = float(c.rng.uniform(0.004, 0.010))
            c.add_spark(sx, sy, w * float(c.rng.uniform(3.0, 7.2)), w, float(c.rng.uniform(-0.14, 0.14)), brightness=float(c.rng.uniform(0.6, 1.25)))

    elif idx == 7:
        # 7. Crisp Diamond Prism Shards & Starlight Needles (sharp caster energy, zero soap bubbles!)
        ox, oy = -0.36, 0.0
        # Primary sharp 4-point diamond star glint + thin diagonal prism rays
        c.add_star_point(ox, oy, radius=0.026, brightness=1.55, halo_scale=2.8)
        c.add_anamorphic_streak(ox, oy, length=0.46, thickness=0.011, angle=0.12, brightness=1.20, asymmetry=0.45)
        c.add_anamorphic_streak(ox, oy, length=0.34, thickness=0.009, angle=-0.22, brightness=0.95, asymmetry=0.40)
        c.add_anamorphic_streak(ox, oy, length=0.16, thickness=0.007, angle=math.pi * 0.5 + 0.12, brightness=0.65, asymmetry=0.0)
        # Scattered crisp miniature 4-point diamond star glints flying outward along +X
        glints = [
            (-0.08, -0.22, 0.015, 0.22, 1.25),
            ( 0.06,  0.18, 0.018, 0.26, 1.35),
            ( 0.22, -0.06, 0.016, 0.28, 1.30),
            ( 0.34,  0.26, 0.012, 0.18, 1.05),
            ( 0.42, -0.20, 0.013, 0.20, 1.10),
            ( 0.52,  0.05, 0.011, 0.18, 1.00),
            (-0.18,  0.28, 0.012, 0.16, 0.95),
        ]
        for gx, gy, rad, slen, br in glints:
            c.add_star_point(gx, gy, radius=rad, brightness=br, halo_scale=2.2)
            c.add_anamorphic_streak(gx, gy, length=slen, thickness=0.006, angle=0.04, brightness=br * 0.85, asymmetry=0.25)
            c.add_anamorphic_streak(gx, gy, length=slen * 0.42, thickness=0.005, angle=math.pi * 0.5, brightness=br * 0.55, asymmetry=0.0)
        c.add_spark_cone(ox, oy, spread_rad=0.58, count=42, dist_range=(0.08, 1.12), size_range=(0.0035, 0.0095), elong_range=(3.2, 7.5))

    else:
        # 8. Twin Fanning Luminous Spark Streams (graceful diverging magic trails along +X)
        ox, oy = -0.56, 0.0
        c.add_star_point(ox + 0.04, oy, radius=0.032, brightness=1.35, halo_scale=3.2)
        for base_ang in (-0.28, -0.06, 0.22):
            c.add_anamorphic_streak(ox + math.cos(base_ang) * 0.24, oy + math.sin(base_ang) * 0.24, length=0.44, thickness=0.010, angle=base_ang, brightness=0.88, asymmetry=0.40)
            for j in range(9):
                dist = 0.12 + j * 0.11 + float(c.rng.uniform(-0.03, 0.03))
                px = ox + math.cos(base_ang) * dist + float(c.rng.uniform(-0.025, 0.025))
                py = oy + math.sin(base_ang) * dist + float(c.rng.uniform(-0.025, 0.025))
                w = float(c.rng.uniform(0.005, 0.011)) * max(0.45, 1.15 - dist * 0.45)
                c.add_spark(px, py, w * float(c.rng.uniform(2.8, 6.2)), w, base_ang, brightness=float(c.rng.uniform(0.7, 1.35)))
        c.add_spark_cone(ox, oy, spread_rad=0.52, count=36, dist_range=(0.10, 1.18), size_range=(0.0035, 0.009), elong_range=(2.4, 5.8))

    return c.render()


# ---------------------------------------------------------------------------
# Real-Time Directional Gravity Drip Rivulet Textures (256x64 Horizontal Trail + 128x128 Head)
# Horizontal orientation (U = 0 start -> U = 1 leading tip, V = across thickness)
# maps natively onto WoW Frame:CreateLine() at ANY 360-degree slanted angle!
# ---------------------------------------------------------------------------
def build_drip_trail(is_poison: bool, width: int = 256, height: int = 64) -> Image.Image:
    lin_u = np.linspace(0.0, 1.0, width, dtype=np.float32)   # 0 = origin, 1 = leading tip
    lin_y = np.linspace(-1.0, 1.0, height, dtype=np.float32) # across thickness
    U, Y = np.meshgrid(lin_u, lin_y)

    # Gentle organic meander across thickness + tapered emergence at u=0
    center_y = np.sin(U * (2.2 * math.pi)) * 0.11 * smoothstep(0.0, 0.25, U) * (1.0 - 0.85 * smoothstep(0.82, 1.0, U))
    n_var = fbm_2d(U * 8.0 - 1.3, Y * 3.5 + 2.1, 9101 if is_poison else 8101, 3)
    start_taper = smoothstep(0.0, 0.14, U)
    end_taper = 1.0 - 0.18 * smoothstep(0.88, 1.0, U)
    bead_wave = 0.86 + 0.20 * np.sin(U * 17.0 + 0.5) + (n_var - 0.5) * 0.16
    half_h = (0.16 + 0.06 * U) * (0.38 + 0.62 * start_taper) * end_taper * bead_wave

    dy = (Y - center_y) / np.maximum(half_h, 1e-4)
    field = np.exp(-(dy * dy) * 1.45)

    edge_guard = 1.0 - smoothstep(0.74, 0.96, np.abs(Y))
    field = field * edge_guard

    thr = 0.32
    sil_alpha = smoothstep(thr - 0.05, thr + 0.05, field) * smoothstep(0.0, 0.06, U)
    inside = np.clip((field - (thr - 0.01)) / 0.72, 0.0, 1.0)
    dome = np.power(inside, 0.45)

    gy, gx = np.gradient(dome)
    nx = -gx * 4.0
    ny = -gy * 10.0
    nz = np.ones_like(nx, dtype=np.float32)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen
    ny /= nlen
    nz /= nlen
    slope = np.clip(np.sqrt(nx * nx + ny * ny), 0.0, 1.0)

    lx, ly, lz = -0.45, -0.58, 0.678
    ndotl = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
    hx, hy, hz = lx, ly, lz + 1.0
    hlen = math.sqrt(hx * hx + hy * hy + hz * hz)
    ndoth = np.clip((nx * hx + ny * hy + nz * hz) / hlen, 0.0, 1.0)
    spec = np.power(ndoth, 34.0) * 0.65 * smoothstep(0.10, 0.50, slope)
    meniscus = smoothstep(0.02, 0.18, inside) * (1.0 - smoothstep(0.24, 0.65, inside))

    if is_poison:
        c_in = np.array([122.0, 214.0, 18.0], dtype=np.float32)
        c_rim = np.array([182.0, 250.0, 30.0], dtype=np.float32)
        c_spec = np.array([252.0, 255.0, 232.0], dtype=np.float32)
        rw = np.clip(meniscus * 0.85 + slope * 0.4, 0.0, 1.0)[..., None]
        col = c_in * (1.0 - rw) + c_rim * rw + spec[..., None] * c_spec
        alpha = sil_alpha * np.clip(0.24 + 0.30 * inside + 0.46 * meniscus + 0.32 * spec, 0.0, 0.86)
        bleed = np.array([140.0, 224.0, 20.0], dtype=np.float32)
    else:
        c_in = np.array([148.0, 12.0, 18.0], dtype=np.float32)
        c_deep = np.array([62.0, 4.0, 8.0], dtype=np.float32)
        c_spec = np.array([255.0, 205.0, 208.0], dtype=np.float32)
        w = smoothstep(0.15, 0.85, inside)[..., None]
        col = c_in * (1.0 - w) + c_deep * w
        col = col * (0.82 + 0.24 * ndotl[..., None]) + spec[..., None] * 0.68 * c_spec
        alpha = sil_alpha * np.clip(0.32 + 0.40 * inside + 0.32 * meniscus + 0.26 * spec, 0.0, 0.90)
        bleed = np.array([96.0, 8.0, 14.0], dtype=np.float32)

    vis = smoothstep(0.0, 0.06, alpha)[..., None]
    final_rgb = bleed * (1.0 - vis) + col * vis

    out = np.zeros((height, width, 4), dtype=np.uint8)
    out[..., :3] = np.clip(final_rgb, 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def build_drip_head(is_poison: bool, size: int = 128) -> Image.Image:
    """Swollen glistening gravity teardrop bead riding at the leading tip of a drip trail."""
    lin = np.linspace(-1.0, 1.0, size, dtype=np.float32)
    X, Y = np.meshgrid(lin, lin)  # Y = -1 top (neck), Y = +1 bottom (heavy bulb)

    # Plump vertical teardrop: narrow tapering neck toward top (-Y), heavy rounded dome at bottom (+Y)
    yn = (Y - 0.08) / 0.62
    width_mod = np.clip(1.0 + 0.48 * np.tanh((Y + 0.05) * 1.9), 0.22, 1.48)
    xn = X / (0.36 * width_mod)
    d2 = xn * xn + yn * yn
    field = np.exp(-d2 * 1.45)

    # Soft circular boundary guard so border alpha is strictly 0
    r = np.sqrt(X * X + Y * Y)
    field = field * (1.0 - smoothstep(0.76, 0.94, r))

    thr = 0.34
    sil_alpha = smoothstep(thr - 0.045, thr + 0.045, field)
    inside = np.clip((field - (thr - 0.01)) / 0.72, 0.0, 1.0)
    dome = np.power(inside, 0.40)

    gy, gx = np.gradient(dome)
    nx = -gx * 16.0
    ny = -gy * 16.0
    nz = np.ones_like(nx, dtype=np.float32)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen
    ny /= nlen
    nz /= nlen
    slope = np.clip(np.sqrt(nx * nx + ny * ny), 0.0, 1.0)

    lx, ly, lz = -0.50, -0.62, 0.605
    ndotl = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
    caustic_dir = np.clip(-(nx * lx + ny * ly) + 0.28 * nz, 0.0, 1.0)
    caustic = np.power(caustic_dir, 2.2) * smoothstep(0.18, 0.72, slope)

    hx, hy, hz = lx, ly, lz + 1.0
    hlen = math.sqrt(hx * hx + hy * hy + hz * hz)
    ndoth = np.clip((nx * hx + ny * hy + nz * hz) / hlen, 0.0, 1.0)
    spec = np.power(ndoth, 40.0) * 0.85 * smoothstep(0.08, 0.52, slope)
    meniscus = smoothstep(0.02, 0.16, inside) * (1.0 - smoothstep(0.22, 0.64, inside))

    if is_poison:
        c_in = np.array([118.0, 212.0, 18.0], dtype=np.float32)
        c_rim = np.array([176.0, 250.0, 28.0], dtype=np.float32)
        c_caustic = np.array([232.0, 255.0, 102.0], dtype=np.float32)
        c_spec = np.array([254.0, 255.0, 236.0], dtype=np.float32)
        rw = np.clip(meniscus * 0.85 + slope * 0.45, 0.0, 1.0)[..., None]
        col = c_in * (1.0 - rw) + c_rim * rw
        col = col + caustic[..., None] * 0.58 * c_caustic + spec[..., None] * c_spec
        alpha = sil_alpha * np.clip(0.32 + 0.40 * inside + 0.46 * meniscus + 0.45 * spec + 0.24 * caustic, 0.0, 0.96)
        bleed = np.array([140.0, 224.0, 20.0], dtype=np.float32)
    else:
        c_thin = np.array([164.0, 16.0, 22.0], dtype=np.float32)
        c_mid = np.array([104.0, 8.0, 14.0], dtype=np.float32)
        c_deep = np.array([40.0, 3.0, 6.0], dtype=np.float32)
        c_caustic = np.array([204.0, 28.0, 36.0], dtype=np.float32)
        c_spec = np.array([255.0, 214.0, 216.0], dtype=np.float32)
        # Heavier pooled dark crimson at the bottom bulge of the drop
        bulge = np.clip(inside * (0.82 + 0.30 * np.clip(Y, 0.0, 1.0)), 0.0, 1.0)
        w1 = smoothstep(0.0, 0.42, bulge)[..., None]
        w2 = smoothstep(0.36, 0.86, bulge)[..., None]
        col = c_thin * (1.0 - w1) + c_mid * w1
        col = col * (1.0 - w2) + c_deep * w2
        col = col * (0.82 + 0.26 * ndotl[..., None]) + caustic[..., None] * 0.40 * c_caustic + spec[..., None] * 0.82 * c_spec
        alpha = sil_alpha * np.clip(0.42 + 0.46 * inside + 0.34 * meniscus + 0.32 * spec, 0.0, 0.97)
        bleed = np.array([96.0, 8.0, 14.0], dtype=np.float32)

    vis = smoothstep(0.0, 0.06, alpha)[..., None]
    final_rgb = bleed * (1.0 - vis) + col * vis

    out = np.zeros((size, size, 4), dtype=np.uint8)
    out[..., :3] = np.clip(final_rgb, 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    for prefix, is_poison, base_seed in [("splatter", False, 3100), ("poison", True, 5200)]:
        for idx in range(1, 9):
            img = build_archetype(idx, base_seed + idx * 131, is_poison=is_poison)
            out_path = os.path.join(OUT_DIR, f"{prefix}_{idx}.tga")
            img.save(out_path, format="TGA", compression=None)
            arr = np.array(img)
            alpha = arr[..., 3]
            cov = float((alpha > 12).mean() * 100.0)
            bmax = int(max(alpha[0, :].max(), alpha[-1, :].max(), alpha[:, 0].max(), alpha[:, -1].max()))
            assert bmax == 0, f"{out_path} has border alpha {bmax}"
            print(f"[OK] {prefix}_{idx}.tga (glass-lens) | cov={cov:5.1f}% | max_a={int(alpha.max())} | border={bmax}")

    for idx in range(1, 9):
        img = build_light_archetype(idx, 7400 + idx * 137)
        out_path = os.path.join(OUT_DIR, f"light_{idx}.tga")
        img.save(out_path, format="TGA", compression=None)
        arr = np.array(img)
        alpha = arr[..., 3]
        cov = float((alpha > 12).mean() * 100.0)
        bmax = int(max(alpha[0, :].max(), alpha[-1, :].max(), alpha[:, 0].max(), alpha[:, -1].max()))
        assert bmax == 0, f"{out_path} has border alpha {bmax}"
        print(f"[OK] light_{idx}.tga (optical-add) | cov={cov:5.1f}% | max_a={int(alpha.max())} | border={bmax}")

    for suffix, is_poison in [("blood", False), ("poison", True)]:
        trail = build_drip_trail(is_poison=is_poison)
        head = build_drip_head(is_poison=is_poison)
        for name, im in [(f"drip_trail_{suffix}.tga", trail), (f"drip_head_{suffix}.tga", head)]:
            p = os.path.join(OUT_DIR, name)
            im.save(p, format="TGA", compression=None)
            a = np.array(im)[..., 3]
            print(f"[OK] {name} | {im.size} {im.mode} | max_a={int(a.max())}")


if __name__ == "__main__":
    main()
