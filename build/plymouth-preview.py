#!/usr/bin/env python3
"""
ORBITAL DARK — Plymouth design preview.

This is not a capture of a live plymouthd session (plymouthd needs a real DRM
or framebuffer device). It re-renders the *same* geometry, at the *same*
coordinates, with the *same* PNG assets, and renders the text through the
*same* Pango engine plymouth uses.

Layout constants are read out of org.orbital.dark.script, so the preview cannot
drift from the theme: edit the script and the preview follows.

    python3 build/plymouth-preview.py [--out previews]

Outputs:
    previews/plymouth-boot.png
    previews/plymouth-password.png
    previews/plymouth-storyboard.png
"""

from __future__ import annotations

import argparse
import math
import re
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PLY_DIR = ROOT / "plymouth/theme/org.orbital.dark"
SCRIPT = PLY_DIR / "org.orbital.dark.script"

W, H = 1920, 1080
S = 1.0

TEXT = (245, 240, 255)
MUTED = (169, 155, 191)


def layout() -> dict[str, float]:
    src = SCRIPT.read_text(encoding="utf-8")

    def grab(pattern: str, name: str) -> float:
        m = re.search(pattern, src)
        if not m:
            raise SystemExit(f"layout pattern not found for {name!r}: {pattern!r}")
        return float(m.group(1))

    vals = {
        "emblem_d": grab(r"emblem_d = Math\.Int\(([\d.]+) \* s\)", "emblem_d"),
        "emblem_cy": grab(r"emblem_cy = screen_y \+ screen_height \* ([\d.]+)", "emblem_cy"),
        "glow": grab(r"glow_d = Math\.Int\(emblem_d \* ([\d.]+)\)", "glow"),
        "loader_r": grab(r"loader_r = emblem_d \* ([\d.]+)", "loader_r"),
        "dot_step": grab(r"dot_step = ([\d.]+)", "dot_step"),
        "dot_d": grab(r"dot_d = Math\.Int\(([\d.]+) \* s\)", "dot_d"),
        "name_px": grab(r"name_px = Math\.Int\(([\d.]+) \* s\)", "name_px"),
        "name_gap": grab(r"name_y = emblem_cy \+ emblem_d / 2 \+ ([\d.]+) \* screen_height", "name_gap"),
        "caption_px": grab(r"caption_px = Math\.Int\(([\d.]+) \* s\)", "caption_px"),
        "caption_gap": grab(r"caption_y = name_y \+ name_image\.GetHeight\(\) \+ ([\d.]+) \* screen_height", "caption_gap"),
        "rule_w": grab(r"rule_w = Math\.Int\(Math\.Min\(([\d.]+) \* s, screen_width \* ([\d.]+)\)\)", "rule_w"),
        "rule_h": grab(r"rule_h = Math\.Int\(([\d.]+) \* s\)", "rule_h"),
        "rule_gap": grab(r"rule_y = caption_y \+ caption_image\.GetHeight\(\) \+ ([\d.]+) \* screen_height", "rule_gap"),
        "msg_px": grab(r"msg_px = Math\.Int\(([\d.]+) \* s\)", "msg_px"),
        "msg_gap": grab(r"message_y = rule_y \+ rule_h \+ ([\d.]+) \* screen_height", "msg_gap"),
        "entry_w": grab(r"entry_w = Math\.Int\(Math\.Min\(([\d.]+) \* s, screen_width \* ([\d.]+)\)\)", "entry_w"),
        "entry_cy": grab(r"entry_h = Math\.Int\(([\d.]+) \* s\)", "entry_cy"),
        "password_y": grab(r"password_y = screen_y \+ screen_height \* ([\d.]+)", "password_y"),
        "bullet_px": grab(r"bullet_px = Math\.Int\(([\d.]+) \* s\)", "bullet_px"),
        "bullet_gap": grab(r"bullet_gap = Math\.Int\(([\d.]+) \* s\)", "bullet_gap"),
    }
    return vals


def pango(text: str, px_pt: int, color: tuple[int, int, int], weight: str = "") -> Image.Image:
    """Render text exactly as plymouth's label-pango does (96 dpi)."""
    font = f"Ubuntu {weight}{px_pt}".replace("  ", " ")
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as fh:
        out = fh.name
    try:
        subprocess.run(
            [
                "pango-view", "--no-display", "--font", font,
                "--text", text, "--background", "transparent",
                "--foreground", "#%02x%02x%02x" % color,
                "--margin", "0", "-q", "-o", out,
            ],
            check=True,
            capture_output=True,
        )
        return Image.open(out).convert("RGBA")
    finally:
        Path(out).unlink(missing_ok=True)


def paste(base: Image.Image, layer: Image.Image, cx: float, top: float, opacity: float = 1.0) -> None:
    if opacity < 1.0:
        layer = layer.copy()
        a = layer.getchannel("A").point(lambda v: int(v * opacity))
        layer.putalpha(a)
    base.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(top))))


def dot_ring(base: Image.Image, cfg: dict[str, float], angle_deg: float) -> None:
    dot = Image.open(PLY_DIR / "dot.png").convert("RGBA")
    d = max(3, int(round(cfg["dot_d"] * S)))
    dot = dot.resize((d, d), Image.LANCZOS)
    n = int(re.search(r"dot_n = (\d+)", SCRIPT.read_text(encoding="utf-8")).group(1))
    cx, cy = W / 2, cfg["emblem_cy"] * H
    r = cfg["emblem_d"] * cfg["loader_r"]
    for i in range(n):
        a = math.radians(angle_deg - i * cfg["dot_step"])
        f = (n - i) / n
        sprite = dot.copy()
        alpha = sprite.getchannel("A").point(lambda v, o=0.92 * f * f: int(v * o))
        sprite.putalpha(alpha)
        paste(base, sprite, cx + r * math.cos(a), cy + r * math.sin(a) - d / 2)


def compose(angle: float = 210.0, password: bool = False) -> Image.Image:
    cfg = layout()
    base = Image.open(PLY_DIR / "wallpaper.png").convert("RGBA")

    glow = Image.open(PLY_DIR / "glow.png").convert("RGBA")
    gd = int(round(cfg["emblem_d"] * cfg["glow"] * S))
    paste(base, glow.resize((gd, gd), Image.LANCZOS),
          W / 2, cfg["emblem_cy"] * H - gd / 2, 0.34)

    em = Image.open(PLY_DIR / "emblem.png").convert("RGBA")
    ed = int(round(cfg["emblem_d"] * S))
    paste(base, em.resize((ed, ed), Image.LANCZOS), W / 2, cfg["emblem_cy"] * H - ed / 2)

    dot_ring(base, cfg, angle)

    name = pango("\u2009".join("BEZALEEL"), int(round(cfg["name_px"])), TEXT, "Light ")
    name_y = cfg["emblem_cy"] * H + cfg["emblem_d"] / 2 + cfg["name_gap"] * H
    paste(base, name, W / 2, name_y)

    if password:
        prompt = pango("Password:", int(round(cfg["caption_px"])), MUTED)
        cfg["password_y"] = cfg["password_y"]
        entry_y = cfg["password_y"] * H
        paste(base, prompt, W / 2, entry_y - prompt.height - 16)
        entry = Image.open(PLY_DIR / "entry.png").convert("RGBA")
        ew = int(round(min(cfg["entry_w"] * S, W * 0.58)))
        eh = int(round(cfg["entry_cy"] * S))
        entry = entry.resize((ew, eh), Image.LANCZOS)
        base.alpha_composite(entry, (int(W / 2 - ew / 2), int(entry_y)))
        bullet = Image.open(PLY_DIR / "bullet.png").convert("RGBA")
        bd = max(6, int(round(cfg["bullet_px"] * S)))
        bullet = bullet.resize((bd, bd), Image.LANCZOS)
        gap = int(round(cfg["bullet_gap"] * S))
        for i in range(8):
            base.alpha_composite(bullet, (int(W / 2 - ew / 2 + 20 + i * gap),
                                          int(entry_y + (eh - bd) / 2)))
        return base

    caption = pango("PREPARING YOUR WORKSPACE...", int(round(cfg["caption_px"])), MUTED)
    cap_y = name_y + name.height + cfg["caption_gap"] * H
    paste(base, caption, W / 2, cap_y)

    rule_w = int(round(min(cfg["rule_w"] * S, W * 0.24)))
    rule_h = max(2, int(round(cfg["rule_h"] * S)))
    rule_y = cap_y + caption.height + cfg["rule_gap"] * H
    rule_x = W / 2 - rule_w / 2

    progress = Image.open(PLY_DIR / "progress.png").convert("RGBA")
    track = progress.resize((rule_w, rule_h), Image.LANCZOS)
    alpha = track.getchannel("A").point(lambda v: int(v * 0.28))
    track.putalpha(alpha)
    base.alpha_composite(track, (int(rule_x), int(rule_y)))

    dash_w = max(24, int(round(72 * S)))
    dash = progress.resize((dash_w, rule_h), Image.LANCZOS)
    alpha = dash.getchannel("A").point(lambda v: int(v * 0.70))
    dash.putalpha(alpha)
    base.alpha_composite(dash, (int(rule_x + rule_w * 0.34), int(rule_y)))

    return base


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "previews"))
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    boot = compose(210.0)
    boot.convert("RGB").save(out / "plymouth-boot.png", optimize=True)
    print(f"  wrote {out / 'plymouth-boot.png'}")

    pw = compose(210.0, password=True)
    pw.convert("RGB").save(out / "plymouth-password.png", optimize=True)
    print(f"  wrote {out / 'plymouth-password.png'}")

    frames = [compose(a) for a in (0.0, 90.0, 180.0, 270.0)]
    sheet = Image.new("RGB", (W, H // 2 * 2))
    for i, f in enumerate(frames):
        thumb = f.resize((W // 2, H // 2), Image.LANCZOS)
        sheet.paste(thumb.convert("RGB"), ((i % 2) * (W // 2), (i // 2) * (H // 2)))
    sheet.save(out / "plymouth-storyboard.png", optimize=True)
    print(f"  wrote {out / 'plymouth-storyboard.png'}")


if __name__ == "__main__":
    main()
