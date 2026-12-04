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

class_name VisualThrottler
extends Node

## Dynamic Visual Throttling (80% Frame Budget).
## Monitors TIME_PROCESS + TIME_PHYSICS_PROCESS.
## > 13.3 ms for 15 consecutive frames -> steps down visual fidelity (Level 1, then Level 2).
## < 9.5 ms stably for 2.0 seconds -> restores visual fidelity one level at a time.

signal fidelity_changed(new_level: int)

const HIGH_FRAME_BUDGET_MS: float = 13.3
const RESTORE_THRESHOLD_MS: float = 9.5
const CONSECUTIVE_OVER_FRAMES: int = 30
const RESTORE_STABLE_SECONDS: float = 2.0

## 0 = Full Fidelity, 1 = Reduced (no floating dmg, half particles), 2 = Minimal (flat 2-frame flashes, no idle anims)
var throttle_level: int = 0
var last_frame_ms: float = 0.0
var is_gameplay_paused: bool = false

var _over_budget_streak: int = 0
var _under_budget_timer: float = 0.0
var _warmup_frames: int = 45


func _process(delta: float) -> void:
	if is_gameplay_paused:
		_over_budget_streak = 0
		return
	if _warmup_frames > 0:
		_warmup_frames -= 1
		return

	var proc_sec: float = Performance.get_monitor(Performance.TIME_PROCESS)
	var phys_sec: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	last_frame_ms = (proc_sec + phys_sec) * 1000.0

	if last_frame_ms > HIGH_FRAME_BUDGET_MS:
		_over_budget_streak += 1
		_under_budget_timer = 0.0
		if _over_budget_streak >= CONSECUTIVE_OVER_FRAMES and throttle_level < 2:
			throttle_level += 1
			_over_budget_streak = 0
			emit_signal("fidelity_changed", throttle_level)
	elif last_frame_ms < RESTORE_THRESHOLD_MS:
		_over_budget_streak = 0
		if throttle_level > 0:
			_under_budget_timer += delta
			if _under_budget_timer >= RESTORE_STABLE_SECONDS:
				throttle_level -= 1
				_under_budget_timer = 0.0
				emit_signal("fidelity_changed", throttle_level)
	else:
		_over_budget_streak = 0
		_under_budget_timer = maxf(0.0, _under_budget_timer - delta * 0.5)


func show_floating_damage() -> bool:
	return throttle_level == 0


func particle_multiplier() -> float:
	if throttle_level == 0:
		return 1.0
	if throttle_level == 1:
		return 0.5
	return 0.0


func use_flat_flashes() -> bool:
	return throttle_level >= 2


func allow_idle_animations() -> bool:
	return throttle_level < 2
