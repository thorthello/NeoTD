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

extends Node

## Versioned JSON persistence for R&D Hangar (Data Core milestones, horizontal unlocks, themes).
## Zero external stat boosts.

const SAVE_PATH: String = "user://neotd_save.json"
const SAVE_VERSION: int = 1
const MAX_RANGE_BOOST_TIER: int = 5

var data: Dictionary = {
	"save_version": SAVE_VERSION,
	"data_cores": 0,
	"unlocked_ai_chips": [],
	"unlocked_gadgets": [],
	"unlocked_sidegrades": [],
	"unlocked_mutators": [],
	"unlocked_abilities": [],
	"unlocked_themes": ["patrol_orange"],
	"equipped_gadget": "",
	"active_theme": "patrol_orange",
	"active_mutators": [],
	"completed_milestones": {},
	"range_boost_tier": 0,
	"dc_spent_total": 0,
}


func _ready() -> void:
	load_save()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		save_data()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY and int(parsed.get("save_version", 0)) == SAVE_VERSION:
		for k in data.keys():
			if parsed.has(k):
				data[k] = parsed[k]


func save_data() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func get_data_cores() -> int:
	return int(data.get("data_cores", 0))


func add_data_cores(amount: int) -> void:
	if amount <= 0:
		return
	data["data_cores"] = get_data_cores() + amount
	save_data()


func award_milestone(milestone_key: String, dc_reward: int) -> bool:
	var milestones: Dictionary = data.get("completed_milestones", {})
	if milestones.has(milestone_key):
		return false
	milestones[milestone_key] = true
	data["completed_milestones"] = milestones
	data["data_cores"] = get_data_cores() + dc_reward
	save_data()
	return true


func is_unlocked(category: String, item_id: String) -> bool:
	var arr: Array = data.get(category, [])
	return arr.has(item_id)


func purchase_unlock(category: String, item_id: String, cost_dc: int) -> bool:
	if is_unlocked(category, item_id):
		return true
	if get_data_cores() < cost_dc:
		return false
	data["data_cores"] = get_data_cores() - cost_dc
	data["dc_spent_total"] = int(data.get("dc_spent_total", 0)) + cost_dc
	var arr: Array = data.get(category, [])
	arr.append(item_id)
	data[category] = arr
	save_data()
	return true


func set_equipped_gadget(gadget_id: String) -> void:
	data["equipped_gadget"] = gadget_id
	save_data()


func get_equipped_gadget() -> String:
	return String(data.get("equipped_gadget", ""))


func get_range_boost_tier() -> int:
	return clampi(int(data.get("range_boost_tier", 0)), 0, MAX_RANGE_BOOST_TIER)


func get_range_multiplier() -> float:
	return 1.0 + 0.05 * float(get_range_boost_tier())


func purchase_range_tier(cost_dc: int) -> bool:
	var tier: int = get_range_boost_tier()
	if tier >= MAX_RANGE_BOOST_TIER or get_data_cores() < cost_dc:
		return false
	data["data_cores"] = get_data_cores() - cost_dc
	data["dc_spent_total"] = int(data.get("dc_spent_total", 0)) + cost_dc
	data["range_boost_tier"] = tier + 1
	save_data()
	return true


func calculate_hangar_refund(hangar_defs: Dictionary) -> int:
	var tracked: int = int(data.get("dc_spent_total", 0))
	if tracked > 0:
		return tracked
	var total: int = 0
	var cat_map := {
		"unlocked_ai_chips": "ai_chips",
		"unlocked_gadgets": "gadgets",
		"unlocked_sidegrades": "sidegrades",
		"unlocked_mutators": "mutators",
		"unlocked_abilities": "abilities",
	}
	for save_cat in cat_map.keys():
		var def_key: String = cat_map[save_cat]
		for item in hangar_defs.get(def_key, []):
			if is_unlocked(save_cat, String(item.get("id", ""))):
				total += int(item.get("cost_dc", 0))
	var tier: int = get_range_boost_tier()
	var range_defs: Array = hangar_defs.get("range_upgrades", [])
	for i in range(mini(tier, range_defs.size())):
		total += int(range_defs[i].get("cost_dc", 0))
	return total


func has_any_hangar_unlocks() -> bool:
	if get_range_boost_tier() > 0:
		return true
	for k in ["unlocked_ai_chips", "unlocked_gadgets", "unlocked_sidegrades", "unlocked_mutators", "unlocked_abilities"]:
		if not (data.get(k, []) as Array).is_empty():
			return true
	return false


func reset_hangar_unlocks(hangar_defs: Dictionary) -> int:
	if not has_any_hangar_unlocks():
		return 0
	var refund: int = calculate_hangar_refund(hangar_defs)
	data["data_cores"] = get_data_cores() + refund
	data["dc_spent_total"] = 0
	data["range_boost_tier"] = 0
	data["unlocked_ai_chips"] = []
	data["unlocked_gadgets"] = []
	data["unlocked_sidegrades"] = []
	data["unlocked_mutators"] = []
	data["unlocked_abilities"] = []
	data["equipped_gadget"] = ""
	data["active_mutators"] = []
	save_data()
	return refund


func set_active_theme(theme_id: String) -> void:
	if is_unlocked("unlocked_themes", theme_id):
		data["active_theme"] = theme_id
		save_data()


func get_active_theme() -> String:
	return String(data.get("active_theme", "patrol_orange"))
