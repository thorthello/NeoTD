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
const MAX_TOWER_MOD_SLOTS: int = 4
const TOWER_CLASS_KEYS: Array[String] = ["vulcan", "railgun", "mortar", "frost", "tesla"]

var data: Dictionary = {
	"save_version": SAVE_VERSION,
	"data_cores": 0,
	"unlocked_ai_chips": [],
	"unlocked_gadgets": [],
	"unlocked_sidegrades": [],
	"unlocked_mutators": [],
	"unlocked_abilities": [],
	"unlocked_themes": ["patrol_orange"],
	"owned_mods": {},
	"tower_loadouts": {
		"vulcan": ["", "", "", ""],
		"railgun": ["", "", "", ""],
		"mortar": ["", "", "", ""],
		"frost": ["", "", "", ""],
		"tesla": ["", "", "", ""],
	},
	"tower_default_ai": {
		"vulcan": "default",
		"railgun": "default",
		"mortar": "default",
		"frost": "default",
		"tesla": "default",
	},
	"equipped_gadget": "",
	"active_theme": "patrol_orange",
	"active_mutators": [],
	"completed_milestones": {},
	"range_boost_tier": 0,
	"dc_spent_total": 0,
}


var _cached_mod_defs: Array = []


func _ready() -> void:
	load_save()
	_load_mod_defs()


func _load_mod_defs() -> void:
	if not _cached_mod_defs.is_empty():
		return
	var file := FileAccess.open("res://data/game_defs.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_cached_mod_defs = (parsed as Dictionary).get("hangar", {}).get("turret_mods", [])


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
	_ensure_mod_structures()


func _ensure_mod_structures() -> void:
	if typeof(data.get("owned_mods")) != TYPE_DICTIONARY:
		data["owned_mods"] = {}
	if typeof(data.get("tower_loadouts")) != TYPE_DICTIONARY:
		data["tower_loadouts"] = {}
	var loadouts: Dictionary = data["tower_loadouts"]
	for tk in TOWER_CLASS_KEYS:
		var arr: Variant = loadouts.get(tk, [])
		var clean: Array = []
		if typeof(arr) == TYPE_ARRAY:
			for i in range(mini((arr as Array).size(), MAX_TOWER_MOD_SLOTS)):
				clean.append(String((arr as Array)[i]))
		while clean.size() < MAX_TOWER_MOD_SLOTS:
			clean.append("")
		loadouts[tk] = clean
	if typeof(data.get("tower_default_ai")) != TYPE_DICTIONARY:
		data["tower_default_ai"] = {}
	var ai_map: Dictionary = data["tower_default_ai"]
	for tk in TOWER_CLASS_KEYS:
		if not ai_map.has(tk):
			ai_map[tk] = "default"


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
	var owned_m: Dictionary = data.get("owned_mods", {})
	for m in hangar_defs.get("turret_mods", []):
		var m_id: String = String(m.get("id", ""))
		total += int(owned_m.get(m_id, 0)) * int(m.get("cost_dc", 0))
	return total


func has_any_hangar_unlocks() -> bool:
	if get_range_boost_tier() > 0:
		return true
	for k in ["unlocked_ai_chips", "unlocked_gadgets", "unlocked_sidegrades", "unlocked_mutators", "unlocked_abilities"]:
		if not (data.get(k, []) as Array).is_empty():
			return true
	var owned_m: Dictionary = data.get("owned_mods", {})
	for v in owned_m.values():
		if int(v) > 0:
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
	data["owned_mods"] = {}
	data["tower_loadouts"] = {}
	data["tower_default_ai"] = {}
	_ensure_mod_structures()
	data["equipped_gadget"] = ""
	data["active_mutators"] = []
	save_data()
	return refund


func get_mod_owned_count(mod_id: String) -> int:
	var owned: Dictionary = data.get("owned_mods", {})
	return maxi(0, int(owned.get(mod_id, 0)))


func get_mod_equipped_count(mod_id: String) -> int:
	var count: int = 0
	var loadouts: Dictionary = data.get("tower_loadouts", {})
	for tk in TOWER_CLASS_KEYS:
		var slots: Array = loadouts.get(tk, [])
		for s in slots:
			if String(s) == mod_id:
				count += 1
	return count


func get_mod_available_count(mod_id: String) -> int:
	return maxi(0, get_mod_owned_count(mod_id) - get_mod_equipped_count(mod_id))


func purchase_mod(mod_id: String, cost_dc: int) -> bool:
	if get_data_cores() < cost_dc:
		return false
	data["data_cores"] = get_data_cores() - cost_dc
	data["dc_spent_total"] = int(data.get("dc_spent_total", 0)) + cost_dc
	var owned: Dictionary = data.get("owned_mods", {})
	owned[mod_id] = maxi(0, int(owned.get(mod_id, 0))) + 1
	data["owned_mods"] = owned
	save_data()
	return true


func get_tower_loadout(tower_key: String) -> Array:
	_ensure_mod_structures()
	return (data["tower_loadouts"].get(tower_key, ["", "", "", ""]) as Array).duplicate()


func set_tower_slot_mod(tower_key: String, slot_idx: int, mod_id: String) -> bool:
	_ensure_mod_structures()
	if slot_idx < 0 or slot_idx >= MAX_TOWER_MOD_SLOTS:
		return false
	var loadouts: Dictionary = data["tower_loadouts"]
	if not loadouts.has(tower_key):
		return false
	var slots: Array = loadouts[tower_key]
	var prev_id: String = String(slots[slot_idx])
	if prev_id == mod_id:
		return true
	if not mod_id.is_empty() and get_mod_available_count(mod_id) <= 0:
		return false
	slots[slot_idx] = mod_id
	loadouts[tower_key] = slots
	data["tower_loadouts"] = loadouts
	save_data()
	return true


func get_tower_default_ai(tower_key: String) -> String:
	_ensure_mod_structures()
	return String(data["tower_default_ai"].get(tower_key, "default"))


func set_tower_default_ai(tower_key: String, ai_id: String) -> void:
	_ensure_mod_structures()
	if not data["tower_default_ai"].has(tower_key):
		return
	data["tower_default_ai"][tower_key] = ai_id
	save_data()


func get_tower_mod_summary(tower_key: String, mod_defs: Array = []) -> Dictionary:
	if mod_defs.is_empty():
		_load_mod_defs()
		mod_defs = _cached_mod_defs
	var dmg_pct: float = 0.0
	var rof_pct: float = 0.0
	var rng_pct: float = 0.0
	var armor_pen_add: float = 0.0
	var shield_dmg_pct: float = 0.0
	var armor_dmg_pct: float = 0.0

	var mod_by_id: Dictionary = {}
	for m in mod_defs:
		mod_by_id[String(m.get("id", ""))] = m

	var slots: Array = get_tower_loadout(tower_key)
	for s in slots:
		var mid: String = String(s)
		if mid.is_empty() or not mod_by_id.has(mid):
			continue
		var mods: Dictionary = mod_by_id[mid].get("modifiers", {})
		dmg_pct += float(mods.get("damage_pct", 0.0))
		rof_pct += float(mods.get("rof_pct", 0.0))
		rng_pct += float(mods.get("range_pct", 0.0))
		armor_pen_add += float(mods.get("armor_pen_add", 0.0))
		shield_dmg_pct += float(mods.get("shield_dmg_pct", 0.0))
		armor_dmg_pct += float(mods.get("armor_dmg_pct", 0.0))

	return {
		"damage_mult": maxf(0.25, 1.0 + dmg_pct),
		"rof_mult": maxf(0.25, 1.0 + rof_pct),
		"range_mult": maxf(0.25, 1.0 + rng_pct),
		"armor_pen_add": clampf(armor_pen_add, 0.0, 0.90),
		"shield_dmg_mult": maxf(0.25, 1.0 + shield_dmg_pct),
		"armor_dmg_mult": maxf(0.25, 1.0 + armor_dmg_pct),
	}


func set_active_theme(theme_id: String) -> void:
	if is_unlocked("unlocked_themes", theme_id):
		data["active_theme"] = theme_id
		save_data()


func get_active_theme() -> String:
	return String(data.get("active_theme", "patrol_orange"))


const BACKUP_HMAC_KEY: String = "NeoTD-MAGI-1998-AGPLv3-BackupKey"


func _compute_backup_hmac(payload: String) -> String:
	var ctx := HMACContext.new()
	var err: Error = ctx.start(HashingContext.HASH_SHA256, BACKUP_HMAC_KEY.to_utf8_buffer())
	if err != OK:
		return ""
	ctx.update(payload.to_utf8_buffer())
	return ctx.finish().hex_encode()


func export_backup_json() -> String:
	var raw_json: String = JSON.stringify(data)
	var b64: String = Marshalls.utf8_to_base64(raw_json)
	var wrapper := {
		"v": SAVE_VERSION,
		"payload": b64,
		"sig": _compute_backup_hmac(b64),
	}
	return JSON.stringify(wrapper, "\t")


func parse_backup_json(raw_text: String) -> Dictionary:
	var outer_parsed: Variant = JSON.parse_string(raw_text.strip_edges())
	if typeof(outer_parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Invalid JSON format."}
	var outer: Dictionary = outer_parsed
	if int(outer.get("v", 0)) != SAVE_VERSION or not outer.has("payload") or not outer.has("sig"):
		return {"ok": false, "error": "Unsupported or unsigned backup file."}
	var b64: String = String(outer.get("payload", ""))
	var sig: String = String(outer.get("sig", ""))
	if b64.is_empty() or sig.is_empty() or _compute_backup_hmac(b64) != sig:
		return {"ok": false, "error": "Invalid or tampered backup signature."}

	var inner_text: String = Marshalls.base64_to_utf8(b64)
	var parsed: Variant = JSON.parse_string(inner_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Corrupted backup payload."}
	var d: Dictionary = parsed
	if int(d.get("save_version", 0)) != SAVE_VERSION:
		return {"ok": false, "error": "Incompatible save version."}
	if not d.has("data_cores") or int(d.get("data_cores", -1)) < 0 or int(d.get("dc_spent_total", 0)) < 0:
		return {"ok": false, "error": "Missing or invalid Data Cores field."}

	# Sanity check: equipped mods cannot exceed owned_mods
	var owned_m: Dictionary = d.get("owned_mods", {}) if typeof(d.get("owned_mods")) == TYPE_DICTIONARY else {}
	var loadouts: Dictionary = d.get("tower_loadouts", {}) if typeof(d.get("tower_loadouts")) == TYPE_DICTIONARY else {}
	var eq_counts: Dictionary = {}
	for tk in TOWER_CLASS_KEYS:
		var slots: Variant = loadouts.get(tk, [])
		if typeof(slots) == TYPE_ARRAY:
			for s in (slots as Array):
				var mid: String = String(s)
				if not mid.is_empty():
					eq_counts[mid] = int(eq_counts.get(mid, 0)) + 1
	for mid in eq_counts.keys():
		if int(eq_counts[mid]) > int(owned_m.get(mid, 0)):
			return {"ok": false, "error": "Inconsistent mod loadout counts."}

	var dc: int = int(d.get("data_cores", 0))
	var milestones: int = (d.get("completed_milestones", {}) as Dictionary).size() if typeof(d.get("completed_milestones")) == TYPE_DICTIONARY else 0
	return {
		"ok": true,
		"data": d,
		"summary": "%d DC, %d Milestones" % [dc, milestones],
	}


func apply_imported_data(imported: Dictionary) -> void:
	for k in data.keys():
		if imported.has(k):
			data[k] = imported[k]
	_ensure_mod_structures()
	save_data()
