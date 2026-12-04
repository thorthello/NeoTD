#!/usr/bin/env python3
# NeoTD - Tactical 2D Mecha Tower Defense
# Copyright (C) 2026 NeoTD Contributors
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

"""Generates the 16x16 pixel-art UI icon & pattern sheet (res://assets/sprites/ui_icons.png)."""

import math
from pathlib import Path
from PIL import Image, ImageDraw

TILE = 16
COLS = 8
ROWS = 2

OUTLINE = (13, 17, 23, 255)
AMBER = (224, 159, 36, 255)
GOLD = (255, 216, 107, 255)
CYAN = (0, 229, 255, 255)
STEEL = (138, 156, 178, 255)
WHITE = (230, 237, 243, 255)
GREEN = (72, 199, 116, 255)
BLUE = (102, 166, 235, 255)
RED = (235, 74, 56, 255)
BG_NAVY = (13, 17, 23, 255)
GRID_LINE = (22, 30, 40, 255)


def cell(col: int, row: int) -> tuple[int, int]:
    return col * TILE, row * TILE


def build_ui_icons(out_path: Path) -> None:
    img = Image.new("RGBA", (COLS * TILE, ROWS * TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # (0,0) Crosshair / Target Icon
    ox, oy = cell(0, 0)
    d.ellipse([ox + 3, oy + 3, ox + 12, oy + 12], outline=AMBER)
    d.line([ox + 8, oy + 1, ox + 8, oy + 5], fill=GOLD)
    d.line([ox + 8, oy + 10, ox + 8, oy + 14], fill=GOLD)
    d.line([ox + 1, oy + 8, ox + 5, oy + 8], fill=GOLD)
    d.line([ox + 10, oy + 8, ox + 14, oy + 8], fill=GOLD)
    d.rectangle([ox + 7, oy + 7, ox + 8, oy + 8], fill=RED)

    # (1,0) City Skyline Icon (URBAN)
    ox, oy = cell(1, 0)
    d.rectangle([ox + 2, oy + 7, ox + 5, oy + 14], fill=BLUE, outline=OUTLINE)
    d.rectangle([ox + 6, oy + 3, ox + 10, oy + 14], fill=STEEL, outline=OUTLINE)
    d.rectangle([ox + 11, oy + 6, ox + 14, oy + 14], fill=BLUE, outline=OUTLINE)
    d.point((ox + 7, oy + 5), fill=GOLD)
    d.point((ox + 9, oy + 7), fill=GOLD)
    d.point((ox + 3, oy + 9), fill=CYAN)

    # (2,0) Mountain / Pine Icon (RURAL)
    ox, oy = cell(2, 0)
    d.polygon([(ox + 2, oy + 13), (ox + 7, oy + 4), (ox + 12, oy + 13)], fill=(68, 92, 74, 255), outline=OUTLINE)
    d.polygon([(ox + 8, oy + 13), (ox + 11, oy + 6), (ox + 14, oy + 13)], fill=GREEN, outline=OUTLINE)
    d.polygon([(ox + 5, oy + 13), (ox + 8, oy + 7), (ox + 11, oy + 13)], fill=(52, 168, 92, 255), outline=OUTLINE)

    # (3,0) Hexagonal Data Core Icon (DC)
    ox, oy = cell(3, 0)
    cx, cy = ox + 8, oy + 8
    pts = [(cx + math.cos(a) * 6, cy + math.sin(a) * 6) for a in [i * math.tau / 6.0 for i in range(6)]]
    d.polygon(pts, fill=(0, 140, 180, 255), outline=CYAN)
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=WHITE)

    # (4,0) Mecha Head / Hangar Icon
    ox, oy = cell(4, 0)
    d.rectangle([ox + 4, oy + 4, ox + 11, oy + 12], fill=STEEL, outline=OUTLINE)
    d.line([ox + 3, oy + 5, ox + 5, oy + 2], fill=AMBER)
    d.line([ox + 12, oy + 5, ox + 10, oy + 2], fill=AMBER)
    d.rectangle([ox + 5, oy + 7, ox + 10, oy + 9], fill=(22, 28, 36, 255))
    d.rectangle([ox + 6, oy + 8, ox + 9, oy + 8], fill=(0, 255, 102, 255))

    # (5,0) Chip / Circuit Icon
    ox, oy = cell(5, 0)
    d.rectangle([ox + 4, oy + 4, ox + 11, oy + 11], fill=(32, 42, 54, 255), outline=CYAN)
    d.rectangle([ox + 6, oy + 6, ox + 9, oy + 9], fill=AMBER)
    for k in [5, 8, 10]:
        d.line([ox + k, oy + 2, ox + k, oy + 3], fill=GOLD)
        d.line([ox + k, oy + 12, ox + k, oy + 13], fill=GOLD)
        d.line([ox + 2, oy + k, ox + 3, oy + k], fill=GOLD)
        d.line([ox + 12, oy + k, ox + 13, oy + k], fill=GOLD)

    # (6,0) Dice / Randomize Icon
    ox, oy = cell(6, 0)
    d.rectangle([ox + 3, oy + 3, ox + 12, oy + 12], fill=WHITE, outline=OUTLINE)
    for px, py in [(5, 5), (10, 5), (8, 8), (5, 10), (10, 10)]:
        d.point((ox + px, oy + py), fill=OUTLINE)

    # (7,0) Shield / Warning Triangle Icon
    ox, oy = cell(7, 0)
    d.polygon([(ox + 8, oy + 2), (ox + 14, oy + 13), (ox + 2, oy + 13)], fill=AMBER, outline=OUTLINE)
    d.line([ox + 8, oy + 6, ox + 8, oy + 9], fill=OUTLINE)
    d.point((ox + 8, oy + 11), fill=OUTLINE)

    # (0,1) 16x16 Hazard Stripe Tile
    ox, oy = cell(0, 1)
    for y in range(TILE):
        for x in range(TILE):
            col = AMBER if ((x + y) // 4) % 2 == 0 else (18, 22, 28, 255)
            d.point((ox + x, oy + y), fill=col)

    # (1,1) 16x16 Subtle Tactical Grid Background Tile
    ox, oy = cell(1, 1)
    d.rectangle([ox, oy, ox + 15, oy + 15], fill=BG_NAVY)
    d.line([ox, oy, ox + 15, oy], fill=GRID_LINE)
    d.line([ox, oy, ox, oy + 15], fill=GRID_LINE)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path, "PNG")
    print(f"Generated UI icons {out_path} ({img.width}x{img.height})")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    build_ui_icons(root / "assets" / "sprites" / "ui_icons.png")
