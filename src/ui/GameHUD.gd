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

class_name GameHUD
extends CanvasLayer

## Minimalist 1990s mecha-industrial HUD with:
## - Octagonal Coin (C) indicator, Base HP, Wave counter, FPS/Throttle badge
## - Tactical Pause [||], Speed Toggle [1x/2x/3x], [NEXT WAVE +C]
## - Two-tap confirmation contextual dock for building and upgrading turrets

signal exit_requested

var sim: SimulationManager = null

var _wave_label: Label = null
var _hp_label: Label = null
var _hp_bar_ctrl: Control = null
var _coin_label: Label = null
var _pause_btn: Button = null
var _speed_btn: Button = null
var _next_wave_btn: Button = null
var _auto_wave_btn: Button = null
var _gadget_btn: Button = null
var _mute_btn: Button = null
var _dock_panel: PanelContainer = null
var _dock_title: Label = null
var _dock_buttons_box: HBoxContainer = null
var _exit_btn: Button = null
var _set_btn: Button = null
var _settings_modal: SettingsModal = null
var _pre_settings_paused: bool = false
var _pre_settings_speed: int = 1
var _exit_confirm_modal: Control = null
var _pre_exit_paused: bool = false
var _pre_exit_speed: int = 1

var _pending_action_key: String = ""
var _pending_cell: Vector2i = Vector2i(-1, -1)
var _pending_tower: Tower = null
var _turret_icons: Dictionary = {}
var _coin_icon_tex: Texture2D = null
var _comms_overlay: Control = null
var _comms_panel: PanelContainer = null
var _comms_portrait: TextureRect = null
var _comms_callsign_lbl: Label = null
var _comms_msg_lbl: Label = null
var _comms_prompt_lbl: Label = null
var _operator_tex: Texture2D = null
var _dispatch_tex: Texture2D = null
var _comms_blink_time: float = 0.0
var _pre_comms_paused: bool = false
var _pre_comms_speed: int = 1
var _abilities_box: VBoxContainer = null
var _ability_icons: Dictionary = {}
var _ability_slots: Dictionary = {}


func _ready() -> void:
	_build_turret_icons()
	_build_ui()


func _process(delta: float) -> void:
	if _comms_overlay != null and _comms_overlay.visible:
		_update_comms_position()
		_comms_blink_time += delta
		if _comms_prompt_lbl != null:
			_comms_prompt_lbl.modulate.a = 1.0 if fmod(_comms_blink_time, 0.9) < 0.55 else 0.30
	if sim != null and sim.match_active and not _ability_slots.is_empty():
		_refresh_ability_slots()


func _input(event: InputEvent) -> void:
	if _comms_overlay != null and _comms_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			_dismiss_comms_vignette()


func bind_simulation(p_sim: SimulationManager) -> void:
	sim = p_sim
	if not sim.state_changed.is_connected(_refresh):
		sim.state_changed.connect(_refresh)
	if not sim.inter_wave_tick.is_connected(_on_inter_wave_tick):
		sim.inter_wave_tick.connect(_on_inter_wave_tick)
	if sim.throttler != null and not sim.throttler.fidelity_changed.is_connected(_on_fidelity_changed):
		sim.throttler.fidelity_changed.connect(_on_fidelity_changed)
	if not sim.tower_selected.is_connected(_on_tower_selected):
		sim.tower_selected.connect(_on_tower_selected)
	if not sim.tile_selected.is_connected(_on_tile_selected):
		sim.tile_selected.connect(_on_tile_selected)
	if not sim.commander_incoming.is_connected(_on_commander_incoming):
		sim.commander_incoming.connect(_on_commander_incoming)
	if not sim.mission_intro_brief.is_connected(_on_mission_intro_brief):
		sim.mission_intro_brief.connect(_on_mission_intro_brief)
	if _settings_modal != null:
		_settings_modal.bind_simulation(sim)
	_rebuild_ability_slots()
	_refresh()


func _on_inter_wave_tick(_seconds_left: int) -> void:
	_refresh_wave_button()


func _on_fidelity_changed(_new_level: int) -> void:
	_refresh()


func _build_turret_icons() -> void:
	var atlas_tex: Texture2D = load("res://assets/sprites/neotd_atlas.png")
	if atlas_tex == null:
		return
	var coin_at := AtlasTexture.new()
	coin_at.atlas = atlas_tex
	coin_at.region = Rect2(5 * 32, 2 * 32, 32, 32)
	_coin_icon_tex = coin_at

	var atlas_img: Image = atlas_tex.get_image()
	if atlas_img == null:
		return
	var ped_rect := Rect2i(0, 3 * 32, 32, 32)

	var col_map := {
		TowerData.ClassId.VULCAN: 1,
		TowerData.ClassId.RAILGUN: 2,
		TowerData.ClassId.MORTAR: 3,
		TowerData.ClassId.FROST: 4,
		TowerData.ClassId.TESLA: 5,
	}
	for cid in col_map.keys():
		var comp := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		comp.fill(Color(0, 0, 0, 0))
		comp.blend_rect(atlas_img, ped_rect, Vector2i.ZERO)
		var top_rect := Rect2i(int(col_map[cid]) * 32, 3 * 32, 32, 32)
		comp.blend_rect(atlas_img, top_rect, Vector2i.ZERO)
		_turret_icons[cid] = ImageTexture.create_from_image(comp)

	var ab_tex: Texture2D = _load_portrait_tex("res://assets/sprites/abilities_atlas.png")
	if ab_tex != null:
		var ab_names := ["airstrike", "overboost", "plasma_bomb"]
		for i in range(ab_names.size()):
			var at := AtlasTexture.new()
			at.atlas = ab_tex
			at.region = Rect2(i * 32, 0, 32, 32)
			_ability_icons[ab_names[i]] = at


func _make_panel_style(border_col: Color = Color("#4a5868")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#181e26")
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _make_mecha_btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb


func _style_mecha_button(btn: Button, border_col: Color = Color("#4a5a6e")) -> void:
	btn.add_theme_stylebox_override("normal", _make_mecha_btn_style(Color("#19212c"), border_col))
	btn.add_theme_stylebox_override("hover", _make_mecha_btn_style(Color("#253142"), Color("#e88a24")))
	btn.add_theme_stylebox_override("pressed", _make_mecha_btn_style(Color("#3a2814"), Color("#ffd86b")))
	btn.add_theme_stylebox_override("disabled", _make_mecha_btn_style(Color("#12171f"), Color("#2c3542")))


func _draw_top_cockpit_bg(ctrl: Control) -> void:
	var w: float = ctrl.size.x
	var h: float = ctrl.size.y
	# Main dark gunmetal cockpit bar
	ctrl.draw_rect(Rect2(0, 0, w, h), Color("#0f141b"), true)
	ctrl.draw_line(Vector2(0, h - 1.0), Vector2(w, h - 1.0), Color("#e88a24"), 1.0)
	# Hazard corner ticks
	ctrl.draw_rect(Rect2(0, 0, 3, h - 1), Color("#d99b1e"), true)
	ctrl.draw_rect(Rect2(w - 3, 0, 3, h - 1), Color("#d99b1e"), true)
	# Fixed pod frames: Wave (28..114), Base HP (118..224), Coin (228..296)
	for pod in [
		[Rect2(28, 3, 86, 20), Color("#e88a24")],
		[Rect2(118, 2, 106, 22), Color("#4a5a6e")],
		[Rect2(228, 3, 68, 20), Color("#d99b1e")],
	]:
		ctrl.draw_rect(pod[0], Color("#161d26"), true)
		ctrl.draw_rect(pod[0], pod[1], false, 1.0)


func _draw_segmented_hp(ctrl: Control) -> void:
	var w: float = ctrl.size.x
	var h: float = ctrl.size.y
	ctrl.draw_rect(Rect2(0, 0, w, h), Color("#141920"), true)
	ctrl.draw_rect(Rect2(0, 0, w, h), Color("#3a4654"), false, 1.0)
	var ratio: float = 1.0
	if sim != null and sim.max_base_hp > 0:
		ratio = clampf(float(sim.base_hp) / float(sim.max_base_hp), 0.0, 1.0)
	var segments: int = 10
	var filled: int = int(ceil(ratio * float(segments)))
	var seg_w: float = (w - 4.0 - float(segments - 1)) / float(segments)
	for i in range(segments):
		var sx: float = 2.0 + float(i) * (seg_w + 1.0)
		var col: Color = Color("#e03c2d") if i < filled else Color("#242b35")
		ctrl.draw_rect(Rect2(sx, 2.0, seg_w, h - 4.0), col, true)


func _draw_coin_icon(ctrl: Control) -> void:
	var c := Vector2(7, 7)
	var r: float = 6.0
	var pts := PackedVector2Array()
	for i in range(8):
		var ang: float = (float(i) + 0.5) * (TAU / 8.0)
		pts.append(c + Vector2.from_angle(ang) * r)
	ctrl.draw_colored_polygon(pts, Color("#d9921e"))
	ctrl.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#ffe07d"), 1.0)
	var font: Font = ThemeDB.fallback_font
	ctrl.draw_string(font, Vector2(4.2, 10.2), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#1a1205"))


func _build_ui() -> void:
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	SafeAreaHelper.apply_to_margin_container(root, get_viewport())
	get_viewport().size_changed.connect(func() -> void: SafeAreaHelper.apply_to_margin_container(root, get_viewport()))

	var ui_layer := Control.new()
	ui_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui_layer)

	# Top tactical mecha-industrial cockpit bar (fixed 480x26 layout)
	var top_panel := Control.new()
	ui_layer.add_child(top_panel)
	top_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_panel.custom_minimum_size = Vector2(0, 26)
	top_panel.offset_bottom = 26
	top_panel.draw.connect(_draw_top_cockpit_bg.bind(top_panel))

	# Slot 1: Abort / Exit Button on far left before Wave (x=4..26)
	_exit_btn = Button.new()
	_exit_btn.position = Vector2(4, 3)
	_exit_btn.size = Vector2(22, 20)
	_exit_btn.text = "ESC"
	_exit_btn.add_theme_font_size_override("font_size", 6)
	_style_mecha_button(_exit_btn, Color("#d93829"))
	_exit_btn.pressed.connect(_on_exit_pressed)
	top_panel.add_child(_exit_btn)

	# Slot 2: Wave Pod (x=28..114)
	_wave_label = Label.new()
	_wave_label.position = Vector2(30, 5)
	_wave_label.size = Vector2(82, 16)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.add_theme_font_size_override("font_size", 8)
	_wave_label.add_theme_color_override("font_color", Color("#ffb84d"))
	top_panel.add_child(_wave_label)

	# Slot 3: Base HP Pod (x=118..224)
	_hp_label = Label.new()
	_hp_label.position = Vector2(120, 3)
	_hp_label.size = Vector2(102, 10)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 7)
	_hp_label.add_theme_color_override("font_color", Color("#d8e2ef"))
	top_panel.add_child(_hp_label)

	_hp_bar_ctrl = Control.new()
	_hp_bar_ctrl.position = Vector2(123, 14)
	_hp_bar_ctrl.size = Vector2(96, 7)
	_hp_bar_ctrl.draw.connect(_draw_segmented_hp.bind(_hp_bar_ctrl))
	top_panel.add_child(_hp_bar_ctrl)

	# Slot 4: Coin Pod (x=228..296)
	var coin_icon := TextureRect.new()
	coin_icon.position = Vector2(231, 6)
	coin_icon.size = Vector2(14, 14)
	coin_icon.texture = _coin_icon_tex
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_panel.add_child(coin_icon)

	_coin_label = Label.new()
	_coin_label.position = Vector2(246, 6)
	_coin_label.size = Vector2(47, 14)
	_coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coin_label.add_theme_font_size_override("font_size", 8)
	_coin_label.add_theme_color_override("font_color", Color("#ffd86b"))
	top_panel.add_child(_coin_label)

	# Slot 5: Pause Button (x=300..320)
	_pause_btn = Button.new()
	_pause_btn.position = Vector2(300, 3)
	_pause_btn.size = Vector2(20, 20)
	_pause_btn.text = "||"
	_pause_btn.add_theme_font_size_override("font_size", 8)
	_style_mecha_button(_pause_btn, Color("#4a5a6e"))
	_pause_btn.pressed.connect(_on_pause_pressed)
	top_panel.add_child(_pause_btn)

	# Slot 6: Speed Button (x=322..344)
	_speed_btn = Button.new()
	_speed_btn.position = Vector2(322, 3)
	_speed_btn.size = Vector2(22, 20)
	_speed_btn.text = "1x"
	_speed_btn.add_theme_font_size_override("font_size", 8)
	_style_mecha_button(_speed_btn, Color("#4a5a6e"))
	_speed_btn.pressed.connect(_on_speed_pressed)
	top_panel.add_child(_speed_btn)

	# Slot 7: Gadget Button (x=346..364)
	_gadget_btn = Button.new()
	_gadget_btn.position = Vector2(346, 3)
	_gadget_btn.size = Vector2(18, 20)
	_gadget_btn.text = "G"
	_gadget_btn.add_theme_font_size_override("font_size", 7)
	_style_mecha_button(_gadget_btn, Color("#4aa8ff"))
	_gadget_btn.pressed.connect(_on_gadget_pressed)
	top_panel.add_child(_gadget_btn)

	# Slot 8: Quick Mute Button (x=366..388)
	_mute_btn = Button.new()
	_mute_btn.position = Vector2(366, 3)
	_mute_btn.size = Vector2(22, 20)
	_mute_btn.text = "MUT" if AudioManager.is_all_muted() else "SND"
	_mute_btn.add_theme_font_size_override("font_size", 6)
	_style_mecha_button(_mute_btn, Color("#e09f24"))
	_mute_btn.pressed.connect(_on_mute_pressed)
	top_panel.add_child(_mute_btn)

	# Slot 9a: Auto-Wave Toggle Button (anchored top-right beside Next Wave)
	_auto_wave_btn = Button.new()
	_auto_wave_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_auto_wave_btn.offset_left = -88
	_auto_wave_btn.offset_top = 3
	_auto_wave_btn.offset_right = -64
	_auto_wave_btn.offset_bottom = 23
	_auto_wave_btn.text = "AUTO"
	_auto_wave_btn.tooltip_text = "Auto-Call Next Wave (Full Early Bonus)"
	_auto_wave_btn.add_theme_font_size_override("font_size", 6)
	_style_mecha_button(_auto_wave_btn, Color("#4a5a6e"))
	_auto_wave_btn.pressed.connect(_on_auto_wave_pressed)
	top_panel.add_child(_auto_wave_btn)

	# Slot 9b: Next Wave Button anchored to far right edge for thumb reachability
	_next_wave_btn = Button.new()
	_next_wave_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_next_wave_btn.offset_left = -62
	_next_wave_btn.offset_top = 3
	_next_wave_btn.offset_right = -4
	_next_wave_btn.offset_bottom = 23
	_next_wave_btn.text = "NEXT +0C"
	_next_wave_btn.add_theme_font_size_override("font_size", 6)
	_style_mecha_button(_next_wave_btn, Color("#38d973"))
	_next_wave_btn.pressed.connect(_on_next_wave_pressed)
	top_panel.add_child(_next_wave_btn)

	# Bottom contextual two-tap dock (leaves 52px on bottom-right for [ SET ])
	_dock_panel = PanelContainer.new()
	_dock_panel.visible = false
	_dock_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#e88a24")))
	ui_layer.add_child(_dock_panel)
	_dock_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_dock_panel.offset_top = -48
	_dock_panel.offset_bottom = 0
	_dock_panel.offset_right = -52
	_dock_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dock_panel.custom_minimum_size = Vector2(0, 36)

	var vbox := VBoxContainer.new()
	_dock_panel.add_child(vbox)

	_dock_title = Label.new()
	_dock_title.add_theme_font_size_override("font_size", 8)
	_dock_title.add_theme_color_override("font_color", Color("#ffd86b"))
	vbox.add_child(_dock_title)

	_dock_buttons_box = HBoxContainer.new()
	_dock_buttons_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_dock_buttons_box)

	# Bottom-right tactical Settings button (always accessible across all dock states)
	_set_btn = Button.new()
	_set_btn.text = "[ SET ]"
	_set_btn.tooltip_text = "Audio & Display Settings"
	_set_btn.add_theme_font_size_override("font_size", 7)
	_style_mecha_button(_set_btn, Color("#e09f24"))
	_set_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_set_btn.offset_left = -48
	_set_btn.offset_top = -28
	_set_btn.offset_right = -4
	_set_btn.offset_bottom = -4
	_set_btn.pressed.connect(_on_settings_pressed)
	ui_layer.add_child(_set_btn)

	# Top-right vertical column for unlocked Special Abilities
	_abilities_box = VBoxContainer.new()
	_abilities_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_abilities_box.offset_left = -38
	_abilities_box.offset_top = 30
	_abilities_box.offset_right = -4
	_abilities_box.offset_bottom = 160
	_abilities_box.add_theme_constant_override("separation", 4)
	_abilities_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_abilities_box)

	# 1990s JRPG / Ghost-in-the-Shell style Commander Comms Overlay (pauses & waits for tap)
	_build_comms_vignette()

	# Shared in-game Settings modal overlay (blocks map tap-through & auto-pauses)
	_settings_modal = SettingsModal.new()
	_settings_modal.closed.connect(_on_settings_closed)
	add_child(_settings_modal)

	# Exit confirmation modal overlay (blocks map tap-through & auto-pauses)
	_build_exit_confirm_modal()


func _build_comms_vignette() -> void:
	_comms_overlay = Control.new()
	_comms_overlay.visible = false
	_comms_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_comms_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_comms_overlay.gui_input.connect(_on_comms_gui_input)
	add_child(_comms_overlay)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.06, 0.35)
	backdrop.mouse_filter = Control.MOUSE_FILTER_PASS
	_comms_overlay.add_child(backdrop)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_mc.mouse_filter = Control.MOUSE_FILTER_PASS
	_comms_overlay.add_child(safe_mc)
	if get_viewport() != null:
		SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport())

	var comms_layer := Control.new()
	comms_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	safe_mc.add_child(comms_layer)

	_comms_panel = PanelContainer.new()
	_comms_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.098, 0.125, 0.96)
	sb.border_color = Color("#00e5ff")
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	_comms_panel.add_theme_stylebox_override("panel", sb)
	_comms_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_comms_panel.custom_minimum_size = Vector2(310, 58)
	comms_layer.add_child(_comms_panel)
	_update_comms_position()

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 8)
	_comms_panel.add_child(row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color("#0d1117")
	p_sb.border_color = Color("#e09f24")
	p_sb.set_border_width_all(1)
	p_sb.set_content_margin_all(1)
	portrait_frame.add_theme_stylebox_override("panel", p_sb)
	row.add_child(portrait_frame)

	_operator_tex = _load_portrait_tex("res://assets/sprites/operator_portrait.png")
	_dispatch_tex = _load_portrait_tex("res://assets/sprites/dispatch_portrait.png")

	_comms_portrait = TextureRect.new()
	_comms_portrait.texture = _operator_tex
	_comms_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_comms_portrait.custom_minimum_size = Vector2(44, 44)
	_comms_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_comms_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_comms_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(_comms_portrait)

	var txt_col := VBoxContainer.new()
	txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_col.mouse_filter = Control.MOUSE_FILTER_PASS
	txt_col.add_theme_constant_override("separation", 2)
	row.add_child(txt_col)

	_comms_callsign_lbl = Label.new()
	_comms_callsign_lbl.text = "TAC-COM // UNIT-09  [RADAR ALERT]"
	_comms_callsign_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_callsign_lbl.add_theme_font_size_override("font_size", 7)
	_comms_callsign_lbl.add_theme_color_override("font_color", Color("#00e5ff"))
	txt_col.add_child(_comms_callsign_lbl)

	_comms_msg_lbl = Label.new()
	_comms_msg_lbl.text = ""
	_comms_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comms_msg_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_comms_msg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_msg_lbl.add_theme_font_size_override("font_size", 8)
	_comms_msg_lbl.add_theme_color_override("font_color", Color("#f0f4f8"))
	txt_col.add_child(_comms_msg_lbl)

	_comms_prompt_lbl = Label.new()
	_comms_prompt_lbl.text = "▼ TAP TO CONTINUE"
	_comms_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_comms_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_prompt_lbl.add_theme_font_size_override("font_size", 7)
	_comms_prompt_lbl.add_theme_color_override("font_color", Color("#ffd86b"))
	txt_col.add_child(_comms_prompt_lbl)


func _update_comms_position() -> void:
	if _comms_panel == null:
		return
	var bottom_off: float = -54.0 if (_dock_panel != null and _dock_panel.visible) else -6.0
	_comms_panel.offset_left = 6.0
	_comms_panel.offset_right = 324.0
	_comms_panel.offset_bottom = bottom_off
	_comms_panel.offset_top = bottom_off - 60.0


func _load_portrait_tex(res_path: String) -> Texture2D:
	var tex: Texture2D = load(res_path)
	if tex == null:
		var img := Image.load_from_file(res_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	return tex


func _show_comms_dialog(portrait_tex: Texture2D, callsign_text: String, msg_text: String) -> void:
	if _comms_overlay == null or _comms_msg_lbl == null:
		return
	if _comms_portrait != null and portrait_tex != null:
		_comms_portrait.texture = portrait_tex
	if _comms_callsign_lbl != null:
		_comms_callsign_lbl.text = callsign_text
	_comms_msg_lbl.text = msg_text
	if sim != null:
		_pre_comms_paused = sim.is_paused
		_pre_comms_speed = sim.speed_multiplier
		sim.is_paused = true
		_refresh()
	_comms_blink_time = 0.0
	_update_comms_position()
	_comms_overlay.visible = true


func _on_mission_intro_brief() -> void:
	_show_comms_dialog(
		_dispatch_tex,
		"HQ DISPATCH // OPS-02  [MISSION START]",
		"Good luck, Commander! Hostiles are inbound — deploy your turrets and hold the line!"
	)


func _on_commander_incoming(wave_num: int) -> void:
	var msg: String = (
		"COMMANDER UNIT ON RADAR! Hold the choke point — focus fire and stay sharp!"
		if wave_num == 10
		else "WAVE %d COMMANDER INBOUND! Heavy armor & shield signature — push them back!" % wave_num
	)
	_show_comms_dialog(_operator_tex, "TAC-COM // UNIT-09  [RADAR ALERT]", msg)


func _on_comms_gui_input(event: InputEvent) -> void:
	if _comms_overlay == null or not _comms_overlay.visible:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_comms_overlay.accept_event()
		_dismiss_comms_vignette()


func _dismiss_comms_vignette() -> void:
	if _comms_overlay == null or not _comms_overlay.visible:
		return
	AudioManager.play_sfx("ui_click")
	_comms_overlay.visible = false
	if sim != null:
		sim.is_paused = _pre_comms_paused
		sim.speed_multiplier = _pre_comms_speed
		_refresh()


func _refresh() -> void:
	if sim == null or _wave_label == null:
		return
	var thr_lvl: int = sim.throttler.throttle_level if sim.throttler != null else 0
	var thr_tag: String = "" if thr_lvl == 0 else (" T%d" % thr_lvl)
	_wave_label.text = "WAVE %d/%s%s" % [
		sim.current_wave,
		("INF" if sim.is_infinite else str(sim.total_waves)),
		thr_tag,
	]
	_hp_label.text = "BASE HP: %d/%d" % [sim.base_hp, sim.max_base_hp]
	_hp_bar_ctrl.queue_redraw()
	_coin_label.text = "%d C" % sim.coins
	_pause_btn.text = ">" if sim.is_paused else "||"
	_speed_btn.text = "%dx" % sim.speed_multiplier
	_gadget_btn.disabled = sim.equipped_gadget.is_empty() or sim.gadget_used
	if _mute_btn != null:
		_mute_btn.text = "MUT" if AudioManager.is_all_muted() else "SND"
	if _ability_slots.size() != sim.unlocked_abilities.size():
		_rebuild_ability_slots()
	_refresh_ability_slots()
	_refresh_wave_button()


func _rebuild_ability_slots() -> void:
	if _abilities_box == null or sim == null:
		return
	for c in _abilities_box.get_children():
		c.queue_free()
	_ability_slots.clear()

	for ab_id in sim.unlocked_abilities:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(34, 34)
		btn.tooltip_text = ab_id.to_upper().replace("_", " ")
		_style_mecha_button(btn, Color("#4a5a6e"))
		btn.pressed.connect(_on_ability_pressed.bind(ab_id))
		_abilities_box.add_child(btn)

		var ico := TextureRect.new()
		ico.texture = _ability_icons.get(ab_id)
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ico.offset_left = 3
		ico.offset_top = 3
		ico.offset_right = -3
		ico.offset_bottom = -3
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(ico)

		var pie := Control.new()
		pie.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pie.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pie.draw.connect(_draw_ability_pie.bind(pie, ab_id))
		btn.add_child(pie)

		_ability_slots[ab_id] = {"btn": btn, "ico": ico, "pie": pie}


func _refresh_ability_slots() -> void:
	if sim == null:
		return
	for ab_id in _ability_slots.keys():
		var slot: Dictionary = _ability_slots[ab_id]
		var btn: Button = slot["btn"]
		var ico: TextureRect = slot["ico"]
		var pie: Control = slot["pie"]
		var prog: float = sim.get_ability_progress(ab_id)
		var ready: bool = (prog >= 1.0)
		var is_targeting: bool = (sim.pending_ability_id == ab_id)
		ico.modulate = Color.WHITE if ready else Color(0.68, 0.70, 0.75, 0.90)
		if is_targeting:
			_style_mecha_button(btn, Color("#ff5522"))
		elif ready:
			_style_mecha_button(btn, Color("#00e5ff"))
		else:
			_style_mecha_button(btn, Color("#4a5a6e"))
		pie.queue_redraw()


func _draw_ability_pie(ctrl: Control, ab_id: String) -> void:
	if sim == null:
		return
	var prog: float = sim.get_ability_progress(ab_id)
	if prog >= 1.0:
		return
	if prog <= 0.001:
		return
	var c: Vector2 = ctrl.size * 0.5
	var r: float = minf(ctrl.size.x, ctrl.size.y) * 0.44
	var steps: int = maxi(3, int(ceil(prog * 28.0)))
	var pts := PackedVector2Array([c])
	var start_ang: float = -PI * 0.5
	var end_ang: float = start_ang + TAU * prog
	for i in range(steps + 1):
		var a: float = lerpf(start_ang, end_ang, float(i) / float(steps))
		pts.append(c + Vector2.from_angle(a) * r)
	ctrl.draw_colored_polygon(pts, Color(0.88, 0.15, 0.20, 0.58))


func _on_ability_pressed(ab_id: String) -> void:
	if sim == null or not sim.is_ability_ready(ab_id):
		return
	AudioManager.play_sfx("ui_click")
	if ab_id == "airstrike":
		sim.pending_ability_id = "" if sim.pending_ability_id == "airstrike" else "airstrike"
		sim.queue_redraw()
		_refresh_ability_slots()
	else:
		sim.trigger_ability(ab_id)
		_refresh_ability_slots()


func _refresh_wave_button() -> void:
	if sim == null or _next_wave_btn == null:
		return
	if _auto_wave_btn != null:
		_auto_wave_btn.text = "AUTO*" if sim.auto_next_wave else "AUTO"
		_style_mecha_button(_auto_wave_btn, Color("#00e5ff") if sim.auto_next_wave else Color("#4a5a6e"))
	if sim.wave_in_progress:
		_next_wave_btn.disabled = true
		_next_wave_btn.text = "AUTO RUN" if sim.auto_next_wave else "ACTIVE"
	else:
		_next_wave_btn.disabled = false
		var bonus: int = int(round(clampf(sim.inter_wave_timer / SimulationManager.INTER_WAVE_DURATION, 0.0, 1.0) * 15.0))
		_next_wave_btn.text = "NEXT +%dC %ds" % [bonus, int(ceil(sim.inter_wave_timer))]


func _on_pause_pressed() -> void:
	if sim == null:
		return
	AudioManager.play_sfx("ui_click")
	sim.is_paused = not sim.is_paused
	_refresh()


func _on_speed_pressed() -> void:
	if sim == null:
		return
	AudioManager.play_sfx("ui_click")
	sim.speed_multiplier = (sim.speed_multiplier % 3) + 1
	_refresh()


func _on_settings_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if sim != null:
		_pre_settings_paused = sim.is_paused
		_pre_settings_speed = sim.speed_multiplier
		sim.is_paused = true
		_refresh()
	if _settings_modal != null:
		_settings_modal.open()


func _on_settings_closed() -> void:
	if sim != null:
		sim.is_paused = _pre_settings_paused
		sim.speed_multiplier = _pre_settings_speed
		_refresh()


func _build_exit_confirm_modal() -> void:
	_exit_confirm_modal = Control.new()
	_exit_confirm_modal.visible = false
	_exit_confirm_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_exit_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_exit_confirm_modal)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.05, 0.08, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_exit_confirm_modal.add_child(backdrop)

	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exit_confirm_modal.add_child(safe_margin)
	if get_viewport() != null:
		SafeAreaHelper.apply_to_margin_container(safe_margin, get_viewport())

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_child(center)

	var panel := PanelContainer.new()
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#131920")
	modal_sb.border_color = Color("#d93829")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", modal_sb)
	panel.custom_minimum_size = Vector2(260, 105)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "ABORT MISSION?"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", Color("#ff4d4d"))
	vbox.add_child(title_lbl)

	var msg_lbl := Label.new()
	msg_lbl.text = "Exit current battle and return to main terminal?"
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.add_theme_font_size_override("font_size", 8)
	msg_lbl.add_theme_color_override("font_color", Color("#d8e2ef"))
	vbox.add_child(msg_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var yes_btn := Button.new()
	yes_btn.text = "[ YES ]"
	yes_btn.custom_minimum_size = Vector2(84, 24)
	yes_btn.add_theme_font_size_override("font_size", 9)
	_style_mecha_button(yes_btn, Color("#d93829"))
	yes_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_exit_confirm_modal.visible = false
		emit_signal("exit_requested")
	)
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "[ NO ]"
	no_btn.custom_minimum_size = Vector2(84, 24)
	no_btn.add_theme_font_size_override("font_size", 9)
	_style_mecha_button(no_btn, Color("#e09f24"))
	no_btn.pressed.connect(_on_exit_cancelled)
	btn_row.add_child(no_btn)


func _on_exit_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if sim != null:
		_pre_exit_paused = sim.is_paused
		_pre_exit_speed = sim.speed_multiplier
		sim.is_paused = true
		_refresh()
	if _exit_confirm_modal != null:
		_exit_confirm_modal.visible = true


func _on_exit_cancelled() -> void:
	AudioManager.play_sfx("ui_click")
	if _exit_confirm_modal != null:
		_exit_confirm_modal.visible = false
	if sim != null:
		sim.is_paused = _pre_exit_paused
		sim.speed_multiplier = _pre_exit_speed
		_refresh()


func _on_next_wave_pressed() -> void:
	if sim != null:
		AudioManager.play_sfx("ui_click")
		sim.launch_next_wave_early()


func _on_auto_wave_pressed() -> void:
	if sim != null:
		AudioManager.play_sfx("ui_click")
		sim.set_auto_next_wave(not sim.auto_next_wave)
		_refresh()


func _on_gadget_pressed() -> void:
	if sim != null:
		AudioManager.play_sfx("ui_click")
		sim.activate_gadget(sim.selected_tower)


func _on_mute_pressed() -> void:
	AudioManager.toggle_quick_mute()
	if _mute_btn != null:
		_mute_btn.text = "MUT" if AudioManager.is_all_muted() else "SND"
	AudioManager.play_sfx("ui_click")


func _on_tile_selected(cell: Vector2i) -> void:
	_pending_action_key = ""
	_pending_cell = cell
	_pending_tower = null
	if sim != null:
		sim.clear_build_preview()
	for child in _dock_buttons_box.get_children():
		child.queue_free()

	if sim == null or not sim.map_data.is_buildable(cell):
		_dock_panel.visible = false
		return

	_dock_panel.visible = true
	var tile_type: int = sim.map_data.get_tile(cell)
	var mod_tag: String = ""
	if tile_type == MapData.TileType.ELEVATED:
		mod_tag = " [ELEVATED +10% RNG]"
	elif tile_type == MapData.TileType.ENERGY_CORE:
		mod_tag = " [CORE +10% DMG / +25% LV4-5]"
	_dock_title.text = "BUILD AT (%d,%d)%s — TAP TO PREVIEW RANGE, TAP AGAIN TO BUILD" % [cell.x, cell.y, mod_tag]

	var accent_colors := {
		TowerData.ClassId.VULCAN: Color("#00ff66"),
		TowerData.ClassId.RAILGUN: Color("#00aaff"),
		TowerData.ClassId.MORTAR: Color("#ff2a2a"),
		TowerData.ClassId.FROST: Color("#ffffff"),
		TowerData.ClassId.TESLA: Color("#b46cff"),
	}

	for cid in [
		TowerData.ClassId.VULCAN,
		TowerData.ClassId.RAILGUN,
		TowerData.ClassId.MORTAR,
		TowerData.ClassId.FROST,
		TowerData.ClassId.TESLA,
	]:
		var def: Dictionary = TowerData.get_def(cid)
		var cost: int = int(def["build_cost"])
		var accent: Color = accent_colors.get(cid, Color("#4a5868"))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(72, 26)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = sim.coins < cost
		_style_mecha_button(btn, Color("#4a5868"))

		var hbox := HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 3)
		btn.add_child(hbox)

		var bar := ColorRect.new()
		bar.color = accent
		bar.custom_minimum_size = Vector2(2, 22)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(bar)

		var icon_rect := TextureRect.new()
		icon_rect.texture = _turret_icons.get(cid)
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.custom_minimum_size = Vector2(20, 20)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon_rect)

		var text_vbox := VBoxContainer.new()
		text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		text_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_vbox.add_theme_constant_override("separation", -2)
		hbox.add_child(text_vbox)

		var name_lbl := Label.new()
		name_lbl.text = String(def["name"]).to_upper()
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color("#e6edf3") if sim.coins >= cost else Color("#6b7685"))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_vbox.add_child(name_lbl)

		var cost_lbl := Label.new()
		var base_cost_text := "%d C" % cost
		cost_lbl.text = base_cost_text
		cost_lbl.add_theme_font_size_override("font_size", 7)
		cost_lbl.add_theme_color_override("font_color", Color("#ffd86b") if sim.coins >= cost else Color("#5c6470"))
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_vbox.add_child(cost_lbl)

		btn.set_meta("cost_lbl", cost_lbl)
		btn.set_meta("base_cost_text", base_cost_text)
		btn.set_meta("accent_col", accent)
		btn.pressed.connect(_on_build_btn_pressed.bind(cid, btn))
		_dock_buttons_box.add_child(btn)


func _on_build_btn_pressed(class_id: int, btn: Button) -> void:
	var key := "build_%d" % class_id
	if _pending_action_key != key:
		_pending_action_key = key
		for child in _dock_buttons_box.get_children():
			if child is Button and child.has_meta("cost_lbl"):
				var cl: Label = child.get_meta("cost_lbl")
				cl.text = String(child.get_meta("base_cost_text"))
				cl.add_theme_color_override("font_color", Color("#ffd86b"))
				_style_mecha_button(child, Color("#4a5868"))
		if btn.has_meta("cost_lbl"):
			var active_cl: Label = btn.get_meta("cost_lbl")
			active_cl.text = "CONFIRM?"
			active_cl.add_theme_color_override("font_color", Color("#00ff88"))
			_style_mecha_button(btn, Color("#e09f24"))
		if sim != null:
			sim.set_build_preview(_pending_cell, class_id)
		return
	_pending_action_key = ""
	if sim != null:
		sim.clear_build_preview()
		sim.build_tower(_pending_cell, class_id)


func _on_tower_selected(t: Tower) -> void:
	_pending_action_key = ""
	_pending_tower = t
	if sim != null:
		sim.clear_build_preview()
	for child in _dock_buttons_box.get_children():
		child.queue_free()

	if t == null:
		_dock_panel.visible = false
		return

	_dock_panel.visible = true
	_dock_title.text = "%s LV.%d | DMG %.0f | INV %dC — TAP TWICE TO UPGRADE" % [
		t.class_name_str.to_upper(),
		t.level,
		t.total_damage_dealt,
		t.total_invested,
	]

	if t.can_upgrade():
		var cost: int = t.get_upgrade_cost()
		var up_btn := Button.new()
		up_btn.text = "UPGRADE LV.%d (%dC)" % [t.level + 1, cost]
		up_btn.disabled = sim.coins < cost
		up_btn.add_theme_font_size_override("font_size", 9)
		up_btn.pressed.connect(_on_upgrade_btn_pressed.bind(false, up_btn))
		_dock_buttons_box.add_child(up_btn)

		var def: Dictionary = TowerData.get_def(t.class_id)
		var sg_id: String = String(def.get("sidegrade_id", ""))
		if t.level == 4 and not sg_id.is_empty() and SaveManager.is_unlocked("unlocked_sidegrades", sg_id):
			var sg_btn := Button.new()
			sg_btn.text = "5B: %s (%dC)" % [def["sidegrade_name"], cost]
			sg_btn.disabled = sim.coins < cost
			sg_btn.add_theme_font_size_override("font_size", 9)
			sg_btn.pressed.connect(_on_upgrade_btn_pressed.bind(true, sg_btn))
			_dock_buttons_box.add_child(sg_btn)

	# AI Chip selector
	var ai_btn := Button.new()
	ai_btn.text = "AI: %s" % _ai_name(t.ai_chip)
	ai_btn.add_theme_font_size_override("font_size", 9)
	ai_btn.pressed.connect(func() -> void:
		t.ai_chip = (t.ai_chip + 1) % 5
		_on_tower_selected(t)
	)
	_dock_buttons_box.add_child(ai_btn)

	# Sell button (60% of Lv.1 build cost, two-tap confirmation)
	var lv1_cost: int = int(TowerData.get_def(t.class_id)["build_cost"])
	var sell_refund: int = int(round(float(lv1_cost) * 0.60))
	var sell_btn := Button.new()
	sell_btn.text = "SELL (+%dC)" % sell_refund
	sell_btn.add_theme_font_size_override("font_size", 9)
	_style_mecha_button(sell_btn, Color("#d93829"))
	sell_btn.pressed.connect(_on_sell_btn_pressed.bind(sell_btn))
	_dock_buttons_box.add_child(sell_btn)


func _on_upgrade_btn_pressed(use_5b: bool, btn: Button) -> void:
	var key := "upg_%s" % str(use_5b)
	if _pending_action_key != key:
		_pending_action_key = key
		btn.text = "CONFIRM?"
		return
	_pending_action_key = ""
	sim.upgrade_tower(_pending_tower, use_5b)


func _on_sell_btn_pressed(btn: Button) -> void:
	if _pending_action_key != "sell":
		_pending_action_key = "sell"
		btn.text = "CONFIRM SELL?"
		return
	_pending_action_key = ""
	if sim != null and _pending_tower != null:
		sim.sell_tower(_pending_tower)


func _ai_name(chip: int) -> String:
	match chip:
		Tower.AIChip.BREAKER:
			return "BREAKER"
		Tower.AIChip.SHATTER:
			return "SHATTER"
		Tower.AIChip.CLUSTER:
			return "CLUSTER"
		Tower.AIChip.NO_CHILL:
			return "NO-CHILL"
		_:
			return "FIRST"
