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

class_name ObjectPool
extends RefCounted

## Pre-allocated generic Object Pool to eliminate runtime GC/allocation spikes
## on legacy hardware (iPhone 6 / Intel Celeron).

var _pool: Array = []
var _factory: Callable
var _reset_cb: Callable


func _init(initial_size: int, factory: Callable, reset_cb: Callable = Callable()) -> void:
	_factory = factory
	_reset_cb = reset_cb
	for i in range(initial_size):
		var obj: Variant = _factory.call()
		if _reset_cb.is_valid():
			_reset_cb.call(obj)
		_pool.append(obj)


func acquire() -> Variant:
	if _pool.is_empty():
		var obj: Variant = _factory.call()
		return obj
	return _pool.pop_back()


func release(obj: Variant) -> void:
	if obj == null:
		return
	if _reset_cb.is_valid():
		_reset_cb.call(obj)
	_pool.append(obj)


func available_count() -> int:
	return _pool.size()
