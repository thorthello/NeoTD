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

class_name HangarUI
extends Control

## Horizontal R&D Hangar UI: spends finite Data Core (DC) milestones on AI Chips,
## Active Field Gadgets, Lv 5B Sidegrades, and Mode Mutators using 2-column iconic cards.

signal back_requested

const THEME_PATH: String = "res://assets/themes/neotd_theme.tres"
const UI_ICONS_PATH: String = "res://assets/sprites/ui_icons.png"
const ATLAS_PATH: String = "res://assets/sprites/neotd_atlas.png"
const TABS: Array[String] = ["SKILL", "MOD"]
const TOWER_META: Array[Dictionary] = [
	{"key": "vulcan", "name": "VULCAN", "class_id": TowerData.ClassId.VULCAN},
	{"key": "railgun", "name": "RAILGUN", "class_id": TowerData.ClassId.RAILGUN},
	{"key": "mortar", "name": "MORTAR", "class_id": TowerData.ClassId.MORTAR},
	{"key": "frost", "name": "FROST", "class_id": TowerData.ClassId.FROST},
	{"key": "tesla", "name": "TESLA", "class_id": TowerData.ClassId.TESLA},
]

var _dc_label: Label = null
var _items_box: VBoxContainer = null
var _reset_btn: Button = null
var _confirm_modal: Control = null
var _confirm_title: Label = null
var _confirm_msg: Label = null
var _confirm_callback: Callable = Callable()
var _defs: Dictionary = {}
var _icons: Dictionary = {}
var _active_tab: String = "SKILL"
var _tab_buttons: Dictionary = {}
var _selected_tower: String = "vulcan"
var _selected_slot: int = 0


func _ready() -> void:
	var t: Theme = load(THEME_PATH)
	if t != null:
		theme = t
	_load_defs()
	_slice_icons()
	_build_ui()
	refresh()


func _load_defs() -> void:
	var file := FileAccess.open("res://data/game_defs.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_defs = parsed.get("hangar", {})


func _slice_icons() -> void:
	var ui_tex: Texture2D = load(UI_ICONS_PATH)
	if ui_tex != null:
		var names := ["crosshair", "urban", "rural", "dc", "mecha", "chip", "dice", "warning"]
		for i in range(names.size()):
			var at := AtlasTexture.new()
			at.atlas = ui_tex
			at.region = Rect2(i * 16, 0, 16, 16)
			_icons[names[i]] = at

	var atlas_tex: Texture2D = load(ATLAS_PATH)
	if atlas_tex != null:
		var atlas_img: Image = atlas_tex.get_image()
		if atlas_img != null:
			var ped_rect := Rect2i(0, 3 * 32, 32, 32)
			var t_cols := {"vulcan": 1, "railgun": 2, "mortar": 3, "frost": 4, "tesla": 5}
			for tk in t_cols.keys():
				var comp := Image.create(32, 32, false, Image.FORMAT_RGBA8)
				comp.fill(Color(0, 0, 0, 0))
				comp.blend_rect(atlas_img, ped_rect, Vector2i.ZERO)
				comp.blend_rect(atlas_img, Rect2i(int(t_cols[tk]) * 32, 3 * 32, 32, 32), Vector2i.ZERO)
				_icons["turret_%s" % tk] = ImageTexture.create_from_image(comp)

	var ab_tex: Texture2D = load("res://assets/sprites/abilities_atlas.png")
	if ab_tex == null:
		var ab_img := Image.load_from_file("res://assets/sprites/abilities_atlas.png")
		if ab_img != null and not ab_img.is_empty():
			ab_tex = ImageTexture.create_from_image(ab_img)
	if ab_tex != null:
		var ab_names := ["airstrike", "overboost", "plasma_bomb"]
		for i in range(ab_names.size()):
			var at := AtlasTexture.new()
			at.atlas = ab_tex
			at.region = Rect2(i * 32, 0, 32, 32)
			_icons["ability_%s" % ab_names[i]] = at


func _build_ui() -> void:
	set_anchors_preset(PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#0d1117")
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_preset(PRESET_FULL_RECT)
	add_child(safe_mc)
	SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 4)
	get_viewport().size_changed.connect(func() -> void: SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 4))

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.clip_contents = true
	vbox.add_theme_constant_override("separation", 4)
	safe_mc.add_child(vbox)

	# Clean Header Bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "R&D HANGAR // TACTICAL UNLOCKS"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 10)
	title_lbl.add_theme_color_override("font_color", Color("#e09f24"))
	header.add_child(title_lbl)

	var dc_ico := TextureRect.new()
	dc_ico.texture = _icons.get("dc")
	dc_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dc_ico.custom_minimum_size = Vector2(14, 14)
	dc_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(dc_ico)

	_dc_label = Label.new()
	_dc_label.text = "0 DC"
	_dc_label.add_theme_font_size_override("font_size", 9)
	_dc_label.add_theme_color_override("font_color", Color("#00e5ff"))
	header.add_child(_dc_label)

	_reset_btn = Button.new()
	_reset_btn.text = "[ RESET ]"
	_reset_btn.tooltip_text = "Reset all skills and refund spent Data Cores"
	_reset_btn.custom_minimum_size = Vector2(58, 20)
	_reset_btn.add_theme_font_size_override("font_size", 8)
	_style_action_btn(_reset_btn, Color("#d93829"))
	_reset_btn.pressed.connect(_on_reset_pressed)
	header.add_child(_reset_btn)

	var back_btn := Button.new()
	back_btn.text = "[ BACK ]"
	back_btn.custom_minimum_size = Vector2(58, 20)
	back_btn.add_theme_font_size_override("font_size", 8)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		emit_signal("back_requested")
	)
	header.add_child(back_btn)

	# Browser-style extensible Tab Bar (SKILL | MOD | ...) connected to _tab_panel
	var browser_box := VBoxContainer.new()
	browser_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser_box.clip_contents = true
	browser_box.add_theme_constant_override("separation", 0)
	vbox.add_child(browser_box)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 3)
	browser_box.add_child(tab_bar)
	for tab_id in TABS:
		var tbtn := Button.new()
		tbtn.text = " %s " % tab_id
		tbtn.custom_minimum_size = Vector2(78, 22)
		tbtn.add_theme_font_size_override("font_size", 8)
		tbtn.pressed.connect(func() -> void:
			if _active_tab != tab_id:
				AudioManager.play_sfx("ui_click")
				_active_tab = tab_id
				refresh()
		)
		tab_bar.add_child(tbtn)
		_tab_buttons[tab_id] = tbtn

	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color("#111720")
	outer_sb.border_color = Color("#00e5ff")
	outer_sb.set_border_width_all(2)
	outer_sb.set_content_margin_all(6)

	var tab_panel := PanelContainer.new()
	tab_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_panel.clip_contents = true
	tab_panel.add_theme_stylebox_override("panel", outer_sb)
	browser_box.add_child(tab_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.clip_contents = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	tab_panel.add_child(scroll)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_items_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_items_box)

	_build_confirm_modal()


func _build_confirm_modal() -> void:
	_confirm_modal = Control.new()
	_confirm_modal.visible = false
	_confirm_modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_modal)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.05, 0.08, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_modal.add_child(backdrop)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	safe_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm_modal.add_child(safe_mc)
	if get_viewport() != null:
		SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport())

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_mc.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#131920")
	sb.border_color = Color("#e09f24")
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(280, 110)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_confirm_title = Label.new()
	_confirm_title.text = "CONFIRM?"
	_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title.add_theme_font_size_override("font_size", 10)
	_confirm_title.add_theme_color_override("font_color", Color("#e09f24"))
	vbox.add_child(_confirm_title)

	_confirm_msg = Label.new()
	_confirm_msg.text = ""
	_confirm_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_msg.add_theme_font_size_override("font_size", 8)
	_confirm_msg.add_theme_color_override("font_color", Color("#d8e2ef"))
	vbox.add_child(_confirm_msg)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var yes_btn := Button.new()
	yes_btn.text = "[ YES ]"
	yes_btn.custom_minimum_size = Vector2(84, 24)
	yes_btn.add_theme_font_size_override("font_size", 9)
	_style_action_btn(yes_btn, Color("#38d973"))
	yes_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_upgrade")
		_confirm_modal.visible = false
		if _confirm_callback.is_valid():
			_confirm_callback.call()
		_confirm_callback = Callable()
	)
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "[ NO ]"
	no_btn.custom_minimum_size = Vector2(84, 24)
	no_btn.add_theme_font_size_override("font_size", 9)
	_style_action_btn(no_btn, Color("#d93829"))
	no_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_confirm_modal.visible = false
		_confirm_callback = Callable()
	)
	btn_row.add_child(no_btn)


func _open_confirm(title_text: String, msg_text: String, on_confirm: Callable) -> void:
	if _confirm_modal == null:
		return
	_confirm_title.text = title_text
	_confirm_msg.text = msg_text
	_confirm_callback = on_confirm
	_confirm_modal.visible = true


func _on_reset_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var refund: int = SaveManager.calculate_hangar_refund(_defs)
	_open_confirm(
		"RESET HANGAR SKILLS?",
		"Refund all %d DC spent and clear all unlocked skills?" % refund,
		func() -> void:
			SaveManager.reset_hangar_unlocks(_defs)
			refresh()
	)


func refresh() -> void:
	if _dc_label == null:
		return
	_dc_label.text = "%d DC" % SaveManager.get_data_cores()
	if _reset_btn != null:
		_reset_btn.disabled = not SaveManager.has_any_hangar_unlocks()
	for tab_id in _tab_buttons.keys():
		var tbtn: Button = _tab_buttons[tab_id]
		var is_active: bool = (tab_id == _active_tab)
		_style_browser_tab(tbtn, is_active, Color("#111720"), Color("#00e5ff"))
		tbtn.add_theme_color_override("font_color", Color("#00e5ff") if is_active else Color("#7f91a6"))
	for c in _items_box.get_children():
		c.queue_free()

	if _active_tab == "MOD":
		_refresh_mod_tab()
	else:
		_refresh_skill_tab()


func _refresh_skill_tab() -> void:
	_add_range_section()
	_add_section("SPECIAL ABILITIES (ACTIVE IN BATTLE)", "unlocked_abilities", _defs.get("abilities", []), "ability")
	_add_mods_shop_section()
	_add_section("TARGETING AI CHIPS", "unlocked_ai_chips", _defs.get("ai_chips", []), "ai")
	_add_section("FIELD GADGETS (1 EQUIP / MATCH)", "unlocked_gadgets", _defs.get("gadgets", []), "gadget")
	_add_section("LV 5B SIDEGRADES", "unlocked_sidegrades", _defs.get("sidegrades", []), "sidegrade")
	_add_section("MODE MUTATORS", "unlocked_mutators", _defs.get("mutators", []), "mutator")


func _add_mods_shop_section() -> void:
	var mod_defs: Array = _defs.get("turret_mods", [])
	if mod_defs.is_empty():
		return
	var lbl := Label.new()
	lbl.text = "TURRET MODS (OPPOSING TUNING - STACKABLE UP TO 4X IN MOD TAB)"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#e09f24"))
	_items_box.add_child(lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	_items_box.add_child(grid)

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color("#161d26")
	card_sb.border_color = Color("#2e3b4b")
	card_sb.set_border_width_all(1)
	card_sb.set_content_margin_all(6)

	for item in mod_defs:
		var mod_id: String = String(item["id"])
		var cost: int = int(item["cost_dc"])
		var owned: int = SaveManager.get_mod_owned_count(mod_id)
		var avail: int = SaveManager.get_mod_available_count(mod_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", card_sb)
		grid.add_child(card)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var ico := TextureRect.new()
		ico.texture = _icons.get("chip")
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.custom_minimum_size = Vector2(20, 20)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ico)

		var text_v := VBoxContainer.new()
		text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_v.alignment = BoxContainer.ALIGNMENT_CENTER
		text_v.mouse_filter = Control.MOUSE_FILTER_PASS
		text_v.add_theme_constant_override("separation", 1)
		row.add_child(text_v)

		var name_lbl := Label.new()
		name_lbl.text = "%s (%d/%d)" % [String(item["name"]), avail, owned]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color("#00e5ff") if owned > 0 else Color("#f0f4f8"))
		text_v.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(item["description"])
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_lbl.add_theme_font_size_override("font_size", 6)
		desc_lbl.add_theme_color_override("font_color", Color("#9fb0c2"))
		text_v.add_child(desc_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 22)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.add_theme_font_size_override("font_size", 7)
		var can_afford: bool = SaveManager.get_data_cores() >= cost
		btn.text = "BUY [%d DC]" % cost
		btn.disabled = not can_afford
		if can_afford:
			_style_action_btn(btn, Color("#e09f24"))
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_open_confirm(
				"CONFIRM PURCHASE?",
				"Buy +1 %s for %d DC?" % [String(item["name"]), cost],
				func() -> void:
					SaveManager.purchase_mod(mod_id, cost)
					refresh()
			)
		)
		row.add_child(btn)


func _refresh_mod_tab() -> void:
	# Connected browser-tab container for the 5 turret classes
	var turret_browser := VBoxContainer.new()
	turret_browser.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turret_browser.mouse_filter = Control.MOUSE_FILTER_PASS
	turret_browser.add_theme_constant_override("separation", 0)
	_items_box.add_child(turret_browser)

	# 1. Turret browser tabs
	var sel_bar := HBoxContainer.new()
	sel_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	sel_bar.add_theme_constant_override("separation", 3)
	turret_browser.add_child(sel_bar)

	var sel_meta: Dictionary = TOWER_META[0]
	for tm in TOWER_META:
		var tk: String = String(tm["key"])
		var is_sel: bool = (tk == _selected_tower)
		if is_sel:
			sel_meta = tm
		var tbtn := Button.new()
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 24)
		tbtn.text = String(tm["name"])
		tbtn.icon = _icons.get("turret_%s" % tk)
		tbtn.expand_icon = true
		tbtn.add_theme_font_size_override("font_size", 7)
		_style_browser_tab(tbtn, is_sel, Color("#17202b"), Color("#e09f24"))
		tbtn.add_theme_color_override("font_color", Color("#e09f24") if is_sel else Color("#7f91a6"))
		tbtn.pressed.connect(func() -> void:
			if _selected_tower != tk:
				AudioManager.play_sfx("ui_click")
				_selected_tower = tk
				_selected_slot = 0
				refresh()
		)
		sel_bar.add_child(tbtn)

	# Connected Turret Sheet
	var sheet_sb := StyleBoxFlat.new()
	sheet_sb.bg_color = Color("#17202b")
	sheet_sb.border_color = Color("#e09f24")
	sheet_sb.set_border_width_all(2)
	sheet_sb.set_content_margin_all(6)

	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet.add_theme_stylebox_override("panel", sheet_sb)
	turret_browser.add_child(sheet)

	var sheet_v := VBoxContainer.new()
	sheet_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_v.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet_v.add_theme_constant_override("separation", 6)
	sheet.add_child(sheet_v)

	var mod_defs: Array = _defs.get("turret_mods", [])
	var mod_by_id: Dictionary = {}
	for m in mod_defs:
		mod_by_id[String(m["id"])] = m

	# 2. Clean borderless stats strip inside the sheet
	var class_id: int = int(sel_meta["class_id"])
	var tdef: Dictionary = TowerData.get_def(class_id)
	var summary: Dictionary = SaveManager.get_tower_mod_summary(_selected_tower, mod_defs)
	var base_dmg: float = float(tdef["damage"][0])
	var base_rof: float = float(tdef["rof"][0])
	var base_rng: float = float(tdef["range"][0]) * SaveManager.get_range_multiplier()
	var mod_dmg: float = base_dmg * float(summary["damage_mult"])
	var mod_rof: float = base_rof * float(summary["rof_mult"])
	var mod_rng: float = base_rng * float(summary["range_mult"])
	var ap_pct: int = int(round(float(summary["armor_pen_add"]) * 100.0))
	var sh_pct: int = int(round((float(summary["shield_dmg_mult"]) - 1.0) * 100.0))
	var ar_pct: int = int(round((float(summary["armor_dmg_mult"]) - 1.0) * 100.0))

	var stats_sb := StyleBoxFlat.new()
	stats_sb.bg_color = Color("#0f151d")
	stats_sb.set_content_margin_all(5)
	var stats_card := PanelContainer.new()
	stats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_card.add_theme_stylebox_override("panel", stats_sb)
	sheet_v.add_child(stats_card)

	var stats_line := Label.new()
	stats_line.text = "%s LV1  |  DMG: %.0f -> %.1f  |  ROF: %.2f -> %.2f/s  |  RNG: %.2f -> %.2f  |  AP:+%d%%  SHD:%+d%%  ARM:%+d%%" % [
		String(sel_meta["name"]), base_dmg, mod_dmg, base_rof, mod_rof, base_rng, mod_rng, ap_pct, sh_pct, ar_pct
	]
	stats_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_line.add_theme_font_size_override("font_size", 7)
	stats_line.add_theme_color_override("font_color", Color("#d8e2ef"))
	stats_card.add_child(stats_line)

	# 3. 4 Clean Single-Border Mod Slots
	var slots_hdr := Label.new()
	slots_hdr.text = "MOD SLOTS (SELECT A SLOT, THEN EQUIP A MOD BELOW)"
	slots_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_hdr.add_theme_font_size_override("font_size", 7)
	slots_hdr.add_theme_color_override("font_color", Color("#e09f24"))
	sheet_v.add_child(slots_hdr)

	var slots_grid := GridContainer.new()
	slots_grid.columns = 2
	slots_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	slots_grid.add_theme_constant_override("h_separation", 6)
	slots_grid.add_theme_constant_override("v_separation", 4)
	sheet_v.add_child(slots_grid)

	var loadout: Array = SaveManager.get_tower_loadout(_selected_tower)
	for slot_idx in range(SaveManager.MAX_TOWER_MOD_SLOTS):
		var eq_id: String = String(loadout[slot_idx])
		var is_cur_slot: bool = (slot_idx == _selected_slot)

		var srow := HBoxContainer.new()
		srow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		srow.mouse_filter = Control.MOUSE_FILTER_PASS
		srow.add_theme_constant_override("separation", 3)
		slots_grid.add_child(srow)

		var pick_btn := Button.new()
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.clip_text = true
		pick_btn.custom_minimum_size = Vector2(0, 22)
		pick_btn.add_theme_font_size_override("font_size", 7)
		var mod_name: String = String(mod_by_id[eq_id]["name"]) if mod_by_id.has(eq_id) else "EMPTY"
		pick_btn.text = " SLOT %d: %s" % [slot_idx + 1, mod_name]
		var slot_col: Color = Color("#00e5ff") if is_cur_slot else (Color("#38d973") if not eq_id.is_empty() else Color("#283546"))
		_style_action_btn(pick_btn, slot_col)
		pick_btn.add_theme_color_override("font_color", Color("#00e5ff") if is_cur_slot else Color("#e6edf3"))
		pick_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_selected_slot = slot_idx
			refresh()
		)
		srow.add_child(pick_btn)

		if not eq_id.is_empty():
			var clr_btn := Button.new()
			clr_btn.text = "X"
			clr_btn.custom_minimum_size = Vector2(22, 22)
			clr_btn.add_theme_font_size_override("font_size", 7)
			_style_action_btn(clr_btn, Color("#d93829"))
			clr_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_click")
				SaveManager.set_tower_slot_mod(_selected_tower, slot_idx, "")
				_selected_slot = slot_idx
				refresh()
			)
			srow.add_child(clr_btn)

	# 4. Owned Mods Inventory (equip into _selected_slot)
	var inv_hdr := Label.new()
	inv_hdr.text = "EQUIP INTO SLOT %d (BUY MORE IN SKILL TAB)" % (_selected_slot + 1)
	inv_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_hdr.add_theme_font_size_override("font_size", 7)
	inv_hdr.add_theme_color_override("font_color", Color("#e09f24"))
	sheet_v.add_child(inv_hdr)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 2
	inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	inv_grid.add_theme_constant_override("h_separation", 6)
	inv_grid.add_theme_constant_override("v_separation", 4)
	sheet_v.add_child(inv_grid)

	var inv_sb := StyleBoxFlat.new()
	inv_sb.bg_color = Color("#111720")
	inv_sb.border_color = Color("#24303e")
	inv_sb.set_border_width_all(1)
	inv_sb.set_content_margin_all(5)

	for item in mod_defs:
		var mod_id: String = String(item["id"])
		var owned: int = SaveManager.get_mod_owned_count(mod_id)
		var avail: int = SaveManager.get_mod_available_count(mod_id)

		var icard := PanelContainer.new()
		icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		icard.mouse_filter = Control.MOUSE_FILTER_PASS
		icard.add_theme_stylebox_override("panel", inv_sb)
		inv_grid.add_child(icard)

		var irow := HBoxContainer.new()
		irow.mouse_filter = Control.MOUSE_FILTER_PASS
		irow.add_theme_constant_override("separation", 6)
		icard.add_child(irow)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_PASS
		irow.add_child(tv)

		var nl := Label.new()
		nl.text = "%s (%d/%d)" % [String(item["name"]), avail, owned]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 7)
		nl.add_theme_color_override("font_color", Color("#f0f4f8") if avail > 0 else Color("#6e7d8f"))
		tv.add_child(nl)

		var dl := Label.new()
		dl.text = String(item["description"])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dl.add_theme_font_size_override("font_size", 6)
		dl.add_theme_color_override("font_color", Color("#9fb0c2"))
		tv.add_child(dl)

		var eq_btn := Button.new()
		eq_btn.custom_minimum_size = Vector2(62, 22)
		eq_btn.add_theme_font_size_override("font_size", 7)
		eq_btn.text = "EQUIP S%d" % (_selected_slot + 1)
		eq_btn.disabled = (avail <= 0)
		if avail > 0:
			_style_action_btn(eq_btn, Color("#38d973"))
		eq_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_upgrade")
			SaveManager.set_tower_slot_mod(_selected_tower, _selected_slot, mod_id)
			# Auto-advance to next empty slot for fast configuration
			var updated: Array = SaveManager.get_tower_loadout(_selected_tower)
			for idx in range(updated.size()):
				if String(updated[idx]).is_empty():
					_selected_slot = idx
					break
			refresh()
		)
		irow.add_child(eq_btn)

	# 5. Default AI Chip selector for this turret
	var ai_hdr := Label.new()
	ai_hdr.text = "DEFAULT TARGETING AI CHIP ON DEPLOY"
	ai_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai_hdr.add_theme_font_size_override("font_size", 7)
	ai_hdr.add_theme_color_override("font_color", Color("#e09f24"))
	sheet_v.add_child(ai_hdr)

	var ai_row := HBoxContainer.new()
	ai_row.mouse_filter = Control.MOUSE_FILTER_PASS
	ai_row.add_theme_constant_override("separation", 4)
	sheet_v.add_child(ai_row)

	var cur_ai: String = SaveManager.get_tower_default_ai(_selected_tower)
	var ai_options: Array[Dictionary] = [{"id": "default", "name": "STANDARD", "unlocked": true}]
	for ai_item in _defs.get("ai_chips", []):
		var aid: String = String(ai_item["id"])
		ai_options.append({
			"id": aid,
			"name": String(ai_item["name"]).replace(" AI", ""),
			"unlocked": SaveManager.is_unlocked("unlocked_ai_chips", aid),
		})
	for opt in ai_options:
		var oid: String = String(opt["id"])
		var is_eq: bool = (oid == cur_ai)
		var is_unl: bool = bool(opt["unlocked"])
		var ab := Button.new()
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 20)
		ab.text = String(opt["name"]) if is_unl else ("%s (LOCK)" % String(opt["name"]))
		ab.disabled = not is_unl
		ab.add_theme_font_size_override("font_size", 7)
		_style_action_btn(ab, Color("#00e5ff") if is_eq else Color("#2e3b4b"))
		ab.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			SaveManager.set_tower_default_ai(_selected_tower, oid)
			refresh()
		)
		ai_row.add_child(ab)


func _add_range_section() -> void:
	var lbl := Label.new()
	lbl.text = "TURRET RANGE CALIBRATION (+5% / TIER, MAX 5)"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#e09f24"))
	_items_box.add_child(lbl)

	var tier: int = SaveManager.get_range_boost_tier()
	var max_tier: int = SaveManager.MAX_RANGE_BOOST_TIER
	var tiers_arr: Array = _defs.get("range_upgrades", [])
	var next_cost: int = 0
	var is_maxed: bool = (tier >= max_tier)
	if not is_maxed and tier < tiers_arr.size():
		next_cost = int(tiers_arr[tier]["cost_dc"])

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color("#161d26")
	card_sb.border_color = Color("#00e5ff") if tier > 0 else Color("#2e3b4b")
	card_sb.set_border_width_all(1)
	card_sb.set_content_margin_all(6)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", card_sb)
	_items_box.add_child(card)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var ico := TextureRect.new()
	ico.texture = _icons.get("chip")
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.custom_minimum_size = Vector2(24, 24)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ico)

	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.alignment = BoxContainer.ALIGNMENT_CENTER
	text_v.mouse_filter = Control.MOUSE_FILTER_PASS
	text_v.add_theme_constant_override("separation", 2)
	row.add_child(text_v)

	var name_lbl := Label.new()
	name_lbl.text = "RANGE AMPLIFIER  [ TIER %d / %d  |  +%d%% ]" % [tier, max_tier, tier * 5]
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 8)
	name_lbl.add_theme_color_override("font_color", Color("#f0f4f8"))
	text_v.add_child(name_lbl)

	var pips_row := HBoxContainer.new()
	pips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_row.add_theme_constant_override("separation", 3)
	text_v.add_child(pips_row)
	for i in range(max_tier):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 4)
		pip.color = Color("#00e5ff") if i < tier else Color("#2a3544")
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips_row.add_child(pip)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(78, 22)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.add_theme_font_size_override("font_size", 7)
	if is_maxed:
		btn.text = "MAXED (+25%)"
		btn.disabled = true
		_style_action_btn(btn, Color("#38d973"))
	else:
		var can_afford: bool = SaveManager.get_data_cores() >= next_cost
		btn.text = "TIER %d [%d DC]" % [tier + 1, next_cost]
		btn.disabled = not can_afford
		if can_afford:
			_style_action_btn(btn, Color("#e09f24"))
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_open_confirm(
				"CONFIRM PURCHASE?",
				"Unlock RANGE AMPLIFIER TIER %d (+%d%%) for %d DC?" % [tier + 1, (tier + 1) * 5, next_cost],
				func() -> void:
					SaveManager.purchase_range_tier(next_cost)
					refresh()
			)
		)
	row.add_child(btn)


func _add_section(title: String, save_cat: String, entries: Array, kind: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#e09f24"))
	_items_box.add_child(lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	_items_box.add_child(grid)

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color("#161d26")
	card_sb.border_color = Color("#2e3b4b")
	card_sb.set_border_width_all(1)
	card_sb.set_content_margin_all(6)

	for item in entries:
		var item_id: String = String(item["id"])
		var cost: int = int(item["cost_dc"])
		var unlocked: bool = SaveManager.is_unlocked(save_cat, item_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", card_sb)
		grid.add_child(card)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		# Left 24x24/32x32 icon
		var ico_tex: Texture2D = _resolve_item_icon(kind, item)
		var ico := TextureRect.new()
		ico.texture = ico_tex
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.custom_minimum_size = Vector2(24, 24)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ico)

		# Center title + 1-line description
		var text_v := VBoxContainer.new()
		text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_v.alignment = BoxContainer.ALIGNMENT_CENTER
		text_v.mouse_filter = Control.MOUSE_FILTER_PASS
		text_v.add_theme_constant_override("separation", 1)
		row.add_child(text_v)

		var name_lbl := Label.new()
		name_lbl.text = String(item["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 8)
		name_lbl.add_theme_color_override("font_color", Color("#f0f4f8"))
		text_v.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(item["description"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_lbl.add_theme_font_size_override("font_size", 6)
		desc_lbl.add_theme_color_override("font_color", Color("#9fb0c2"))
		text_v.add_child(desc_lbl)

		# Right action button
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 22)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.add_theme_font_size_override("font_size", 7)
		if unlocked:
			if kind == "gadget":
				var equipped: bool = (SaveManager.get_equipped_gadget() == item_id)
				btn.text = "[ EQUIPPED ]" if equipped else "[ EQUIP ]"
				btn.disabled = equipped
				_style_action_btn(btn, Color("#38d973") if equipped else Color("#e09f24"))
				btn.pressed.connect(func() -> void:
					SaveManager.set_equipped_gadget(item_id)
					refresh()
				)
			elif kind == "mutator":
				var muts: Array = SaveManager.data.get("active_mutators", [])
				var active_m: bool = muts.has(item_id)
				btn.text = "[ ACTIVE ]" if active_m else "[ ENABLE ]"
				_style_action_btn(btn, Color("#00e5ff") if active_m else Color("#2e3b4b"))
				btn.pressed.connect(func() -> void:
					if active_m:
						muts.erase(item_id)
					else:
						muts.append(item_id)
					SaveManager.data["active_mutators"] = muts
					SaveManager.save_data()
					refresh()
				)
			else:
				btn.text = "UNLOCKED"
				btn.disabled = true
		else:
			var can_afford: bool = SaveManager.get_data_cores() >= cost
			btn.text = "UNLOCK [%d DC]" % cost
			btn.disabled = not can_afford
			if can_afford:
				_style_action_btn(btn, Color("#e09f24"))
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_click")
				_open_confirm(
					"CONFIRM PURCHASE?",
					"Unlock %s for %d DC?" % [String(item["name"]), cost],
					func() -> void:
						SaveManager.purchase_unlock(save_cat, item_id, cost)
						refresh()
				)
			)
		row.add_child(btn)


func _resolve_item_icon(kind: String, item: Dictionary) -> Texture2D:
	if kind == "ability":
		var ab_id: String = String(item.get("id", ""))
		if _icons.has("ability_%s" % ab_id):
			return _icons["ability_%s" % ab_id]
	elif kind == "sidegrade":
		var tw: String = String(item.get("tower", "vulcan"))
		if _icons.has("turret_%s" % tw):
			return _icons["turret_%s" % tw]
	elif kind == "gadget":
		return _icons.get("crosshair")
	elif kind == "mutator":
		return _icons.get("warning")
	return _icons.get("chip")


func _style_action_btn(btn: Button, border_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1e2733")
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_content_margin_all(3)
	btn.add_theme_stylebox_override("normal", sb)


func _style_browser_tab(btn: Button, active: bool, active_bg: Color, border_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = active_bg
		sb.border_color = border_col
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 0
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
	else:
		sb.bg_color = Color("#0c1016")
		sb.border_color = Color("#24303e")
		sb.set_border_width_all(1)
		sb.corner_radius_top_left = 3
		sb.corner_radius_top_right = 3
	sb.set_content_margin_all(4)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
