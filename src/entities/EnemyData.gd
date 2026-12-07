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

class_name EnemyData
extends RefCounted

## Enemy archetype base stats (Wave 1) and deterministic wave scaling formulas.

enum Archetype {
	DRONE,
	SWARM,
	INCURSOR,
	HEAVY_LABOR,
	AT_UNIT,
	CORE_00_BOSS,
}

const DEFS: Dictionary = {
	Archetype.DRONE: {
		"name": "Drone",
		"hp": 115.0,
		"speed": 1.4,
		"armor": 0.0,
		"shield": 0.0,
		"coin": 6,
		"color": Color(0.85, 0.72, 0.25),
		"radius": 4.0,
	},
	Archetype.SWARM: {
		"name": "Swarm",
		"hp": 42.0,
		"speed": 1.8,
		"armor": 0.0,
		"shield": 0.0,
		"coin": 3,
		"color": Color(0.95, 0.45, 0.22),
		"radius": 3.0,
	},
	Archetype.INCURSOR: {
		"name": "Incursor",
		"hp": 95.0,
		"speed": 2.5,
		"armor": 0.10,
		"shield": 0.0,
		"coin": 8,
		"color": Color(0.95, 0.25, 0.45),
		"radius": 4.0,
	},
	Archetype.HEAVY_LABOR: {
		"name": "HeavyLabor",
		"hp": 360.0,
		"speed": 0.85,
		"armor": 0.55,
		"shield": 0.0,
		"coin": 16,
		"color": Color(0.55, 0.62, 0.70),
		"radius": 6.0,
	},
	Archetype.AT_UNIT: {
		"name": "ATUnit",
		"hp": 180.0,
		"speed": 1.2,
		"armor": 0.15,
		"shield": 200.0,
		"coin": 14,
		"color": Color(0.45, 0.82, 0.98),
		"radius": 5.0,
	},
	Archetype.CORE_00_BOSS: {
		"name": "CORE-00",
		"hp": 18000.0,
		"speed": 0.55,
		"armor": 0.50,
		"shield": 4500.0,
		"coin": 350,
		"color": Color(0.92, 0.15, 0.28),
		"radius": 7.5,
	},
}


static func get_def(archetype: int) -> Dictionary:
	return DEFS.get(archetype, DEFS[Archetype.DRONE])


static func wave_hp_multiplier(wave_num: int, difficulty: String = "Normal") -> float:
	# Infinitode 2-inspired exponential scaling calibrated per difficulty: R^(wave - 1).
	var w_idx: int = maxi(1, wave_num) - 1
	var rate: float = 1.055
	match difficulty:
		"Easy":
			rate = 1.045
		"Hard":
			rate = 1.065
		"Infinite":
			rate = 1.060
		_:
			rate = 1.055
	return pow(rate, float(w_idx))


static func scaled_coin_drop(base_coin: int, _wave_num: int) -> int:
	# Constant 1.0x kill bounty across all waves.
	return base_coin


static func wave_clear_bonus(wave_num: int) -> int:
	return 15 + maxi(1, wave_num)
