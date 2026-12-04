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

class_name CombatDebriefing
extends CanvasLayer

## Opaque 2-column COMBAT DEBRIEFING modal with Mission/Economy telemetry
## on the left and a 64x64 MVP Turret Spotlight Card on the right.

signal close_requested

const THEME_PATH: String = "res://assets/themes/neotd_theme.tres"
const ATLAS_PATH: String = "res://assets/sprites/neotd_atlas.png"

var _outcome_lbl: Label = null
var _breach_lbl: Label = null
var _econ_lbl: Label = null
var _combat_lbl: Label = null

var _mvp_icon: TextureRect = null
var _mvp_name_lbl: Label = null
var _mvp_dmg_lbl: Label = null
var _roi_lbl: Label = null
var _turret_icons: Dictionary = {}


func _ready() -> void:
	visible = false
	_bake_turret_icons()
	_build_ui()


func _bake_turret_icons() -> void:
	var atlas_tex: Texture2D = load(ATLAS_PATH)
	if atlas_tex == null:
		return
	var atlas_img: Image = atlas_tex.get_image()
	if atlas_img == null:
		return
	var ped_rect := Rect2i(0, 3 * 32, 32, 32)
	var col_map := {"Vulcan": 1, "Railgun": 2, "Mortar": 3, "Frost": 4, "Tesla": 5}
	for cname in col_map.keys():
		var comp := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		comp.fill(Color(0, 0, 0, 0))
		comp.blend_rect(atlas_img, ped_rect, Vector2i.ZERO)
		comp.blend_rect(atlas_img, Rect2i(int(col_map[cname]) * 32, 3 * 32, 32, 32), Vector2i.ZERO)
		_turret_icons[cname] = ImageTexture.create_from_image(comp)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var t: Theme = load(THEME_PATH)
	if t != null:
		root.theme = t
	add_child(root)

	# Full-screen dimmer over battlefield
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.03, 0.04, 0.06, 0.88)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dimmer)

	var safe_mc := MarginContainer.new()
	safe_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(safe_mc)
	SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 10)
	get_viewport().size_changed.connect(func() -> void: SafeAreaHelper.apply_to_margin_container(safe_mc, get_viewport(), 10))

	# Opaque centered command modal
	var modal := PanelContainer.new()
	modal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color("#11161d")
	modal_sb.border_color = Color("#3b4859")
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(8)
	modal.add_theme_stylebox_override("panel", modal_sb)
	safe_mc.add_child(modal)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 5)
	modal.add_child(main_v)

	# Slim amber top accent + title
	var accent := ColorRect.new()
	accent.color = Color("#e09f24")
	accent.custom_minimum_size = Vector2(0, 2)
	main_v.add_child(accent)

	var title := Label.new()
	title.text = "COMBAT DEBRIEFING // TACTICAL TELEMETRY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#e09f24"))
	main_v.add_child(title)

	# 2-Column Body (65% Left / 35% Right)
	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 8)
	main_v.add_child(body_h)

	# --- LEFT COLUMN (65%): MISSION & ECONOMY ---
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 0.65
	left_v.add_theme_constant_override("separation", 4)
	body_h.add_child(left_v)

	_outcome_lbl = Label.new()
	_outcome_lbl.add_theme_font_size_override("font_size", 10)
	left_v.add_child(_outcome_lbl)

	_breach_lbl = Label.new()
	_breach_lbl.add_theme_font_size_override("font_size", 7)
	_breach_lbl.add_theme_color_override("font_color", Color("#9fb0c2"))
	left_v.add_child(_breach_lbl)

	var econ_panel := _make_stat_panel()
	left_v.add_child(econ_panel)
	_econ_lbl = Label.new()
	_econ_lbl.add_theme_font_size_override("font_size", 7)
	econ_panel.add_child(_econ_lbl)

	var combat_panel := _make_stat_panel()
	left_v.add_child(combat_panel)
	_combat_lbl = Label.new()
	_combat_lbl.add_theme_font_size_override("font_size", 7)
	combat_panel.add_child(_combat_lbl)

	# --- RIGHT COLUMN (35%): MVP TURRET SPOTLIGHT ---
	var mvp_panel := PanelContainer.new()
	mvp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mvp_panel.size_flags_stretch_ratio = 0.35
	var mvp_sb := StyleBoxFlat.new()
	mvp_sb.bg_color = Color("#161d26")
	mvp_sb.border_color = Color("#e09f24")
	mvp_sb.set_border_width_all(1)
	mvp_sb.set_content_margin_all(6)
	mvp_panel.add_theme_stylebox_override("panel", mvp_sb)
	body_h.add_child(mvp_panel)

	var mvp_v := VBoxContainer.new()
	mvp_v.alignment = BoxContainer.ALIGNMENT_CENTER
	mvp_v.add_theme_constant_override("separation", 4)
	mvp_panel.add_child(mvp_v)

	var mvp_hdr := Label.new()
	mvp_hdr.text = "MVP UNIT // TOP DAMAGE"
	mvp_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvp_hdr.add_theme_font_size_override("font_size", 8)
	mvp_hdr.add_theme_color_override("font_color", Color("#e09f24"))
	mvp_v.add_child(mvp_hdr)

	var icon_center := CenterContainer.new()
	mvp_v.add_child(icon_center)
	_mvp_icon = TextureRect.new()
	_mvp_icon.custom_minimum_size = Vector2(64, 64)
	_mvp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mvp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mvp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_center.add_child(_mvp_icon)

	_mvp_name_lbl = Label.new()
	_mvp_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_name_lbl.add_theme_font_size_override("font_size", 9)
	_mvp_name_lbl.add_theme_color_override("font_color", Color("#f0f4f8"))
	mvp_v.add_child(_mvp_name_lbl)

	_mvp_dmg_lbl = Label.new()
	_mvp_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_dmg_lbl.add_theme_font_size_override("font_size", 8)
	_mvp_dmg_lbl.add_theme_color_override("font_color", Color("#00e5ff"))
	mvp_v.add_child(_mvp_dmg_lbl)

	_roi_lbl = Label.new()
	_roi_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roi_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roi_lbl.add_theme_font_size_override("font_size", 7)
	_roi_lbl.add_theme_color_override("font_color", Color("#ffd86b"))
	mvp_v.add_child(_roi_lbl)

	# Footer: Centered [ RETURN TO COMMAND ]
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	main_v.add_child(foot)

	var close_btn := Button.new()
	close_btn.text = "[ RETURN TO COMMAND ]"
	close_btn.custom_minimum_size = Vector2(160, 24)
	close_btn.add_theme_font_size_override("font_size", 9)
	close_btn.pressed.connect(func() -> void:
		visible = false
		emit_signal("close_requested")
	)
	foot.add_child(close_btn)


func _make_stat_panel() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#161d26")
	sb.border_color = Color("#2e3b4b")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(5)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func show_report(r: Dictionary) -> void:
	visible = true
	var is_win: bool = bool(r.get("victory", false))
	if is_win:
		_outcome_lbl.text = "MISSION ACCOMPLISHED — WAVES %d/%d" % [int(r["waves_cleared"]), int(r["total_waves"])]
		_outcome_lbl.add_theme_color_override("font_color", Color("#38d973"))
		_breach_lbl.text = "PERIMETER SECURE — ZERO BASE BREACHES"
	else:
		_outcome_lbl.text = "BASE BREACHED — WAVE %d/%d" % [int(r["defeat_wave"]), int(r["total_waves"])]
		_outcome_lbl.add_theme_color_override("font_color", Color("#e84a38"))
		_breach_lbl.text = "BREACH UNIT: %s (REM HP: %.0f)" % [String(r["defeat_enemy"]).to_upper(), float(r["defeat_hp"])]

	_econ_lbl.text = (
		"COIN ECONOMY\n"
		+ "  EARNED: %d C  (KILLS: %d | CLEAR: %d | EARLY: %d)\n" % [
			int(r["coins_total_earned"]), int(r["coins_kills"]), int(r["coins_wave_clear"]), int(r["coins_early_bonus"])
		]
		+ "  SPENT:  %d C  (BUILD: %d | UPGRADE: %d)" % [
			int(r["coins_spent_build"]) + int(r["coins_spent_upgrade"]), int(r["coins_spent_build"]), int(r["coins_spent_upgrade"])
		]
	)

	_combat_lbl.text = (
		"COMBAT EFFICIENCY\n"
		+ "  EFFECTIVE DMG: %.0f | SHIELD ABSORBED: %.0f\n" % [float(r["total_effective_damage"]), float(r["total_shield_absorbed"])]
		+ "  ARMOR MITIGATED: %.0f | EFFICIENCY: %.1f%%" % [float(r["total_armor_mitigated"]), float(r["efficiency_ratio"]) * 100.0]
	)

	var mvp_cls: String = String(r.get("mvp_class", "N/A"))
	_mvp_icon.texture = _turret_icons.get(mvp_cls, null)
	if int(r.get("mvp_id", -1)) >= 0:
		_mvp_name_lbl.text = "#%d %s (LV.%d)" % [int(r["mvp_id"]), mvp_cls.to_upper(), int(r.get("mvp_level", 1))]
		_mvp_dmg_lbl.text = "TOTAL DMG: %.0f" % float(r["mvp_damage"])
	else:
		_mvp_name_lbl.text = "NO TURRETS BUILT"
		_mvp_dmg_lbl.text = "TOTAL DMG: 0"

	if int(r.get("roi_id", -1)) >= 0:
		_roi_lbl.text = "HIGHEST ROI: #%d %s (%.2f DMG/C)" % [int(r["roi_id"]), String(r["roi_class"]).to_upper(), float(r["best_roi"])]
	else:
		_roi_lbl.text = "HIGHEST ROI: N/A"
