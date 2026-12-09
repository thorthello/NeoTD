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

class_name Projectile
extends RefCounted

## Pooled mathematical projectile (Vulcan bullet, Railgun slug/beam, Mortar shell).
## Zero physics nodes; collision is resolved via deterministic distance checks.

enum Kind {
	BULLET,
	MORTAR_SHELL,
	FLAK_SHRAPNEL,
}

var active: bool = false
var kind: int = Kind.BULLET
var source_tower_id: int = -1
var source_class: String = "Vulcan"
var damage: float = 0.0
var damage_type: int = CombatResolver.DamageType.PHYSICAL
var armor_ignore: float = 0.0
var shield_dmg_mult: float = 1.0
var armor_dmg_mult: float = 1.0
var aoe_radius_px: float = 0.0
var leave_napalm: bool = false

var position: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var target_enemy: Enemy = null
var speed_px: float = 240.0
var flight_progress: float = 0.0
var start_pos: Vector2 = Vector2.ZERO
var arc_height: float = 18.0

## Pooled GPU Sprite2D node (null in headless mode).
var sprite: Sprite2D = null


func reset() -> void:
	active = false
	source_tower_id = -1
	damage = 0.0
	armor_ignore = 0.0
	shield_dmg_mult = 1.0
	armor_dmg_mult = 1.0
	aoe_radius_px = 0.0
	leave_napalm = false
	target_enemy = null
	flight_progress = 0.0
	if sprite != null:
		sprite.visible = false
