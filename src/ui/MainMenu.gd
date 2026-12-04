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

class_name MainMenu
extends Control

## 1990s Mecha-Industrial Tactical Command Terminal Main Menu.
## Clean borderless column layout with unified Amber/Slate/Cyan Data hierarchy.

signal start_match_requested(map_data: MapData, difficulty: String)
signal open_hangar_requested

const THEME_PATH: String = "res://assets/themes/neotd_theme.tres"
const UI_ICONS_PATH: String = "res://assets/sprites/ui_icons.png"
const ATLAS_PATH: String = "res://assets/sprites/neotd_atlas.png"

const SECTOR_META: Array[Dictionary] = [
	{"id": 1, "code": "SECTOR 01", "title": "DRAINAGE CANAL", "stars": 1, "biome": MapData.Biome.URBAN},
	{"id": 6, "code": "SECTOR 06", "title": "VALLEY OUTPOST", "stars": 2, "biome": MapData.Biome.RURAL},
	{"id": 12, "code": "SECTOR 12", "title": "REACTOR CONDUIT", "stars": 3, "biome": MapData.Biome.URBAN},
	{"id": 20, "code": "SECTOR 20", "title": "CORE-00 CITADEL", "stars": 4, "biome": MapData.Biome.URBAN},
]

const SEED_PRESETS: Array[String] = [
	"PATLABOR-98",
	"MAGI-01",
	"RX78-SECTOR",
	"NERV-GEO",
	"INGRAM-03",
	"VALKYRIE-7",
]

var _selected_level_id: int = 1
var _selected_difficulty: String = "Normal"
var _selected_biome: int = MapData.Biome.URBAN

var _ui_icons: Dictionary = {}
var _hazard_tex: Texture2D = null

var _dc_label: Label = null
var _hangar_pip: ColorRect = null
var _radar_preview: TextureRect = null
var _radar_caption: Label = null
var _seed_input: LineEdit = null

var _sector_buttons: Dictionary = {}
var _diff_buttons: Dictionary = {}
var _urban_btn: Button = null
var _rural_btn: Button = null

var _codex_overlay: PanelContainer = null
var _settings_overlay: PanelContainer = null
var _credits_overlay: PanelContainer = null


func _ready() -> void:
	var t: Theme = load(THEME_PATH)
	if t != null:
		theme = t
	_slice_ui_icons()
	_build_ui()
	refresh_status()
	_select_sector(1)


func refresh_status() -> void:
	if _dc_label != null:
		_dc_label.text = "%d DC" % SaveManager.get_data_cores()
	if _hangar_pip != null:
		_hangar_pip.visible = SaveManager.get_data_cores() > 0


func _slice_ui_icons() -> void:
	var tex: Texture2D = load(UI_ICONS_PATH)
	if tex == null:
		return
	var names := ["crosshair", "urban", "rural", "dc", "mecha", "chip", "dice", "warning"]
	for i in range(names.size()):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * 16, 0, 16, 16)
		_ui_icons[names[i]] = at

	var img: Image = tex.get_image()
	if img != null:
		_hazard_tex = ImageTexture.create_from_image(img.get_region(Rect2i(0, 16, 16, 16)))


func _make_hazard_bar(h: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _hazard_tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	tr.custom_minimum_size = Vector2(0, h)
	return tr


func _make_v_divider() -> ColorRect:
	var div := ColorRect.new()
	div.color = Color("#25303d")
	div.custom_minimum_size = Vector2(1, 0)
	return div


func _style_btn(btn: Button, border_col: Color, bg_col: Color = Color("#18202a"), border_w: int = 1) -> void:
	var norm := StyleBoxFlat.new()
	norm.bg_color = bg_col
	norm.border_color = border_col
	norm.set_border_width_all(border_w)
	norm.content_margin_left = 4
	norm.content_margin_right = 4
	norm.content_margin_top = 2
	norm.content_margin_bottom = 2
	btn.add_theme_stylebox_override("normal", norm)


func _build_ui() -> void:
	set_anchors_preset(PRESET_FULL_RECT)

	# Clean solid dark slate background (zero grid clutter)
	var bg := ColorRect.new()
	bg.color = Color("#0d1117")
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_preset(PRESET_FULL_RECT)
	add_child(safe_mc)
	SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport())
	get_viewport().size_changed.connect(func() -> void: SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport()))

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 2)
	safe_mc.add_child(main_vbox)

	# Slim top hazard trim
	main_vbox.add_child(_make_hazard_bar(2))

	# Top Header Bar (no duplicate AGPLv3 button)
	var header_panel := PanelContainer.new()
	main_vbox.add_child(header_panel)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 5)
	header_panel.add_child(header_row)

	var emblem := TextureRect.new()
	emblem.texture = _ui_icons.get("mecha")
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emblem.custom_minimum_size = Vector2(16, 16)
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_row.add_child(emblem)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", -2)
	header_row.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = "NEOTD // TACTICAL MECHA DEFENSE"
	title_lbl.add_theme_font_size_override("font_size", 9)
	title_lbl.add_theme_color_override("font_color", Color("#e6edf3"))
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "OS VER 4.7 // MAGI-NET LINKED"
	sub_lbl.add_theme_font_size_override("font_size", 6)
	sub_lbl.add_theme_color_override("font_color", Color("#e09f24"))
	title_box.add_child(sub_lbl)

	var dc_icon := TextureRect.new()
	dc_icon.texture = _ui_icons.get("dc")
	dc_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dc_icon.custom_minimum_size = Vector2(14, 14)
	dc_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_row.add_child(dc_icon)

	_dc_label = Label.new()
	_dc_label.text = "0 DC"
	_dc_label.add_theme_font_size_override("font_size", 8)
	_dc_label.add_theme_color_override("font_color", Color("#00e5ff"))
	header_row.add_child(_dc_label)

	# 3-Column Tactical Body (borderless containers + 1px dividers)
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 3)
	main_vbox.add_child(body_hbox)

	# --- LEFT COLUMN: CAMPAIGN DEPLOYMENT ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.05
	body_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 3)
	left_panel.add_child(left_vbox)

	var left_hdr := HBoxContainer.new()
	left_vbox.add_child(left_hdr)
	var ch_ico := TextureRect.new()
	ch_ico.texture = _ui_icons.get("crosshair")
	ch_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ch_ico.custom_minimum_size = Vector2(12, 12)
	ch_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left_hdr.add_child(ch_ico)
	var left_title := Label.new()
	left_title.text = "CAMPAIGN DEPLOYMENT"
	left_title.add_theme_font_size_override("font_size", 7)
	left_title.add_theme_color_override("font_color", Color("#e09f24"))
	left_hdr.add_child(left_title)

	var sector_scroll := ScrollContainer.new()
	sector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(sector_scroll)

	var sector_list := VBoxContainer.new()
	sector_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sector_list.add_theme_constant_override("separation", 3)
	sector_scroll.add_child(sector_list)

	for s in SECTOR_META:
		var sid: int = int(s["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 32)
		btn.pressed.connect(_select_sector.bind(sid))
		sector_list.add_child(btn)
		_sector_buttons[sid] = btn

		var row := HBoxContainer.new()
		row.set_anchors_preset(PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)
		btn.add_child(row)

		var b_ico := TextureRect.new()
		b_ico.texture = _ui_icons.get("urban" if int(s["biome"]) == MapData.Biome.URBAN else "rural")
		b_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b_ico.custom_minimum_size = Vector2(14, 14)
		b_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(b_ico)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.alignment = BoxContainer.ALIGNMENT_CENTER
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_theme_constant_override("separation", -2)
		row.add_child(info_v)

		var l1 := Label.new()
		l1.text = "%s // %s" % [s["code"], s["title"]]
		l1.add_theme_font_size_override("font_size", 7)
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_child(l1)

		var stars_str: String = "LVL " + "*".repeat(int(s["stars"]))
		var l2 := Label.new()
		l2.text = "%s | %s" % [stars_str, "URBAN" if int(s["biome"]) == MapData.Biome.URBAN else "RURAL"]
		l2.add_theme_font_size_override("font_size", 6)
		l2.add_theme_color_override("font_color", Color("#8b95a5"))
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_child(l2)

	body_hbox.add_child(_make_v_divider())

	# --- CENTER COLUMN: MISSION BRIEFING & RADAR PREVIEW ---
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_stretch_ratio = 1.15
	body_hbox.add_child(center_panel)

	var center_vbox := VBoxContainer.new()
	center_vbox.add_theme_constant_override("separation", 3)
	center_panel.add_child(center_vbox)

	var cen_title := Label.new()
	cen_title.text = "MISSION BRIEFING // RADAR"
	cen_title.add_theme_font_size_override("font_size", 7)
	cen_title.add_theme_color_override("font_color", Color("#e09f24"))
	center_vbox.add_child(cen_title)

	var radar_frame := PanelContainer.new()
	radar_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var radar_sb := StyleBoxFlat.new()
	radar_sb.bg_color = Color("#0a1219")
	radar_sb.border_color = Color("#2e3b4b")
	radar_sb.set_border_width_all(1)
	radar_sb.set_content_margin_all(2)
	radar_frame.add_theme_stylebox_override("panel", radar_sb)
	center_vbox.add_child(radar_frame)

	_radar_preview = TextureRect.new()
	_radar_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_radar_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_radar_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	radar_frame.add_child(_radar_preview)

	_radar_caption = Label.new()
	_radar_caption.text = "SECTOR 01"
	_radar_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radar_caption.add_theme_font_size_override("font_size", 7)
	_radar_caption.add_theme_color_override("font_color", Color("#00e5ff"))
	center_vbox.add_child(_radar_caption)

	# Segmented Difficulty Bar
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 2)
	center_vbox.add_child(diff_row)
	for d_entry in [
		{"id": "Easy", "lbl": "EASY"},
		{"id": "Normal", "lbl": "NORM"},
		{"id": "Hard", "lbl": "HARD"},
		{"id": "Infinite", "lbl": "INF"},
	]:
		var d_btn := Button.new()
		d_btn.text = d_entry["lbl"]
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.add_theme_font_size_override("font_size", 7)
		d_btn.pressed.connect(_select_difficulty.bind(String(d_entry["id"])))
		diff_row.add_child(d_btn)
		_diff_buttons[String(d_entry["id"])] = d_btn

	# Biome Toggle Cards
	var biome_row := HBoxContainer.new()
	biome_row.add_theme_constant_override("separation", 3)
	center_vbox.add_child(biome_row)

	_urban_btn = Button.new()
	_urban_btn.text = "URBAN"
	_urban_btn.icon = _ui_icons.get("urban")
	_urban_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_urban_btn.add_theme_font_size_override("font_size", 7)
	_urban_btn.pressed.connect(func() -> void: _select_biome(MapData.Biome.URBAN))
	biome_row.add_child(_urban_btn)

	_rural_btn = Button.new()
	_rural_btn.text = "RURAL"
	_rural_btn.icon = _ui_icons.get("rural")
	_rural_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rural_btn.add_theme_font_size_override("font_size", 7)
	_rural_btn.pressed.connect(func() -> void: _select_biome(MapData.Biome.RURAL))
	biome_row.add_child(_rural_btn)

	var deploy_btn := Button.new()
	deploy_btn.text = ">> DEPLOY SECTOR <<"
	deploy_btn.add_theme_font_size_override("font_size", 8)
	_style_btn(deploy_btn, Color("#e09f24"), Color("#261d0f"), 2)
	deploy_btn.pressed.connect(_on_deploy_sector_pressed)
	center_vbox.add_child(deploy_btn)

	body_hbox.add_child(_make_v_divider())

	# --- RIGHT COLUMN: SPECIAL OPS & R&D ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.95
	body_hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 4)
	right_panel.add_child(right_vbox)

	var right_hdr := Label.new()
	right_hdr.text = "SPECIAL OPS & R&D"
	right_hdr.add_theme_font_size_override("font_size", 7)
	right_hdr.add_theme_color_override("font_color", Color("#e09f24"))
	right_vbox.add_child(right_hdr)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 2)
	right_vbox.add_child(seed_row)

	_seed_input = LineEdit.new()
	_seed_input.text = "PATLABOR-98"
	_seed_input.placeholder_text = "SEED"
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.add_theme_font_size_override("font_size", 7)
	_seed_input.text_changed.connect(func(_nt: String) -> void: _update_procedural_preview())
	seed_row.add_child(_seed_input)

	var dice_btn := Button.new()
	dice_btn.icon = _ui_icons.get("dice")
	dice_btn.custom_minimum_size = Vector2(22, 20)
	dice_btn.pressed.connect(_on_randomize_seed)
	seed_row.add_child(dice_btn)

	var proc_btn := Button.new()
	proc_btn.text = "DEPLOY PROCEDURAL"
	proc_btn.add_theme_font_size_override("font_size", 7)
	_style_btn(proc_btn, Color("#e09f24"), Color("#261d0f"), 2)
	proc_btn.pressed.connect(_on_procedural_pressed)
	right_vbox.add_child(proc_btn)

	# Featured R&D Hangar Card (Slate/Amber integration)
	var hangar_btn := Button.new()
	hangar_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hangar_btn.text = "R&D HANGAR"
	hangar_btn.icon = _ui_icons.get("mecha")
	hangar_btn.add_theme_font_size_override("font_size", 9)
	hangar_btn.add_theme_color_override("font_color", Color("#e09f24"))
	_style_btn(hangar_btn, Color("#3b4859"), Color("#18202a"), 1)
	hangar_btn.pressed.connect(func() -> void: emit_signal("open_hangar_requested"))
	right_vbox.add_child(hangar_btn)

	_hangar_pip = ColorRect.new()
	_hangar_pip.color = Color("#00e5ff")
	_hangar_pip.position = Vector2(4, 4)
	_hangar_pip.size = Vector2(5, 5)
	_hangar_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hangar_btn.add_child(_hangar_pip)

	# Quick Codex & Settings buttons
	var codex_btn := Button.new()
	codex_btn.text = "DATABASE / CODEX"
	codex_btn.icon = _ui_icons.get("chip")
	codex_btn.add_theme_font_size_override("font_size", 7)
	codex_btn.pressed.connect(_open_codex)
	right_vbox.add_child(codex_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS // THEME"
	settings_btn.icon = _ui_icons.get("warning")
	settings_btn.add_theme_font_size_override("font_size", 7)
	settings_btn.pressed.connect(_open_settings)
	right_vbox.add_child(settings_btn)

	# Bottom Footer Bar (single compact CREDITS // AGPLv3 button)
	var footer_panel := PanelContainer.new()
	main_vbox.add_child(footer_panel)
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 6)
	footer_panel.add_child(foot_row)

	var sys_lbl := Label.new()
	sys_lbl.text = "SYS.RDY // 60HZ // COMPATIBILITY"
	sys_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sys_lbl.add_theme_font_size_override("font_size", 6)
	sys_lbl.add_theme_color_override("font_color", Color("#6b7685"))
	foot_row.add_child(sys_lbl)

	var credits_btn := Button.new()
	credits_btn.text = "CREDITS // AGPLv3"
	credits_btn.add_theme_font_size_override("font_size", 7)
	credits_btn.pressed.connect(_open_credits)
	foot_row.add_child(credits_btn)

	# Slim bottom hazard trim
	main_vbox.add_child(_make_hazard_bar(2))

	# Modals
	_build_codex_modal()
	_build_settings_modal()
	_build_credits_modal()

	_select_difficulty(_selected_difficulty)
	_select_biome(_selected_biome)


func _select_sector(lid: int) -> void:
	_selected_level_id = lid
	for sid in _sector_buttons.keys():
		var b: Button = _sector_buttons[sid]
		_style_btn(b, Color("#e09f24") if sid == lid else Color("#2e3b4b"), Color("#232d3b") if sid == lid else Color("#18202a"), 1)
	var m := MapParser.load_level_from_json(lid)
	if m != null:
		_selected_biome = m.biome
		_select_biome(_selected_biome)
		_bake_radar_preview(m)
		_radar_caption.text = "%s (%dx%d | %dW)" % [m.map_name, m.width, m.height, m.total_waves]


func _select_difficulty(diff: String) -> void:
	_selected_difficulty = diff
	for k in _diff_buttons.keys():
		var b: Button = _diff_buttons[k]
		_style_btn(b, Color("#e09f24") if k == diff else Color("#2e3b4b"), Color("#232d3b") if k == diff else Color("#18202a"), 1)


func _select_biome(b_id: int) -> void:
	_selected_biome = b_id
	_style_btn(_urban_btn, Color("#e09f24") if b_id == MapData.Biome.URBAN else Color("#2e3b4b"), Color("#232d3b") if b_id == MapData.Biome.URBAN else Color("#18202a"), 1)
	_style_btn(_rural_btn, Color("#e09f24") if b_id == MapData.Biome.RURAL else Color("#2e3b4b"), Color("#232d3b") if b_id == MapData.Biome.RURAL else Color("#18202a"), 1)


func _bake_radar_preview(m: MapData) -> void:
	var scale_px: int = 4
	var w: int = m.width * scale_px
	var h: int = m.height * scale_px
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#0a1219"))

	for y in range(m.height):
		for x in range(m.width):
			var t: int = m.get_tile(Vector2i(x, y))
			var col := Color("#121c26")
			match t:
				MapData.TileType.BUILDABLE:
					col = Color("#1b2836")
				MapData.TileType.PATH:
					col = Color("#7a8899")
				MapData.TileType.SPAWN:
					col = Color("#ff4a38")
				MapData.TileType.BASE:
					col = Color("#38a2ff")
				MapData.TileType.WATER:
					col = Color("#1d6fa5")
				MapData.TileType.SLOPE:
					col = Color("#e09f24")
				MapData.TileType.ELEVATED:
					col = Color("#4f5d6e")
				MapData.TileType.ENERGY_CORE:
					col = Color("#ff7b00")
			img.fill_rect(Rect2i(x * scale_px, y * scale_px, scale_px, scale_px), col)
			if y % 2 == 0:
				img.fill_rect(Rect2i(x * scale_px, y * scale_px, scale_px, 1), Color(col.r, col.g, col.b, 0.85))

	_radar_preview.texture = ImageTexture.create_from_image(img)


func _on_randomize_seed() -> void:
	var idx: int = randi() % SEED_PRESETS.size()
	_seed_input.text = "%s-%02d" % [SEED_PRESETS[idx], randi() % 99]
	_update_procedural_preview()


func _update_procedural_preview() -> void:
	var s: String = _seed_input.text.strip_edges()
	if s.is_empty():
		s = "NEOTD-01"
	var pm := MapGenerator.generate(s, 2, _selected_biome, 20)
	_bake_radar_preview(pm)
	_radar_caption.text = "PROC SEED: %s" % s.to_upper()


func _on_deploy_sector_pressed() -> void:
	var map_data := MapParser.load_level_from_json(_selected_level_id)
	if map_data != null:
		map_data.biome = _selected_biome
		emit_signal("start_match_requested", map_data, _selected_difficulty)


func _on_procedural_pressed() -> void:
	var s: String = _seed_input.text.strip_edges()
	if s.is_empty():
		s = "NEOTD-01"
	var map_data := MapGenerator.generate(s, 2, _selected_biome, 20)
	emit_signal("start_match_requested", map_data, _selected_difficulty)


func _build_codex_modal() -> void:
	_codex_overlay = PanelContainer.new()
	_codex_overlay.visible = false
	_codex_overlay.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_codex_overlay)

	var vbox := VBoxContainer.new()
	_codex_overlay.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var lbl := Label.new()
	lbl.text = "TACTICAL DATABASE // TURRETS & HOSTILES"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color("#e09f24"))
	hdr.add_child(lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.add_theme_font_size_override("font_size", 8)
	close_btn.pressed.connect(func() -> void: _codex_overlay.visible = false)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var atlas: Texture2D = load(ATLAS_PATH)
	var t_hdr := Label.new()
	t_hdr.text = "--- DEFENSE TURRETS ---"
	t_hdr.add_theme_font_size_override("font_size", 8)
	list.add_child(t_hdr)

	var turret_cols := {
		TowerData.ClassId.VULCAN: 1,
		TowerData.ClassId.RAILGUN: 2,
		TowerData.ClassId.MORTAR: 3,
		TowerData.ClassId.FROST: 4,
		TowerData.ClassId.TESLA: 5,
	}
	for cid in [TowerData.ClassId.VULCAN, TowerData.ClassId.RAILGUN, TowerData.ClassId.MORTAR, TowerData.ClassId.FROST, TowerData.ClassId.TESLA]:
		var def: Dictionary = TowerData.get_def(cid)
		var row := HBoxContainer.new()
		list.add_child(row)
		if atlas != null:
			var at := AtlasTexture.new()
			at.atlas = atlas
			at.region = Rect2(int(turret_cols[cid]) * 32, 3 * 32, 32, 32)
			var tr := TextureRect.new()
			tr.texture = at
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(18, 18)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			row.add_child(tr)
		var desc := Label.new()
		desc.text = "%s (%dC) | %s | DMG %.0f->%.0f | RNG %.1f" % [
			def["name"], int(def["build_cost"]), def["role"], float(def["damage"][0]), float(def["damage"][4]), float(def["range"][0])
		]
		desc.add_theme_font_size_override("font_size", 7)
		row.add_child(desc)

	var e_hdr := Label.new()
	e_hdr.text = "--- HOSTILE ARCHETYPES (WAVE 1 BASE) ---"
	e_hdr.add_theme_font_size_override("font_size", 8)
	list.add_child(e_hdr)

	var e_cols := {
		EnemyData.Archetype.DRONE: Rect2(0, 4 * 32, 32, 32),
		EnemyData.Archetype.SWARM: Rect2(32, 4 * 32, 32, 32),
		EnemyData.Archetype.INCURSOR: Rect2(64, 4 * 32, 32, 32),
		EnemyData.Archetype.HEAVY_LABOR: Rect2(96, 4 * 32, 32, 32),
		EnemyData.Archetype.AT_UNIT: Rect2(128, 4 * 32, 32, 32),
		EnemyData.Archetype.CORE_00_BOSS: Rect2(0, 5 * 32, 64, 64),
	}
	for arch in [EnemyData.Archetype.DRONE, EnemyData.Archetype.SWARM, EnemyData.Archetype.INCURSOR, EnemyData.Archetype.HEAVY_LABOR, EnemyData.Archetype.AT_UNIT, EnemyData.Archetype.CORE_00_BOSS]:
		var edef: Dictionary = EnemyData.get_def(arch)
		var row := HBoxContainer.new()
		list.add_child(row)
		if atlas != null:
			var at := AtlasTexture.new()
			at.atlas = atlas
			at.region = e_cols[arch]
			var tr := TextureRect.new()
			tr.texture = at
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(18, 18)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			row.add_child(tr)
		var desc := Label.new()
		desc.text = "%s | HP %.0f | SHD %.0f | ARM %.0f%% | SPD %.2f t/s" % [
			edef["name"], float(edef["hp"]), float(edef["shield"]), float(edef["armor"]) * 100.0, float(edef["speed"])
		]
		desc.add_theme_font_size_override("font_size", 7)
		row.add_child(desc)


func _build_settings_modal() -> void:
	_settings_overlay = PanelContainer.new()
	_settings_overlay.visible = false
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#131920")
	modal_sb.border_color = Color("#e09f24")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(10)
	_settings_overlay.add_theme_stylebox_override("panel", modal_sb)
	_settings_overlay.set_anchors_preset(PRESET_CENTER)
	_settings_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_settings_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_settings_overlay.custom_minimum_size = Vector2(310, 175)
	add_child(_settings_overlay)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_settings_overlay.add_child(vbox)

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

	var sfx_toggle := Button.new()
	sfx_toggle.custom_minimum_size = Vector2(56, 20)
	sfx_toggle.text = "[ ON ]" if AudioManager.sfx_enabled else "[ MUTED ]"
	sfx_toggle.add_theme_font_size_override("font_size", 7)
	sfx_row.add_child(sfx_toggle)

	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 100.0
	sfx_slider.step = 5.0
	sfx_slider.value = round(AudioManager.sfx_volume * 100.0)
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_row.add_child(sfx_slider)

	var sfx_pct := Label.new()
	sfx_pct.custom_minimum_size = Vector2(32, 0)
	sfx_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_pct.text = "%d%%" % int(sfx_slider.value)
	sfx_pct.add_theme_font_size_override("font_size", 8)
	sfx_row.add_child(sfx_pct)

	sfx_toggle.pressed.connect(func() -> void:
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		sfx_toggle.text = "[ ON ]" if AudioManager.sfx_enabled else "[ MUTED ]"
		AudioManager.play_sfx("ui_click")
	)
	sfx_slider.value_changed.connect(func(v: float) -> void:
		sfx_pct.text = "%d%%" % int(v)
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

	var bgm_toggle := Button.new()
	bgm_toggle.custom_minimum_size = Vector2(56, 20)
	bgm_toggle.text = "[ ON ]" if AudioManager.music_enabled else "[ MUTED ]"
	bgm_toggle.add_theme_font_size_override("font_size", 7)
	bgm_row.add_child(bgm_toggle)

	var bgm_slider := HSlider.new()
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 100.0
	bgm_slider.step = 5.0
	bgm_slider.value = round(AudioManager.music_volume * 100.0)
	bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_row.add_child(bgm_slider)

	var bgm_pct := Label.new()
	bgm_pct.custom_minimum_size = Vector2(32, 0)
	bgm_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bgm_pct.text = "%d%%" % int(bgm_slider.value)
	bgm_pct.add_theme_font_size_override("font_size", 8)
	bgm_row.add_child(bgm_pct)

	bgm_toggle.pressed.connect(func() -> void:
		AudioManager.set_music_enabled(not AudioManager.music_enabled)
		bgm_toggle.text = "[ ON ]" if AudioManager.music_enabled else "[ MUTED ]"
		AudioManager.play_sfx("ui_click")
	)
	bgm_slider.value_changed.connect(func(v: float) -> void:
		bgm_pct.text = "%d%%" % int(v)
		AudioManager.set_music_volume(v / 100.0)
	)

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
	_style_btn(close_btn, Color("#e09f24"), Color("#232d3b"), 1)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_settings_overlay.visible = false
	)
	vbox.add_child(close_btn)


func _build_credits_modal() -> void:
	_credits_overlay = PanelContainer.new()
	_credits_overlay.visible = false
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#131920")
	modal_sb.border_color = Color("#e09f24")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(12)
	_credits_overlay.add_theme_stylebox_override("panel", modal_sb)
	_credits_overlay.set_anchors_preset(PRESET_CENTER)
	_credits_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_credits_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_credits_overlay.custom_minimum_size = Vector2(420, 220)
	add_child(_credits_overlay)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_credits_overlay.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "NEOTD // TACTICAL MECHA DEFENSE"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color("#e09f24"))
	vbox.add_child(title_lbl)

	var author_lbl := Label.new()
	author_lbl.text = "Created by ThorThello"
	author_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	author_lbl.add_theme_font_size_override("font_size", 11)
	author_lbl.add_theme_color_override("font_color", Color("#00e5ff"))
	vbox.add_child(author_lbl)

	var license_lbl := Label.new()
	license_lbl.text = "Released under GNU AGPLv3 (AGPL-3.0-or-later)"
	license_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	license_lbl.add_theme_font_size_override("font_size", 10)
	vbox.add_child(license_lbl)

	var repo_hdr := Label.new()
	repo_hdr.text = "Source code, updates & issue tracker:"
	repo_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	repo_hdr.add_theme_font_size_override("font_size", 9)
	repo_hdr.add_theme_color_override("font_color", Color("#9fb0c2"))
	vbox.add_child(repo_hdr)

	var repo_url: String = "https://github.com/thorthello/NeoTD"
	var link_row := HBoxContainer.new()
	link_row.alignment = BoxContainer.ALIGNMENT_CENTER
	link_row.add_theme_constant_override("separation", 8)
	vbox.add_child(link_row)

	var link_btn := LinkButton.new()
	link_btn.text = repo_url
	link_btn.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	link_btn.add_theme_font_size_override("font_size", 10)
	link_btn.add_theme_color_override("font_color", Color("#00e5ff"))
	link_btn.add_theme_color_override("font_hover_color", Color("#ffd86b"))
	link_btn.pressed.connect(func() -> void: OS.shell_open(repo_url))
	link_row.add_child(link_btn)

	var copy_btn := Button.new()
	copy_btn.text = "[ COPY URL ]"
	copy_btn.custom_minimum_size = Vector2(82, 22)
	copy_btn.add_theme_font_size_override("font_size", 9)
	_style_btn(copy_btn, Color("#00e5ff"), Color("#18202a"), 1)
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(repo_url)
		copy_btn.text = "[ COPIED! ]"
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if is_instance_valid(copy_btn):
				copy_btn.text = "[ COPY URL ]"
		)
	)
	link_row.add_child(copy_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "[ CLOSE ]"
	close_btn.custom_minimum_size = Vector2(100, 24)
	close_btn.add_theme_font_size_override("font_size", 11)
	_style_btn(close_btn, Color("#e09f24"), Color("#232d3b"), 1)
	close_btn.pressed.connect(func() -> void: _credits_overlay.visible = false)
	btn_row.add_child(close_btn)


func _open_codex() -> void:
	_codex_overlay.visible = true


func _open_settings() -> void:
	_settings_overlay.visible = true


func _open_credits() -> void:
	_credits_overlay.visible = true
