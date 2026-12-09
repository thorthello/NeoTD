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

class_name SimulationManager
extends Node2D

## Deterministic fixed-step simulation engine (dt = 1/60s).
## Supports 1x / 2x / 3x sequential sub-steps without touching Engine.time_scale.
## Renders Urban/Rural biomes, turrets, enemies, projectiles, and throttled VFX procedurally.

signal state_changed
signal match_ended(report: Dictionary)
signal tower_selected(tower: Tower)
signal tile_selected(cell: Vector2i)
signal inter_wave_tick(seconds_left: int)
signal commander_incoming(wave_num: int)
signal mission_intro_brief

const FIXED_DT: float = 1.0 / 60.0
const STARTING_COINS: int = 350
const STARTING_BASE_HP: int = 20
const INTER_WAVE_DURATION: float = 12.0
const ABILITY_COSTS := {
	"airstrike": 14000.0,
	"overboost": 26000.0,
	"plasma_bomb": 42000.0,
}

var map_data: MapData = null
var throttler: VisualThrottler = null
var telemetry: TelemetryTracker = TelemetryTracker.new()

var is_paused: bool = false
var speed_multiplier: int = 1
var auto_next_wave: bool = false
var match_active: bool = false
var headless_mode: bool = false

var coins: int = STARTING_COINS
var base_hp: int = STARTING_BASE_HP
var max_base_hp: int = STARTING_BASE_HP
var difficulty: String = "Normal"
var is_infinite: bool = false

var current_wave: int = 0
var total_waves: int = 20
var inter_wave_timer: float = INTER_WAVE_DURATION
var wave_in_progress: bool = false
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0

var active_enemies: Array[Enemy] = []
var active_projectiles: Array[Projectile] = []
var towers: Array[Tower] = []
var tower_by_cell: Dictionary = {}

## Napalm zones: Array of { "pos": Vector2, "timer": float, "tick": float, "tower_id": int }
var napalm_zones: Array[Dictionary] = []

## Lightweight VFX structs (beams, arcs, explosions, floating damage numbers)
var vfx_beams: Array[Dictionary] = []
var vfx_flashes: Array[Dictionary] = []
var vfx_floating_texts: Array[Dictionary] = []

## Equipped field gadget state
var equipped_gadget: String = ""
var gadget_used: bool = false
var overdrive_timer: float = 0.0

## Unlocked special abilities state (charged by normalized damage dealt)
var unlocked_abilities: Array[String] = []
var ability_charge: Dictionary = {"airstrike": 0.0, "overboost": 0.0, "plasma_bomb": 0.0}
var ability_overboost_timer: float = 0.0
var pending_ability_id: String = ""
var active_aircraft: Array[Dictionary] = []
var vfx_screen_flash_timer: float = 0.0
var _abilities_tex: Texture2D = null
var _jet_tex: AtlasTexture = null
var _bomber_tex: AtlasTexture = null

var selected_cell: Vector2i = Vector2i(-1, -1)
var selected_tower: Tower = null
var hovered_cell: Vector2i = Vector2i(-1, -1)
var preview_cell: Vector2i = Vector2i(-1, -1)
var preview_class_id: int = -1

var _enemy_pool: ObjectPool = null
var _proj_pool: ObjectPool = null
var _next_uid: int = 1
var _next_tower_id: int = 1
var _accumulator: float = 0.0
var _sim_time: float = 0.0
var _tower_by_id: Dictionary = {}
var _last_inter_wave_sec: int = -1

var map_renderer: MapRenderer = null
var _towers_layer: Node2D = null
var _enemies_layer: Node2D = null
var _proj_layer: Node2D = null
var _atlas_tex: Texture2D = null
var _atlas_regions: Dictionary = {}
var _audio_mgr: Node = null


func _ready() -> void:
	if not headless_mode:
		_audio_mgr = get_node_or_null("/root/AudioManager")
		_init_visual_layers()
	_init_pools()
	if not headless_mode:
		throttler = VisualThrottler.new()
		throttler.name = "VisualThrottler"
		add_child(throttler)


func _play_sfx(sfx_id: String, jitter: float = 0.0) -> void:
	if _audio_mgr != null:
		_audio_mgr.play_sfx(sfx_id, jitter)


func _init_visual_layers() -> void:
	_atlas_tex = load("res://assets/sprites/neotd_atlas.png")
	_slice_atlas_regions()

	map_renderer = MapRenderer.new()
	map_renderer.name = "MapRenderer"
	map_renderer.z_index = -10
	add_child(map_renderer)

	_towers_layer = Node2D.new()
	_towers_layer.name = "TowersLayer"
	_towers_layer.z_index = -5
	add_child(_towers_layer)

	_enemies_layer = Node2D.new()
	_enemies_layer.name = "EnemiesLayer"
	_enemies_layer.z_index = -3
	add_child(_enemies_layer)

	_proj_layer = Node2D.new()
	_proj_layer.name = "ProjectilesLayer"
	_proj_layer.z_index = -2
	add_child(_proj_layer)


func _make_atlas_region(col: int, row: int, w_tiles: int = 1, h_tiles: int = 1) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = _atlas_tex
	at.region = Rect2(col * 32, row * 32, w_tiles * 32, h_tiles * 32)
	return at


func _slice_atlas_regions() -> void:
	if _atlas_tex == null:
		return
	_atlas_regions["turret_base_lv1"] = _make_atlas_region(0, 3)
	_atlas_regions["turret_base_lv2"] = _make_atlas_region(0, 7)
	_atlas_regions["turret_base_lv3"] = _make_atlas_region(1, 7)
	_atlas_regions["turret_base_lv4"] = _make_atlas_region(2, 7)
	_atlas_regions["turret_base_lv5"] = _make_atlas_region(3, 7)
	_atlas_regions["turret_base_lv5b"] = _make_atlas_region(4, 7)
	_atlas_regions["tower_%d" % TowerData.ClassId.VULCAN] = _make_atlas_region(1, 3)
	_atlas_regions["tower_%d" % TowerData.ClassId.RAILGUN] = _make_atlas_region(2, 3)
	_atlas_regions["tower_%d" % TowerData.ClassId.MORTAR] = _make_atlas_region(3, 3)
	_atlas_regions["tower_%d" % TowerData.ClassId.FROST] = _make_atlas_region(4, 3)
	_atlas_regions["tower_%d" % TowerData.ClassId.TESLA] = _make_atlas_region(5, 3)
	_atlas_regions["tower_%d_lv5" % TowerData.ClassId.VULCAN] = _make_atlas_region(1, 8)
	_atlas_regions["tower_%d_lv5" % TowerData.ClassId.RAILGUN] = _make_atlas_region(2, 8)
	_atlas_regions["tower_%d_lv5" % TowerData.ClassId.MORTAR] = _make_atlas_region(3, 8)
	_atlas_regions["tower_%d_lv5" % TowerData.ClassId.FROST] = _make_atlas_region(4, 8)
	_atlas_regions["tower_%d_lv5" % TowerData.ClassId.TESLA] = _make_atlas_region(5, 8)

	_atlas_regions["enemy_%d" % EnemyData.Archetype.DRONE] = _make_atlas_region(0, 4)
	_atlas_regions["enemy_%d" % EnemyData.Archetype.SWARM] = _make_atlas_region(1, 4)
	_atlas_regions["enemy_%d" % EnemyData.Archetype.INCURSOR] = _make_atlas_region(2, 4)
	_atlas_regions["enemy_%d" % EnemyData.Archetype.HEAVY_LABOR] = _make_atlas_region(3, 4)
	_atlas_regions["enemy_%d" % EnemyData.Archetype.AT_UNIT] = _make_atlas_region(4, 4)
	_atlas_regions["enemy_%d" % EnemyData.Archetype.CORE_00_BOSS] = _make_atlas_region(0, 5, 2, 2)

	_atlas_regions["proj_%d" % Projectile.Kind.BULLET] = _make_atlas_region(3, 2)
	_atlas_regions["proj_%d" % Projectile.Kind.MORTAR_SHELL] = _make_atlas_region(4, 2)

	_abilities_tex = load("res://assets/sprites/abilities_atlas.png")
	if _abilities_tex == null:
		var ab_img := Image.load_from_file("res://assets/sprites/abilities_atlas.png")
		if ab_img != null and not ab_img.is_empty():
			_abilities_tex = ImageTexture.create_from_image(ab_img)
	if _abilities_tex != null:
		_jet_tex = AtlasTexture.new()
		_jet_tex.atlas = _abilities_tex
		_jet_tex.region = Rect2(0, 32, 64, 32)
		_bomber_tex = AtlasTexture.new()
		_bomber_tex.atlas = _abilities_tex
		_bomber_tex.region = Rect2(64, 32, 64, 32)


func _create_pooled_sprite(parent: Node2D) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(0.5, 0.5)
	sp.visible = false
	parent.add_child(sp)
	return sp


func _init_pools() -> void:
	if _enemy_pool == null:
		_enemy_pool = ObjectPool.new(
			128,
			func() -> Enemy:
				var e := Enemy.new()
				if not headless_mode and _enemies_layer != null:
					e.sprite = _create_pooled_sprite(_enemies_layer)
				return e,
			func(e: Enemy) -> void: e.reset()
		)
	if _proj_pool == null:
		_proj_pool = ObjectPool.new(
			128,
			func() -> Projectile:
				var p := Projectile.new()
				if not headless_mode and _proj_layer != null:
					p.sprite = _create_pooled_sprite(_proj_layer)
				return p,
			func(p: Projectile) -> void: p.reset()
		)


func start_match(p_map: MapData, p_difficulty: String = "Normal", p_gadget: String = "") -> void:
	_init_pools()
	map_data = p_map
	map_data.occupied_tiles.clear()
	difficulty = p_difficulty
	is_infinite = (p_difficulty == "Infinite")
	var base_waves: int = maxi(10, map_data.total_waves)
	match p_difficulty:
		"Easy":
			total_waves = maxi(10, base_waves - 3)
		"Normal":
			total_waves = base_waves
		"Hard":
			total_waves = base_waves + 5
		"Infinite":
			total_waves = 9999
		_:
			total_waves = base_waves

	coins = STARTING_COINS
	base_hp = STARTING_BASE_HP
	max_base_hp = STARTING_BASE_HP
	current_wave = 0
	inter_wave_timer = INTER_WAVE_DURATION
	wave_in_progress = false
	is_paused = false
	speed_multiplier = 1
	auto_next_wave = false
	match_active = true
	equipped_gadget = p_gadget
	gadget_used = false
	overdrive_timer = 0.0
	ability_overboost_timer = 0.0
	pending_ability_id = ""
	active_aircraft.clear()
	vfx_screen_flash_timer = 0.0
	ability_charge = {"airstrike": 0.0, "overboost": 0.0, "plasma_bomb": 0.0}
	unlocked_abilities.clear()
	if is_inside_tree():
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			var raw_ab: Array = sm.data.get("unlocked_abilities", [])
			for ab_id in ["airstrike", "overboost", "plasma_bomb"]:
				if raw_ab.has(ab_id):
					unlocked_abilities.append(ab_id)
	selected_cell = Vector2i(-1, -1)
	selected_tower = null

	for e in active_enemies:
		_enemy_pool.release(e)
	active_enemies.clear()
	for p in active_projectiles:
		_proj_pool.release(p)
	active_projectiles.clear()
	for t in towers:
		if t.base_sprite != null:
			t.base_sprite.queue_free()
		if t.top_sprite != null:
			t.top_sprite.queue_free()
	towers.clear()
	tower_by_cell.clear()
	_tower_by_id.clear()
	napalm_zones.clear()
	vfx_beams.clear()
	vfx_flashes.clear()
	vfx_floating_texts.clear()
	spawn_queue.clear()

	telemetry.reset(STARTING_COINS, total_waves)
	emit_signal("state_changed")
	if not headless_mode:
		if map_renderer != null:
			map_renderer.render_map(map_data)
		queue_redraw()
		emit_signal("mission_intro_brief")


func _process(delta: float) -> void:
	if headless_mode or not match_active:
		return
	if throttler != null:
		throttler.is_gameplay_paused = is_paused

	if not is_paused:
		_accumulator = minf(_accumulator + delta, 0.25)
		while _accumulator >= FIXED_DT:
			_accumulator -= FIXED_DT
			for _sub in range(speed_multiplier):
				step_simulation(FIXED_DT)
				if not match_active:
					break

	_update_vfx(delta)
	var has_vfx: bool = (not vfx_beams.is_empty() or not vfx_flashes.is_empty() or not vfx_floating_texts.is_empty() or not active_aircraft.is_empty() or vfx_screen_flash_timer > 0.0 or not pending_ability_id.is_empty())
	if not is_paused or has_vfx:
		queue_redraw()


## Executes exactly one deterministic fixed-step tick (dt = 1/60s).
func step_simulation(dt: float) -> void:
	if not match_active or map_data == null:
		return
	_sim_time += dt

	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - dt)
	if ability_overboost_timer > 0.0:
		ability_overboost_timer = maxf(0.0, ability_overboost_timer - dt)
	if vfx_screen_flash_timer > 0.0:
		vfx_screen_flash_timer = maxf(0.0, vfx_screen_flash_timer - dt)

	_update_wave_spawner(dt)
	_update_aircraft(dt)
	_update_enemies(dt)
	_update_napalm_zones(dt)
	_update_towers(dt)
	_update_projectiles(dt)

	# Check wave completion
	if wave_in_progress and spawn_queue.is_empty() and active_enemies.is_empty():
		wave_in_progress = false
		telemetry.waves_cleared = current_wave
		var bonus: int = EnemyData.wave_clear_bonus(current_wave)
		coins += bonus
		telemetry.coins_earned_wave_clear += bonus
		if not is_infinite and current_wave >= total_waves:
			_finish_match(true)
			return
		inter_wave_timer = INTER_WAVE_DURATION
		if auto_next_wave:
			launch_next_wave_early()
		else:
			emit_signal("state_changed")


func set_auto_next_wave(enabled: bool) -> void:
	auto_next_wave = enabled
	if auto_next_wave and match_active and not wave_in_progress:
		launch_next_wave_early()
	else:
		emit_signal("state_changed")


func launch_next_wave_early() -> int:
	if not match_active or wave_in_progress:
		return 0
	var ratio: float = clampf(inter_wave_timer / INTER_WAVE_DURATION, 0.0, 1.0)
	var early_bonus: int = int(round(ratio * 15.0))
	if early_bonus > 0:
		coins += early_bonus
		telemetry.coins_earned_early_wave += early_bonus
	_start_next_wave()
	return early_bonus


func _start_next_wave() -> void:
	current_wave += 1
	wave_in_progress = true
	inter_wave_timer = 0.0
	spawn_queue = _build_wave_composition(current_wave)
	spawn_timer = 0.0
	_play_sfx("wave_start")
	emit_signal("state_changed")
	if current_wave > 0 and current_wave % 10 == 0:
		emit_signal("commander_incoming", current_wave)


func _build_wave_composition(wave_num: int) -> Array[Dictionary]:
	var q: Array[Dictionary] = []
	var count_base: int = 6 + int(float(wave_num) * 1.4)
	var interval: float = maxf(0.28, 0.85 - float(wave_num) * 0.02)

	for i in range(count_base):
		var arch: int = EnemyData.Archetype.DRONE
		if wave_num >= 2 and i % 4 == 1:
			arch = EnemyData.Archetype.SWARM
		if wave_num >= 3 and i % 5 == 2:
			arch = EnemyData.Archetype.INCURSOR
		if wave_num >= 5 and i % 6 == 3:
			arch = EnemyData.Archetype.HEAVY_LABOR
		if wave_num >= 7 and i % 7 == 4:
			arch = EnemyData.Archetype.AT_UNIT
		q.append({"archetype": arch, "delay": interval})

	# Commander Elite unit every 10 waves (Wave 10, 20, 30...)
	if wave_num > 0 and wave_num % 10 == 0:
		var cmd_arch: int = EnemyData.Archetype.AT_UNIT if (wave_num % 20 == 0) else EnemyData.Archetype.HEAVY_LABOR
		q.append({"archetype": cmd_arch, "delay": 1.2, "commander": true})

	# Boss CORE-00 on Level 20 final wave (or every 20 waves in Infinite)
	if (map_data.has_boss and wave_num == total_waves) or (is_infinite and wave_num % 20 == 0):
		q.append({"archetype": EnemyData.Archetype.CORE_00_BOSS, "delay": 1.8})

	return q


func _update_wave_spawner(dt: float) -> void:
	if not wave_in_progress:
		inter_wave_timer -= dt
		var rem_sec: int = maxi(0, int(ceil(inter_wave_timer)))
		if rem_sec != _last_inter_wave_sec:
			_last_inter_wave_sec = rem_sec
			emit_signal("inter_wave_tick", rem_sec)
		if inter_wave_timer <= 0.0:
			_start_next_wave()
		return

	if spawn_queue.is_empty():
		return

	spawn_timer -= dt
	if spawn_timer <= 0.0:
		var entry: Dictionary = spawn_queue.pop_front()
		var sp_idx: int = _next_uid % map_data.spawn_cells.size()
		_spawn_enemy(int(entry["archetype"]), map_data.spawn_cells[sp_idx], bool(entry.get("commander", false)))
		if not spawn_queue.is_empty():
			spawn_timer = float(spawn_queue[0]["delay"])


func _spawn_enemy(archetype: int, spawn_cell: Vector2i, is_commander: bool = false) -> Enemy:
	var e: Enemy = _enemy_pool.acquire()
	e.configure(_next_uid, archetype, current_wave, spawn_cell, map_data, is_infinite, difficulty, is_commander)
	_next_uid += 1
	if e.sprite != null:
		e.sprite.texture = _atlas_regions.get("enemy_%d" % archetype)
		e.sprite.position = e.position
		e.sprite.rotation = (e.target_world - e.position).angle()
		e.sprite.scale = Vector2(0.62, 0.62) if is_commander else Vector2(0.5, 0.5)
		e.sprite.visible = true
	active_enemies.append(e)
	return e


func _update_enemies(dt: float) -> void:
	var idx: int = active_enemies.size() - 1
	while idx >= 0:
		var e: Enemy = active_enemies[idx]
		if not e.active or e.hp <= 0.0:
			_release_enemy_at(idx)
			idx -= 1
			continue

		e.anim_phase += dt * 6.0

		# Process status effects (including Burn DoT)
		_tick_enemy_statuses(e, dt)
		if e.hp <= 0.0:
			_on_enemy_killed(e)
			_release_enemy_at(idx)
			idx -= 1
			continue

		# Shield regeneration after 4s without taking hits (unless disabled by Tesla Lv4)
		if e.max_shield > 0.0 and not e.has_status(StatusEffect.Type.SHIELD_DISABLE):
			if e.shield_regen_timer > 0.0:
				e.shield_regen_timer -= dt
			elif e.shield < e.max_shield:
				e.shield = minf(e.max_shield, e.shield + e.max_shield * 0.15 * dt)

		# Movement along directed graph
		var speed_px: float = e.get_effective_speed_px(map_data)
		var step_dist: float = speed_px * dt
		if step_dist > 0.0:
			var to_target: Vector2 = e.target_world - e.position
			var dist: float = to_target.length()
			if dist <= step_dist:
				e.position = e.target_world
				e.distance_traveled += dist
				e.current_cell = e.target_cell
				if map_data.get_tile(e.current_cell) == MapData.TileType.BASE:
					_on_enemy_reached_base(e)
					_release_enemy_at(idx)
					idx -= 1
					continue
				e.target_cell = map_data.get_next_hop(e.current_cell, e.branch_seed)
				e.target_world = map_data.cell_to_world_center(e.target_cell)
			else:
				e.position += (to_target / dist) * step_dist
				e.distance_traveled += step_dist

		if e.sprite != null:
			e.sprite.position = e.position
			e.sprite.rotation = (e.target_world - e.position).angle()

		idx -= 1


func _tick_enemy_statuses(e: Enemy, dt: float) -> void:
	var i: int = e.statuses.size() - 1
	while i >= 0:
		var st: StatusEffect = e.statuses[i]
		st.duration -= dt
		if st.type == StatusEffect.Type.BURN:
			st.tick_timer += dt
			if st.tick_timer >= 0.5:
				st.tick_timer -= 0.5
				var res := CombatResolver.resolve_hit(e, st.magnitude * 0.5, CombatResolver.DamageType.TRUE_BURN)
				telemetry.record_damage(st.source_tower_id, "Mortar", res.hp_damage, res.shield_damage, res.mitigated_damage)
				_charge_abilities_from_damage(res.hp_damage, res.shield_damage)
		if st.duration <= 0.0:
			e.statuses.remove_at(i)
		i -= 1


func _update_napalm_zones(dt: float) -> void:
	var i: int = napalm_zones.size() - 1
	while i >= 0:
		var z: Dictionary = napalm_zones[i]
		z["timer"] = float(z["timer"]) - dt
		z["tick"] = float(z["tick"]) + dt
		if float(z["tick"]) >= 0.5:
			z["tick"] = float(z["tick"]) - 0.5
			var pos: Vector2 = z["pos"]
			var tid: int = int(z["tower_id"])
			for e in active_enemies:
				if e.active and e.position.distance_squared_to(pos) <= 18.0 * 18.0:
					var res := CombatResolver.resolve_hit(e, 12.5, CombatResolver.DamageType.TRUE_BURN)
					telemetry.record_damage(tid, "Mortar", res.hp_damage, res.shield_damage, res.mitigated_damage)
					_charge_abilities_from_damage(res.hp_damage, res.shield_damage)
					_check_boss_emp(e)
		if float(z["timer"]) <= 0.0:
			napalm_zones.remove_at(i)
		i -= 1


func _update_towers(dt: float) -> void:
	var overdrive: bool = overdrive_timer > 0.0
	var boost_5x: bool = ability_overboost_timer > 0.0
	for t in towers:
		if t.recoil_timer > 0.0:
			t.recoil_timer = maxf(0.0, t.recoil_timer - dt)
		if t.top_sprite != null and t.class_id != TowerData.ClassId.TESLA:
			var recoil: float = -1.2 if t.recoil_timer > 0.0 else 0.0
			t.top_sprite.position = t.position + Vector2.from_angle(t.aim_angle) * recoil
			t.top_sprite.rotation = t.aim_angle
		if t.emp_timer > 0.0:
			t.emp_timer = maxf(0.0, t.emp_timer - dt)
			continue

		if t.cooldown_timer > 0.0:
			t.cooldown_timer -= dt
		if t.cooldown_timer > 0.0:
			continue

		var target: Enemy = t.select_target(active_enemies)
		if target == null:
			continue

		t.aim_angle = (target.position - t.position).angle()
		var rof: float = t.get_rof(target, overdrive) * (5.0 if boost_5x else 1.0)
		t.cooldown_timer = 1.0 / rof
		t.recoil_timer = 0.08
		_fire_tower(t, target)


func _fire_tower(t: Tower, target: Enemy) -> void:
	var dmg: float = t.get_damage() * (1.50 if ability_overboost_timer > 0.0 else 1.0)
	match t.class_id:
		TowerData.ClassId.VULCAN:
			var armor_pen: float = clampf((0.30 if t.level >= 5 else 0.0) + t.mod_armor_pen_add, 0.0, 0.90)
			_spawn_bullet(t, target, dmg, armor_pen)
			_play_sfx("vulcan_fire", 0.05)
			if t.level >= 5 and t.is_sidegrade_5b:
				# Vulcan Flak sidegrade hits up to 2 nearby targets for 50% damage
				var extra: int = 0
				for e in active_enemies:
					if e != target and e.active and e.position.distance_squared_to(target.position) <= 24.0 * 24.0:
						_apply_direct_hit(t, e, dmg * 0.5, CombatResolver.DamageType.PHYSICAL, armor_pen)
						extra += 1
						if extra >= 2:
							break

		TowerData.ClassId.RAILGUN:
			# Instant electromagnetic beam; Lv4+ pierces up to 2 aligned enemies
			var dir: Vector2 = (target.position - t.position).normalized()
			var max_len: float = t.get_range_px()
			var hits: int = 0
			var max_hits: int = 2 if t.level >= 4 else 1
			var end_pt: Vector2 = target.position
			for e in active_enemies:
				if not e.active:
					continue
				var rel: Vector2 = e.position - t.position
				var proj_len: float = rel.dot(dir)
				if proj_len >= 0.0 and proj_len <= max_len:
					var perp: float = absf(rel.cross(dir))
					if perp <= e.radius + 4.0:
						_apply_direct_hit(t, e, dmg, CombatResolver.DamageType.PHYSICAL, t.mod_armor_pen_add)
						if t.level >= 5:
							e.apply_status(StatusEffect.Type.SHATTERED_ARMOR, 3.0, 0.25, t.id)
							if t.is_sidegrade_5b:
								e.apply_status(StatusEffect.Type.EMP_STUN, 0.6, 1.0, t.id)
						end_pt = t.position + dir * proj_len
						hits += 1
						if hits >= max_hits:
							break
			_add_beam_vfx(t.position, end_pt, Color(0.35, 0.72, 1.0), 0.14)
			_play_sfx("railgun_fire")

		TowerData.ClassId.MORTAR:
			_play_sfx("mortar_fire")
			var aoe_tiles: float = 1.8 if t.level >= 4 else 1.4
			var p: Projectile = _proj_pool.acquire()
			p.active = true
			p.kind = Projectile.Kind.MORTAR_SHELL
			p.source_tower_id = t.id
			p.source_class = t.class_name_str
			p.damage = dmg
			p.damage_type = CombatResolver.DamageType.EXPLOSIVE
			p.armor_ignore = t.mod_armor_pen_add
			p.shield_dmg_mult = t.mod_shield_dmg_mult
			p.armor_dmg_mult = t.mod_armor_dmg_mult
			p.aoe_radius_px = aoe_tiles * float(MapData.TILE_SIZE)
			p.leave_napalm = (t.level >= 5)
			p.start_pos = t.position
			p.position = t.position
			p.target_pos = target.position
			p.speed_px = 135.0
			p.flight_progress = 0.0
			if p.sprite != null:
				p.sprite.texture = _atlas_regions.get("proj_%d" % p.kind)
				p.sprite.position = p.position
				p.sprite.visible = true
			active_projectiles.append(p)

		TowerData.ClassId.FROST:
			t.frost_pulse_counter += 1
			var def: Dictionary = TowerData.get_def(TowerData.ClassId.FROST)
			var slow_val: float = float(def["slow"][t.level - 1])
			var r_sq: float = t.get_range_px()
			r_sq *= r_sq
			var freeze_pulse: bool = (t.level >= 5 and (t.frost_pulse_counter % 4) == 0)
			for e in active_enemies:
				if e.active and t.position.distance_squared_to(e.position) <= r_sq:
					_apply_direct_hit(t, e, dmg, CombatResolver.DamageType.CRYO, t.mod_armor_pen_add)
					e.apply_status(StatusEffect.Type.SLOW, 1.2, slow_val, t.id)
					if t.level >= 4:
						e.apply_status(StatusEffect.Type.ARMOR_REDUCTION, 1.2, 0.15, t.id)
					if freeze_pulse:
						e.apply_status(StatusEffect.Type.FREEZE, 0.8, 1.0, t.id)
					if t.level >= 5 and t.is_sidegrade_5b:
						e.apply_status(StatusEffect.Type.PERMAFROST, 999.0, 0.20, t.id)
			_add_flash_vfx(t.position, t.get_range_px(), Color(0.75, 0.92, 1.0, 0.35), 0.18)
			_play_sfx("frost_pulse")

		TowerData.ClassId.TESLA:
			var def: Dictionary = TowerData.get_def(TowerData.ClassId.TESLA)
			var max_chains: int = int(def["chains"][t.level - 1])
			var chain_targets: Array[Enemy] = [target]
			var last_pos: Vector2 = target.position
			var chain_r_sq: float = (2.2 * float(MapData.TILE_SIZE))
			chain_r_sq *= chain_r_sq

			for _c in range(1, max_chains):
				var next_e: Enemy = null
				var best_d: float = chain_r_sq
				for e in active_enemies:
					if e.active and not chain_targets.has(e):
						var d: float = last_pos.distance_squared_to(e.position)
						if d <= best_d:
							best_d = d
							next_e = e
				if next_e == null:
					break
				chain_targets.append(next_e)
				last_pos = next_e.position

			var prev_pt: Vector2 = t.position
			for idx_c in range(chain_targets.size()):
				var ce: Enemy = chain_targets[idx_c]
				var on_water: bool = (map_data.get_tile(ce.current_cell) == MapData.TileType.WATER)
				var arc_dmg: float = dmg * (0.75 if idx_c > 0 else 1.0)
				# Tesla Lv5: +50% primary arc damage on Water tiles.
				if idx_c == 0 and t.level >= 5 and on_water:
					arc_dmg *= 1.50
				_apply_direct_hit(t, ce, arc_dmg, CombatResolver.DamageType.TESLA, 0.0, on_water)
				if t.level >= 4:
					ce.apply_status(StatusEffect.Type.SHIELD_DISABLE, 5.0, 1.0, t.id)
				_add_beam_vfx(prev_pt, ce.position, Color(0.55, 0.88, 1.0), 0.12)
				prev_pt = ce.position
			_play_sfx("tesla_zap")


func _spawn_bullet(t: Tower, target: Enemy, dmg: float, armor_pen: float) -> void:
	var p: Projectile = _proj_pool.acquire()
	p.active = true
	p.kind = Projectile.Kind.BULLET
	p.source_tower_id = t.id
	p.source_class = t.class_name_str
	p.damage = dmg
	p.damage_type = CombatResolver.DamageType.PHYSICAL
	p.armor_ignore = armor_pen
	p.shield_dmg_mult = t.mod_shield_dmg_mult
	p.armor_dmg_mult = t.mod_armor_dmg_mult
	p.position = t.position
	p.target_enemy = target
	p.target_pos = target.position
	p.speed_px = 260.0
	if p.sprite != null:
		p.sprite.texture = _atlas_regions.get("proj_%d" % p.kind)
		p.sprite.position = p.position
		p.sprite.visible = true
	active_projectiles.append(p)


func _update_projectiles(dt: float) -> void:
	var i: int = active_projectiles.size() - 1
	while i >= 0:
		var p: Projectile = active_projectiles[i]
		if not p.active:
			_release_projectile_at(i)
			i -= 1
			continue

		if p.kind == Projectile.Kind.BULLET:
			if p.target_enemy != null and p.target_enemy.active:
				p.target_pos = p.target_enemy.position
			var to_t: Vector2 = p.target_pos - p.position
			var dist: float = to_t.length()
			var step: float = p.speed_px * dt
			if dist <= step + 4.0:
				if p.target_enemy != null and p.target_enemy.active:
					_apply_hit_from_proj(p, p.target_enemy, p.damage)
				_release_projectile_at(i)
			else:
				p.position += (to_t / dist) * step
		elif p.kind == Projectile.Kind.MORTAR_SHELL:
			var total_dist: float = maxf(1.0, p.start_pos.distance_to(p.target_pos))
			p.flight_progress += (p.speed_px * dt) / total_dist
			p.position = p.start_pos.lerp(p.target_pos, clampf(p.flight_progress, 0.0, 1.0))
			if p.flight_progress >= 1.0:
				_detonate_mortar(p)
				_release_projectile_at(i)
				i -= 1
				continue
		if p.sprite != null and p.active:
			p.sprite.position = p.position
		i -= 1


func _detonate_mortar(p: Projectile) -> void:
	var r_sq: float = p.aoe_radius_px * p.aoe_radius_px
	for e in active_enemies:
		if e.active and p.target_pos.distance_squared_to(e.position) <= r_sq:
			_apply_hit_from_proj(p, e, p.damage)
	if p.leave_napalm:
		napalm_zones.append({
			"pos": p.target_pos,
			"timer": 2.5,
			"tick": 0.0,
			"tower_id": p.source_tower_id,
		})
	_add_flash_vfx(p.target_pos, p.aoe_radius_px, Color(1.0, 0.55, 0.18, 0.75), 0.16)
	_play_sfx("mortar_boom")


func _apply_hit_from_proj(p: Projectile, e: Enemy, dmg: float) -> void:
	var res := CombatResolver.resolve_hit(e, dmg, p.damage_type, p.armor_ignore, false, p.shield_dmg_mult, p.armor_dmg_mult)
	if _tower_by_id.has(p.source_tower_id):
		var src_tower: Tower = _tower_by_id[p.source_tower_id]
		src_tower.total_damage_dealt += res.hp_damage + res.shield_damage
	telemetry.record_damage(p.source_tower_id, p.source_class, res.hp_damage, res.shield_damage, res.mitigated_damage)
	_charge_abilities_from_damage(res.hp_damage, res.shield_damage)
	_spawn_floating_dmg(e.position, res.hp_damage + res.shield_damage)
	_check_boss_emp(e)
	if res.killed:
		_on_enemy_killed(e)


func _apply_direct_hit(
	t: Tower,
	e: Enemy,
	dmg: float,
	damage_type: int,
	armor_pen: float,
	on_water: bool = false
) -> void:
	var res := CombatResolver.resolve_hit(e, dmg, damage_type, armor_pen, on_water, t.mod_shield_dmg_mult, t.mod_armor_dmg_mult)
	t.total_damage_dealt += res.hp_damage + res.shield_damage
	telemetry.record_damage(t.id, t.class_name_str, res.hp_damage, res.shield_damage, res.mitigated_damage)
	_charge_abilities_from_damage(res.hp_damage, res.shield_damage)
	_spawn_floating_dmg(e.position, res.hp_damage + res.shield_damage)
	_check_boss_emp(e)
	if res.killed:
		_on_enemy_killed(e)


func _check_boss_emp(e: Enemy) -> void:
	if e.archetype != EnemyData.Archetype.CORE_00_BOSS or e.hp <= 0.0:
		return
	var hp_ratio: float = e.hp / e.max_hp
	while hp_ratio <= e.boss_next_emp_threshold and e.boss_next_emp_threshold > 0.0:
		e.boss_next_emp_threshold -= 0.33
		# EMP within 2 tiles for 1.2s
		var emp_r_sq: float = pow(2.0 * float(MapData.TILE_SIZE), 2.0)
		for t in towers:
			if t.position.distance_squared_to(e.position) <= emp_r_sq:
				t.emp_timer = maxf(t.emp_timer, 1.2)
		# Spawn 4 Drones
		for _d in range(4):
			_spawn_enemy(EnemyData.Archetype.DRONE, e.current_cell)
		_add_flash_vfx(e.position, 2.0 * float(MapData.TILE_SIZE), Color(0.95, 0.2, 0.35, 0.7), 0.28)


func _on_enemy_killed(e: Enemy) -> void:
	if not e.active:
		return
	e.active = false
	coins += e.coin_reward
	telemetry.coins_earned_kills += e.coin_reward
	emit_signal("state_changed")


func _on_enemy_reached_base(e: Enemy) -> void:
	var hp_loss: int = 5 if e.archetype == EnemyData.Archetype.CORE_00_BOSS else 1
	base_hp = maxi(0, base_hp - hp_loss)
	telemetry.record_breach(e.display_name, current_wave, e.hp)
	_play_sfx("base_hit")
	emit_signal("state_changed")
	if base_hp <= 0:
		_finish_match(false)


func _finish_match(victory: bool) -> void:
	match_active = false
	telemetry.victory = victory
	if victory:
		telemetry.waves_cleared = total_waves
	emit_signal("match_ended", telemetry.build_debrief_report())


func _release_enemy_at(idx: int) -> void:
	var e: Enemy = active_enemies[idx]
	active_enemies.remove_at(idx)
	_enemy_pool.release(e)


func _release_projectile_at(idx: int) -> void:
	var p: Projectile = active_projectiles[idx]
	active_projectiles.remove_at(idx)
	_proj_pool.release(p)


# --- Building, Upgrading & Field Gadgets ---

func build_tower(cell: Vector2i, class_id: int) -> Tower:
	if not match_active or map_data == null:
		return null
	if not map_data.is_buildable(cell):
		return null
	var def: Dictionary = TowerData.get_def(class_id)
	var cost: int = int(def["build_cost"])
	if coins < cost:
		return null

	coins -= cost
	var t := Tower.new()
	t.configure(_next_tower_id, class_id, cell, map_data)
	_next_tower_id += 1
	if not headless_mode and _towers_layer != null:
		var base_sp := Sprite2D.new()
		base_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		base_sp.scale = Vector2(0.5, 0.5)
		base_sp.position = t.position
		_towers_layer.add_child(base_sp)
		t.base_sprite = base_sp

		var top_sp := Sprite2D.new()
		top_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		top_sp.scale = Vector2(0.5, 0.5)
		top_sp.position = t.position
		_towers_layer.add_child(top_sp)
		t.top_sprite = top_sp
		t.sync_visuals(_atlas_regions)
	towers.append(t)
	tower_by_cell[cell] = t
	_tower_by_id[t.id] = t
	map_data.occupied_tiles[cell] = true
	telemetry.register_tower(t.id, t.class_name_str, cost)
	selected_tower = t
	selected_cell = cell
	_play_sfx("ui_build")
	emit_signal("state_changed")
	emit_signal("tower_selected", t)
	return t


func upgrade_tower(t: Tower, use_5b: bool = false) -> bool:
	if t == null or not t.can_upgrade():
		return false
	var cost: int = t.get_upgrade_cost()
	if coins < cost:
		return false
	coins -= cost
	t.level += 1
	t.total_invested += cost
	if t.level == 5 and use_5b:
		t.is_sidegrade_5b = true
	if not headless_mode:
		t.sync_visuals(_atlas_regions)
	telemetry.record_upgrade(t.id, t.level, cost)
	_play_sfx("ui_upgrade")
	emit_signal("state_changed")
	emit_signal("tower_selected", t)
	return true


func activate_gadget(target_tower: Tower = null) -> bool:
	if gadget_used or equipped_gadget.is_empty():
		return false
	match equipped_gadget:
		"scanner":
			for e in active_enemies:
				if e.active:
					e.apply_status(StatusEffect.Type.SCANNER_WEAKPOINT, 8.0, 0.15)
		"portable_emp":
			for e in active_enemies:
				if e.active:
					e.apply_status(StatusEffect.Type.EMP_STUN, 2.5, 1.0)
					e.shield *= 0.75
		"overdrive":
			overdrive_timer = 6.0
		"scrap_converter":
			if target_tower == null:
				return false
			var refund: int = int(round(float(target_tower.total_invested) * 0.5))
			coins += refund
			telemetry.coins_earned_scrap += refund
			_remove_tower(target_tower)
		_:
			return false
	gadget_used = true
	emit_signal("state_changed")
	return true


func debug_grant_coins(amount: int = 1000) -> void:
	if not OS.is_debug_build() or not match_active:
		return
	coins += amount
	emit_signal("state_changed")


func debug_charge_abilities() -> void:
	if not OS.is_debug_build() or not match_active:
		return
	for ab_id in unlocked_abilities:
		ability_charge[ab_id] = float(ABILITY_COSTS.get(ab_id, 14000.0))
	emit_signal("state_changed")


func debug_jump_to_wave(target_wave: int = 10) -> void:
	if not OS.is_debug_build() or not match_active:
		return
	for e in active_enemies:
		_enemy_pool.release(e)
	active_enemies.clear()
	spawn_queue.clear()
	current_wave = maxi(0, target_wave - 1)
	wave_in_progress = false
	inter_wave_timer = 0.0
	_start_next_wave()


func _charge_abilities_from_damage(hp_dmg: float, shield_dmg: float) -> void:
	if unlocked_abilities.is_empty():
		return
	var total: float = hp_dmg + shield_dmg
	if total <= 0.0:
		return
	var hp_mult: float = maxf(1.0, EnemyData.wave_hp_multiplier(maxi(1, current_wave), difficulty))
	var norm: float = total / hp_mult
	for ab_id in unlocked_abilities:
		var cap: float = float(ABILITY_COSTS.get(ab_id, 14000.0))
		ability_charge[ab_id] = minf(cap, float(ability_charge.get(ab_id, 0.0)) + norm)


func get_ability_progress(ab_id: String) -> float:
	var cap: float = float(ABILITY_COSTS.get(ab_id, 14000.0))
	if cap <= 0.0:
		return 1.0
	return clampf(float(ability_charge.get(ab_id, 0.0)) / cap, 0.0, 1.0)


func is_ability_ready(ab_id: String) -> bool:
	return unlocked_abilities.has(ab_id) and get_ability_progress(ab_id) >= 1.0


func trigger_ability(ab_id: String, target_row: int = -1) -> bool:
	if not match_active or map_data == null or not is_ability_ready(ab_id):
		return false
	ability_charge[ab_id] = 0.0
	pending_ability_id = ""
	var map_w: float = float(map_data.width * MapData.TILE_SIZE)
	var map_h: float = float(map_data.height * MapData.TILE_SIZE)

	match ab_id:
		"airstrike":
			var row: int = clampi(target_row if target_row >= 0 else int(map_data.height / 2), 0, map_data.height - 1)
			var row_y: float = (float(row) + 0.5) * float(MapData.TILE_SIZE)
			active_aircraft.append({
				"kind": "airstrike",
				"pos": Vector2(map_w + 24.0, row_y),
				"speed": 260.0,
				"last_bomb_x": map_w + 48.0,
			})
			_play_sfx("airstrike_jet")
		"overboost":
			ability_overboost_timer = 5.0
			_play_sfx("overboost_on")
		"plasma_bomb":
			active_aircraft.append({
				"kind": "plasma_bomb",
				"pos": Vector2(map_w + 32.0, map_h * 0.5),
				"speed": 150.0,
				"detonated": false,
			})
			_play_sfx("airstrike_jet")
		_:
			return false
	emit_signal("state_changed")
	return true


func _update_aircraft(dt: float) -> void:
	if active_aircraft.is_empty() or map_data == null:
		return
	var map_w: float = float(map_data.width * MapData.TILE_SIZE)
	var hp_mult: float = maxf(1.0, EnemyData.wave_hp_multiplier(maxi(1, current_wave), difficulty))
	var i: int = active_aircraft.size() - 1
	while i >= 0:
		var ac: Dictionary = active_aircraft[i]
		var pos: Vector2 = ac["pos"]
		pos.x -= float(ac["speed"]) * dt
		ac["pos"] = pos

		if ac["kind"] == "airstrike":
			var last_x: float = float(ac["last_bomb_x"])
			if pos.x <= map_w and pos.x >= 0.0 and last_x - pos.x >= float(MapData.TILE_SIZE):
				ac["last_bomb_x"] = pos.x
				_add_flash_vfx(pos, 15.0, Color(1.0, 0.45, 0.12, 0.9), 0.25)
				var bomb_dmg: float = 220.0 * hp_mult
				for e in active_enemies:
					if e.active and e.hp > 0.0 and e.position.distance_to(pos) <= 26.0:
						e.hp = maxf(0.0, e.hp - bomb_dmg)
				napalm_zones.append({
					"pos": pos,
					"timer": 4.0,
					"tick": 0.25,
					"tower_id": 0,
					"dps": 28.0 * hp_mult,
				})
		elif ac["kind"] == "plasma_bomb" and not bool(ac["detonated"]):
			if pos.x <= map_w * 0.5:
				ac["detonated"] = true
				vfx_screen_flash_timer = 0.65
				_play_sfx("plasma_boom")
				var plasma_dmg: float = 450.0 * hp_mult
				for e in active_enemies:
					if e.active and e.hp > 0.0:
						e.shield = 0.0
						e.hp = maxf(0.0, e.hp - plasma_dmg)
						if e.hp > 0.0:
							e.apply_status(StatusEffect.Type.EMP_STUN, 3.0, 1.0)

		if pos.x < -48.0:
			active_aircraft.remove_at(i)
		i -= 1


func sell_tower(t: Tower) -> int:
	if t == null:
		return 0
	var lv1_cost: int = int(TowerData.get_def(t.class_id)["build_cost"])
	var refund: int = int(round(float(lv1_cost) * 0.60))
	coins += refund
	telemetry.coins_earned_scrap += refund
	_remove_tower(t)
	selected_cell = Vector2i(-1, -1)
	_play_sfx("ui_click")
	emit_signal("state_changed")
	emit_signal("tower_selected", null)
	return refund


func _remove_tower(t: Tower) -> void:
	map_data.occupied_tiles.erase(t.cell)
	tower_by_cell.erase(t.cell)
	_tower_by_id.erase(t.id)
	if t.base_sprite != null:
		t.base_sprite.queue_free()
	if t.top_sprite != null:
		t.top_sprite.queue_free()
	towers.erase(t)
	if selected_tower == t:
		selected_tower = null


# --- VFX & Procedural Pixel-Art Rendering ---

func _add_beam_vfx(from_pt: Vector2, to_pt: Vector2, col: Color, dur: float) -> void:
	if headless_mode:
		return
	vfx_beams.append({"a": from_pt, "b": to_pt, "color": col, "timer": dur, "max_t": dur})


func _add_flash_vfx(pos: Vector2, rad: float, col: Color, dur: float) -> void:
	if headless_mode:
		return
	var actual_dur: float = (2.0 * FIXED_DT) if (throttler != null and throttler.use_flat_flashes()) else dur
	vfx_flashes.append({"pos": pos, "r": rad, "color": col, "timer": actual_dur, "max_t": actual_dur})


func _spawn_floating_dmg(pos: Vector2, amount: float) -> void:
	if headless_mode or amount < 1.0:
		return
	if throttler != null and not throttler.show_floating_damage():
		return
	vfx_floating_texts.append({"pos": pos + Vector2(0, -6), "text": "%d" % int(round(amount)), "timer": 0.45})


func _update_vfx(delta: float) -> void:
	var i: int = vfx_beams.size() - 1
	while i >= 0:
		vfx_beams[i]["timer"] = float(vfx_beams[i]["timer"]) - delta
		if float(vfx_beams[i]["timer"]) <= 0.0:
			vfx_beams.remove_at(i)
		i -= 1
	i = vfx_flashes.size() - 1
	while i >= 0:
		vfx_flashes[i]["timer"] = float(vfx_flashes[i]["timer"]) - delta
		if float(vfx_flashes[i]["timer"]) <= 0.0:
			vfx_flashes.remove_at(i)
		i -= 1
	i = vfx_floating_texts.size() - 1
	while i >= 0:
		vfx_floating_texts[i]["timer"] = float(vfx_floating_texts[i]["timer"]) - delta
		vfx_floating_texts[i]["pos"] = Vector2(vfx_floating_texts[i]["pos"]) + Vector2(0, -14.0 * delta)
		if float(vfx_floating_texts[i]["timer"]) <= 0.0:
			vfx_floating_texts.remove_at(i)
		i -= 1


func _draw() -> void:
	if map_data == null:
		return

	var ts: float = float(MapData.TILE_SIZE)
	var allow_idle: bool = (throttler == null or throttler.allow_idle_animations())

	# 1. Selection cursor (Bright Cyan #00e5ff with corner brackets to contrast with Lv2 Green perimeter)
	if selected_cell.x >= 0:
		var srect := Rect2(Vector2(selected_cell.x * ts, selected_cell.y * ts), Vector2(ts, ts))
		var valid_sel: bool = map_data.is_buildable(selected_cell) or tower_by_cell.has(selected_cell)
		var sel_col: Color = Color(0.0, 0.898, 1.0, 0.98) if valid_sel else Color(0.95, 0.25, 0.25, 0.85)
		draw_rect(srect, Color(sel_col.r, sel_col.g, sel_col.b, 0.35), false, 1.0)
		var blen: float = 4.5
		var x0: float = srect.position.x
		var y0: float = srect.position.y
		var x1: float = srect.end.x
		var y1: float = srect.end.y
		for corner in [
			[Vector2(x0, y0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(x1, y0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(x0, y1), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
			[Vector2(x1, y1), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
		]:
			var c_pt: Vector2 = corner[0]
			draw_line(c_pt, c_pt + corner[1] * blen, sel_col, 1.6)
			draw_line(c_pt, c_pt + corner[2] * blen, sel_col, 1.6)

	if pending_ability_id == "airstrike" and selected_cell.y >= 0:
		var row_y: float = float(selected_cell.y) * ts
		draw_rect(Rect2(0.0, row_y, float(map_data.width) * ts, ts), Color(1.0, 0.35, 0.15, 0.22), true)
		draw_rect(Rect2(0.0, row_y, float(map_data.width) * ts, ts), Color(1.0, 0.55, 0.20, 0.85), false, 1.2)

	# 2. Napalm zones
	for z in napalm_zones:
		draw_circle(z["pos"], 14.0, Color(1.0, 0.38, 0.1, 0.35))

	# 3. Dynamic turret overlays (Tesla crackling arcs, EMP, Overboost, range rings)
	for t in towers:
		var p: Vector2 = t.position
		if ability_overboost_timer > 0.0:
			draw_arc(p, 8.5 + sin(_sim_time * 16.0) * 1.2, 0.0, TAU, 20, Color(0.0, 0.90, 1.0, 0.85), 1.4)
		if t.class_id == TowerData.ClassId.TESLA and allow_idle:
			var arc_phase: float = _sim_time * 18.0 + float(t.id) * 1.7
			for a_idx in range(2):
				var ang: float = arc_phase + float(a_idx) * PI
				var mid_pt: Vector2 = p + Vector2.from_angle(ang + 0.25) * 4.5
				var end_pt: Vector2 = p + Vector2.from_angle(ang - 0.15) * 6.8
				draw_line(p + Vector2.from_angle(ang) * 2.8, mid_pt, Color("#b46cff"), 1.0)
				draw_line(mid_pt, end_pt, Color("#d8b4ff"), 1.0)
		if t.emp_timer > 0.0:
			draw_circle(p, 6.5, Color(0.95, 0.2, 0.35, 0.5))

	if selected_tower != null:
		draw_arc(selected_tower.position, selected_tower.get_range_px(), 0.0, TAU, 36, Color(0.0, 0.898, 1.0, 0.65), 1.0)
	elif preview_class_id >= 0 and preview_cell.x >= 0:
		var p_center: Vector2 = map_data.cell_to_world_center(preview_cell)
		var p_def: Dictionary = TowerData.get_def(preview_class_id)
		var r_tiles: float = float(p_def["range"][0])
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("get_range_multiplier"):
			r_tiles *= float(sm.call("get_range_multiplier"))
		if map_data.get_tile(preview_cell) == MapData.TileType.ELEVATED:
			r_tiles *= 1.10
		var r_px: float = r_tiles * ts
		draw_circle(p_center, r_px, Color(0.25, 0.90, 1.0, 0.10))
		draw_arc(p_center, r_px, 0.0, TAU, 40, Color(0.25, 0.90, 1.0, 0.78), 1.2)
		var min_r_px: float = float(p_def.get("min_range", 0.0)) * ts
		if min_r_px > 0.0:
			draw_arc(p_center, min_r_px, 0.0, TAU, 24, Color(1.0, 0.30, 0.30, 0.65), 1.0)

	# 4. Enemy shield arcs & HP bars
	for e in active_enemies:
		if not e.active:
			continue
		var p: Vector2 = e.position
		if e.is_commander_unit:
			draw_arc(p, e.radius + 2.6, 0.0, TAU, 20, Color(1.0, 0.25, 0.15, 0.9), 1.4)
		if e.shield > 0.0:
			draw_arc(p, e.radius + 1.8, 0.0, TAU, 16, Color(0.35, 0.85, 1.0, 0.85), 1.0)
		var bw: float = e.radius * 2.4
		var hp_pct: float = clampf(e.hp / e.max_hp, 0.0, 1.0)
		draw_rect(Rect2(p + Vector2(-bw * 0.5, -e.radius - 4.0), Vector2(bw, 1.8)), Color(0.08, 0.08, 0.1), true)
		draw_rect(Rect2(p + Vector2(-bw * 0.5, -e.radius - 4.0), Vector2(bw * hp_pct, 1.8)), Color(0.25, 0.95, 0.45), true)

	# 5. Dynamic combat VFX (Railgun beams, Tesla chains, explosions, floating damage)
	for b in vfx_beams:
		draw_line(b["a"], b["b"], b["color"], 1.5)
	for f in vfx_flashes:
		draw_arc(f["pos"], f["r"], 0.0, TAU, 24, f["color"], 1.5)
	var font: Font = ThemeDB.fallback_font
	for ft in vfx_floating_texts:
		draw_string(font, ft["pos"], ft["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 8, Color(1.0, 0.95, 0.65))

	# 6. Futuristic Anime Aircraft & Full-Screen Plasma Shockwave
	for ac in active_aircraft:
		var apos: Vector2 = ac["pos"]
		if ac["kind"] == "airstrike" and _jet_tex != null:
			draw_texture_rect(_jet_tex, Rect2(apos - Vector2(18, 9), Vector2(36, 18)), false)
		elif ac["kind"] == "plasma_bomb" and _bomber_tex != null:
			draw_texture_rect(_bomber_tex, Rect2(apos - Vector2(26, 13), Vector2(52, 26)), false)

	if vfx_screen_flash_timer > 0.0:
		var alpha: float = clampf(vfx_screen_flash_timer / 0.65, 0.0, 1.0)
		var map_w: float = float(map_data.width * MapData.TILE_SIZE)
		var map_h: float = float(map_data.height * MapData.TILE_SIZE)
		draw_rect(Rect2(Vector2(-64, -64), Vector2(map_w + 128, map_h + 128)), Color(0.55, 0.95, 1.0, alpha * 0.62), true)
		var wave_r: float = (1.0 - alpha) * maxf(map_w, map_h) * 0.75
		draw_arc(Vector2(map_w * 0.5, map_h * 0.5), wave_r, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, alpha), 3.0)


func set_build_preview(cell: Vector2i, class_id: int) -> void:
	preview_cell = cell
	preview_class_id = class_id
	if not headless_mode:
		queue_redraw()


func clear_build_preview() -> void:
	if preview_class_id != -1 or preview_cell.x != -1:
		preview_cell = Vector2i(-1, -1)
		preview_class_id = -1
		if not headless_mode:
			queue_redraw()

