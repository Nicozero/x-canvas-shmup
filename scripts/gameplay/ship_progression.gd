class_name ShipProgression
extends RefCounted

signal level_changed(previous_level: int, new_level: int)

const MIN_LEVEL: int = 1
const MAX_LEVEL: int = 5
var level: int = MIN_LEVEL

func upgrade() -> bool:
	return _set_level(level + 1)

func downgrade_on_hit() -> bool:
	return _set_level(level - 1)

func set_level(target_level: int) -> bool:
	return _set_level(target_level)

func _set_level(target_level: int) -> bool:
	var next_level := clampi(target_level, MIN_LEVEL, MAX_LEVEL)
	if next_level == level:
		return false
	var previous := level
	level = next_level
	level_changed.emit(previous, level)
	return true
