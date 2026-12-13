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

class_name TowerData
extends RefCounted

## Static definitions for all 5 NeoTD base turrets (Lv 1..5) and Lv 5B sidegrades.

enum ClassId {
	VULCAN,
	RAILGUN,
	MORTAR,
	FROST,
	TESLA,
}

const CLASS_NAMES: Dictionary = {
	ClassId.VULCAN: "Vulcan",
	ClassId.RAILGUN: "Railgun",
	ClassId.MORTAR: "Mortar",
	ClassId.FROST: "Frost",
	ClassId.TESLA: "Tesla",
}

const DEFS: Dictionary = {
	ClassId.VULCAN: {
		"name": "Vulcan",
		"role": "HIGH-ROF GATLING",
		"build_cost": 75,
		"upgrade_costs": [55, 95, 150, 240],
		"damage": [9.0, 16.0, 26.0, 38.0, 54.0],
		"rof": [3.0, 3.3, 3.6, 4.0, 4.5],
		"range": [1.92, 2.04, 2.16, 2.32, 2.44],
		"min_range": 0.0,
		"led_color": Color(0.22, 0.95, 0.42),
		"has_led": true,
		"sidegrade_id": "vulcan_flak",
		"sidegrade_name": "Vulcan Flak",
	},
	ClassId.RAILGUN: {
		"name": "Railgun",
		"role": "ARMOR-PIERCING RAIL",
		"build_cost": 165,
		"upgrade_costs": [125, 205, 320, 480],
		"damage": [60.0, 105.0, 172.0, 262.0, 385.0],
		"rof": [0.50, 0.55, 0.60, 0.68, 0.75],
		"range": [3.20, 3.40, 3.64, 3.92, 4.16],
		"min_range": 0.0,
		"led_color": Color(0.28, 0.66, 1.0),
		"has_led": true,
		"sidegrade_id": "railgun_seismic",
		"sidegrade_name": "Railgun Seismic",
	},
	ClassId.MORTAR: {
		"name": "Mortar",
		"role": "SIEGE ARTILLERY",
		"build_cost": 145,
		"upgrade_costs": [110, 180, 280, 420],
		"damage": [26.0, 48.0, 78.0, 120.0, 176.0],
		"rof": [0.80, 0.87, 0.94, 1.02, 1.10],
		"range": [2.88, 3.00, 3.20, 3.32, 3.52],
		"min_range": 1.0,
		"led_color": Color(1.0, 0.28, 0.28),
		"has_led": true,
		"sidegrade_id": "",
		"sidegrade_name": "",
	},
	ClassId.FROST: {
		"name": "Frost",
		"role": "CRYO EMITTER",
		"build_cost": 100,
		"upgrade_costs": [75, 125, 195, 300],
		"damage": [3.0, 5.0, 9.0, 13.0, 18.0],
		"slow": [0.25, 0.30, 0.35, 0.40, 0.45],
		"rof": [1.50, 1.62, 1.75, 1.88, 2.00],
		"range": [1.80, 1.88, 2.00, 2.12, 2.24],
		"min_range": 0.0,
		"led_color": Color(0.95, 0.98, 1.0),
		"has_led": true,
		"sidegrade_id": "frost_permafrost",
		"sidegrade_name": "Frost Permafrost",
	},
	ClassId.TESLA: {
		"name": "Tesla",
		"role": "ARC COIL (ANTI-SHIELD)",
		"build_cost": 175,
		"upgrade_costs": [130, 220, 340, 510],
		"damage": [17.0, 30.0, 50.0, 75.0, 108.0],
		"chains": [2, 2, 3, 3, 4],
		"rof": [1.20, 1.30, 1.40, 1.50, 1.60],
		"range": [1.68, 1.80, 1.92, 2.04, 2.16],
		"min_range": 0.0,
		"led_color": Color.TRANSPARENT,
		"has_led": false,
		"sidegrade_id": "",
		"sidegrade_name": "",
	},
}


static func get_def(class_id: int) -> Dictionary:
	return DEFS.get(class_id, DEFS[ClassId.VULCAN])


static func get_upgrade_cost(class_id: int, current_level: int, on_energy_core: bool = false) -> int:
	if current_level < 1 or current_level >= 5:
		return 0
	var def: Dictionary = get_def(class_id)
	var base_cost: int = int(def["upgrade_costs"][current_level - 1])
	# Luxury Level 5 flagship upgrade: 2.0x cost for Lv.4 -> Lv.5 (including Lv.5B sidegrades).
	if current_level == 4:
		base_cost *= 2
	# Energy Core terrain modifier: +25% Lv 4-5 upgrade cost.
	if on_energy_core and current_level >= 3:
		return int(round(float(base_cost) * 1.25))
	return base_cost
