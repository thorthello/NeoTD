#!/usr/bin/env python3
# NeoTD - Tactical 2D Mecha Tower Defense
# Copyright (C) 2026 NeoTD Contributors
# Licensed under GNU AGPLv3 (AGPL-3.0-or-later).

"""Generates abilities_atlas.png (192x64):
Row 0 (y=0..31): 32x32 icons for (0,0) Airstrike, (1,0) Overboost, (2,0) Plasma Bomb.
Row 1 (y=32..63): 64x32 left-facing 90s anime fighter jet (0..63) and heavy bomber (64..127).
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUTLINE = (13, 17, 23, 255)
SLATE_DARK = (24, 32, 44, 255)
SLATE_MID = (68, 86, 110, 255)
SLATE_LIGHT = (132, 158, 190, 255)
CYAN = (0, 229, 255, 255)
CYAN_LIGHT = (170, 248, 255, 255)
AMBER = (255, 176, 32, 255)
ORANGE = (255, 102, 24, 255)
RED = (238, 48, 42, 255)
WHITE = (240, 248, 255, 255)


def draw_icons(d: ImageDraw.ImageDraw) -> None:
    # (0, 0) AIRSTRIKE: Jet silhouette + 3 diagonal napalm bombs + flame glow
    d.rectangle([2, 2, 29, 29], fill=(32, 22, 22, 255), outline=OUTLINE)
    d.polygon([(6, 10), (24, 6), (20, 12), (26, 14), (14, 15)], fill=SLATE_LIGHT, outline=OUTLINE)
    d.rectangle([10, 8, 15, 11], fill=CYAN)
    for bx, by in [(10, 19), (16, 21), (22, 18)]:
        d.ellipse([bx - 2, by - 2, bx + 2, by + 2], fill=ORANGE, outline=OUTLINE)
        d.point((bx, by), fill=AMBER)

    # (32, 0) OVERBOOST: Glowing cyan lightning bolt + 5X energy ring
    ox = 32
    d.rectangle([ox + 2, 2, ox + 29, 29], fill=(16, 30, 42, 255), outline=OUTLINE)
    d.ellipse([ox + 5, 5, ox + 26, 26], outline=CYAN, width=2)
    d.polygon(
        [(ox + 18, 6), (ox + 11, 16), (ox + 16, 16), (ox + 13, 25), (ox + 21, 14), (ox + 16, 14)],
        fill=AMBER,
        outline=OUTLINE,
    )

    # (64, 0) PLASMA BOMB: Radiant plasma orb + shockwave rings
    ox = 64
    d.rectangle([ox + 2, 2, ox + 29, 29], fill=(18, 22, 42, 255), outline=OUTLINE)
    d.ellipse([ox + 4, 4, ox + 27, 27], outline=CYAN)
    d.ellipse([ox + 8, 8, ox + 23, 23], fill=CYAN, outline=OUTLINE)
    d.ellipse([ox + 12, 12, ox + 19, 19], fill=WHITE)


def draw_fighter_jet(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    # Futuristic 90s anime interceptor facing LEFT (64x32)
    # Afterburner flame on right
    d.polygon([(ox + 50, oy + 14), (ox + 62, oy + 16), (ox + 50, oy + 18)], fill=ORANGE)
    d.polygon([(ox + 50, oy + 15), (ox + 57, oy + 16), (ox + 50, oy + 17)], fill=AMBER)
    # Swept delta wings
    d.polygon(
        [(ox + 16, oy + 15), (ox + 42, oy + 3), (ox + 48, oy + 5), (ox + 38, oy + 15)],
        fill=SLATE_MID,
        outline=OUTLINE,
    )
    d.polygon(
        [(ox + 16, oy + 16), (ox + 42, oy + 28), (ox + 48, oy + 26), (ox + 38, oy + 16)],
        fill=SLATE_MID,
        outline=OUTLINE,
    )
    # Main fuselage
    d.polygon(
        [(ox + 4, oy + 16), (ox + 18, oy + 11), (ox + 50, oy + 12), (ox + 52, oy + 16), (ox + 50, oy + 20), (ox + 18, oy + 21)],
        fill=SLATE_LIGHT,
        outline=OUTLINE,
    )
    # Cyan canopy + red wingtip stripes
    d.polygon([(ox + 12, oy + 16), (ox + 20, oy + 13), (ox + 28, oy + 16), (ox + 20, oy + 19)], fill=CYAN, outline=OUTLINE)
    d.rectangle([ox + 38, oy + 5, ox + 45, oy + 7], fill=RED)
    d.rectangle([ox + 38, oy + 24, ox + 45, oy + 26], fill=RED)


def draw_heavy_bomber(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    # Heavy stealth twin-engine anime bomber facing LEFT (64x32)
    # Dual plasma thrusters on right
    for ey in [10, 21]:
        d.polygon([(ox + 52, oy + ey - 2), (ox + 63, oy + ey), (ox + 52, oy + ey + 2)], fill=CYAN)
        d.polygon([(ox + 52, oy + ey - 1), (ox + 59, oy + ey), (ox + 52, oy + ey + 1)], fill=WHITE)
    # Broad stealth wings
    d.polygon(
        [(ox + 12, oy + 14), (ox + 36, oy + 1), (ox + 52, oy + 3), (ox + 48, oy + 14)],
        fill=SLATE_DARK,
        outline=OUTLINE,
    )
    d.polygon(
        [(ox + 12, oy + 17), (ox + 36, oy + 30), (ox + 52, oy + 28), (ox + 48, oy + 17)],
        fill=SLATE_DARK,
        outline=OUTLINE,
    )
    # Armored central hull
    d.polygon(
        [(ox + 3, oy + 16), (ox + 14, oy + 8), (ox + 52, oy + 8), (ox + 55, oy + 16), (ox + 52, oy + 24), (ox + 14, oy + 24)],
        fill=SLATE_MID,
        outline=OUTLINE,
    )
    # Glowing cyan plasma bay & cockpit visor
    d.polygon([(ox + 7, oy + 16), (ox + 15, oy + 12), (ox + 21, oy + 16), (ox + 15, oy + 20)], fill=CYAN_LIGHT, outline=OUTLINE)
    d.ellipse([ox + 27, oy + 12, ox + 36, oy + 20], fill=CYAN, outline=OUTLINE)
    d.rectangle([ox + 36, oy + 3, ox + 47, oy + 5], fill=AMBER)
    d.rectangle([ox + 36, oy + 26, ox + 47, oy + 28], fill=AMBER)


def main() -> None:
    img = Image.new("RGBA", (192, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw_icons(d)
    draw_fighter_jet(d, 0, 32)
    draw_heavy_bomber(d, 64, 32)
    out = Path(__file__).resolve().parents[2] / "assets" / "sprites" / "abilities_atlas.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"Generated {out} ({img.width}x{img.height})")


if __name__ == "__main__":
    main()
