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

class_name CombatResolver
extends RefCounted

## Pure mathematical combat damage pipeline for NeoTD.
## Handles Armor mitigation, Energy Shields, Tesla shield-bypass, and StatusEffect multipliers.

enum DamageType {
	PHYSICAL,
	EXPLOSIVE,
	CRYO,
	TESLA,
	TRUE_BURN,
}

class HitResult extends RefCounted:
	var hp_damage: float = 0.0
	var shield_damage: float = 0.0
	var mitigated_damage: float = 0.0
	var killed: bool = false


static func resolve_hit(
	enemy: Variant,
	base_damage: float,
	damage_type: int,
	armor_ignore_ratio: float = 0.0,
	on_water_tile: bool = false,
	shield_dmg_mult: float = 1.0,
	armor_dmg_mult: float = 1.0
) -> HitResult:
	var result := HitResult.new()
	if enemy == null or not enemy.active or base_damage <= 0.0:
		return result

	var working_damage: float = base_damage

	# Terrain modifier: Water amplifies Tesla damage by +25%.
	if damage_type == DamageType.TESLA and on_water_tile:
		working_damage *= 1.25

	# Apply Shattered Armor (+25% damage taken) and Structural Scanner (+15% weakpoint).
	var incoming_mult: float = 1.0
	if enemy.has_status(StatusEffect.Type.SHATTERED_ARMOR):
		incoming_mult += 0.25
	if enemy.has_status(StatusEffect.Type.SCANNER_WEAKPOINT):
		incoming_mult += 0.15
	working_damage *= incoming_mult

	# Energy Shields absorb 100% of Physical/Explosive/Cryo damage; Tesla & Burn bypass shields.
	var bypasses_shield: bool = (
		damage_type == DamageType.TESLA or damage_type == DamageType.TRUE_BURN
	)
	if not bypasses_shield and enemy.shield > 0.0:
		var effective_shield_dmg: float = working_damage * maxf(0.25, shield_dmg_mult)
		var absorbed: float = minf(enemy.shield, effective_shield_dmg)
		enemy.shield -= absorbed
		enemy.shield_regen_timer = 4.0
		result.shield_damage = absorbed
		working_damage -= absorbed / maxf(0.25, shield_dmg_mult)
		if working_damage <= 0.001:
			return result

	# Reset shield regeneration timer on any hit.
	enemy.shield_regen_timer = 4.0

	# Armor mitigation applies to Physical/Explosive (and Cryo); Tesla/Burn ignore armor.
	var final_hp_damage: float = working_damage
	if damage_type == DamageType.PHYSICAL or damage_type == DamageType.EXPLOSIVE:
		var base_armor: float = enemy.armor
		if enemy.has_status(StatusEffect.Type.ARMOR_REDUCTION):
			base_armor = maxf(0.0, base_armor - enemy.get_status_magnitude(StatusEffect.Type.ARMOR_REDUCTION))
		var effective_armor: float = clampf(base_armor * (1.0 - armor_ignore_ratio), 0.0, 0.95)
		var post_armor: float = maxf(working_damage * (1.0 - effective_armor), working_damage * 0.15)
		if base_armor > 0.0:
			post_armor *= maxf(0.25, armor_dmg_mult)
		result.mitigated_damage = maxf(0.0, working_damage - post_armor)
		final_hp_damage = post_armor

	var applied_hp: float = minf(enemy.hp, final_hp_damage)
	enemy.hp -= final_hp_damage
	result.hp_damage = applied_hp
	if enemy.hp <= 0.0:
		enemy.hp = 0.0
		result.killed = true

	return result
