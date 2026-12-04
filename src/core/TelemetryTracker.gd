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

class_name TelemetryTracker
extends RefCounted

## Aggregates match combat telemetry for the COMBAT DEBRIEFING terminal report.

var coins_starting: int = 250
var coins_earned_kills: int = 0
var coins_earned_wave_clear: int = 0
var coins_earned_early_wave: int = 0
var coins_earned_scrap: int = 0
var coins_spent_build: int = 0
var coins_spent_upgrade: int = 0

var victory: bool = false
var waves_cleared: int = 0
var total_waves: int = 15
var defeat_cause_enemy: String = "NONE"
var defeat_cause_wave: int = 0
var defeat_cause_hp: float = 0.0

var total_hp_damage: float = 0.0
var total_shield_damage: float = 0.0
var total_armor_mitigated: float = 0.0

## tower_id -> { "class": String, "level": int, "damage": float, "invested": int }
var tower_stats: Dictionary = {}

## tower_class -> float
var damage_by_class: Dictionary = {
	"Vulcan": 0.0,
	"Railgun": 0.0,
	"Mortar": 0.0,
	"Frost": 0.0,
	"Tesla": 0.0,
}


func reset(starting_coins: int, p_total_waves: int) -> void:
	coins_starting = starting_coins
	coins_earned_kills = 0
	coins_earned_wave_clear = 0
	coins_earned_early_wave = 0
	coins_earned_scrap = 0
	coins_spent_build = 0
	coins_spent_upgrade = 0
	victory = false
	waves_cleared = 0
	total_waves = p_total_waves
	defeat_cause_enemy = "NONE"
	defeat_cause_wave = 0
	defeat_cause_hp = 0.0
	total_hp_damage = 0.0
	total_shield_damage = 0.0
	total_armor_mitigated = 0.0
	tower_stats.clear()
	for k in damage_by_class.keys():
		damage_by_class[k] = 0.0


func register_tower(tower_id: int, tower_class: String, cost: int) -> void:
	tower_stats[tower_id] = {
		"class": tower_class,
		"level": 1,
		"damage": 0.0,
		"invested": cost,
	}
	coins_spent_build += cost


func record_upgrade(tower_id: int, new_level: int, cost: int) -> void:
	if tower_stats.has(tower_id):
		tower_stats[tower_id]["level"] = new_level
		tower_stats[tower_id]["invested"] = int(tower_stats[tower_id]["invested"]) + cost
	coins_spent_upgrade += cost


func record_damage(
	tower_id: int,
	tower_class: String,
	hp_dmg: float,
	shield_dmg: float,
	mitigated_dmg: float
) -> void:
	var effective: float = hp_dmg + shield_dmg
	total_hp_damage += hp_dmg
	total_shield_damage += shield_dmg
	total_armor_mitigated += mitigated_dmg

	if tower_stats.has(tower_id):
		tower_stats[tower_id]["damage"] = float(tower_stats[tower_id]["damage"]) + effective
	if damage_by_class.has(tower_class):
		damage_by_class[tower_class] = float(damage_by_class[tower_class]) + effective


func record_breach(enemy_name: String, wave_num: int, remaining_hp: float) -> void:
	if defeat_cause_enemy == "NONE":
		defeat_cause_enemy = enemy_name
		defeat_cause_wave = wave_num
		defeat_cause_hp = remaining_hp


func build_debrief_report() -> Dictionary:
	var mvp_id: int = -1
	var mvp_class: String = "N/A"
	var mvp_level: int = 1
	var mvp_dmg: float = -1.0

	var roi_id: int = -1
	var roi_class: String = "N/A"
	var best_roi: float = -1.0

	for tid in tower_stats.keys():
		var entry: Dictionary = tower_stats[tid]
		var dmg: float = float(entry["damage"])
		var inv: int = maxi(1, int(entry["invested"]))
		var roi: float = dmg / float(inv)
		if dmg > mvp_dmg:
			mvp_dmg = dmg
			mvp_id = tid
			mvp_class = String(entry["class"])
			mvp_level = int(entry.get("level", 1))
		if roi > best_roi:
			best_roi = roi
			roi_id = tid
			roi_class = String(entry["class"])

	var total_effective: float = total_hp_damage + total_shield_damage
	var total_raw: float = total_effective + total_armor_mitigated
	var efficiency_ratio: float = 1.0 if total_raw <= 0.0 else (total_effective / total_raw)

	return {
		"victory": victory,
		"waves_cleared": waves_cleared,
		"total_waves": total_waves,
		"coins_total_earned": coins_starting + coins_earned_kills + coins_earned_wave_clear + coins_earned_early_wave + coins_earned_scrap,
		"coins_kills": coins_earned_kills,
		"coins_wave_clear": coins_earned_wave_clear,
		"coins_early_bonus": coins_earned_early_wave,
		"coins_scrap": coins_earned_scrap,
		"coins_spent_build": coins_spent_build,
		"coins_spent_upgrade": coins_spent_upgrade,
		"defeat_enemy": defeat_cause_enemy,
		"defeat_wave": defeat_cause_wave,
		"defeat_hp": defeat_cause_hp,
		"mvp_id": mvp_id,
		"mvp_class": mvp_class,
		"mvp_level": mvp_level,
		"mvp_damage": maxf(0.0, mvp_dmg),
		"roi_id": roi_id,
		"roi_class": roi_class,
		"best_roi": maxf(0.0, best_roi),
		"damage_by_class": damage_by_class.duplicate(),
		"total_effective_damage": total_effective,
		"total_shield_absorbed": total_shield_damage,
		"total_armor_mitigated": total_armor_mitigated,
		"efficiency_ratio": efficiency_ratio,
	}
