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

class_name Enemy
extends RefCounted

## Pooled mathematical Enemy unit. Zero physics nodes (no Area2D / RigidBody2D).
## Rendered procedurally by SimulationManager._draw() using 1990s mecha silhouettes.

var active: bool = false
var uid: int = 0
var archetype: int = EnemyData.Archetype.DRONE
var display_name: String = "Drone"

var max_hp: float = 100.0
var hp: float = 100.0
var base_speed_tiles: float = 1.4
var armor: float = 0.0
var max_shield: float = 0.0
var shield: float = 0.0
var shield_regen_timer: float = 0.0
var coin_reward: int = 8
var radius: float = 4.0
var body_color: Color = Color.WHITE

var position: Vector2 = Vector2.ZERO
var current_cell: Vector2i = Vector2i.ZERO
var target_cell: Vector2i = Vector2i.ZERO
var target_world: Vector2 = Vector2.ZERO
var branch_seed: int = 0
var distance_traveled: float = 0.0
var wave_spawned: int = 1
var reached_base: bool = false
var is_commander_unit: bool = false

## Boss CORE-00 state: triggers 1.2s EMP + spawns 4 Drones at 66% and 33% HP.
var boss_next_emp_threshold: float = 0.66

## Active StatusEffect instances.
var statuses: Array[StatusEffect] = []

## Visual idle bobbing phase (disabled at VisualThrottler Level 2).
var anim_phase: float = 0.0

## Pooled GPU Sprite2D node (null in headless mode).
var sprite: Sprite2D = null


func reset() -> void:
	active = false
	uid = 0
	hp = 0.0
	shield = 0.0
	shield_regen_timer = 0.0
	distance_traveled = 0.0
	reached_base = false
	is_commander_unit = false
	boss_next_emp_threshold = 0.66
	statuses.clear()
	anim_phase = 0.0
	if sprite != null:
		sprite.visible = false


func configure(
	p_uid: int,
	p_archetype: int,
	wave_num: int,
	spawn_cell: Vector2i,
	map_data: MapData,
	scale_boss: bool = false,
	difficulty: String = "Normal",
	p_is_commander: bool = false
) -> void:
	reset()
	active = true
	uid = p_uid
	archetype = p_archetype
	wave_spawned = wave_num
	branch_seed = p_uid
	is_commander_unit = p_is_commander

	var def: Dictionary = EnemyData.get_def(p_archetype)
	display_name = String(def["name"])
	var hp_mult: float = EnemyData.wave_hp_multiplier(wave_num, difficulty)
	if p_archetype == EnemyData.Archetype.CORE_00_BOSS:
		hp_mult = (1.0 + (hp_mult - 1.0) * 0.50) if scale_boss else 1.0

	max_hp = float(def["hp"]) * hp_mult
	if p_is_commander:
		max_hp *= 1.80
	hp = max_hp
	base_speed_tiles = float(def["speed"])
	armor = float(def["armor"])
	max_shield = float(def["shield"]) * (1.0 if p_archetype == EnemyData.Archetype.CORE_00_BOSS else hp_mult)
	if p_is_commander:
		max_shield *= 1.40
	shield = max_shield
	coin_reward = EnemyData.scaled_coin_drop(int(def["coin"]), wave_num) + (25 if p_is_commander else 0)
	radius = float(def["radius"]) + (1.5 if p_is_commander else 0.0)
	body_color = def["color"]

	current_cell = spawn_cell
	position = map_data.cell_to_world_center(spawn_cell)
	target_cell = map_data.get_next_hop(current_cell, branch_seed)
	target_world = map_data.cell_to_world_center(target_cell)


func apply_status(
	p_type: int,
	p_duration: float,
	p_magnitude: float,
	source_tower_id: int = -1
) -> void:
	for st in statuses:
		if st.type == p_type:
			if p_magnitude >= st.magnitude:
				st.magnitude = p_magnitude
				st.source_tower_id = source_tower_id
			st.duration = maxf(st.duration, p_duration)
			return
	statuses.append(StatusEffect.new(p_type, p_duration, p_magnitude, source_tower_id))


func has_status(p_type: int) -> bool:
	for st in statuses:
		if st.type == p_type and st.duration > 0.0:
			return true
	return false


func get_status_magnitude(p_type: int) -> float:
	var best: float = 0.0
	for st in statuses:
		if st.type == p_type and st.duration > 0.0:
			best = maxf(best, st.magnitude)
	return best


func is_slowed() -> bool:
	return has_status(StatusEffect.Type.SLOW) or has_status(StatusEffect.Type.PERMAFROST)


func get_effective_speed_px(map_data: MapData) -> float:
	if has_status(StatusEffect.Type.FREEZE) or has_status(StatusEffect.Type.EMP_STUN):
		return 0.0

	var speed_mult: float = 1.0
	var tile: int = map_data.get_tile(current_cell)
	if tile == MapData.TileType.WATER:
		speed_mult *= 0.70
	elif tile == MapData.TileType.SLOPE:
		speed_mult *= 1.40

	var slow_val: float = maxf(
		get_status_magnitude(StatusEffect.Type.SLOW),
		get_status_magnitude(StatusEffect.Type.PERMAFROST)
	)
	if slow_val > 0.0:
		# Water reduces Frost slow effectiveness by 25%.
		if tile == MapData.TileType.WATER:
			slow_val *= 0.75
		speed_mult *= maxf(0.15, 1.0 - slow_val)

	return base_speed_tiles * float(MapData.TILE_SIZE) * speed_mult
