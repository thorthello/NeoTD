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

var _dc_label: Label = null
var _items_box: VBoxContainer = null
var _reset_btn: Button = null
var _confirm_modal: Control = null
var _confirm_title: Label = null
var _confirm_msg: Label = null
var _confirm_callback: Callable = Callable()
var _defs: Dictionary = {}
var _icons: Dictionary = {}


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
			var t_cols := {"vulcan": 1, "railgun": 2, "frost": 4}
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

	if OS.is_debug_build():
		var dev_dc_btn := Button.new()
		dev_dc_btn.text = "[ +500 DC ]"
		dev_dc_btn.tooltip_text = "Debug Sandbox: Grant +500 Data Cores"
		dev_dc_btn.custom_minimum_size = Vector2(68, 20)
		dev_dc_btn.add_theme_font_size_override("font_size", 8)
		_style_action_btn(dev_dc_btn, Color("#00e5ff"))
		dev_dc_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_upgrade")
			SaveManager.add_data_cores(500)
			refresh()
		)
		header.add_child(dev_dc_btn)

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

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(scroll)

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
	for c in _items_box.get_children():
		c.queue_free()

	_add_range_section()
	_add_section("SPECIAL ABILITIES (ACTIVE IN BATTLE)", "unlocked_abilities", _defs.get("abilities", []), "ability")
	_add_section("TARGETING AI CHIPS", "unlocked_ai_chips", _defs.get("ai_chips", []), "ai")
	_add_section("FIELD GADGETS (1 EQUIP / MATCH)", "unlocked_gadgets", _defs.get("gadgets", []), "gadget")
	_add_section("LV 5B SIDEGRADES", "unlocked_sidegrades", _defs.get("sidegrades", []), "sidegrade")
	_add_section("MODE MUTATORS", "unlocked_mutators", _defs.get("mutators", []), "mutator")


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
		btn.custom_minimum_size = Vector2(64, 22)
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
