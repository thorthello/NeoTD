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

class_name FreeCamera2D
extends Camera2D

## Unconstrained tactical Camera2D with dynamic map limits (+3-tile HUD margin),
## 6px pan deadzone, mouse-wheel zoom, and continuous multi-touch pinch-to-zoom (0.5x - 2.5x).

signal tile_tapped(world_pos: Vector2)

const MIN_ZOOM: float = 0.5
const MAX_ZOOM: float = 2.5
const ZOOM_STEP: float = 0.15
const PAN_DEADZONE_PX: float = 10.0
const HUD_MARGIN_H_TILES: float = 5.5
const HUD_MARGIN_V_TILES: float = 6.5

var _bounds_min: Vector2 = Vector2.ZERO
var _bounds_max: Vector2 = Vector2(480, 270)

var _mouse_down: bool = false
var _mouse_press_pos: Vector2 = Vector2.ZERO
var _is_panning: bool = false

## Active touch points: touch_index -> screen_position
var _touches: Dictionary = {}
var _touch_press_pos: Vector2 = Vector2.ZERO
var _touch_is_panning: bool = false
var _prev_pinch_dist: float = 0.0


func configure_for_map(map_data: MapData) -> void:
	var ts: float = float(MapData.TILE_SIZE)
	var margin_x: float = HUD_MARGIN_H_TILES * ts
	var margin_y: float = HUD_MARGIN_V_TILES * ts
	var map_w: float = float(map_data.width) * ts
	var map_h: float = float(map_data.height) * ts

	_bounds_min = Vector2(-margin_x, -margin_y)
	_bounds_max = Vector2(map_w + margin_x, map_h + margin_y)

	limit_left = int(_bounds_min.x)
	limit_top = int(_bounds_min.y)
	limit_right = int(_bounds_max.x)
	limit_bottom = int(_bounds_max.y)

	zoom = Vector2.ONE
	position = Vector2(map_w * 0.5, map_h * 0.5)
	_clamp_position()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_set_zoom_scalar(zoom.x + ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_zoom_scalar(zoom.x - ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_down = true
				_mouse_press_pos = mb.position
				_is_panning = false
			else:
				if _mouse_down and not _is_panning:
					emit_signal("tile_tapped", get_global_mouse_position())
				_mouse_down = false
				_is_panning = false

	elif event is InputEventMouseMotion and _mouse_down:
		var mm: InputEventMouseMotion = event
		if not _is_panning and mm.position.distance_to(_mouse_press_pos) > PAN_DEADZONE_PX:
			_is_panning = true
		if _is_panning:
			position -= mm.relative / zoom.x
			_clamp_position()

	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_touch_press_pos = st.position
				_touch_is_panning = false
			elif _touches.size() == 2:
				_prev_pinch_dist = _get_pinch_distance()
				_touch_is_panning = true
		else:
			if _touches.size() == 1 and not _touch_is_panning and _touches.has(st.index):
				var world_pt: Vector2 = get_canvas_transform().affine_inverse() * st.position
				emit_signal("tile_tapped", world_pt)
			_touches.erase(st.index)
			if _touches.size() < 2:
				_prev_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			if not _touch_is_panning and sd.position.distance_to(_touch_press_pos) > PAN_DEADZONE_PX:
				_touch_is_panning = true
			if _touch_is_panning:
				position -= sd.relative / zoom.x
				_clamp_position()
		elif _touches.size() >= 2:
			var curr_dist: float = _get_pinch_distance()
			if _prev_pinch_dist > 1.0 and curr_dist > 1.0:
				var factor: float = curr_dist / _prev_pinch_dist
				_set_zoom_scalar(zoom.x * factor)
			_prev_pinch_dist = curr_dist


func _get_pinch_distance() -> float:
	var keys := _touches.keys()
	if keys.size() < 2:
		return 0.0
	var p1: Vector2 = _touches[keys[0]]
	var p2: Vector2 = _touches[keys[1]]
	return p1.distance_to(p2)


func _set_zoom_scalar(val: float) -> void:
	var clamped: float = clampf(val, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(clamped, clamped)
	_clamp_position()


func _clamp_position() -> void:
	position.x = clampf(position.x, _bounds_min.x, _bounds_max.x)
	position.y = clampf(position.y, _bounds_min.y, _bounds_max.y)
