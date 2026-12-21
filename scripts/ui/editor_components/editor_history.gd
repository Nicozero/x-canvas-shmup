extends RefCounted
class_name EditorHistory

## Bounded pixel-frame history. One snapshot is recorded at the start of an
## editing action, not on every pixel update.

var limit: int = 40
var undo_stack: Array[PackedColorArray] = []
var redo_stack: Array[PackedColorArray] = []

func push_snapshot(pixels: PackedColorArray) -> void:
	undo_stack.append(pixels.duplicate())
	if undo_stack.size() > limit:
		undo_stack.pop_front()
	redo_stack.clear()

func undo(current: PackedColorArray) -> PackedColorArray:
	if undo_stack.is_empty():
		return current
	redo_stack.append(current.duplicate())
	return undo_stack.pop_back()

func redo(current: PackedColorArray) -> PackedColorArray:
	if redo_stack.is_empty():
		return current
	undo_stack.append(current.duplicate())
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
