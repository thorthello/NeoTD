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

class_name SettingsModal
extends Control

## Reusable 1990s mecha-terminal Settings modal overlay for MainMenu and BattleHUD.
## Blocks input tap-through behind the modal and persists changes via AudioManager/SaveManager.

signal closed

var _sfx_toggle: Button = null
var _sfx_slider: HSlider = null
var _sfx_pct: Label = null
var _bgm_toggle: Button = null
var _bgm_slider: HSlider = null
var _bgm_pct: Label = null
var _syncing: bool = false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open() -> void:
	sync_from_audio_manager()
	visible = true


func close() -> void:
	visible = false
	emit_signal("closed")


func sync_from_audio_manager() -> void:
	_syncing = true
	if _sfx_toggle != null:
		_sfx_toggle.text = "[ ON ]" if AudioManager.sfx_enabled else "[ MUTED ]"
	if _sfx_slider != null:
		_sfx_slider.value = round(AudioManager.sfx_volume * 100.0)
	if _sfx_pct != null:
		_sfx_pct.text = "%d%%" % int(round(AudioManager.sfx_volume * 100.0))
	if _bgm_toggle != null:
		_bgm_toggle.text = "[ ON ]" if AudioManager.music_enabled else "[ MUTED ]"
	if _bgm_slider != null:
		_bgm_slider.value = round(AudioManager.music_volume * 100.0)
	if _bgm_pct != null:
		_bgm_pct.text = "%d%%" % int(round(AudioManager.music_volume * 100.0))
	_syncing = false


func _build_ui() -> void:
	# Dimmed backdrop that blocks map/menu tap-through while modal is open
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.06, 0.09, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var panel := PanelContainer.new()
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#131920")
	modal_sb.border_color = Color("#e09f24")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", modal_sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(310, 175)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "TERMINAL SETTINGS // AUDIO & THEME"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color("#e09f24"))
	vbox.add_child(lbl)

	# Sound Effects (SFX) Row
	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 6)
	vbox.add_child(sfx_row)

	var sfx_lbl := Label.new()
	sfx_lbl.text = "SFX"
	sfx_lbl.custom_minimum_size = Vector2(36, 0)
	sfx_lbl.add_theme_font_size_override("font_size", 8)
	sfx_row.add_child(sfx_lbl)

	_sfx_toggle = Button.new()
	_sfx_toggle.custom_minimum_size = Vector2(56, 20)
	_sfx_toggle.add_theme_font_size_override("font_size", 7)
	sfx_row.add_child(_sfx_toggle)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 100.0
	_sfx_slider.step = 5.0
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_row.add_child(_sfx_slider)

	_sfx_pct = Label.new()
	_sfx_pct.custom_minimum_size = Vector2(32, 0)
	_sfx_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_pct.add_theme_font_size_override("font_size", 8)
	sfx_row.add_child(_sfx_pct)

	_sfx_toggle.pressed.connect(func() -> void:
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		_sfx_toggle.text = "[ ON ]" if AudioManager.sfx_enabled else "[ MUTED ]"
		AudioManager.play_sfx("ui_click")
	)
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		if _syncing:
			return
		_sfx_pct.text = "%d%%" % int(v)
		AudioManager.set_sfx_volume(v / 100.0)
		AudioManager.play_sfx("ui_click")
	)

	# Retro Music (BGM) Row
	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 6)
	vbox.add_child(bgm_row)

	var bgm_lbl := Label.new()
	bgm_lbl.text = "BGM"
	bgm_lbl.custom_minimum_size = Vector2(36, 0)
	bgm_lbl.add_theme_font_size_override("font_size", 8)
	bgm_row.add_child(bgm_lbl)

	_bgm_toggle = Button.new()
	_bgm_toggle.custom_minimum_size = Vector2(56, 20)
	_bgm_toggle.add_theme_font_size_override("font_size", 7)
	bgm_row.add_child(_bgm_toggle)

	_bgm_slider = HSlider.new()
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 100.0
	_bgm_slider.step = 5.0
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_row.add_child(_bgm_slider)

	_bgm_pct = Label.new()
	_bgm_pct.custom_minimum_size = Vector2(32, 0)
	_bgm_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bgm_pct.add_theme_font_size_override("font_size", 8)
	bgm_row.add_child(_bgm_pct)

	_bgm_toggle.pressed.connect(func() -> void:
		AudioManager.set_music_enabled(not AudioManager.music_enabled)
		_bgm_toggle.text = "[ ON ]" if AudioManager.music_enabled else "[ MUTED ]"
		AudioManager.play_sfx("ui_click")
	)
	_bgm_slider.value_changed.connect(func(v: float) -> void:
		if _syncing:
			return
		_bgm_pct.text = "%d%%" % int(v)
		AudioManager.set_music_volume(v / 100.0)
	)

	# Theme Preset Row
	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 4)
	vbox.add_child(theme_row)
	for t_id in ["patrol_orange", "eva_unit", "rx_tactical"]:
		var btn := Button.new()
		btn.text = t_id.to_upper()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			SaveManager.set_active_theme(t_id)
		)
		theme_row.add_child(btn)

	var close_btn := Button.new()
	close_btn.text = "[ CLOSE ]"
	close_btn.custom_minimum_size = Vector2(0, 22)
	close_btn.add_theme_font_size_override("font_size", 8)
	var close_sb := StyleBoxFlat.new()
	close_sb.bg_color = Color("#232d3b")
	close_sb.border_color = Color("#e09f24")
	close_sb.set_border_width_all(1)
	close_sb.content_margin_left = 4
	close_sb.content_margin_right = 4
	close_sb.content_margin_top = 2
	close_sb.content_margin_bottom = 2
	close_btn.add_theme_stylebox_override("normal", close_sb)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		close()
	)
	vbox.add_child(close_btn)

	sync_from_audio_manager()
