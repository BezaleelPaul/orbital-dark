#!/usr/bin/env python3
"""
ORBITAL DARK — asset builder.

Source of truth for every raster asset used by the three themes.
Run from anywhere:

    python3 build/build-assets.py

It never modifies the source wallpaper. Outputs:

    assets/background/orbital-background-1920x1080.png   (shared master)
    assets/overlays/scrim-1920x1080.png                  (legibility overlay)
    assets/orbit/*.png                                   (emblem + orbit layers)
    assets/icons/*.png                                   (SDDM controls)
    plasma/theme/org.orbital.dark/contents/splash/images/ (deployed copies)
    sddm/theme/org.orbital.dark/                          (deployed copies)
    plymouth/theme/org.orbital.dark/                      (deployed copies)

Palette
    #08070D  background
    #A66BFF  primary neon purple
    #C8A8FF  secondary lavender
    #E7D7FF  highlight
    #F5F0FF  main typography
    #A99BBF  muted typography
"""

from __future__ import annotations

import hashlib
import math
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SOURCE = Path("/home/bezaleelpaul/Downloads/Neon Orbital Dawn.png")

BG = "#08070D"
PRIMARY = "#A66BFF"
LAVENDER = "#C8A8FF"
HIGHLIGHT = "#E7D7FF"
TEXT = "#F5F0FF"
MUTED = "#A99BBF"

TARGET_W, TARGET_H = 1920, 1080

FONT_LIGHT = "/usr/share/fonts/truetype/ubuntu/Ubuntu-L.ttf"
FONT_REGULAR = "/usr/share/fonts/truetype/ubuntu/Ubuntu-R.ttf"

OUT_BG = ROOT / "assets/background"
OUT_OVERLAY = ROOT / "assets/overlays"
OUT_ORBIT = ROOT / "assets/orbit"
OUT_ICONS = ROOT / "assets/icons"

PLASMA_IMG = ROOT / "plasma/theme/org.orbital.dark/contents/splash/images"
SDDM_DIR = ROOT / "sddm/theme/org.orbital.dark"
PLY_DIR = ROOT / "plymouth/theme/org.orbital.dark"


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------

def hex_rgba(color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    color = color.lstrip("#")
    return (int(color[0:2], 16), int(color[2:4], 16), int(color[4:6], 16), alpha)


def smoothstep(edge0: float, edge1: float, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def radial_layer(size: int, stops: list[tuple[float, tuple[int, int, int], int]], gamma: float = 1.0) -> Image.Image:
    """Radial alpha glow. stops: [(radius_fraction, (r,g,b), alpha), ...]."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    c = (size - 1) / 2.0
    r = np.sqrt((xx - c) ** 2 + (yy - c) ** 2) / (size / 2.0)

    radius = np.array([s[0] for s in stops], dtype=np.float32)
    alpha = np.array([s[2] for s in stops], dtype=np.float32)
    cols = np.array([s[1] for s in stops], dtype=np.float32)

    a = np.interp(r, radius, alpha, left=alpha[0], right=alpha[-1]) / 255.0
    a = np.clip(a, 0, 1) ** gamma
    rgb = np.empty((size, size, 3), dtype=np.float32)
    for ch in range(3):
        rgb[..., ch] = np.interp(r, radius, cols[:, ch])
    rgb = np.clip(rgb, 0, 255)
    arr = np.dstack([rgb, (a * 255)]).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def save_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True, compress_level=9)
    print(f"  wrote {path.relative_to(ROOT)}  ({img.width}x{img.height}, {path.stat().st_size // 1024} KiB)")


def load_font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def tracked_text(text: str, font: ImageFont.FreeTypeFont, tracking: int, color: str) -> Image.Image:
    """Render text with manual letter-spacing on a transparent canvas (3x supersampled)."""
    S = 3
    f = load_font(font.path, font.size * S)
    tr = tracking * S
    widths = []
    for ch in text:
        box = f.getbbox(ch) if ch != " " else (0, 0, f.size * 0.3, 0)
        widths.append(box[2] - box[0] if ch != " " else f.size // 3)
    total = sum(widths) + tr * (len(text) - 1)
    asc, desc = f.getmetrics()
    pad = f.size
    canvas = Image.new("RGBA", (int(total) + pad * 2, asc + desc + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    x = pad
    fill = hex_rgba(color)
    for ch, w in zip(text, widths):
        if ch != " ":
            d.text((x, pad), ch, font=f, fill=fill)
        x += w + tr
    return canvas.resize((canvas.width // S, canvas.height // S), Image.LANCZOS)


# --------------------------------------------------------------------------
# background + scrim
# --------------------------------------------------------------------------

def build_background() -> Image.Image:
    if not SOURCE.exists():
        sys.exit(f"FATAL: source wallpaper missing: {SOURCE}")

    src = Image.open(SOURCE).convert("RGB")
    print(f"source: {src.width}x{src.height} {Image.open(SOURCE).format}")

    scale = max(TARGET_W / src.width, TARGET_H / src.height)
    new = src.resize((math.ceil(src.width * scale), math.ceil(src.height * scale)), Image.LANCZOS)
    left = (new.width - TARGET_W) // 2
    top = (new.height - TARGET_H) // 2
    bg = new.crop((left, top, left + TARGET_W, top + TARGET_H))

    # Very mild micro-contrast recovery after 1.4x upscale. No colour grading
    # is baked in: the original palette is preserved.
    bg = bg.filter(ImageFilter.UnsharpMask(radius=1.1, percent=55, threshold=3))

    save_png(bg, OUT_BG / "orbital-background-1920x1080.png")
    md5 = hashlib.md5(SOURCE.read_bytes()).hexdigest()
    (OUT_BG / "source-info.txt").write_text(
        "ORBITAL DARK — background provenance\n"
        "=====================================\n"
        f"source      : {SOURCE}\n"
        f"source md5  : {md5}\n"
        f"source size : {src.width}x{src.height} {Image.open(SOURCE).format}\n"
        f"derived     : {TARGET_W}x{TARGET_H} PNG, aspect-preserving cover crop\n"
        "processing  : Lanczos upscale (1.406x) + mild unsharp mask, no colour grading\n"
        "note        : the source file is never modified; this file is the deployed copy.\n"
    )
    return bg


def build_scrim() -> None:
    """Legibility overlay: top scrim + soft edge vignette + gentle text-backdrop."""
    w, h = TARGET_W, TARGET_H
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x = xx / (w - 1)
    y = yy / (h - 1)
    r = np.sqrt(((x - 0.5) * 1.02) ** 2 + ((y - 0.48) * 0.98) ** 2) / 0.7071

    top = 0.34 * np.clip((0.60 - y) / 0.60, 0, 1) ** 1.5
    edge = 0.30 * smoothstep(0.42, 0.98, r) ** 1.4
    # Two soft pools: one behind the emblem, one behind the stacked text.
    centre = 0.14 * np.exp(-(((x - 0.5) ** 2) / 0.045 + ((y - 0.42) ** 2) / 0.020))
    lower = 0.17 * np.exp(-(((x - 0.5) ** 2) / 0.070 + ((y - 0.63) ** 2) / 0.030))
    band = 0.20 * np.exp(-(((x - 0.5) ** 2) / 0.075 + ((y - 0.45) ** 2) / 0.040))
    alpha = np.clip(top + edge + centre + lower + band, 0, 0.68)

    rgb = np.zeros((h, w, 3), dtype=np.float32)
    rgb[..., 0], rgb[..., 1], rgb[..., 2] = 5, 4, 10
    arr = np.dstack([rgb, alpha * 255]).astype(np.uint8)
    save_png(Image.fromarray(arr, "RGBA"), OUT_OVERLAY / "scrim-1920x1080.png")


# --------------------------------------------------------------------------
# atmosphere: star fields + light sweep
# --------------------------------------------------------------------------

def build_stars() -> None:
    """Two sparse star layers. They are separate so they can twinkle out of
    phase with one another using only an opacity animation."""

    rng = np.random.default_rng(20260609)

    def layer(count: int, alpha_lo: int, alpha_hi: int, radius: tuple[float, float],
              bright_ratio: float, seed_offset: int) -> Image.Image:
        nonlocal rng
        w, h = TARGET_W, TARGET_H
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        rng = np.random.default_rng(20260609 + seed_offset)
        for _ in range(count):
            x = float(rng.integers(0, w))
            # keep the lower third (planet + reflection) clean
            y = float(rng.uniform(0, h * 0.68))
            r = float(rng.uniform(*radius))
            a = int(rng.integers(alpha_lo, alpha_hi + 1))
            col = hex_rgba(HIGHLIGHT if rng.random() < bright_ratio else LAVENDER, a)
            d.ellipse([x - r, y - r, x + r, y + r], fill=col)
        # A whisper of bloom around the bigger stars only.
        glow = img.filter(ImageFilter.GaussianBlur(2.2))
        glow.putalpha(glow.getchannel("A").point(lambda v: int(v * 0.55)))
        return Image.alpha_composite(glow, img)

    save_png(layer(150, 26, 96, (0.5, 1.25), 0.24, 0), OUT_OVERLAY / "stars-a.png")
    save_png(layer(70, 34, 132, (0.7, 1.7), 0.30, 4000), OUT_OVERLAY / "stars-b.png")


def build_sweep() -> None:
    """Full-width diagonal specular band.

    It is built at screen width and taller than the screen so that translating
    it in QML never exposes a bounding-box edge: the alpha is zero everywhere
    except along the band itself."""
    w, h = TARGET_W, 2400
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # band centre travels diagonally: x = a + slope * (y - h/2)
    centre = 0.42 * w + 0.30 * (yy - h / 2.0)
    d = (xx - centre) / 170.0
    a = np.exp(-(d ** 2)) * 62.0
    band = np.zeros((h, w, 4), dtype=np.uint8)
    rgb = hex_rgba(HIGHLIGHT)[:3]
    band[..., 0], band[..., 1], band[..., 2] = rgb
    band[..., 3] = a.astype(np.uint8)
    save_png(Image.fromarray(band, "RGBA"), OUT_OVERLAY / "sweep.png")


# --------------------------------------------------------------------------
# emblem + orbit layers
# --------------------------------------------------------------------------

def build_emblem() -> None:
    """The emblem is displayed at roughly 200-330 px, so every stroke here is
    specified in *asset* pixels and then converted: a 3.5 px stroke in a 1024
    asset still lands near one screen pixel when the QML scales it down."""
    size = 1024
    S = 3
    work = size * S
    half = work / 2.0
    c = int(half)

    def px(v: float) -> int:
        return max(1, int(round(v * S)))

    rings = Image.new("RGBA", (work, work), (0, 0, 0, 0))
    d = ImageDraw.Draw(rings)

    def circle(radius, color, width_px, alpha=255):
        d.ellipse([c - radius, c - radius, c + radius, c + radius],
                  outline=hex_rgba(color, alpha), width=px(width_px))

    outer_r = 0.90 * half
    circle(outer_r, PRIMARY, 3.4, 150)

    # precision ticks on the outer ring
    for deg in range(0, 360, 10):
        a = math.radians(deg)
        major = deg % 30 == 0
        r1 = outer_r + 0.010 * half
        r2 = outer_r + (0.055 if major else 0.032) * half
        d.line([c + math.cos(a) * r1, c + math.sin(a) * r1,
                c + math.cos(a) * r2, c + math.sin(a) * r2],
               fill=hex_rgba(LAVENDER, 150 if major else 95),
               width=px(2.6 if major else 1.9))

    circle(0.60 * half, PRIMARY, 2.6, 110)

    # tilted ellipses give the mark its orbital depth
    for radius_x, radius_y, angle, alpha, width in [
        (0.86, 0.34, 20, 105, 3.0),
        (0.74, 0.30, -28, 70, 2.4),
    ]:
        layer = Image.new("RGBA", (work, work), (0, 0, 0, 0))
        dl = ImageDraw.Draw(layer)
        dl.ellipse([c - radius_x * half, c - radius_y * half,
                    c + radius_x * half, c + radius_y * half],
                   outline=hex_rgba(PRIMARY, alpha), width=px(width))
        layer = layer.rotate(angle, resample=Image.BICUBIC, center=(c, c))
        rings = Image.alpha_composite(rings, layer)

    # nodes riding the outer orbit
    for deg in (38, 152, 262, 318):
        a = math.radians(deg)
        nx = c + math.cos(a) * outer_r
        ny = c + math.sin(a) * outer_r
        rr = 0.019 * half
        d.ellipse([nx - rr, ny - rr, nx + rr, ny + rr], fill=hex_rgba(HIGHLIGHT, 235))
        glow_r = 0.045 * half
        d.ellipse([nx - glow_r, ny - glow_r, nx + glow_r, ny + glow_r],
                  outline=hex_rgba(PRIMARY, 70), width=px(2.0))

    rings = rings.resize((size, size), Image.LANCZOS)

    # core light
    glow = radial_layer(size, [
        (0.00, hex_rgba(TEXT)[:3], 252),
        (0.045, hex_rgba(HIGHLIGHT)[:3], 238),
        (0.10, hex_rgba(LAVENDER)[:3], 104),
        (0.24, hex_rgba(PRIMARY)[:3], 38),
        (0.52, hex_rgba(PRIMARY)[:3], 8),
        (1.00, hex_rgba(PRIMARY)[:3], 0),
    ], gamma=1.35)

    emblem = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    emblem = Image.alpha_composite(emblem, glow)
    emblem = Image.alpha_composite(emblem, rings)

    # crisp core
    core = ImageDraw.Draw(emblem)
    rr = 0.026 * size
    core.ellipse([size / 2 - rr, size / 2 - rr, size / 2 + rr, size / 2 + rr],
                 fill=hex_rgba(TEXT, 250))
    save_png(emblem, OUT_ORBIT / "emblem-1024.png")

    # standalone soft glow used for the breathing effect
    pulse = radial_layer(512, [
        (0.00, hex_rgba(HIGHLIGHT)[:3], 210),
        (0.12, hex_rgba(LAVENDER)[:3], 120),
        (0.30, hex_rgba(PRIMARY)[:3], 50),
        (0.70, hex_rgba(PRIMARY)[:3], 8),
        (1.00, hex_rgba(PRIMARY)[:3], 0),
    ], gamma=1.3)
    save_png(pulse, OUT_ORBIT / "glow-core-512.png")

    # faint orbital paths behind the emblem (rotates slowly)
    orbits = Image.new("RGBA", (work, work), (0, 0, 0, 0))
    od = ImageDraw.Draw(orbits)
    od.ellipse([c - 0.36 * half, c - 0.36 * half, c + 0.36 * half, c + 0.36 * half],
               outline=hex_rgba(LAVENDER, 55), width=px(2.2))
    layer = Image.new("RGBA", (work, work), (0, 0, 0, 0))
    dl = ImageDraw.Draw(layer)
    dl.ellipse([c - 0.98 * half, c - 0.40 * half, c + 0.98 * half, c + 0.40 * half],
               outline=hex_rgba(PRIMARY, 72), width=px(2.4))
    layer = layer.rotate(-16, resample=Image.BICUBIC, center=(c, c))
    orbits = Image.alpha_composite(orbits, layer)
    save_png(orbits.resize((size, size), Image.LANCZOS), OUT_ORBIT / "orbits-faint-1024.png")


def build_arcs() -> None:
    size = 1024
    S = 3
    work = size * S
    half = work / 2.0
    c = int(half)

    def px(v: float) -> int:
        return max(1, int(round(v * S)))

    def arc_layer(radius, width_px, start_deg, sweep_deg, peak_alpha, color_in, color_out):
        layer = Image.new("RGBA", (work, work), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        steps = int(sweep_deg / 0.5)
        r = radius * half
        for i in range(steps):
            t0 = i / steps
            a0 = math.radians(start_deg + sweep_deg * t0)
            a1 = math.radians(start_deg + sweep_deg * (i + 1) / steps)
            alpha = int(peak_alpha * (t0 ** 2.0))
            col = tuple(int(color_in[k] + (color_out[k] - color_in[k]) * (t0 ** 0.6)) for k in range(3))
            d.arc([c - r, c - r, c + r, c + r],
                  start=math.degrees(a0), end=math.degrees(a1) + 0.6,
                  fill=(*col, alpha), width=px(width_px))
        # leading head glow
        a = math.radians(start_deg + sweep_deg)
        hx, hy = c + math.cos(a) * r, c + math.sin(a) * r
        for rad, al in [(0.030, 55), (0.018, 120), (0.008, 235)]:
            rr = rad * half
            d.ellipse([hx - rr, hy - rr, hx + rr, hy + rr],
                      fill=hex_rgba(HIGHLIGHT, al))
        return layer.resize((size, size), Image.LANCZOS)

    save_png(arc_layer(0.90, 3.4, -40, 250, 225, hex_rgba(PRIMARY)[:3], hex_rgba(HIGHLIGHT)[:3]),
             OUT_ORBIT / "arc-outer-1024.png")
    save_png(arc_layer(0.60, 2.6, 120, 210, 155, hex_rgba(PRIMARY)[:3], hex_rgba(LAVENDER)[:3]),
             OUT_ORBIT / "arc-inner-1024.png")

    # orbit dot used by Plasma + SDDM + Plymouth
    dot = radial_layer(96, [
        (0.00, hex_rgba(TEXT)[:3], 255),
        (0.10, hex_rgba(HIGHLIGHT)[:3], 255),
        (0.22, hex_rgba(LAVENDER)[:3], 190),
        (0.45, hex_rgba(PRIMARY)[:3], 70),
        (1.00, hex_rgba(PRIMARY)[:3], 0),
    ], gamma=1.1)
    save_png(dot, OUT_ORBIT / "orbit-dot-96.png")


def build_wordmarks() -> None:
    """Only the BEZALEEL halo is still an asset: the wordmark and subline are
    now literal QML text, which keeps them crisp and editable."""
    # Elliptical halo sat behind the BEZALEEL lockup so the name appears to
    # glow without any runtime blur shader.
    w, h = 1280, 420
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x = (xx - (w - 1) / 2) / (w / 2)
    y = (yy - (h - 1) / 2) / (h / 2)
    d = np.sqrt((x / 1.0) ** 2 + (y / 0.62) ** 2)
    a = np.clip(np.exp(-(d ** 2) * 3.1), 0, 1) ** 1.25
    rgb = np.array(hex_rgba(PRIMARY)[:3], dtype=np.float32)
    core = np.clip(1.0 - d * 1.55, 0, 1) ** 2
    rgb = rgb + (np.array(hex_rgba(HIGHLIGHT)[:3], dtype=np.float32) - rgb) * core[..., None]
    arr = np.dstack([rgb, a * 120]).astype(np.uint8)
    save_png(Image.fromarray(arr, "RGBA"), OUT_ORBIT / "name-glow.png")


def build_avatar() -> None:
    size = 256
    S = 2
    w = size * S
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 0, w - 1, w - 1], fill=hex_rgba("#14111F"))
    d.ellipse([w * 0.025, w * 0.025, w * 0.975, w * 0.975], outline=hex_rgba(PRIMARY, 120),
              width=int(2 * S))
    # simple orbit glyph: ring + node
    cx, cy = w / 2, w / 2
    for rad in (0.30, 0.20):
        d.ellipse([cx - w * rad, cy - w * rad, cx + w * rad, cy + w * rad],
                  outline=hex_rgba(LAVENDER, 90 if rad == 0.30 else 50), width=int(1.2 * S))
    d.ellipse([cx + w * 0.30 - w * 0.035, cy - w * 0.035,
               cx + w * 0.30 + w * 0.035, cy + w * 0.035], fill=hex_rgba(HIGHLIGHT, 220))
    d.ellipse([cx - w * 0.045, cy - w * 0.045, cx + w * 0.045, cy + w * 0.045],
              fill=hex_rgba(TEXT, 230))
    save_png(img.resize((size, size), Image.LANCZOS), OUT_ICONS / "avatar-default.png")


def build_icons() -> None:
    """Line icons drawn at 96 px with a 6.5 px stroke.

    These are displayed at 21-23 px in the greeter, so the stroke has to be
    heavier than it looks on a 96 px canvas: a 3 px stroke collapses to a
    sub-pixel hairline when scaled to 22 px and disappears over a busy
    wallpaper."""
    size = 96
    S = 4
    w = size * S
    stroke = int(6.5 * S)
    thin = int(5.5 * S)
    col = hex_rgba(TEXT, 242)

    def new():
        img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
        return img, ImageDraw.Draw(img)

    def save(img, name):
        save_png(img.resize((size, size), Image.LANCZOS), OUT_ICONS / name)

    # power: ring open at the top (gap ~84 degrees centred on 270), stem down
    # through the gap to the centre of the ring
    img, d = new()
    cx, cy, r = w / 2, w * 0.545, w * 0.285
    d.arc([cx - r, cy - r, cx + r, cy + r], start=312, end=228,
          fill=col, width=stroke)
    d.line([cx, w * 0.135, cx, cy], fill=col, width=stroke)
    d.ellipse([cx - stroke / 2, w * 0.135 - stroke / 2,
               cx + stroke / 2, w * 0.135 + stroke / 2], fill=col)
    save(img, "power.png")

    # restart: circular arrow, open at the upper right, with a tangential
    # arrowhead sitting on the arc end (a radial triangle vanishes at 21 px)
    img, d = new()
    cx, cy, r = w / 2, w * 0.545, w * 0.275
    d.arc([cx - r, cy - r, cx + r, cy + r], start=52, end=306,
          fill=col, width=stroke)
    a = math.radians(306)
    tx, ty = -math.sin(a), math.cos(a)          # clockwise tangent
    tip = (cx + (r + stroke * 1.55) * math.cos(a),
           cy + (r + stroke * 1.55) * math.sin(a))
    bx = cx + (r - stroke * 0.60) * math.cos(a)
    by = cy + (r - stroke * 0.60) * math.sin(a)
    half = stroke * 1.25
    d.polygon([tip, (bx - tx * half, by - ty * half),
                    (bx + tx * half, by + ty * half)], fill=col)
    save(img, "reboot.png")

    # suspend: a crescent built as a filled disc minus an offset disc, so it
    # stays legible at 20 px (an outlined crescent turns into a broken arc)
    mask = Image.new("L", (w, w), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([w * 0.13, w * 0.13, w * 0.87, w * 0.87], fill=255)
    md.ellipse([w * 0.40, w * 0.01, w * 1.02, w * 0.63], fill=0)
    img = Image.new("RGBA", (w, w), hex_rgba(TEXT, 242))
    img.putalpha(mask)
    save(img, "suspend.png")

    # chevrons + arrow
    for name, angle in [("chevron-down", 0), ("chevron-left", 90), ("chevron-right", 270)]:
        base = Image.new("RGBA", (w, w), (0, 0, 0, 0))
        bd = ImageDraw.Draw(base)
        bd.line([w * 0.28, w * 0.36, w * 0.50, w * 0.64], fill=col, width=thin)
        bd.line([w * 0.50, w * 0.64, w * 0.72, w * 0.36], fill=col, width=thin)
        base = base.rotate(angle, resample=Image.BICUBIC, center=(w / 2, w / 2))
        save(base, f"{name}.png")

    img, d = new()
    d.line([w * 0.16, w * 0.50, w * 0.74, w * 0.50], fill=col, width=stroke)
    d.line([w * 0.54, w * 0.28, w * 0.78, w * 0.50], fill=col, width=stroke)
    d.line([w * 0.54, w * 0.72, w * 0.78, w * 0.50], fill=col, width=stroke)
    save(img, "arrow-right.png")


def build_plymouth_extras(emblem: Image.Image) -> None:
    # entry field for password dialogs
    w, h = 560, 52
    S = 3
    img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w * S - 1, h * S - 1], fill=hex_rgba("#0C0A14", 175))
    d.line([0, 0, w * S, 0], fill=hex_rgba(PRIMARY, 70), width=S)
    d.line([0, h * S - 1, w * S, h * S - 1], fill=hex_rgba(PRIMARY, 210), width=int(1.4 * S))
    save_png(img.resize((w, h), Image.LANCZOS), PLY_DIR / "entry.png")

    dot = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dot)
    dd.ellipse([5, 5, 19, 19], fill=hex_rgba(LAVENDER, 240))
    save_png(dot, PLY_DIR / "bullet.png")

    # progress hairline (scaled at runtime)
    pw, ph = 480, 4
    prog = Image.new("RGBA", (pw * 3, ph * 3), (0, 0, 0, 0))
    pd = ImageDraw.Draw(prog)
    pd.rounded_rectangle([0, 0, pw * 3 - 1, ph * 3 - 1], radius=ph * 3 // 2,
                         fill=hex_rgba(PRIMARY, 235))
    save_png(prog.resize((pw, ph), Image.LANCZOS), PLY_DIR / "progress.png")

    save_png(Image.open(OUT_ORBIT / "orbit-dot-96.png").resize((40, 40), Image.LANCZOS),
             PLY_DIR / "dot.png")
    save_png(emblem.resize((640, 640), Image.LANCZOS), PLY_DIR / "emblem.png")
    save_png(Image.open(OUT_ORBIT / "glow-core-512.png").resize((320, 320), Image.LANCZOS),
             PLY_DIR / "glow.png")

    # Plymouth redraws in software. Animating several full-screen layers would
    # cost far more than it is worth, so the stars and the scrim are baked into
    # a single wallpaper. Only the small emblem / dot / text sprites move.
    base = Image.open(OUT_BG / "orbital-background-1920x1080.png").convert("RGBA")
    for name, alpha in (("stars-a.png", 0.55), ("stars-b.png", 0.42)):
        layer = Image.open(OUT_OVERLAY / name).convert("RGBA")
        layer.putalpha(layer.getchannel("A").point(lambda v, a=alpha: int(v * a)))
        base = Image.alpha_composite(base, layer)
    base = Image.alpha_composite(base, Image.open(OUT_OVERLAY / "scrim-1920x1080.png").convert("RGBA"))
    save_png(base.convert("RGB"), PLY_DIR / "wallpaper.png")
    print(f"  wrote {PLY_DIR.relative_to(ROOT)}/*  (plymouth sprites)")


# --------------------------------------------------------------------------
# deployment copies
# --------------------------------------------------------------------------

def deploy(img_bg: Image.Image) -> None:
    # Plasma splash assets
    for name in ["emblem-1024.png", "glow-core-512.png", "orbits-faint-1024.png",
                 "arc-outer-1024.png", "arc-inner-1024.png", "orbit-dot-96.png",
                 "name-glow.png"]:
        shutil.copy2(OUT_ORBIT / name, PLASMA_IMG / name)
    shutil.copy2(OUT_OVERLAY / "scrim-1920x1080.png", PLASMA_IMG / "scrim.png")
    shutil.copy2(OUT_OVERLAY / "stars-a.png", PLASMA_IMG / "stars-a.png")
    shutil.copy2(OUT_OVERLAY / "stars-b.png", PLASMA_IMG / "stars-b.png")
    shutil.copy2(OUT_OVERLAY / "sweep.png", PLASMA_IMG / "sweep.png")
    shutil.copy2(OUT_BG / "orbital-background-1920x1080.png", PLASMA_IMG / "background.png")
    print(f"  deployed plasma assets -> {PLASMA_IMG.relative_to(ROOT)}")

    # SDDM assets
    shutil.copy2(OUT_BG / "orbital-background-1920x1080.png", SDDM_DIR / "background.png")
    shutil.copy2(OUT_OVERLAY / "scrim-1920x1080.png", SDDM_DIR / "scrim.png")
    shutil.copy2(OUT_OVERLAY / "stars-a.png", SDDM_DIR / "stars-a.png")
    shutil.copy2(OUT_OVERLAY / "stars-b.png", SDDM_DIR / "stars-b.png")
    shutil.copy2(OUT_ORBIT / "emblem-1024.png", SDDM_DIR / "emblem.png")
    shutil.copy2(OUT_ORBIT / "glow-core-512.png", SDDM_DIR / "glow.png")
    shutil.copy2(OUT_OVERLAY / "sweep.png", SDDM_DIR / "sweep.png")
    shutil.copy2(OUT_ICONS / "avatar-default.png", SDDM_DIR / "avatar-default.png")
    for icon in ["power.png", "reboot.png", "suspend.png", "chevron-down.png",
                 "chevron-left.png", "chevron-right.png", "arrow-right.png"]:
        shutil.copy2(OUT_ICONS / icon, SDDM_DIR / icon)
    print(f"  deployed sddm assets -> {SDDM_DIR.relative_to(ROOT)}")

    # Plymouth assets (the wallpaper is composed in build_plymouth_extras)
    print(f"  deployed plymouth assets -> {PLY_DIR.relative_to(ROOT)}")


def main() -> None:
    print("ORBITAL DARK asset build")
    print("=" * 56)
    bg = build_background()
    build_scrim()
    build_stars()
    build_sweep()
    build_emblem()
    build_arcs()
    build_wordmarks()
    build_avatar()
    build_icons()
    build_plymouth_extras(Image.open(OUT_ORBIT / "emblem-1024.png"))
    deploy(bg)
    print("=" * 56)
    print("done.")


if __name__ == "__main__":
    main()
