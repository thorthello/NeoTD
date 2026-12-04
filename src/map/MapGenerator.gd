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

## Multi-archetype procedural Left-to-Right map generator driven by an alphanumeric Seed.
## Derives one of 5 distinct topological layouts from the seed and validates path length
## and >= 70% buildable coverage within 2.5 tiles of a road segment.

enum Archetype {
	HORIZONTAL_SWEEPS,
	PERIMETER_SPIRAL,
	WAYPOINT_RANDOM_WALK,
	TWIN_LANE_CONDUIT,
	STEPPED_TERRACE,
}

const MIN_USABLE_BUILDABLE_RATIO: float = 0.70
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
	var min_path_tiles: int = int(float(w + h) * 2.1)

	var base_seed: int = seed_str.hash()
	var primary_archetype: int = posmod(base_seed, 5)
	var rng := RandomNumberGenerator.new()

	for attempt in range(MAX_GENERATION_ATTEMPTS):
		rng.seed = base_seed + attempt * 7919
		var arch: int = primary_archetype if attempt < 32 else posmod(primary_archetype + (attempt - 31), 5)
		var map_data := _attempt_generate(rng, w, h, biome, total_waves, seed_str, arch)
		if map_data == null:
			continue
		if not MapParser.compile_directed_graph(map_data):
			continue

		var total_path: int = map_data.get_total_path_tiles()
		var usable_ratio: float = map_data.get_usable_buildable_ratio(2.5)
		if total_path >= min_path_tiles and usable_ratio >= MIN_USABLE_BUILDABLE_RATIO:
			return map_data

	# Deterministic high-density fallback using Horizontal Sweeps
	rng.seed = base_seed
	var fallback := _attempt_generate(rng, w, h, biome, total_waves, seed_str, Archetype.HORIZONTAL_SWEEPS)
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
	archetype: int
) -> MapData:
	var map_data := MapData.new()
	map_data.allocate(w, h)
	map_data.id = 900
	map_data.map_name = "PROC-%s" % seed_str.to_upper().substr(0, 10)
	map_data.biome = biome
	map_data.total_waves = total_waves
	map_data.seed_string = seed_str

	for y in range(h):
		for x in range(w):
			map_data.set_tile(Vector2i(x, y), MapData.TileType.BUILDABLE)

	var ok: bool = false
	match archetype:
		Archetype.HORIZONTAL_SWEEPS:
			ok = _build_horizontal_sweeps(rng, map_data, w, h)
		Archetype.PERIMETER_SPIRAL:
			ok = _build_perimeter_spiral(rng, map_data, w, h)
		Archetype.WAYPOINT_RANDOM_WALK:
			ok = _build_waypoint_random_walk(rng, map_data, w, h)
		Archetype.TWIN_LANE_CONDUIT:
			ok = _build_twin_lane_conduit(rng, map_data, w, h)
		_:
			ok = _build_stepped_terrace(rng, map_data, w, h)

	if not ok:
		return null

	_apply_contextual_terrain(rng, map_data, w, h)
	return map_data


static func _carve_segment(map_data: MapData, from_pt: Vector2i, to_pt: Vector2i) -> void:
	var cur := from_pt
	_mark_path_if_buildable(map_data, cur)
	while cur != to_pt:
		if cur.x != to_pt.x:
			cur.x += 1 if to_pt.x > cur.x else -1
		elif cur.y != to_pt.y:
			cur.y += 1 if to_pt.y > cur.y else -1
		_mark_path_if_buildable(map_data, cur)


static func _carve_polyline(map_data: MapData, pts: Array[Vector2i]) -> void:
	for i in range(pts.size() - 1):
		_carve_segment(map_data, pts[i], pts[i + 1])


static func _mark_path_if_buildable(map_data: MapData, c: Vector2i) -> void:
	if map_data.get_tile(c) == MapData.TileType.BUILDABLE:
		map_data.set_tile(c, MapData.TileType.PATH)


static func _set_spawn_and_base(map_data: MapData, spawns: Array[Vector2i], base: Vector2i) -> void:
	for sp in spawns:
		map_data.set_tile(sp, MapData.TileType.SPAWN)
		map_data.spawn_cells.append(sp)
	map_data.set_tile(base, MapData.TileType.BASE)
	map_data.base_cells.append(base)


## 1. HORIZONTAL_SWEEPS: Long horizontal corridors across top, center, and bottom sectors.
static func _build_horizontal_sweeps(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> bool:
	var flip_v: bool = (rng.randi() % 2 == 0)
	var rows: Array[int] = []
	var y: int = 1
	while y <= h - 2:
		rows.append(y)
		y += 2 if (rows.size() % 2 == 1 or h <= 12) else 3
	# Ensure an odd number of horizontal lanes so the final sweep exits to the right edge
	if rows.size() % 2 == 0:
		rows.pop_back()
	if rows.size() < 3:
		rows = [1, int(h / 2), h - 2]

	if flip_v:
		var flipped: Array[int] = []
		for i in range(rows.size() - 1, -1, -1):
			flipped.append(rows[i])
		rows = flipped

	var left_x: int = rng.randi_range(2, 3)
	var right_x: int = w - rng.randi_range(3, 4)
	var pts: Array[Vector2i] = []
	var start_y: int = rows[0]
	var end_y: int = rows[rows.size() - 1]

	pts.append(Vector2i(0, start_y))
	for i in range(rows.size()):
		var lane_y: int = rows[i]
		var going_right: bool = (i % 2 == 0)
		var target_x: int = right_x if going_right else left_x
		pts.append(Vector2i(target_x, lane_y))
		if i < rows.size() - 1:
			pts.append(Vector2i(target_x, rows[i + 1]))
	pts.append(Vector2i(w - 1, end_y))

	_carve_polyline(map_data, pts)
	_set_spawn_and_base(map_data, [Vector2i(0, start_y)], Vector2i(w - 1, end_y))
	return true


## 2. PERIMETER_SPIRAL: Traces outer flanks first, coils inward around central island, exits east.
static func _build_perimeter_spiral(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> bool:
	var mid_y: int = int(h / 2)
	var flip_v: bool = (rng.randi() % 2 == 0)
	var top_y: int = 1
	var bot_y: int = h - 2
	var upper_mid_y: int = maxi(top_y + 2, mid_y - 2)
	var lower_mid_y: int = mini(bot_y - 2, mid_y + 2)

	var left_outer: int = 1
	var right_outer: int = w - 3
	var left_inner: int = 3
	var right_inner: int = w - 5

	var pts: Array[Vector2i] = []
	var spawn_y: int = mid_y - 1 if not flip_v else mid_y + 1
	pts.append(Vector2i(0, spawn_y))

	if not flip_v:
		pts.append(Vector2i(left_outer, spawn_y))
		pts.append(Vector2i(left_outer, top_y))
		pts.append(Vector2i(right_outer, top_y))
		pts.append(Vector2i(right_outer, upper_mid_y))
		pts.append(Vector2i(left_inner, upper_mid_y))
		pts.append(Vector2i(left_inner, bot_y))
		pts.append(Vector2i(right_outer, bot_y))
		pts.append(Vector2i(right_outer, lower_mid_y))
		pts.append(Vector2i(left_inner + 2, lower_mid_y))
		pts.append(Vector2i(left_inner + 2, mid_y))
		pts.append(Vector2i(w - 1, mid_y))
	else:
		pts.append(Vector2i(left_outer, spawn_y))
		pts.append(Vector2i(left_outer, bot_y))
		pts.append(Vector2i(right_outer, bot_y))
		pts.append(Vector2i(right_outer, lower_mid_y))
		pts.append(Vector2i(left_inner, lower_mid_y))
		pts.append(Vector2i(left_inner, top_y))
		pts.append(Vector2i(right_outer, top_y))
		pts.append(Vector2i(right_outer, upper_mid_y))
		pts.append(Vector2i(left_inner + 2, upper_mid_y))
		pts.append(Vector2i(left_inner + 2, mid_y))
		pts.append(Vector2i(w - 1, mid_y))

	# Optional inner coil extension on larger maps
	if h >= 14 and right_inner - (left_inner + 4) >= 4:
		var tail_idx: int = pts.size() - 1
		var exit_pt: Vector2i = pts[tail_idx]
		pts.remove_at(tail_idx)
		pts.append(Vector2i(right_inner - 2, mid_y))
		pts.append(exit_pt)

	_carve_polyline(map_data, pts)
	_set_spawn_and_base(map_data, [Vector2i(0, spawn_y)], Vector2i(w - 1, mid_y))
	return true


## 3. WAYPOINT_RANDOM_WALK: 4-6 randomized quadrant waypoints connected via constrained self-avoiding BFS.
static func _build_waypoint_random_walk(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> bool:
	var spawn_y: int = rng.randi_range(2, h - 3)
	var base_y: int = rng.randi_range(2, h - 3)
	var wp_count: int = rng.randi_range(4, 6)

	var waypoints: Array[Vector2i] = [Vector2i(1, spawn_y)]
	for i in range(wp_count):
		var x_min: int = clampi(int(float(w - 4) * float(i) / float(wp_count)) + 2, 2, w - 3)
		var x_max: int = clampi(int(float(w - 4) * float(i + 1) / float(wp_count)) + 1, x_min, w - 3)
		var wx: int = rng.randi_range(x_min, x_max)
		# Alternate upper/lower quadrants for rich cross-map traversal
		var wy: int = rng.randi_range(1, maxi(2, int(h / 2) - 1)) if (i % 2 == 0) else rng.randi_range(mini(h - 3, int(h / 2) + 1), h - 2)
		waypoints.append(Vector2i(wx, wy))
	waypoints.append(Vector2i(w - 2, base_y))

	var occupied_road: Dictionary = {}
	var full_path: Array[Vector2i] = [Vector2i(0, spawn_y), Vector2i(1, spawn_y)]
	occupied_road[Vector2i(0, spawn_y)] = true
	occupied_road[Vector2i(1, spawn_y)] = true

	var current := Vector2i(1, spawn_y)
	for i in range(1, waypoints.size()):
		var target: Vector2i = waypoints[i]
		var segment := _constrained_bfs(rng, current, target, occupied_road, w, h)
		if segment.is_empty():
			continue
		for step_idx in range(1, segment.size()):
			var cell: Vector2i = segment[step_idx]
			full_path.append(cell)
			occupied_road[cell] = true
		current = target

	# Guarantee final connection to right-edge BASE
	if current != Vector2i(w - 2, base_y):
		var tail := _constrained_bfs(rng, current, Vector2i(w - 2, base_y), occupied_road, w, h, true)
		if tail.is_empty():
			return false
		for step_idx in range(1, tail.size()):
			full_path.append(tail[step_idx])

	for cell in full_path:
		_mark_path_if_buildable(map_data, cell)
	_mark_path_if_buildable(map_data, Vector2i(w - 2, base_y))
	_set_spawn_and_base(map_data, [Vector2i(0, spawn_y)], Vector2i(w - 1, base_y))
	return true


static func _constrained_bfs(
	rng: RandomNumberGenerator,
	start: Vector2i,
	goal: Vector2i,
	occupied_road: Dictionary,
	w: int,
	h: int,
	allow_relax: bool = false
) -> Array[Vector2i]:
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary = {start: start}
	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			var rev: Array[Vector2i] = []
			var trace := goal
			while trace != start:
				rev.append(trace)
				trace = parent[trace]
			rev.append(start)
			rev.reverse()
			return rev

		# Shuffle directions slightly for organic bends
		var shuffled := dirs.duplicate()
		for j in range(shuffled.size() - 1, 0, -1):
			var k := rng.randi_range(0, j)
			var tmp: Vector2i = shuffled[j]
			shuffled[j] = shuffled[k]
			shuffled[k] = tmp

		for d in shuffled:
			var nxt: Vector2i = cur + d
			if nxt.x < 1 or nxt.x > w - 2 or nxt.y < 1 or nxt.y > h - 2:
				continue
			if parent.has(nxt):
				continue
			if occupied_road.has(nxt) and nxt != goal:
				continue
			# Maintain 1-tile buildable buffer from existing non-local road cells
			if not allow_relax:
				var touches_old_road: bool = false
				for nd in dirs:
					var adj: Vector2i = nxt + nd
					if adj != cur and occupied_road.has(adj):
						touches_old_road = true
						break
				if touches_old_road:
					continue
			parent[nxt] = cur
			queue.append(nxt)

	return []


## 4. TWIN_LANE_CONDUIT: Upper and lower routes weave around central turret islands and merge at BASE.
static func _build_twin_lane_conduit(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> bool:
	var mid_y: int = int(h / 2)
	var dual_spawn: bool = (rng.randi() % 2 == 0)
	var top_y: int = 1
	var bot_y: int = h - 2
	var merge_x: int = w - 3
	var q1_x: int = int(w * 0.28)
	var q2_x: int = int(w * 0.56)
	var q3_x: int = int(w * 0.78)

	var upper_pts: Array[Vector2i] = []
	var lower_pts: Array[Vector2i] = []
	var spawns: Array[Vector2i] = []

	if dual_spawn:
		spawns = [Vector2i(0, 2), Vector2i(0, h - 3)]
		upper_pts = [
			Vector2i(0, 2), Vector2i(q1_x, 2), Vector2i(q1_x, top_y),
			Vector2i(q2_x, top_y), Vector2i(q2_x, mid_y - 2),
			Vector2i(q3_x, mid_y - 2), Vector2i(q3_x, top_y),
			Vector2i(merge_x, top_y), Vector2i(merge_x, mid_y), Vector2i(w - 1, mid_y),
		]
		lower_pts = [
			Vector2i(0, h - 3), Vector2i(q1_x, h - 3), Vector2i(q1_x, bot_y),
			Vector2i(q2_x, bot_y), Vector2i(q2_x, mid_y + 2),
			Vector2i(q3_x, mid_y + 2), Vector2i(q3_x, bot_y),
			Vector2i(merge_x, bot_y), Vector2i(merge_x, mid_y),
		]
	else:
		spawns = [Vector2i(0, mid_y)]
		var split_x: int = 3
		upper_pts = [
			Vector2i(0, mid_y), Vector2i(split_x, mid_y), Vector2i(split_x, top_y),
			Vector2i(q2_x, top_y), Vector2i(q2_x, mid_y - 2),
			Vector2i(q3_x, mid_y - 2), Vector2i(q3_x, top_y),
			Vector2i(merge_x, top_y), Vector2i(merge_x, mid_y), Vector2i(w - 1, mid_y),
		]
		lower_pts = [
			Vector2i(split_x, mid_y), Vector2i(split_x, bot_y),
			Vector2i(q2_x, bot_y), Vector2i(q2_x, mid_y + 2),
			Vector2i(q3_x, mid_y + 2), Vector2i(q3_x, bot_y),
			Vector2i(merge_x, bot_y), Vector2i(merge_x, mid_y),
		]

	_carve_polyline(map_data, upper_pts)
	_carve_polyline(map_data, lower_pts)
	_set_spawn_and_base(map_data, spawns, Vector2i(w - 1, mid_y))
	return true


## 5. STEPPED_TERRACE: Medium horizontal stretches combined with diagonal staircase steps.
static func _build_stepped_terrace(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> bool:
	var flip_v: bool = (rng.randi() % 2 == 0)
	var cur_x: int = 0
	var cur_y: int = 1 if not flip_v else h - 2
	var dir_y: int = 1 if not flip_v else -1
	var pts: Array[Vector2i] = [Vector2i(cur_x, cur_y)]

	# Staircase descent/ascent + mid-map return terrace
	var step_w: int = rng.randi_range(3, 4)
	var step_h: int = 2
	while cur_x + step_w <= w - 4:
		cur_x += step_w
		pts.append(Vector2i(cur_x, cur_y))
		var next_y: int = cur_y + dir_y * step_h
		if next_y < 1 or next_y > h - 2:
			dir_y = -dir_y
			next_y = clampi(cur_y + dir_y * step_h, 1, h - 2)
		cur_y = next_y
		pts.append(Vector2i(cur_x, cur_y))

	# Add an eastern return terrace if height allows
	var end_y: int = h - 2 if cur_y < int(h / 2) else 1
	pts.append(Vector2i(w - 3, cur_y))
	pts.append(Vector2i(w - 3, end_y))
	pts.append(Vector2i(w - 1, end_y))

	_carve_polyline(map_data, pts)
	_set_spawn_and_base(map_data, [pts[0]], Vector2i(w - 1, end_y))
	return true


## Places Water along straightaways, Slopes on outer flanks, and Elevated/Energy Core inside islands.
static func _apply_contextual_terrain(rng: RandomNumberGenerator, map_data: MapData, w: int, h: int) -> void:
	var mid := Vector2(float(w) * 0.5, float(h) * 0.5)
	for y in range(1, h - 1):
		for x in range(2, w - 2):
			var c := Vector2i(x, y)
			var t: int = map_data.get_tile(c)
			if t == MapData.TileType.PATH:
				var is_h_straight: bool = map_data.is_walkable(c + Vector2i(-1, 0)) and map_data.is_walkable(c + Vector2i(1, 0))
				var is_v_straight: bool = map_data.is_walkable(c + Vector2i(0, -1)) and map_data.is_walkable(c + Vector2i(0, 1))
				var is_outer_flank: bool = (y <= 2 or y >= h - 3)
				if is_outer_flank and (is_h_straight or is_v_straight) and rng.randf() < 0.14:
					map_data.set_tile(c, MapData.TileType.SLOPE)
				elif (is_h_straight or is_v_straight) and rng.randf() < 0.10:
					map_data.set_tile(c, MapData.TileType.WATER)
			elif t == MapData.TileType.BUILDABLE:
				var adj_roads: int = 0
				for dir in MapParser.CARDINAL_DIRS:
					if map_data.is_walkable(c + dir):
						adj_roads += 1
				if adj_roads >= 3:
					if rng.randf() < 0.40:
						map_data.set_tile(c, MapData.TileType.ELEVATED)
					elif Vector2(c).distance_to(mid) <= 4.5 and rng.randf() < 0.50:
						map_data.set_tile(c, MapData.TileType.ENERGY_CORE)
				elif adj_roads >= 2:
					var roll := rng.randf()
					if roll < 0.15:
						map_data.set_tile(c, MapData.TileType.ELEVATED)
					elif roll < 0.22 and Vector2(c).distance_to(mid) <= 6.0:
						map_data.set_tile(c, MapData.TileType.ENERGY_CORE)
