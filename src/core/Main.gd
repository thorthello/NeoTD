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

extends Node

## Root scene controller switching cleanly between MainMenu, HangarUI, and GameWorld.

const GAME_WORLD_SCENE := preload("res://scenes/GameWorld.tscn")

@onready var main_menu: MainMenu = $MainMenu
@onready var hangar_ui: HangarUI = $HangarUI

var _active_world: GameWorld = null


func _ready() -> void:
	hangar_ui.visible = false
	main_menu.start_match_requested.connect(_on_start_match)
	main_menu.open_hangar_requested.connect(_on_open_hangar)
	hangar_ui.back_requested.connect(_on_hangar_back)


func _on_start_match(map_data: MapData, difficulty: String) -> void:
	main_menu.visible = false
	hangar_ui.visible = false
	if _active_world != null:
		_active_world.queue_free()
	_active_world = GAME_WORLD_SCENE.instantiate()
	add_child(_active_world)
	_active_world.return_to_menu_requested.connect(_on_return_to_menu)
	_active_world.launch(map_data, difficulty)


func _on_open_hangar() -> void:
	main_menu.visible = false
	hangar_ui.visible = true
	hangar_ui.refresh()


func _on_hangar_back() -> void:
	hangar_ui.visible = false
	main_menu.visible = true
	main_menu.refresh_status()


func _on_return_to_menu() -> void:
	if _active_world != null:
		_active_world.queue_free()
		_active_world = null
	main_menu.visible = true
	main_menu.refresh_status()
