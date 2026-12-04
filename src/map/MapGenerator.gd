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

class_name MapGenerator
extends RefCounted

## Procedural Left-to-Right serpentine map generator driven by an alphanumeric Seed.
## Validates generated layouts against minimum path length and buildable coverage constraints.

const MIN_BUILDABLE_RATIO: float = 0.38
const MAX_GENERATION_ATTEMPTS: int = 24


static func generate(
	seed_str: String,
	act: int = 1,
	biome: int = MapData.Biome.URBAN,
	total_waves: int = 20
) -> MapData:
	var dims := _get_act_dimensions(act)
	var w: int = dims.x
	var h: int = dims.y
	var min_path_length: int = w + int(h * 1.4)

	var base_seed: int = seed_str.hash()
	var rng := RandomNumberGenerator.new()

	for attempt in range(MAX_GENERATION_ATTEMPTS):
		rng.seed = base_seed + attempt * 7919
		var map_data := _attempt_generate(rng, w, h, biome, total_waves, seed_str)
		if map_data == null:
			continue
		if not MapParser.compile_directed_graph(map_data):
			continue

		var sp: Vector2i = map_data.spawn_cells[0]
		var path_len: int = int(map_data.distance_to_base.get(sp, 0))
		if path_len >= min_path_length and map_data.get_buildable_ratio() >= MIN_BUILDABLE_RATIO:
			return map_data

	# Fallback deterministic serpentine if random attempts fail constraints.
	rng.seed = base_seed
	var fallback := _attempt_generate(rng, w, h, biome, total_waves, seed_str, true)
	MapParser.compile_directed_graph(fallback)
	return fallback


static func _get_act_dimensions(act: int) -> Vector2i:
	match clampi(act, 1, 4):
		1:
			return Vector2i(20, 11)
		2:
			return Vector2i(24, 13)
		3:
			return Vector2i(26, 15)
		_:
			return Vector2i(28, 16)


static func _attempt_generate(
	rng: RandomNumberGenerator,
	w: int,
	h: int,
	biome: int,
	total_waves: int,
	seed_str: String,
	force_wide_serpentine: bool = false
) -> MapData:
	var map_data := MapData.new()
	map_data.allocate(w, h)
	map_data.id = 900
	map_data.map_name = "PROC-%s" % seed_str.to_upper().substr(0, 10)
	map_data.biome = biome
	map_data.total_waves = total_waves
	map_data.seed_string = seed_str

	# Fill interior with buildable tiles, keeping top/bottom border blocked.
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			map_data.set_tile(Vector2i(x, y), MapData.TileType.BUILDABLE)

	# Build a Left-to-Right serpentine path using 3-5 vertical columns.
	var cur_x: int = 0
	var cur_y: int = rng.randi_range(2, h - 3)
	var spawn := Vector2i(0, cur_y)
	map_data.set_tile(spawn, MapData.TileType.SPAWN)
	map_data.spawn_cells.append(spawn)

	var num_bends: int = 3 if force_wide_serpentine else rng.randi_range(3, 4)
	var step_x: int = maxi(3, int((w - 4) / num_bends))
	var path_cells: Array[Vector2i] = []

	for bend in range(num_bends):
		var target_x: int = mini(w - 3, cur_x + step_x)
		while cur_x < target_x:
			cur_x += 1
			var c := Vector2i(cur_x, cur_y)
			map_data.set_tile(c, MapData.TileType.PATH)
			path_cells.append(c)

		# Vertical serpentine leg alternating toward top or bottom margin.
		var target_y: int = 2 if (bend % 2 == 0) else (h - 3)
		if not force_wide_serpentine:
			target_y = rng.randi_range(2, 3) if (bend % 2 == 0) else rng.randi_range(h - 4, h - 3)
		var dy: int = 1 if target_y > cur_y else -1
		while cur_y != target_y:
			cur_y += dy
			var c := Vector2i(cur_x, cur_y)
			map_data.set_tile(c, MapData.TileType.PATH)
			path_cells.append(c)

	# Connect horizontally to right-edge BASE.
	while cur_x < w - 2:
		cur_x += 1
		var c := Vector2i(cur_x, cur_y)
		map_data.set_tile(c, MapData.TileType.PATH)
		path_cells.append(c)

	var base := Vector2i(w - 1, cur_y)
	map_data.set_tile(base, MapData.TileType.BASE)
	map_data.base_cells.append(base)

	# Sprinkle terrain modifiers (Water, Slope on path; Elevated, Energy Core on buildable).
	for c in path_cells:
		var roll := rng.randf()
		if roll < 0.10:
			map_data.set_tile(c, MapData.TileType.WATER)
		elif roll < 0.18:
			map_data.set_tile(c, MapData.TileType.SLOPE)

	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if map_data.get_tile(c) == MapData.TileType.BUILDABLE:
				var roll := rng.randf()
				if roll < 0.08:
					map_data.set_tile(c, MapData.TileType.ELEVATED)
				elif roll < 0.12:
					map_data.set_tile(c, MapData.TileType.ENERGY_CORE)

	return map_data
