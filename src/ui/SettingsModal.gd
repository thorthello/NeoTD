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
## Uses a full-rect dimmed backdrop + SafeArea MarginContainer + CenterContainer
## so it stays dead-center across all desktop and mobile aspect ratios.

signal closed
signal save_imported

var _safe_margin: MarginContainer = null
var _panel: PanelContainer = null
var _sfx_toggle: Button = null
var _sfx_slider: HSlider = null
var _sfx_pct: Label = null
var _bgm_toggle: Button = null
var _bgm_slider: HSlider = null
var _bgm_pct: Label = null
var _dev_row: HBoxContainer = null
var _backup_box: VBoxContainer = null
var _backup_status: Label = null
var _confirm_row: HBoxContainer = null
var _pending_import: Dictionary = {}
var _export_dialog: FileDialog = null
var _import_dialog: FileDialog = null
var _sim: SimulationManager = null
var _syncing: bool = false


func bind_simulation(p_sim: SimulationManager) -> void:
	_sim = p_sim
	if _dev_row != null:
		_dev_row.visible = OS.is_debug_build() and (_sim != null)
	if _backup_box != null:
		_backup_box.visible = (_sim == null)
	_update_layout_bounds()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func open() -> void:
	_update_layout_bounds()
	sync_from_audio_manager()
	if _dev_row != null:
		_dev_row.visible = OS.is_debug_build() and (_sim != null)
	if _backup_box != null:
		_backup_box.visible = (_sim == null)
	if _backup_status != null:
		_backup_status.text = "SAVE DATA // BACKUP (.JSON)"
		_backup_status.add_theme_color_override("font_color", Color("#e09f24"))
	if _confirm_row != null:
		_confirm_row.visible = false
	_pending_import = {}
	visible = true


func close() -> void:
	visible = false
	emit_signal("closed")


func _on_viewport_resized() -> void:
	_update_layout_bounds()


func _update_layout_bounds() -> void:
	if _safe_margin != null and get_viewport() != null:
		SafeAreaHelper.apply_to_margin_container(_safe_margin, get_viewport())
	if _panel != null:
		var vp_size: Vector2 = get_viewport_rect().size
		if vp_size.x <= 0.0 or vp_size.y <= 0.0:
			vp_size = Vector2(480.0, 270.0)
		var target_w: float = minf(vp_size.x * 0.78, 360.0)
		var base_h: float = 195.0 if (_sim == null) else 160.0
		var target_h: float = minf(vp_size.y * 0.82, base_h)
		_panel.custom_minimum_size = Vector2(target_w, target_h)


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
	# Full-screen semi-transparent backdrop that blocks map/menu tap-through
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.05, 0.08, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	# Display Safe Area wrapper
	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_margin)

	# CenterContainer guarantees dead-center modal placement on every aspect ratio
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(center)

	_panel = PanelContainer.new()
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#131920")
	modal_sb.border_color = Color("#e09f24")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", modal_sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "TERMINAL SETTINGS // AUDIO"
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
	sfx_lbl.custom_minimum_size = Vector2(34, 0)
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
	bgm_lbl.custom_minimum_size = Vector2(34, 0)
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

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Save Data Backup section (visible in MainMenu only, _sim == null)
	_backup_box = VBoxContainer.new()
	_backup_box.visible = (_sim == null)
	_backup_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_backup_box)

	_backup_status = Label.new()
	_backup_status.text = "SAVE DATA // BACKUP (.JSON)"
	_backup_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backup_status.add_theme_font_size_override("font_size", 7)
	_backup_status.add_theme_color_override("font_color", Color("#e09f24"))
	_backup_box.add_child(_backup_status)

	var backup_btns := HBoxContainer.new()
	backup_btns.add_theme_constant_override("separation", 6)
	_backup_box.add_child(backup_btns)

	var exp_btn := Button.new()
	exp_btn.text = "[ EXPORT .JSON ]"
	exp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_btn.custom_minimum_size = Vector2(0, 20)
	exp_btn.add_theme_font_size_override("font_size", 7)
	exp_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		if _confirm_row != null:
			_confirm_row.visible = false
		if _export_dialog != null:
			_export_dialog.current_file = "neotd_backup.json"
			_export_dialog.popup_centered_ratio(0.75)
	)
	backup_btns.add_child(exp_btn)

	var imp_btn := Button.new()
	imp_btn.text = "[ IMPORT .JSON ]"
	imp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_btn.custom_minimum_size = Vector2(0, 20)
	imp_btn.add_theme_font_size_override("font_size", 7)
	imp_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		if _confirm_row != null:
			_confirm_row.visible = false
		if _import_dialog != null:
			_import_dialog.popup_centered_ratio(0.75)
	)
	backup_btns.add_child(imp_btn)

	_confirm_row = HBoxContainer.new()
	_confirm_row.visible = false
	_confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm_row.add_theme_constant_override("separation", 6)
	_backup_box.add_child(_confirm_row)

	var yes_btn := Button.new()
	yes_btn.text = "[ YES, OVERWRITE ]"
	yes_btn.custom_minimum_size = Vector2(96, 20)
	yes_btn.add_theme_font_size_override("font_size", 7)
	yes_btn.pressed.connect(func() -> void:
		if not _pending_import.is_empty():
			SaveManager.apply_imported_data(_pending_import)
			_pending_import = {}
			_confirm_row.visible = false
			_backup_status.text = "Backup restored successfully!"
			_backup_status.add_theme_color_override("font_color", Color("#38d973"))
			AudioManager.play_sfx("ui_upgrade")
			emit_signal("save_imported")
	)
	_confirm_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "[ CANCEL ]"
	no_btn.custom_minimum_size = Vector2(68, 20)
	no_btn.add_theme_font_size_override("font_size", 7)
	no_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_pending_import = {}
		_confirm_row.visible = false
		_backup_status.text = "Import cancelled."
		_backup_status.add_theme_color_override("font_color", Color("#9fb0c2"))
	)
	_confirm_row.add_child(no_btn)

	_export_dialog = FileDialog.new()
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.use_native_dialog = true
	_export_dialog.filters = PackedStringArray(["*.json ; NeoTD Save JSON"])
	_export_dialog.file_selected.connect(_on_export_file_selected)
	add_child(_export_dialog)

	_import_dialog = FileDialog.new()
	_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_import_dialog.use_native_dialog = true
	_import_dialog.filters = PackedStringArray(["*.json ; NeoTD Save JSON"])
	_import_dialog.file_selected.connect(_on_import_file_selected)
	add_child(_import_dialog)

	if OS.is_debug_build():
		_dev_row = HBoxContainer.new()
		_dev_row.visible = (_sim != null)
		_dev_row.add_theme_constant_override("separation", 4)
		vbox.add_child(_dev_row)

		var dev_coins := Button.new()
		dev_coins.text = "[ +1000 C ]"
		dev_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dev_coins.add_theme_font_size_override("font_size", 7)
		dev_coins.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_upgrade")
			if _sim != null:
				_sim.debug_grant_coins(1000)
		)
		_dev_row.add_child(dev_coins)

		var dev_ab := Button.new()
		dev_ab.text = "[ CHARGE SKILLS ]"
		dev_ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dev_ab.add_theme_font_size_override("font_size", 7)
		dev_ab.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_upgrade")
			if _sim != null:
				_sim.debug_charge_abilities()
		)
		_dev_row.add_child(dev_ab)

		var dev_w10 := Button.new()
		dev_w10.text = "[ WAVE 10 ]"
		dev_w10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dev_w10.add_theme_font_size_override("font_size", 7)
		dev_w10.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			close()
			if _sim != null:
				_sim.debug_jump_to_wave(10)
		)
		_dev_row.add_child(dev_w10)

	var close_btn := Button.new()
	close_btn.text = "[ CLOSE ]"
	close_btn.custom_minimum_size = Vector2(0, 24)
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

	_update_layout_bounds()
	sync_from_audio_manager()


func _on_export_file_selected(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_backup_status.text = "Error: could not write file."
		_backup_status.add_theme_color_override("font_color", Color("#d93829"))
		return
	f.store_string(SaveManager.export_backup_json())
	f.close()
	AudioManager.play_sfx("ui_upgrade")
	_backup_status.text = "Exported: %s" % path.get_file()
	_backup_status.add_theme_color_override("font_color", Color("#38d973"))


func _on_import_file_selected(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_backup_status.text = "Error: could not read file."
		_backup_status.add_theme_color_override("font_color", Color("#d93829"))
		return
	var text := f.get_as_text()
	f.close()
	var res: Dictionary = SaveManager.parse_backup_json(text)
	if not bool(res.get("ok", false)):
		_backup_status.text = String(res.get("error", "Invalid save file."))
		_backup_status.add_theme_color_override("font_color", Color("#d93829"))
		return
	_pending_import = res.get("data", {})
	_backup_status.text = "Restore (%s)? Overwrites current!" % String(res.get("summary", ""))
	_backup_status.add_theme_color_override("font_color", Color("#e09f24"))
	_confirm_row.visible = true
