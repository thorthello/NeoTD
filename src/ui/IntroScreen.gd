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

class_name IntroScreen
extends Control

## 1990s Retro Title / Intro Screen displaying intro_screen.png with safe-area
## blinking prompt, fade-in/out transitions, and zero per-frame _process() overhead.

const INTRO_ART_PATH: String = "res://assets/sprites/intro_screen.png"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"

var _prompt_lbl: Label = null
var _fade_rect: ColorRect = null
var _transitioning: bool = false


func _ready() -> void:
	_build_ui()
	_play_fade_in()


func _build_ui() -> void:
	set_anchors_preset(PRESET_FULL_RECT)

	var bg_art := TextureRect.new()
	bg_art.set_anchors_preset(PRESET_FULL_RECT)
	bg_art.texture = load(INTRO_ART_PATH)
	bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg_art)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_preset(PRESET_FULL_RECT)
	add_child(safe_mc)
	SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 8)
	get_viewport().size_changed.connect(func() -> void: SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 8))

	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_mc.add_child(overlay)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "PRESS ANY KEY OR TAP SCREEN TO START"
	_prompt_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_lbl.offset_top = -24
	_prompt_lbl.offset_bottom = -8
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 9)
	_prompt_lbl.add_theme_color_override("font_color", Color("#ffd86b"))
	_prompt_lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.07, 0.09, 0.95))
	_prompt_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_prompt_lbl.add_theme_constant_override("shadow_offset_y", 1)
	overlay.add_child(_prompt_lbl)

	var ver_lbl := Label.new()
	var app_ver: String = String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	ver_lbl.text = "v%s // GNU AGPLv3" % app_ver
	ver_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver_lbl.add_theme_font_size_override("font_size", 7)
	ver_lbl.add_theme_color_override("font_color", Color("#9fb0c2"))
	overlay.add_child(ver_lbl)

	# Lightweight Timer-driven blink (zero _process() CPU overhead)
	var blink_timer := Timer.new()
	blink_timer.wait_time = 0.55
	blink_timer.autostart = true
	blink_timer.timeout.connect(func() -> void:
		if is_instance_valid(_prompt_lbl) and not _transitioning:
			_prompt_lbl.visible = not _prompt_lbl.visible
	)
	add_child(blink_timer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.05, 0.07, 0.09, 1.0)
	_fade_rect.set_anchors_preset(PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _play_fade_in() -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.4)


func _input(event: InputEvent) -> void:
	if _transitioning:
		return
	var triggered: bool = false
	if event is InputEventKey and event.pressed and not event.echo:
		triggered = true
	elif event is InputEventMouseButton and event.pressed:
		triggered = true
	elif event is InputEventScreenTouch and event.pressed:
		triggered = true

	if triggered:
		_start_transition()


func _start_transition() -> void:
	_transitioning = true
	_prompt_lbl.visible = true
	AudioManager.play_sfx("ui_click")
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.25)
	tw.tween_callback(func() -> void:
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	)
