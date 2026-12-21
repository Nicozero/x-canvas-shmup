extends RefCounted
class_name EditorHistory

## Bounded document snapshots. One snapshot is recorded at the start of an
## editing action, not on every pixel update.

var limit: int = 40
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []

func push_snapshot(state: Dictionary) -> void:
	undo_stack.append(state.duplicate(true))
	if undo_stack.size() > limit:
		undo_stack.pop_front()
	redo_stack.clear()

func undo(current: Dictionary) -> Dictionary:
	if undo_stack.is_empty():
		return current
	redo_stack.append(current.duplicate(true))
	return undo_stack.pop_back()

func redo(current: Dictionary) -> Dictionary:
	if redo_stack.is_empty():
		return current
	undo_stack.append(current.duplicate(true))
	if undo_stack.size() > limit:
		undo_stack.pop_front()
	return redo_stack.pop_back()

func clear() -> void:
	undo_stack.clear()
	redo_stack.clear()

func can_undo() -> bool:
	return not undo_stack.is_empty()

func can_redo() -> bool:
	return not redo_stack.is_empty()
