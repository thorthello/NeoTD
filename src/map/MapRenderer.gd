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

class_name MapRenderer
extends TileMapLayer

## GPU-batched TileMapLayer renderer backed by the 32x32 neotd_atlas.png sprite sheet.
## Scaled 0.5x so 32x32 pixel-art tiles align cleanly to the 16x16 logical grid.

const ATLAS_PATH: String = "res://assets/sprites/neotd_atlas.png"
const ATLAS_TILE_PX: int = 32

var _source_id: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(0.5, 0.5)
	_build_tileset()


func _build_tileset() -> void:
	if tile_set != null:
		return
	var tex: Texture2D = load(ATLAS_PATH)
	if tex == null:
		push_error("MapRenderer: Failed to load %s" % ATLAS_PATH)
		return

	var ts := TileSet.new()
	ts.tile_size = Vector2i(ATLAS_TILE_PX, ATLAS_TILE_PX)

	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(ATLAS_TILE_PX, ATLAS_TILE_PX)

	# Register all terrain/road/border tiles from rows 0..2
	for row in range(3):
		for col in range(8):
			src.create_tile(Vector2i(col, row))

	_source_id = ts.add_source(src)
	tile_set = ts


func render_map(map_data: MapData) -> void:
	if tile_set == null:
		_build_tileset()
	clear()
	if map_data == null:
		return

	var is_urban: bool = (map_data.biome == MapData.Biome.URBAN)
	var row_biome: int = 0 if is_urban else 1

	# Outer 1-tile yellow/black hazard perimeter border
	var border_coord := Vector2i(2, 2)
	for x in range(-1, map_data.width + 1):
		set_cell(Vector2i(x, -1), _source_id, border_coord)
		set_cell(Vector2i(x, map_data.height), _source_id, border_coord)
	for y in range(0, map_data.height):
		set_cell(Vector2i(-1, y), _source_id, border_coord)
		set_cell(Vector2i(map_data.width, y), _source_id, border_coord)

	# Interior tiles
	for y in range(map_data.height):
		for x in range(map_data.width):
			var cell := Vector2i(x, y)
			var t: int = map_data.get_tile(cell)
			var coord := _resolve_atlas_coord(map_data, cell, t, row_biome)
			set_cell(cell, _source_id, coord)


func _resolve_atlas_coord(map_data: MapData, cell: Vector2i, t: int, row_biome: int) -> Vector2i:
	match t:
		MapData.TileType.BUILDABLE:
			return Vector2i(0, row_biome)
		MapData.TileType.BLOCKED:
			return Vector2i(1, row_biome)
		MapData.TileType.PATH:
			var next_c: Vector2i = map_data.get_next_hop(cell, 0)
			var d: Vector2i = next_c - cell
			if abs(d.y) > abs(d.x):
				return Vector2i(3, row_biome)
			return Vector2i(2, row_biome)
		MapData.TileType.WATER:
			return Vector2i(4, row_biome)
		MapData.TileType.SLOPE:
			var next_s: Vector2i = map_data.get_next_hop(cell, 0)
			var ds: Vector2i = next_s - cell
			if ds.y > 0:
				return Vector2i(6, 0)
			if ds.y < 0:
				return Vector2i(7, 0)
			return Vector2i(5, 0)
		MapData.TileType.ELEVATED:
			return Vector2i(5, 1)
		MapData.TileType.ENERGY_CORE:
			return Vector2i(6, 1)
		MapData.TileType.SPAWN:
			return Vector2i(0, 2)
		MapData.TileType.BASE:
			return Vector2i(1, 2)
		_:
			return Vector2i(1, row_biome)
