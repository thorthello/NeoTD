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

class_name GameWorld
extends Node2D

## Coordinates SimulationManager, FreeCamera2D, GameHUD, and CombatDebriefing.

signal return_to_menu_requested

@onready var sim: SimulationManager = $SimulationManager
@onready var cam: FreeCamera2D = $FreeCamera2D
@onready var hud: GameHUD = $GameHUD
@onready var debrief: CombatDebriefing = $CombatDebriefing


func _ready() -> void:
	cam.tile_tapped.connect(_on_tile_tapped)
	hud.bind_simulation(sim)
	hud.exit_requested.connect(func() -> void: emit_signal("return_to_menu_requested"))
	sim.match_ended.connect(_on_match_ended)
	debrief.close_requested.connect(func() -> void: emit_signal("return_to_menu_requested"))


func launch(map_data: MapData, difficulty: String) -> void:
	hud.visible = true
	var gadget: String = SaveManager.get_equipped_gadget()
	sim.start_match(map_data, difficulty, gadget)
	cam.configure_for_map(map_data)


func _on_tile_tapped(world_pos: Vector2) -> void:
	if sim == null or not sim.match_active or sim.map_data == null:
		return
	var cell: Vector2i = sim.map_data.world_to_cell(world_pos)
	if not sim.map_data.in_bounds(cell):
		return
	sim.selected_cell = cell
	if sim.tower_by_cell.has(cell):
		sim.selected_tower = sim.tower_by_cell[cell]
		sim.emit_signal("tower_selected", sim.selected_tower)
	else:
		sim.selected_tower = null
		sim.emit_signal("tile_selected", cell)
	sim.queue_redraw()


func _on_match_ended(report: Dictionary) -> void:
	if bool(report.get("victory", false)) and sim.map_data != null:
		var dc: int = 1
		if sim.difficulty == "Normal":
			dc = 2
		elif sim.difficulty == "Hard":
			dc = 3
		SaveManager.award_milestone("lvl_%d_%s" % [sim.map_data.id, sim.difficulty], dc)
		if sim.base_hp == sim.max_base_hp:
			SaveManager.award_milestone("lvl_%d_fullhp" % sim.map_data.id, 1)
	hud.visible = false
	debrief.show_report(report)
