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
		"hp": 100.0,
		"speed": 1.4,
		"armor": 0.0,
		"shield": 0.0,
		"coin": 8,
		"color": Color(0.85, 0.72, 0.25),
		"radius": 4.0,
	},
	Archetype.SWARM: {
		"name": "Swarm",
		"hp": 35.0,
		"speed": 1.8,
		"armor": 0.0,
		"shield": 0.0,
		"coin": 3,
		"color": Color(0.95, 0.45, 0.22),
		"radius": 3.0,
	},
	Archetype.INCURSOR: {
		"name": "Incursor",
		"hp": 85.0,
		"speed": 2.5,
		"armor": 0.10,
		"shield": 0.0,
		"coin": 10,
		"color": Color(0.95, 0.25, 0.45),
		"radius": 4.0,
	},
	Archetype.HEAVY_LABOR: {
		"name": "HeavyLabor",
		"hp": 340.0,
		"speed": 0.85,
		"armor": 0.65,
		"shield": 0.0,
		"coin": 22,
		"color": Color(0.55, 0.62, 0.70),
		"radius": 6.0,
	},
	Archetype.AT_UNIT: {
		"name": "ATUnit",
		"hp": 160.0,
		"speed": 1.2,
		"armor": 0.15,
		"shield": 180.0,
		"coin": 18,
		"color": Color(0.45, 0.82, 0.98),
		"radius": 5.0,
	},
	Archetype.CORE_00_BOSS: {
		"name": "CORE-00",
		"hp": 18000.0,
		"speed": 0.55,
		"armor": 0.50,
		"shield": 4500.0,
		"coin": 500,
		"color": Color(0.92, 0.15, 0.28),
		"radius": 7.5,
	},
}


static func get_def(archetype: int) -> Dictionary:
	return DEFS.get(archetype, DEFS[Archetype.DRONE])


static func wave_hp_multiplier(wave_num: int) -> float:
	# Tiered +35% HP step-up every 10 waves (1.0x for W1-10, 1.35x for W11-20, 1.35^2 for W21+).
	var tier: int = int(floor(float(maxi(1, wave_num) - 1) / 10.0))
	return pow(1.35, float(tier))


static func scaled_coin_drop(base_coin: int, _wave_num: int) -> int:
	# Constant 1.0x kill bounty across all waves.
	return base_coin


static func wave_clear_bonus(wave_num: int) -> int:
	return 25 + 3 * maxi(1, wave_num)
