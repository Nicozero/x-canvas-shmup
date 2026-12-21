extends RefCounted
class_name EditorHistory

## Bounded document snapshots. Each stack is limited by both count and memory.

var limit: int = 40
var memory_limit_bytes: int = 24 * 1024 * 1024
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []

func _estimate_state_bytes(state: Dictionary) -> int:
	var total := 0
	var layers: Array = state.get("layers", [])
	for layer in layers:
		var layer_frames: Array = layer.get("frames", [])
		for frame in layer_frames:
			var pixels: PackedColorArray = frame
			total += pixels.size() * 16
	return total

func _trim_stack(stack: Array[Dictionary]) -> void:
	var total := 0
	for state in stack:
		total += _estimate_state_bytes(state)
	while not stack.is_empty() and (stack.size() > limit or total > memory_limit_bytes):
		total -= _estimate_state_bytes(stack.pop_front())

func push_snapshot(state: Dictionary) -> void:
	undo_stack.append(state.duplicate(true))
	_trim_stack(undo_stack)
	redo_stack.clear()

func undo(current: Dictionary) -> Dictionary:
	if undo_stack.is_empty():
		return current
	redo_stack.append(current.duplicate(true))
	_trim_stack(redo_stack)
	return undo_stack.pop_back()

func redo(current: Dictionary) -> Dictionary:
	if redo_stack.is_empty():
		return current
	undo_stack.append(current.duplicate(true))
	_trim_stack(undo_stack)
	return redo_stack.pop_back()

func clear() -> void:
	undo_stack.clear()
	redo_stack.clear()

func can_undo() -> bool:
	return not undo_stack.is_empty()

func can_redo() -> bool:
	return not redo_stack.is_empty()
