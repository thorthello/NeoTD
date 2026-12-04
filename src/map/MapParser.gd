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

class_name MapParser
extends RefCounted

## Parses ASCII level definitions into a compiled MapData directed graph.
## Enforces Left-to-Right topological convention: SPAWN on x = 0, BASE on x = width - 1.

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
]


static func load_level_from_json(level_id: int, json_path: String = "res://data/levels.json") -> MapData:
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("MapParser: Failed to open %s" % json_path)
		return null
	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapParser: Invalid JSON in %s" % json_path)
		return null

	var levels: Array = parsed.get("levels", [])
	for entry in levels:
		if int(entry.get("id", -1)) == level_id:
			return parse_ascii_dict(entry)

	push_error("MapParser: Level ID %d not found in %s" % [level_id, json_path])
	return null


static func parse_ascii_dict(entry: Dictionary) -> MapData:
	var ascii_rows: Array = entry.get("ascii", [])
	if ascii_rows.is_empty():
		push_error("MapParser: Empty ASCII map")
		return null

	var h: int = ascii_rows.size()
	var w: int = String(ascii_rows[0]).length()

	var map_data := MapData.new()
	map_data.allocate(w, h)
	map_data.id = int(entry.get("id", 1))
	map_data.map_name = String(entry.get("name", "SECTOR %02d" % map_data.id))
	map_data.total_waves = int(entry.get("waves", 15))
	map_data.has_boss = bool(entry.get("boss_wave", false))
	map_data.biome = (
		MapData.Biome.RURAL
		if String(entry.get("biome", "URBAN")).to_upper() == "RURAL"
		else MapData.Biome.URBAN
	)

	for y in range(h):
		var row: String = String(ascii_rows[y])
		for x in range(min(w, row.length())):
			var ch: String = row.substr(x, 1)
			var cell := Vector2i(x, y)
			var tile_type := _char_to_tile(ch)
			map_data.set_tile(cell, tile_type)
			if tile_type == MapData.TileType.SPAWN:
				if x != 0:
					push_warning("MapParser: SPAWN at %s violates x=0 convention" % str(cell))
				map_data.spawn_cells.append(cell)
			elif tile_type == MapData.TileType.BASE:
				if x != w - 1:
					push_warning("MapParser: BASE at %s violates x=width-1 convention" % str(cell))
				map_data.base_cells.append(cell)

	compile_directed_graph(map_data)
	return map_data


static func compile_directed_graph(map_data: MapData) -> bool:
	map_data.directed_graph.clear()
	map_data.distance_to_base.clear()

	if map_data.base_cells.is_empty() or map_data.spawn_cells.is_empty():
		push_error("MapParser: Missing SPAWN or BASE cell")
		return false

	# Reverse BFS from all BASE cells to compute shortest hop distance field.
	# This guarantees cycle-free forward progress even on maps with loops/branches.
	var queue: Array[Vector2i] = []
	for base_cell in map_data.base_cells:
		map_data.distance_to_base[base_cell] = 0
		queue.append(base_cell)

	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		var curr_dist: int = map_data.distance_to_base[current]

		for dir in CARDINAL_DIRS:
			var prev: Vector2i = current + dir
			if not map_data.is_walkable(prev):
				continue
			if not map_data.distance_to_base.has(prev):
				map_data.distance_to_base[prev] = curr_dist + 1
				queue.append(prev)

	# Build directed edges from every reachable walkable cell toward neighbors
	# strictly closer to BASE (supporting multi-branch splits cleanly).
	for cell in map_data.distance_to_base.keys():
		var my_dist: int = map_data.distance_to_base[cell]
		if my_dist == 0:
			map_data.directed_graph[cell] = []
			continue
		var next_hops: Array[Vector2i] = []
		for dir in CARDINAL_DIRS:
			var nxt: Vector2i = cell + dir
			if map_data.distance_to_base.has(nxt) and map_data.distance_to_base[nxt] < my_dist:
				next_hops.append(nxt)
		map_data.directed_graph[cell] = next_hops

	# Validate every SPAWN can reach a BASE.
	for sp in map_data.spawn_cells:
		if not map_data.distance_to_base.has(sp):
			push_error("MapParser: SPAWN %s has no valid path to BASE" % str(sp))
			return false

	return true


static func _char_to_tile(ch: String) -> int:
	match ch:
		".":
			return MapData.TileType.BUILDABLE
		"#":
			return MapData.TileType.BLOCKED
		"P":
			return MapData.TileType.PATH
		"S":
			return MapData.TileType.SPAWN
		"B":
			return MapData.TileType.BASE
		"W":
			return MapData.TileType.WATER
		"R":
			return MapData.TileType.SLOPE
		"E":
			return MapData.TileType.ELEVATED
		"C":
			return MapData.TileType.ENERGY_CORE
		_:
			return MapData.TileType.BLOCKED
