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

class_name StatusEffect
extends RefCounted

## Represents a deterministic, fixed-step status effect attached to an Enemy or Tower.

enum Type {
	SLOW,
	FREEZE,
	SHATTERED_ARMOR,
	BURN,
	SHIELD_DISABLE,
	ARMOR_REDUCTION,
	PERMAFROST,
	SCANNER_WEAKPOINT,
	EMP_STUN,
}

var type: int = Type.SLOW
var duration: float = 0.0
var magnitude: float = 0.0
var source_tower_id: int = -1
var tick_timer: float = 0.0


func _init(
	p_type: int = Type.SLOW,
	p_duration: float = 0.0,
	p_magnitude: float = 0.0,
	p_source_id: int = -1
) -> void:
	type = p_type
	duration = p_duration
	magnitude = p_magnitude
	source_tower_id = p_source_id


func reset(p_type: int, p_duration: float, p_magnitude: float, p_source_id: int = -1) -> void:
	type = p_type
	duration = p_duration
	magnitude = p_magnitude
	source_tower_id = p_source_id
	tick_timer = 0.0
