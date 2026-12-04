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

## Procedural Left-to-Right Column-Sweep Serpentine map generator driven by an alphanumeric Seed.
## Enforces dense switchbacks, high time-on-target, and >= 75% usable buildable coverage.

const MIN_USABLE_BUILDABLE_RATIO: float = 0.75
const MAX_GENERATION_ATTEMPTS: int = 48


static func generate(
	seed_str: String,
	act: int = 1,
	biome: int = MapData.Biome.URBAN,
	total_waves: int = 20
) -> MapData:
	var dims := _get_act_dimensions(act)
	var w: int = dims.x
	var h: int = dims.y
	var min_path_tiles: int = int(float(w + h) * 2.3)

	var base_seed: int = seed_str.hash()
	var rng := RandomNumberGenerator.new()

	for attempt in range(MAX_GENERATION_ATTEMPTS):
		rng.seed = base_seed + attempt * 7919
		var map_data := _attempt_generate(rng, w, h, biome, total_waves, seed_str, false)
		if map_data == null:
			continue
		if not MapParser.compile_directed_graph(map_data):
			continue

		var total_path: int = map_data.get_total_path_tiles()
		var usable_ratio: float = map_data.get_usable_buildable_ratio(2.5)
		if total_path >= min_path_tiles and usable_ratio >= MIN_USABLE_BUILDABLE_RATIO:
			return map_data

	# Deterministic high-density fallback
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
	force_dense: bool
) -> MapData:
	var map_data := MapData.new()
	map_data.allocate(w, h)
	map_data.id = 900
	map_data.map_name = "PROC-%s" % seed_str.to_upper().substr(0, 10)
	map_data.biome = biome
	map_data.total_waves = total_waves
	map_data.seed_string = seed_str

	# Fill entire grid with buildable terrain (1-tile buildable border on top/bottom)
	for y in range(h):
		for x in range(w):
			map_data.set_tile(Vector2i(x, y), MapData.TileType.BUILDABLE)

	var top_y: int = 1
	var bot_y: int = h - 2
	var start_top: bool = (rng.randi() % 2 == 0)
	var cur_y: int = top_y if start_top else bot_y
	var cur_x: int = 0

	var spawn := Vector2i(0, cur_y)
	map_data.set_tile(spawn, MapData.TileType.SPAWN)
	map_data.spawn_cells.append(spawn)

	var path_cells: Array[Vector2i] = []
	var col_x: int = 2
	var going_down: bool = start_top

	# Column-sweep serpentine across x = 2 .. w - 3
	while col_x <= w - 3:
		while cur_x < col_x:
			cur_x += 1
			var hc := Vector2i(cur_x, cur_y)
			map_data.set_tile(hc, MapData.TileType.PATH)
			path_cells.append(hc)

		var target_y: int = bot_y if going_down else top_y
		var dy: int = 1 if target_y > cur_y else -1
		while cur_y != target_y:
			cur_y += dy
			var vc := Vector2i(cur_x, cur_y)
			map_data.set_tile(vc, MapData.TileType.PATH)
			path_cells.append(vc)

		going_down = not going_down
		var step_x: int = 2 if force_dense else (2 if rng.randf() < 0.45 else 3)
		col_x += step_x

	# Optional mid-map split branch (30% chance on Medium/Large maps)
	if w >= 24 and not force_dense and rng.randf() < 0.30:
		var mid_x: int = int(w / 2)
		var branch_y: int = int(h / 2)
		for bx in range(maxi(2, mid_x - 3), mini(w - 3, mid_x + 4)):
			var bc := Vector2i(bx, branch_y)
			if map_data.get_tile(bc) == MapData.TileType.BUILDABLE:
				map_data.set_tile(bc, MapData.TileType.SLOPE if (bx % 2 == 0) else MapData.TileType.PATH)
				path_cells.append(bc)

	# Connect horizontally to right-edge BASE
	while cur_x < w - 2:
		cur_x += 1
		var ec := Vector2i(cur_x, cur_y)
		map_data.set_tile(ec, MapData.TileType.PATH)
		path_cells.append(ec)

	var base := Vector2i(w - 1, cur_y)
	map_data.set_tile(base, MapData.TileType.BASE)
	map_data.base_cells.append(base)

	# Sprinkle Water & Slope on middle path segments
	for i in range(path_cells.size()):
		var pc: Vector2i = path_cells[i]
		if pc.x <= 1 or pc.x >= w - 2:
			continue
		if map_data.get_tile(pc) != MapData.TileType.PATH:
			continue
		var r := rng.randf()
		if r < 0.08:
			map_data.set_tile(pc, MapData.TileType.WATER)
		elif r < 0.14:
			map_data.set_tile(pc, MapData.TileType.SLOPE)

	# Place Elevated Platforms & Energy Cores on high-value switchback islands
	for y in range(1, h - 1):
		for x in range(2, w - 2):
			var c := Vector2i(x, y)
			if map_data.get_tile(c) != MapData.TileType.BUILDABLE:
				continue
			var adj_roads: int = 0
			for dir in MapParser.CARDINAL_DIRS:
				if map_data.is_walkable(c + dir):
					adj_roads += 1
			if adj_roads >= 2:
				var roll := rng.randf()
				if roll < 0.14:
					map_data.set_tile(c, MapData.TileType.ELEVATED)
				elif roll < 0.22:
					map_data.set_tile(c, MapData.TileType.ENERGY_CORE)

	return map_data
