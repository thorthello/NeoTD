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

"""Generates the 32x32-per-tile 1990s mecha-industrial pixel-art atlas for NeoTD."""

import math
from pathlib import Path
from PIL import Image, ImageDraw

TILE = 32
COLS = 8
ROWS = 9

OUTLINE = (13, 17, 23, 255)        # #0d1117
SLATE_DARK = (20, 24, 29, 255)     # #14181d
SLATE_BASE = (43, 51, 61, 255)     # #2b333d
SLATE_MID = (58, 69, 82, 255)      # #3a4552
SLATE_LIGHT = (92, 108, 128, 255)  # #5c6c80
AMBER = (224, 159, 36, 255)        # #e09f24
AMBER_BRIGHT = (255, 209, 102, 255)
ORANGE_CORE = (255, 123, 0, 255)   # #ff7b00
ASPHALT = (32, 36, 43, 255)
WATER_DEEP = (29, 111, 165, 255)   # #1d6fa5
WATER_LIGHT = (78, 168, 222, 255)  # #4ea8de
CHEVRON_RED = (255, 68, 48, 255)
RURAL_GRASS = (42, 64, 36, 255)
RURAL_GRASS_HI = (60, 88, 52, 255)
RURAL_DIRT = (87, 70, 52, 255)
RURAL_DIRT_DARK = (64, 50, 36, 255)


def cell_origin(col: int, row: int) -> tuple[int, int]:
    return col * TILE, row * TILE


def draw_bolts(d: ImageDraw.ImageDraw, ox: int, oy: int, col: tuple[int, int, int, int]) -> None:
    for bx, by in [(3, 3), (TILE - 5, 3), (3, TILE - 5), (TILE - 5, TILE - 5)]:
        d.rectangle([ox + bx, oy + by, ox + bx + 1, oy + by + 1], fill=col)


def draw_hazard_rect(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = AMBER if ((x + y) // 3) % 2 == 0 else SLATE_DARK
            d.point((x, y), fill=c)


def draw_chevron(d: ImageDraw.ImageDraw, cx: int, cy: int, dx: int, dy: int, col: tuple[int, int, int, int]) -> None:
    if dx != 0:
        # Horizontal chevron pointing dx (+1 or -1)
        for s in range(-5, 6):
            px = cx + dx * (3 - abs(s) // 2)
            py = cy + s
            d.rectangle([px - 1, py, px + 1, py], fill=col)
    else:
        # Vertical chevron pointing dy (+1 or -1)
        for s in range(-5, 6):
            px = cx + s
            py = cy + dy * (3 - abs(s) // 2)
            d.rectangle([px, py - 1, px, py + 1], fill=col)


def draw_screw_head(d: ImageDraw.ImageDraw, cx: int, cy: int) -> None:
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=SLATE_DARK, outline=OUTLINE)
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=SLATE_LIGHT)
    d.line([cx - 1, cy - 1, cx + 1, cy + 1], fill=OUTLINE, width=1)


def build_atlas(out_path: Path) -> None:
    img = Image.new("RGBA", (COLS * TILE, ROWS * TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # --- ROW 0: URBAN TERRAIN & ROADS ---
    # (0,0) URBAN_BUILDABLE: clean steel deck plate with corner bolts & center screw head
    ox, oy = cell_origin(0, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(47, 56, 68, 255), outline=OUTLINE)
    d.rectangle([ox + 1, oy + 1, ox + 30, oy + 30], outline=(62, 74, 90, 255))
    draw_bolts(d, ox, oy, (79, 94, 112, 255))
    draw_screw_head(d, ox + 16, oy + 16)

    # (1,0) URBAN_BLOCKED (bunker wall)
    ox, oy = cell_origin(1, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(22, 27, 34, 255), outline=OUTLINE)
    d.rectangle([ox + 2, oy + 2, ox + 29, oy + 29], fill=(32, 39, 49, 255), outline=SLATE_MID)
    d.line([ox + 2, oy + 16, ox + 29, oy + 16], fill=OUTLINE)
    d.rectangle([ox + 5, oy + 5, ox + 8, oy + 6], fill=(56, 217, 115, 255))
    d.rectangle([ox + 23, oy + 5, ox + 26, oy + 6], fill=(232, 74, 56, 255))

    # (2,0) URBAN_PATH_H
    ox, oy = cell_origin(2, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=ASPHALT)
    d.line([ox, oy + 1, ox + 31, oy + 1], fill=SLATE_MID)
    d.line([ox, oy + 30, ox + 31, oy + 30], fill=SLATE_MID)
    d.rectangle([ox + 3, oy + 15, ox + 11, oy + 16], fill=(168, 178, 192, 255))
    d.rectangle([ox + 20, oy + 15, ox + 28, oy + 16], fill=(168, 178, 192, 255))

    # (3,0) URBAN_PATH_V
    ox, oy = cell_origin(3, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=ASPHALT)
    d.line([ox + 1, oy, ox + 1, oy + 31], fill=SLATE_MID)
    d.line([ox + 30, oy, ox + 30, oy + 31], fill=SLATE_MID)
    d.rectangle([ox + 15, oy + 3, ox + 16, oy + 11], fill=(168, 178, 192, 255))
    d.rectangle([ox + 15, oy + 20, ox + 16, oy + 28], fill=(168, 178, 192, 255))

    # (4,0) URBAN_WATER
    ox, oy = cell_origin(4, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=SLATE_MID, outline=OUTLINE)
    d.rectangle([ox + 3, oy + 3, ox + 28, oy + 28], fill=WATER_DEEP, outline=OUTLINE)
    d.line([ox + 6, oy + 10, ox + 18, oy + 10], fill=WATER_LIGHT, width=2)
    d.line([ox + 12, oy + 20, ox + 25, oy + 20], fill=WATER_LIGHT, width=2)

    # (5,0) SLOPE_RIGHT, (6,0) SLOPE_DOWN, (7,0) SLOPE_UP
    for idx, (dx, dy) in enumerate([(1, 0), (0, 1), (0, -1)]):
        ox, oy = cell_origin(5 + idx, 0)
        d.rectangle([ox, oy, ox + 31, oy + 31], fill=(42, 48, 56, 255), outline=OUTLINE)
        if dx != 0:
            draw_chevron(d, ox + 10, oy + 16, dx, 0, CHEVRON_RED)
            draw_chevron(d, ox + 21, oy + 16, dx, 0, AMBER_BRIGHT)
        else:
            draw_chevron(d, ox + 16, oy + 10, 0, dy, CHEVRON_RED)
            draw_chevron(d, ox + 16, oy + 21, 0, dy, AMBER_BRIGHT)

    # --- ROW 1: RURAL TERRAIN & MODIFIERS ---
    # (0,1) RURAL_BUILDABLE: grass/earth with clean steel mounting plate & screw head
    ox, oy = cell_origin(0, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=RURAL_GRASS, outline=OUTLINE)
    d.rectangle([ox + 3, oy + 3, ox + 28, oy + 28], outline=RURAL_GRASS_HI)
    d.rectangle([ox + 10, oy + 10, ox + 21, oy + 21], fill=SLATE_BASE, outline=OUTLINE)
    draw_screw_head(d, ox + 16, oy + 16)

    # (1,1) RURAL_BLOCKED
    ox, oy = cell_origin(1, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(27, 36, 25, 255), outline=OUTLINE)
    d.ellipse([ox + 5, oy + 6, ox + 26, oy + 26], fill=(54, 66, 48, 255), outline=OUTLINE)
    d.ellipse([ox + 9, oy + 9, ox + 19, oy + 18], fill=(74, 88, 66, 255))

    # (2,1) RURAL_PATH_H
    ox, oy = cell_origin(2, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=RURAL_DIRT)
    d.line([ox, oy + 9, ox + 31, oy + 9], fill=RURAL_DIRT_DARK, width=2)
    d.line([ox, oy + 22, ox + 31, oy + 22], fill=RURAL_DIRT_DARK, width=2)

    # (3,1) RURAL_PATH_V
    ox, oy = cell_origin(3, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=RURAL_DIRT)
    d.line([ox + 9, oy, ox + 9, oy + 31], fill=RURAL_DIRT_DARK, width=2)
    d.line([ox + 22, oy, ox + 22, oy + 31], fill=RURAL_DIRT_DARK, width=2)

    # (4,1) RURAL_WATER
    ox, oy = cell_origin(4, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(64, 58, 48, 255), outline=OUTLINE)
    d.rectangle([ox + 2, oy + 2, ox + 29, oy + 29], fill=WATER_DEEP, outline=OUTLINE)
    d.line([ox + 6, oy + 11, ox + 20, oy + 11], fill=WATER_LIGHT, width=2)
    d.line([ox + 10, oy + 21, ox + 25, oy + 21], fill=WATER_LIGHT, width=2)

    # (5,1) ELEVATED PLATFORM
    ox, oy = cell_origin(5, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=SLATE_DARK, outline=OUTLINE)
    d.rectangle([ox + 3, oy + 3, ox + 28, oy + 28], fill=(79, 93, 110, 255), outline=OUTLINE)
    d.rectangle([ox + 5, oy + 5, ox + 26, oy + 26], outline=(130, 152, 178, 255))
    draw_bolts(d, ox, oy, AMBER)

    # (6,1) ENERGY CORE
    ox, oy = cell_origin(6, 1)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(30, 38, 46, 255), outline=OUTLINE)
    d.rectangle([ox + 3, oy + 3, ox + 28, oy + 28], fill=(44, 54, 66, 255), outline=AMBER)
    d.ellipse([ox + 7, oy + 7, ox + 24, oy + 24], fill=ORANGE_CORE, outline=OUTLINE)
    d.ellipse([ox + 11, oy + 11, ox + 20, oy + 20], fill=AMBER_BRIGHT)

    # --- ROW 2: SPAWN, BASE, BORDER, PROJECTILES, COIN ---
    # (0,2) SPAWN
    ox, oy = cell_origin(0, 2)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(58, 24, 28, 255), outline=OUTLINE)
    d.rectangle([ox + 2, oy + 2, ox + 29, oy + 29], outline=(220, 56, 42, 255))
    draw_chevron(d, ox + 16, oy + 16, 1, 0, (255, 110, 74, 255))

    # (1,2) BASE
    ox, oy = cell_origin(1, 2)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=(22, 48, 74, 255), outline=OUTLINE)
    d.rectangle([ox + 2, oy + 2, ox + 29, oy + 29], outline=(56, 162, 255, 255))
    d.ellipse([ox + 8, oy + 8, ox + 23, oy + 23], fill=(107, 224, 255, 255), outline=OUTLINE)

    # (2,2) HAZARD_BORDER
    ox, oy = cell_origin(2, 2)
    draw_hazard_rect(d, ox, oy, ox + 31, oy + 31)
    d.rectangle([ox, oy, ox + 31, oy + 31], outline=OUTLINE)

    # (3,2) BULLET
    ox, oy = cell_origin(3, 2)
    d.ellipse([ox + 12, oy + 12, ox + 19, oy + 19], fill=AMBER_BRIGHT, outline=OUTLINE)

    # (4,2) MORTAR_SHELL
    ox, oy = cell_origin(4, 2)
    d.ellipse([ox + 10, oy + 10, ox + 21, oy + 21], fill=(255, 110, 40, 255), outline=OUTLINE)
    d.ellipse([ox + 13, oy + 13, ox + 18, oy + 18], fill=AMBER_BRIGHT)

    # (5,2) OCTAGONAL COIN ICON
    ox, oy = cell_origin(5, 2)
    cx, cy = ox + 16, oy + 16
    oct_pts = []
    for i in range(8):
        ang = (i + 0.5) * (math.tau / 8.0)
        oct_pts.append((cx + math.cos(ang) * 13, cy + math.sin(ang) * 13))
    d.polygon(oct_pts, fill=AMBER, outline=OUTLINE)
    inner_pts = []
    for i in range(8):
        ang = (i + 0.5) * (math.tau / 8.0)
        inner_pts.append((cx + math.cos(ang) * 10, cy + math.sin(ang) * 10))
    d.polygon(inner_pts, fill=(242, 184, 52, 255), outline=AMBER_BRIGHT)
    # Pixel 'C' emblem in center
    d.rectangle([cx - 4, cy - 5, cx + 4, cy - 3], fill=SLATE_DARK)
    d.rectangle([cx - 4, cy + 3, cx + 4, cy + 5], fill=SLATE_DARK)
    d.rectangle([cx - 5, cy - 4, cx - 3, cy + 4], fill=SLATE_DARK)

    # --- ROW 3: TURRET PEDESTAL & 5 TOP-DOWN TURRETS ---
    # (0,3) TURRET_BASE
    ox, oy = cell_origin(0, 3)
    d.rectangle([ox + 3, oy + 3, ox + 28, oy + 28], fill=SLATE_BASE, outline=OUTLINE)
    d.rectangle([ox + 4, oy + 4, ox + 27, oy + 27], outline=SLATE_LIGHT)
    d.rectangle([ox + 4, oy + 24, ox + 8, oy + 27], fill=AMBER)
    d.rectangle([ox + 23, oy + 24, ox + 27, oy + 27], fill=AMBER)
    d.ellipse([ox + 7, oy + 7, ox + 24, oy + 24], fill=SLATE_DARK, outline=OUTLINE)

    # (1,3) VULCAN_TOP (Olive-drab + brass ammo + twin rotary barrels + glowing green LED)
    ox, oy = cell_origin(1, 3)
    d.rectangle([ox + 6, oy + 8, ox + 20, oy + 23], fill=(90, 110, 76, 255), outline=OUTLINE)
    d.rectangle([ox + 7, oy + 9, ox + 19, oy + 22], outline=(122, 145, 104, 255))
    d.rectangle([ox + 9, oy + 22, ox + 16, oy + 26], fill=(201, 138, 50, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 11, ox + 30, oy + 14], fill=(142, 153, 166, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 17, ox + 30, oy + 20], fill=(142, 153, 166, 255), outline=OUTLINE)
    d.rectangle([ox + 26, oy + 10, ox + 28, oy + 21], fill=(56, 69, 48, 255), outline=OUTLINE)
    d.rectangle([ox + 10, oy + 13, ox + 14, oy + 18], fill=(0, 255, 102, 255), outline=OUTLINE)

    # (2,3) RAILGUN_TOP (Slate-blue + 20% shorter twin barrel + cyan coils + glowing blue LED)
    ox, oy = cell_origin(2, 3)
    d.rectangle([ox + 6, oy + 8, ox + 19, oy + 23], fill=(60, 86, 120, 255), outline=OUTLINE)
    d.rectangle([ox + 7, oy + 9, ox + 18, oy + 22], outline=(93, 128, 173, 255))
    d.rectangle([ox + 9, oy + 6, ox + 16, oy + 8], fill=(74, 216, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 9, oy + 23, ox + 16, oy + 25], fill=(74, 216, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 11, ox + 26, oy + 14], fill=(109, 142, 184, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 17, ox + 26, oy + 20], fill=(109, 142, 184, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 14, ox + 26, oy + 17], fill=(69, 200, 255, 255))
    d.rectangle([ox + 10, oy + 13, ox + 14, oy + 18], fill=(0, 170, 255, 255), outline=OUTLINE)

    # (3,3) MORTAR_TOP (Gunmetal/olive-grey + distinct thick square muzzle + glowing red LED)
    ox, oy = cell_origin(3, 3)
    d.rectangle([ox + 5, oy + 7, ox + 19, oy + 24], fill=(94, 93, 82, 255), outline=OUTLINE)
    d.rectangle([ox + 16, oy + 9, ox + 24, oy + 22], fill=(107, 105, 93, 255), outline=OUTLINE)
    d.rectangle([ox + 22, oy + 7, ox + 30, oy + 24], fill=(125, 123, 109, 255), outline=OUTLINE)
    d.rectangle([ox + 25, oy + 10, ox + 29, oy + 21], fill=SLATE_DARK)
    d.rectangle([ox + 7, oy + 13, ox + 11, oy + 18], fill=(255, 42, 42, 255), outline=OUTLINE)

    # (4,3) FROST_TOP (White/ice-blue + cooling fins + pure white LED)
    ox, oy = cell_origin(4, 3)
    d.rectangle([ox + 6, oy + 8, ox + 20, oy + 23], fill=(200, 214, 226, 255), outline=OUTLINE)
    d.rectangle([ox + 7, oy + 9, ox + 19, oy + 22], outline=(238, 245, 252, 255))
    d.rectangle([ox + 20, oy + 11, ox + 28, oy + 20], fill=(156, 182, 204, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 14, ox + 27, oy + 17], fill=(107, 224, 255, 255))
    d.rectangle([ox + 8, oy + 10, ox + 12, oy + 14], fill=(255, 255, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 8, oy + 17, ox + 12, oy + 21], fill=(255, 255, 255, 255), outline=OUTLINE)

    # (5,3) TESLA_PYLON (Dark steel lattice + metallic sphere + NO LED lights)
    ox, oy = cell_origin(5, 3)
    d.line([ox + 5, oy + 5, ox + 26, oy + 26], fill=(124, 133, 148, 255), width=2)
    d.line([ox + 26, oy + 5, ox + 5, oy + 26], fill=(124, 133, 148, 255), width=2)
    d.rectangle([ox + 9, oy + 9, ox + 22, oy + 22], outline=(85, 94, 107, 255))
    d.ellipse([ox + 10, oy + 10, ox + 21, oy + 21], fill=(174, 184, 199, 255), outline=OUTLINE)
    d.rectangle([ox + 13, oy + 12, ox + 15, oy + 14], fill=(240, 245, 255, 255))

    # --- ROW 4: 5 ENEMY ARCHETYPES (facing +X) ---
    # (0,4) DRONE
    ox, oy = cell_origin(0, 4)
    d.line([ox + 7, oy + 7, ox + 24, oy + 24], fill=SLATE_LIGHT, width=2)
    d.line([ox + 24, oy + 7, ox + 7, oy + 24], fill=SLATE_LIGHT, width=2)
    d.rectangle([ox + 10, oy + 10, ox + 21, oy + 21], fill=(216, 184, 64, 255), outline=OUTLINE)
    d.rectangle([ox + 18, oy + 14, ox + 21, oy + 17], fill=(255, 59, 48, 255))

    # (1,4) SWARM
    ox, oy = cell_origin(1, 4)
    d.polygon([(ox + 9, oy + 9), (ox + 24, oy + 16), (ox + 9, oy + 23)], fill=(242, 115, 56, 255), outline=OUTLINE)
    d.rectangle([ox + 14, oy + 14, ox + 17, oy + 17], fill=AMBER_BRIGHT)

    # (2,4) INCURSOR
    ox, oy = cell_origin(2, 4)
    d.polygon([(ox + 7, oy + 6), (ox + 26, oy + 16), (ox + 7, oy + 26), (ox + 12, oy + 16)], fill=(242, 64, 115, 255), outline=OUTLINE)
    d.rectangle([ox + 18, oy + 14, ox + 22, oy + 17], fill=(255, 200, 210, 255))

    # (3,4) HEAVY_LABOR
    ox, oy = cell_origin(3, 4)
    d.rectangle([ox + 5, oy + 5, ox + 26, oy + 26], fill=(62, 72, 82, 255), outline=OUTLINE)
    d.rectangle([ox + 8, oy + 7, ox + 23, oy + 24], fill=(140, 158, 178, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 13, ox + 25, oy + 18], fill=(255, 77, 77, 255), outline=OUTLINE)

    # (4,4) AT_UNIT
    ox, oy = cell_origin(4, 4)
    d.rectangle([ox + 7, oy + 7, ox + 24, oy + 24], fill=(115, 209, 250, 255), outline=OUTLINE)
    d.rectangle([ox + 17, oy + 12, ox + 23, oy + 19], fill=(224, 251, 255, 255), outline=OUTLINE)

    # --- ROW 5-6: CORE-00 BOSS (2x2 tiles = 64x64 px at (0,5)) ---
    ox, oy = cell_origin(0, 5)
    d.rectangle([ox + 6, oy + 6, ox + 57, oy + 57], fill=(43, 18, 24, 255), outline=OUTLINE)
    d.rectangle([ox + 10, oy + 10, ox + 53, oy + 53], fill=(235, 38, 72, 255), outline=OUTLINE)
    d.rectangle([ox + 16, oy + 4, ox + 46, oy + 14], fill=(92, 108, 128, 255), outline=OUTLINE)
    d.rectangle([ox + 16, oy + 49, ox + 46, oy + 59], fill=(92, 108, 128, 255), outline=OUTLINE)
    d.ellipse([ox + 24, oy + 22, ox + 42, oy + 40], fill=AMBER_BRIGHT, outline=OUTLINE)

    # --- ROW 7: TURRET BASE RANK VARIANTS (Lv 2, Lv 3, Lv 4, Lv 5, Lv 5B) ---
    def draw_pedestal(col_idx: int, trim_col: tuple[int, int, int, int] = SLATE_LIGHT) -> tuple[int, int]:
        px, py = cell_origin(col_idx, 7)
        d.rectangle([px + 3, py + 3, px + 28, py + 28], fill=SLATE_BASE, outline=OUTLINE)
        d.rectangle([px + 4, py + 4, px + 27, py + 27], outline=trim_col)
        d.rectangle([px + 4, py + 24, px + 8, py + 27], fill=AMBER)
        d.rectangle([px + 23, py + 24, px + 27, py + 27], fill=AMBER)
        d.ellipse([px + 7, py + 7, px + 24, py + 24], fill=SLATE_DARK, outline=OUTLINE)
        return px, py

    # (0,7) Lv 2: 1 bright Amber pip (4x2) in recessed bottom bar
    # (1,7) Lv 3: 2 bright Amber pips (4x2, 1px dark gap)
    # (2,7) Lv 4: 3 bright Amber pips (4x2, 1px dark gap)
    for pip_count in [1, 2, 3]:
        px, py = draw_pedestal(pip_count - 1)
        bar_w = pip_count * 4 + (pip_count - 1) + 2
        bx0 = px + 16 - bar_w // 2
        d.rectangle([bx0, py + 25, bx0 + bar_w - 1, py + 29], fill=OUTLINE, outline=OUTLINE)
        for p_i in range(pip_count):
            ix0 = bx0 + 1 + p_i * 5
            d.rectangle([ix0, py + 26, ix0 + 3, py + 27], fill=AMBER_BRIGHT)

    # (3,7) Lv 5: Solid Gold/Amber metallic trim frame (#ffb703)
    px, py = draw_pedestal(3, (255, 183, 3, 255))
    d.rectangle([px + 2, py + 2, px + 29, py + 29], outline=(255, 183, 3, 255))
    d.rectangle([px + 3, py + 3, px + 28, py + 28], outline=(255, 209, 102, 255))

    # (4,7) Lv 5B: Solid Cyan metallic trim frame (#00e5ff)
    px, py = draw_pedestal(4, (0, 229, 255, 255))
    d.rectangle([px + 2, py + 2, px + 29, py + 29], outline=(0, 229, 255, 255))
    d.rectangle([px + 3, py + 3, px + 28, py + 28], outline=(140, 245, 255, 255))

    # --- ROW 8: REINFORCED LV 5 TURRET TOP SPRITES ---
    # (1,8) VULCAN LV5: heavier twin-barrel shroud + reinforced armor + green LED
    ox, oy = cell_origin(1, 8)
    d.rectangle([ox + 5, oy + 7, ox + 21, oy + 24], fill=(78, 98, 66, 255), outline=OUTLINE)
    d.rectangle([ox + 6, oy + 8, ox + 20, oy + 23], outline=(145, 175, 125, 255))
    d.rectangle([ox + 8, oy + 23, ox + 17, oy + 27], fill=(224, 159, 36, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 10, ox + 31, oy + 21], fill=(56, 69, 48, 255), outline=OUTLINE)
    d.rectangle([ox + 21, oy + 11, ox + 30, oy + 14], fill=(170, 182, 196, 255))
    d.rectangle([ox + 21, oy + 17, ox + 30, oy + 20], fill=(170, 182, 196, 255))
    d.rectangle([ox + 10, oy + 13, ox + 14, oy + 18], fill=(0, 255, 102, 255), outline=OUTLINE)

    # (2,8) RAILGUN LV5: wider cyan coils + reinforced housing + 20% shorter twin rails + blue LED
    ox, oy = cell_origin(2, 8)
    d.rectangle([ox + 5, oy + 7, ox + 19, oy + 24], fill=(50, 76, 110, 255), outline=OUTLINE)
    d.rectangle([ox + 7, oy + 4, ox + 17, oy + 8], fill=(74, 216, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 7, oy + 23, ox + 17, oy + 27], fill=(74, 216, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 10, ox + 26, oy + 14], fill=(140, 172, 214, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 17, ox + 26, oy + 21], fill=(140, 172, 214, 255), outline=OUTLINE)
    d.rectangle([ox + 19, oy + 14, ox + 26, oy + 17], fill=(120, 235, 255, 255))
    d.rectangle([ox + 9, oy + 13, ox + 13, oy + 18], fill=(0, 170, 255, 255), outline=OUTLINE)

    # (3,8) MORTAR LV5: reinforced armor plates + thick square muzzle + red LED
    ox, oy = cell_origin(3, 8)
    d.rectangle([ox + 4, oy + 6, ox + 20, oy + 25], fill=(82, 81, 70, 255), outline=OUTLINE)
    d.rectangle([ox + 5, oy + 7, ox + 19, oy + 24], outline=(145, 142, 126, 255))
    d.rectangle([ox + 16, oy + 8, ox + 24, oy + 23], fill=(107, 105, 93, 255), outline=OUTLINE)
    d.rectangle([ox + 22, oy + 6, ox + 31, oy + 25], fill=(145, 142, 126, 255), outline=OUTLINE)
    d.rectangle([ox + 25, oy + 9, ox + 30, oy + 22], fill=SLATE_DARK)
    d.rectangle([ox + 7, oy + 13, ox + 11, oy + 18], fill=(255, 42, 42, 255), outline=OUTLINE)

    # (4,8) FROST LV5: reinforced cryo armor + wider cooling fins + pure white LED
    ox, oy = cell_origin(4, 8)
    d.rectangle([ox + 5, oy + 6, ox + 21, oy + 25], fill=(180, 202, 222, 255), outline=OUTLINE)
    d.rectangle([ox + 6, oy + 7, ox + 20, oy + 24], outline=(245, 250, 255, 255))
    d.rectangle([ox + 20, oy + 9, ox + 29, oy + 22], fill=(140, 175, 205, 255), outline=OUTLINE)
    d.rectangle([ox + 20, oy + 13, ox + 28, oy + 18], fill=(120, 235, 255, 255))
    d.rectangle([ox + 8, oy + 9, ox + 12, oy + 14], fill=(255, 255, 255, 255), outline=OUTLINE)
    d.rectangle([ox + 8, oy + 17, ox + 12, oy + 22], fill=(255, 255, 255, 255), outline=OUTLINE)

    # (5,8) TESLA LV5: thicker metallic arc ring + steel lattice + sphere (NO LED)
    ox, oy = cell_origin(5, 8)
    d.ellipse([ox + 4, oy + 4, ox + 27, oy + 27], outline=(160, 175, 196, 255), width=2)
    d.line([ox + 6, oy + 6, ox + 25, oy + 25], fill=(138, 148, 166, 255), width=2)
    d.line([ox + 25, oy + 6, ox + 6, oy + 25], fill=(138, 148, 166, 255), width=2)
    d.ellipse([ox + 9, oy + 9, ox + 22, oy + 22], fill=(190, 202, 218, 255), outline=OUTLINE)
    d.rectangle([ox + 12, oy + 11, ox + 15, oy + 14], fill=(245, 250, 255, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path, "PNG")
    print(f"Generated atlas {out_path} ({img.width}x{img.height})")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    build_atlas(root / "assets" / "sprites" / "neotd_atlas.png")
