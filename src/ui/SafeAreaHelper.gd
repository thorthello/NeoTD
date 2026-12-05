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

class_name SafeAreaHelper
extends RefCounted

## Computes display safe-area margins (notch / camera punch-hole / rounded corners)
## converted from physical screen pixels into the active Godot viewport's coordinates.


static func get_viewport_margins(viewport: Viewport) -> Dictionary:
	var result := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	if viewport == null or not OS.has_feature("mobile"):
		return result
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if screen_size.x <= 0 or screen_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return result

	var vp_size: Vector2 = viewport.get_visible_rect().size
	var sx: float = vp_size.x / float(screen_size.x)
	var sy: float = vp_size.y / float(screen_size.y)

	result["left"] = maxi(0, int(ceil(float(safe_rect.position.x) * sx)))
	result["top"] = maxi(0, int(ceil(float(safe_rect.position.y) * sy)))
	result["right"] = maxi(0, int(ceil(float(screen_size.x - safe_rect.end.x) * sx)))
	result["bottom"] = maxi(0, int(ceil(float(screen_size.y - safe_rect.end.y) * sy)))
	return result


static func apply_to_margin_container(mc: MarginContainer, viewport: Viewport, base_pad: int = 0) -> void:
	if mc == null:
		return
	var m := get_viewport_margins(viewport)
	mc.add_theme_constant_override("margin_left", base_pad + int(m["left"]))
	mc.add_theme_constant_override("margin_top", base_pad + int(m["top"]))
	mc.add_theme_constant_override("margin_right", base_pad + int(m["right"]))
	mc.add_theme_constant_override("margin_bottom", base_pad + int(m["bottom"]))
