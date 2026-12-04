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

var data: Dictionary = {
	"save_version": SAVE_VERSION,
	"data_cores": 0,
	"unlocked_ai_chips": [],
	"unlocked_gadgets": [],
	"unlocked_sidegrades": [],
	"unlocked_mutators": [],
	"unlocked_themes": ["patrol_orange"],
	"equipped_gadget": "",
	"active_theme": "patrol_orange",
	"active_mutators": [],
	"completed_milestones": {},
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


func set_active_theme(theme_id: String) -> void:
	if is_unlocked("unlocked_themes", theme_id):
		data["active_theme"] = theme_id
		save_data()


func get_active_theme() -> String:
	return String(data.get("active_theme", "patrol_orange"))
