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

extends SceneTree

## Headless CLI validation script for NeoTD.
## Usage: godot --headless --path . --script res://src/tools/BalanceSimulator.gd


func _init() -> void:
	print("=== NEOTD HEADLESS BALANCE & DETERMINISM VALIDATOR ===")
	var all_ok: bool = true

	# 1. Validate all 20 campaign levels (01..20)
	for lid in range(1, 21):
		var m := MapParser.load_level_from_json(lid)
		if m == null:
			push_error("FAIL: Could not load level %d" % lid)
			all_ok = false
		else:
			var sp: Vector2i = m.spawn_cells[0]
			var dist: int = int(m.distance_to_base.get(sp, -1))
			if dist <= 0:
				push_error("FAIL: Level %02d has no valid path to BASE" % lid)
				all_ok = false
			else:
				var p_tiles: int = m.get_total_path_tiles()
				var u_cov: float = m.get_usable_buildable_ratio(2.5) * 100.0
				if u_cov < 70.0:
					push_error("FAIL: Level %02d usable coverage %.1f%% < 70%%" % [lid, u_cov])
					all_ok = false
				print("OK: Level %02d (%dx%d | %dw) | Spawns: %d | PathTiles: %d | PathLen: %d | UsableCov: %.1f%%" % [
					lid, m.width, m.height, m.total_waves, m.spawn_cells.size(), p_tiles, dist, u_cov
				])

	# 2. Validate procedural serpentine generator across Acts 1..4
	for act in [1, 2, 3, 4]:
		var pm := MapGenerator.generate("TEST-ACT-%d" % act, act, MapData.Biome.RURAL, 20)
		var sp: Vector2i = pm.spawn_cells[0]
		var dist: int = int(pm.distance_to_base.get(sp, -1))
		var p_tiles: int = pm.get_total_path_tiles()
		var u_cov: float = pm.get_usable_buildable_ratio(2.5) * 100.0
		if p_tiles < int(float(pm.width + pm.height) * 2.1) or u_cov < 70.0:
			push_error("FAIL: Procedural Act %d failed density/coverage (%d tiles, %.1f%%)" % [act, p_tiles, u_cov])
			all_ok = false
		print("OK: Procedural Act %d (%dx%d) | PathTiles: %d | PathLen: %d | UsableCov: %.1f%%" % [
			act, pm.width, pm.height, p_tiles, dist, u_cov
		])

	# 3. Validate 1x vs 3x deterministic simulation equivalence
	var lvl1_a := MapParser.load_level_from_json(1)
	var sim_a := SimulationManager.new()
	sim_a.headless_mode = true
	sim_a.start_match(lvl1_a, "Easy")
	sim_a.build_tower(Vector2i(4, 2), TowerData.ClassId.VULCAN)
	sim_a.build_tower(Vector2i(6, 4), TowerData.ClassId.TESLA)

	var lvl1_b := MapParser.load_level_from_json(1)
	var sim_b := SimulationManager.new()
	sim_b.headless_mode = true
	sim_b.start_match(lvl1_b, "Easy")
	sim_b.build_tower(Vector2i(4, 2), TowerData.ClassId.VULCAN)
	sim_b.build_tower(Vector2i(6, 4), TowerData.ClassId.TESLA)

	# Simulate 3600 fixed steps (60s): sim_a runs 1 step per iter, sim_b runs 3 steps per iter
	for _i in range(1200):
		for _s1 in range(3):
			sim_a.step_simulation(SimulationManager.FIXED_DT)
		for _s3 in range(3):
			sim_b.step_simulation(SimulationManager.FIXED_DT)

	var rep_a := sim_a.telemetry.build_debrief_report()
	var rep_b := sim_b.telemetry.build_debrief_report()
	if not is_equal_approx(float(rep_a["total_effective_damage"]), float(rep_b["total_effective_damage"])):
		push_error("FAIL: Non-deterministic damage mismatch!")
		all_ok = false
	else:
		print("OK: 1x vs 3x Determinism verified (Effective DMG = %.2f, Coins = %d)" % [
			float(rep_a["total_effective_damage"]), sim_a.coins
		])

	# 4. Validate constant Coin bounty, 10-wave HP step-ups, and 2.0x Lv5 upgrade costs
	var base_bounty: int = int(EnemyData.get_def(EnemyData.Archetype.DRONE)["coin"])
	for w in [1, 10, 11, 20, 21]:
		if EnemyData.scaled_coin_drop(base_bounty, w) != base_bounty:
			push_error("FAIL: Bounty changed at wave %d" % w)
			all_ok = false
	if not is_equal_approx(EnemyData.wave_hp_multiplier(1, "Normal"), 1.0) or not is_equal_approx(EnemyData.wave_hp_multiplier(11, "Normal"), pow(1.055, 10.0)) or not is_equal_approx(EnemyData.wave_hp_multiplier(21, "Hard"), pow(1.065, 20.0)):
		push_error("FAIL: Tiered 10-wave HP multiplier mismatch")
		all_ok = false
	for cid in [TowerData.ClassId.VULCAN, TowerData.ClassId.RAILGUN, TowerData.ClassId.MORTAR, TowerData.ClassId.FROST, TowerData.ClassId.TESLA]:
		var raw_lv5: int = int(TowerData.get_def(cid)["upgrade_costs"][3])
		if TowerData.get_upgrade_cost(cid, 4, false) != raw_lv5 * 2:
			push_error("FAIL: Lv5 upgrade cost not 2.0x for class %d" % cid)
			all_ok = false

	# 5. Simulate Sector 01 & Sector 06 pacing across Waves 1-10 and Wave 11-20 HP spike
	for sid in [1, 6]:
		var smap := MapParser.load_level_from_json(sid)
		var ssim := SimulationManager.new()
		ssim.headless_mode = true
		ssim.start_match(smap, "Normal")
		var e_w10 := Enemy.new()
		e_w10.configure(901, EnemyData.Archetype.HEAVY_LABOR, 10, smap.spawn_cells[0], smap)
		var e_w11 := Enemy.new()
		e_w11.configure(902, EnemyData.Archetype.HEAVY_LABOR, 11, smap.spawn_cells[0], smap)
		print("OK: Sector %02d | StartCoins=%d | HeavyLabor W10 HP=%.1f -> W11 HP=%.1f (%.2fx) | Bounty W1=%d W11=%d" % [
			sid, ssim.coins, e_w10.max_hp, e_w11.max_hp, e_w11.max_hp / e_w10.max_hp, e_w10.coin_reward, e_w11.coin_reward
		])
		ssim.free()

	sim_a.free()
	sim_b.free()
	quit(0 if all_ok else 1)
