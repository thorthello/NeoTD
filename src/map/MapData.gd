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

class_name MapData
extends RefCounted

## Logical tile size in base viewport pixels (16x16).
const TILE_SIZE: int = 16

enum TileType {
	BUILDABLE,
	BLOCKED,
	PATH,
	SPAWN,
	BASE,
	WATER,
	SLOPE,
	ELEVATED,
	ENERGY_CORE,
}

enum Biome {
	URBAN,
	RURAL,
}

var id: int = 0
var map_name: String = "UNNAMED SECTOR"
var width: int = 20
var height: int = 11
var biome: int = Biome.URBAN
var total_waves: int = 15
var has_boss: bool = false
var seed_string: String = ""

## Flattened grid of TileType values (size = width * height).
var grid: PackedInt32Array = PackedInt32Array()

## Left-edge enemy entry points (x == 0).
var spawn_cells: Array[Vector2i] = []

## Right-edge defense target points (x == width - 1).
var base_cells: Array[Vector2i] = []

## Directed graph: Vector2i -> Array[Vector2i] of valid next hops toward BASE.
var directed_graph: Dictionary = {}

## Hop distance from each walkable cell to the nearest BASE.
var distance_to_base: Dictionary = {}

## Tracks cells currently occupied by placed turrets.
var occupied_tiles: Dictionary = {}


func allocate(w: int, h: int) -> void:
	width = w
	height = h
	grid.resize(w * h)
	grid.fill(TileType.BLOCKED)
	spawn_cells.clear()
	base_cells.clear()
	directed_graph.clear()
	distance_to_base.clear()
	occupied_tiles.clear()


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < width and cell.y >= 0 and cell.y < height


func get_tile(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return TileType.BLOCKED
	return grid[cell.y * width + cell.x]


func set_tile(cell: Vector2i, tile_type: int) -> void:
	if not in_bounds(cell):
		return
	grid[cell.y * width + cell.x] = tile_type


func is_walkable(cell: Vector2i) -> bool:
	var t: int = get_tile(cell)
	return (
		t == TileType.PATH
		or t == TileType.SPAWN
		or t == TileType.BASE
		or t == TileType.WATER
		or t == TileType.SLOPE
	)


func is_buildable(cell: Vector2i) -> bool:
	if occupied_tiles.has(cell):
		return false
	var t: int = get_tile(cell)
	return t == TileType.BUILDABLE or t == TileType.ELEVATED or t == TileType.ENERGY_CORE


func cell_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) + 0.5) * float(TILE_SIZE),
		(float(cell.y) + 0.5) * float(TILE_SIZE)
	)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(TILE_SIZE))),
		int(floor(world_pos.y / float(TILE_SIZE)))
	)


func get_next_hop(current: Vector2i, branch_index: int = 0) -> Vector2i:
	if not directed_graph.has(current):
		return current
	var neighbors: Array = directed_graph[current]
	if neighbors.is_empty():
		return current
	return neighbors[branch_index % neighbors.size()]


func get_buildable_ratio() -> float:
	var buildable_count: int = 0
	for i in range(grid.size()):
		var t: int = grid[i]
		if t == TileType.BUILDABLE or t == TileType.ELEVATED or t == TileType.ENERGY_CORE:
			buildable_count += 1
	if grid.is_empty():
		return 0.0
	return float(buildable_count) / float(grid.size())


func get_total_path_tiles() -> int:
	var count: int = 0
	for i in range(grid.size()):
		var t: int = grid[i]
		if t == TileType.PATH or t == TileType.SPAWN or t == TileType.BASE or t == TileType.WATER or t == TileType.SLOPE:
			count += 1
	return count


func get_usable_buildable_ratio(max_dist_tiles: float = 2.5) -> float:
	var path_cells: Array[Vector2i] = []
	var build_cells: Array[Vector2i] = []
	for y in range(height):
		for x in range(width):
			var c := Vector2i(x, y)
			if is_walkable(c):
				path_cells.append(c)
			else:
				var t: int = get_tile(c)
				if t == TileType.BUILDABLE or t == TileType.ELEVATED or t == TileType.ENERGY_CORE:
					build_cells.append(c)
	if build_cells.is_empty():
		return 0.0
	var max_d_sq: float = max_dist_tiles * max_dist_tiles
	var usable: int = 0
	for bc in build_cells:
		for pc in path_cells:
			var dx: float = float(bc.x - pc.x)
			var dy: float = float(bc.y - pc.y)
			if dx * dx + dy * dy <= max_d_sq:
				usable += 1
				break
	return float(usable) / float(build_cells.size())
