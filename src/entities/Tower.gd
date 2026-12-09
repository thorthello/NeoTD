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

class_name Tower
extends RefCounted

## Represents a placed turret on the 16x16 grid.
## Supports Lv 1..5 irreversible upgrades, Lv 5B sidegrades, AI targeting chips,
## and terrain modifiers (Elevated Platform, Energy Core).

enum AIChip {
	DEFAULT,
	BREAKER,
	SHATTER,
	CLUSTER,
	NO_CHILL,
}

var id: int = 0
var class_id: int = TowerData.ClassId.VULCAN
var class_name_str: String = "Vulcan"
var level: int = 1
var is_sidegrade_5b: bool = false
var ai_chip: int = AIChip.DEFAULT

var cell: Vector2i = Vector2i.ZERO
var position: Vector2 = Vector2.ZERO
var on_elevated: bool = false
var on_energy_core: bool = false

var total_invested: int = 0
var total_damage_dealt: float = 0.0

var mod_damage_mult: float = 1.0
var mod_rof_mult: float = 1.0
var mod_range_mult: float = 1.0
var mod_armor_pen_add: float = 0.0
var mod_shield_dmg_mult: float = 1.0
var mod_armor_dmg_mult: float = 1.0

var cooldown_timer: float = 0.0
var emp_timer: float = 0.0
var frost_pulse_counter: int = 0
var aim_angle: float = 0.0
var recoil_timer: float = 0.0

## GPU Sprite2D nodes (null in headless mode).
var base_sprite: Sprite2D = null
var top_sprite: Sprite2D = null


func configure(p_id: int, p_class_id: int, p_cell: Vector2i, map_data: MapData) -> void:
	id = p_id
	class_id = p_class_id
	var def: Dictionary = TowerData.get_def(p_class_id)
	class_name_str = String(def["name"])
	level = 1
	is_sidegrade_5b = false
	ai_chip = AIChip.DEFAULT
	cell = p_cell
	position = map_data.cell_to_world_center(p_cell)

	var tile_type: int = map_data.get_tile(p_cell)
	on_elevated = (tile_type == MapData.TileType.ELEVATED)
	on_energy_core = (tile_type == MapData.TileType.ENERGY_CORE)

	total_invested = int(def["build_cost"])
	total_damage_dealt = 0.0
	mod_damage_mult = 1.0
	mod_rof_mult = 1.0
	mod_range_mult = 1.0
	mod_armor_pen_add = 0.0
	mod_shield_dmg_mult = 1.0
	mod_armor_dmg_mult = 1.0
	_apply_saved_loadout()
	cooldown_timer = 0.0
	emp_timer = 0.0
	frost_pulse_counter = 0
	aim_angle = 0.0
	recoil_timer = 0.0


func sync_visuals(atlas_regions: Dictionary) -> void:
	if base_sprite != null:
		var base_key: String = "turret_base_lv5b" if (level >= 5 and is_sidegrade_5b) else ("turret_base_lv%d" % clampi(level, 1, 5))
		if atlas_regions.has(base_key):
			base_sprite.texture = atlas_regions[base_key]
	if top_sprite != null:
		var top_key: String = ("tower_%d_lv5" % class_id) if level >= 5 else ("tower_%d" % class_id)
		if atlas_regions.has(top_key):
			top_sprite.texture = atlas_regions[top_key]


func get_damage() -> float:
	var def: Dictionary = TowerData.get_def(class_id)
	var base_dmg: float = float(def["damage"][level - 1])
	if on_energy_core:
		base_dmg *= 1.10
	return base_dmg * mod_damage_mult


func get_rof(target: Enemy = null, overdrive_active: bool = false) -> float:
	var def: Dictionary = TowerData.get_def(class_id)
	var rof: float = float(def["rof"][level - 1])
	# Vulcan Lv4+: +25% RoF against targets below 50% HP.
	if class_id == TowerData.ClassId.VULCAN and level >= 4 and target != null:
		if target.hp < target.max_hp * 0.5:
			rof *= 1.25
	if overdrive_active:
		rof *= 1.50
	return rof * mod_rof_mult


func get_range_px() -> float:
	var def: Dictionary = TowerData.get_def(class_id)
	var tiles: float = float(def["range"][level - 1])
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var sm := (ml as SceneTree).root.get_node_or_null("SaveManager")
		if sm != null and sm.has_method("get_range_multiplier"):
			tiles *= float(sm.call("get_range_multiplier"))
	if on_elevated:
		tiles *= 1.10
	tiles *= mod_range_mult
	return tiles * float(MapData.TILE_SIZE)


func _apply_saved_loadout() -> void:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return
	var sm := (ml as SceneTree).root.get_node_or_null("SaveManager")
	if sm == null:
		return
	var tk: String = class_id_to_key(class_id)
	if sm.has_method("get_tower_mod_summary"):
		var s: Dictionary = sm.call("get_tower_mod_summary", tk)
		mod_damage_mult = float(s.get("damage_mult", 1.0))
		mod_rof_mult = float(s.get("rof_mult", 1.0))
		mod_range_mult = float(s.get("range_mult", 1.0))
		mod_armor_pen_add = float(s.get("armor_pen_add", 0.0))
		mod_shield_dmg_mult = float(s.get("shield_dmg_mult", 1.0))
		mod_armor_dmg_mult = float(s.get("armor_dmg_mult", 1.0))
	if sm.has_method("get_tower_default_ai"):
		var ai_id: String = String(sm.call("get_tower_default_ai", tk))
		if ai_id == "default" or (sm.has_method("is_unlocked") and sm.call("is_unlocked", "unlocked_ai_chips", ai_id)):
			ai_chip = ai_id_to_enum(ai_id)


static func class_id_to_key(p_class_id: int) -> String:
	match p_class_id:
		TowerData.ClassId.VULCAN:
			return "vulcan"
		TowerData.ClassId.RAILGUN:
			return "railgun"
		TowerData.ClassId.MORTAR:
			return "mortar"
		TowerData.ClassId.FROST:
			return "frost"
		TowerData.ClassId.TESLA:
			return "tesla"
	return "vulcan"


static func ai_id_to_enum(ai_id: String) -> int:
	match ai_id:
		"breaker":
			return AIChip.BREAKER
		"shatter":
			return AIChip.SHATTER
		"cluster":
			return AIChip.CLUSTER
		"no_chill":
			return AIChip.NO_CHILL
	return AIChip.DEFAULT


func get_min_range_px() -> float:
	var def: Dictionary = TowerData.get_def(class_id)
	return float(def.get("min_range", 0.0)) * float(MapData.TILE_SIZE)


func get_upgrade_cost() -> int:
	return TowerData.get_upgrade_cost(class_id, level, on_energy_core)


func can_upgrade() -> bool:
	return level < 5


func select_target(enemies: Array[Enemy]) -> Enemy:
	var max_r_sq: float = get_range_px()
	max_r_sq *= max_r_sq
	var min_r_sq: float = get_min_range_px()
	min_r_sq *= min_r_sq

	var candidates: Array[Enemy] = []
	for e in enemies:
		if not e.active or e.hp <= 0.0:
			continue
		var d_sq: float = position.distance_squared_to(e.position)
		if d_sq <= max_r_sq and d_sq >= min_r_sq:
			if ai_chip == AIChip.NO_CHILL and e.is_slowed():
				continue
			candidates.append(e)

	if candidates.is_empty():
		return null

	var best: Enemy = candidates[0]
	var best_score: float = -INF

	for e in candidates:
		var score: float = e.distance_traveled
		match ai_chip:
			AIChip.BREAKER:
				score = (100000.0 if e.shield > 0.0 else 0.0) + e.shield + e.distance_traveled * 0.01
			AIChip.SHATTER:
				score = e.armor * 100000.0 + e.distance_traveled
			AIChip.CLUSTER:
				var neighbor_count: int = 0
				for other in candidates:
					if e.position.distance_squared_to(other.position) <= 24.0 * 24.0:
						neighbor_count += 1
				score = float(neighbor_count) * 1000.0 + e.distance_traveled
			_:
				score = e.distance_traveled
		if score > best_score:
			best_score = score
			best = e

	return best
