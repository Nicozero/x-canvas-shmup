extends SceneTree

const DocumentScript = preload("res://scripts/ui/editor_components/editor_document.gd")
const HistoryScript = preload("res://scripts/ui/editor_components/editor_history.gd")

var failures: int = 0

func _initialize() -> void:
	_test_layered_round_trip()
	_test_legacy_round_trip()
	_test_layer_selection_and_frame_alignment()
	_test_resize_preserves_pixels()
	_test_history_undo_redo()
	if failures == 0:
		print("EDITOR DOCUMENT TESTS: PASS")
		quit(0)
	else:
		push_error("EDITOR DOCUMENT TESTS: %d failure(s)" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _test_layered_round_trip() -> void:
	var source = DocumentScript.new()
	source.reset(Vector2i(3, 2), "Test Ship")
	var base: PackedColorArray = source.frames[0].duplicate()
	base[0] = Color("#ff2244")
	source.frames[0] = base
	source.sync_active_frames()

	var overlay_frames: Array[PackedColorArray] = [source.blank_pixels(source.canvas_size)]
	overlay_frames[0][4] = Color("#22cc88")
	source.layers.append({
		"name": "Glow",
		"visible": true,
		"locked": true,
		"frames": overlay_frames
	})
	source.active_layer = 1
	source.frames = overlay_frames
	source.frame_index = 0

	var serialized: Dictionary = source.to_dictionary()
	var restored = DocumentScript.new()
	var loaded: bool = restored.load_dictionary(serialized)
	_check(loaded, "layered document loads")
	_check(restored.document_name == "Test Ship", "document name survives round trip")
	_check(restored.canvas_size == Vector2i(3, 2), "canvas dimensions survive round trip")
	_check(restored.layers.size() == 2, "all layers survive round trip")
	_check(str(restored.layers[1].get("name", "")) == "Glow", "layer name survives round trip")
	_check(bool(restored.layers[1].get("locked", false)), "layer lock survives round trip")
	_check(restored.active_layer == 1 and restored.frame_index == 0, "active layer and frame survive round trip")
	_check(restored.frames[0][4].is_equal_approx(Color("#22cc88")), "pixel colors survive round trip")

func _test_legacy_round_trip() -> void:
	var legacy := {
		"name": "Old Ship",
		"width": 2,
		"height": 2,
		"frames": [
			["ff0000", "00ff00", "0000ff", "ffffff"],
			["000000", "111111", "222222", "333333"]
		],
		"frame_index": 1
	}
	var restored = DocumentScript.new()
	var loaded: bool = restored.load_dictionary(legacy)
	_check(loaded, "legacy root-frame document loads")
	_check(restored.layers.size() == 1, "legacy document becomes one base layer")
	_check(restored.frames.size() == 2, "legacy animation frames are retained")
	_check(restored.frames[0][0].is_equal_approx(Color("#ff0000")), "legacy pixel colors decode")
	_check(restored.frame_index == 1, "legacy active frame is restored")

func _test_layer_selection_and_frame_alignment() -> void:
	var document = DocumentScript.new()
	document.reset(Vector2i(2, 2))
	var second_frames: Array[PackedColorArray] = [document.blank_pixels(document.canvas_size)]
	second_frames[0][1] = Color("#abcdef")
	document.layers.append({"name": "Second", "visible": true, "locked": false, "frames": second_frames})
	_check(document.select_layer(1), "selecting a valid layer succeeds")
	_check(document.frames[0][1].is_equal_approx(Color("#abcdef")), "selected layer exposes its own frame buffer")
	document.frames[0][2] = Color("#123456")
	document.select_layer(0)
	document.select_layer(1)
	_check(document.frames[0][2].is_equal_approx(Color("#123456")), "edits sync before switching layers")

func _test_resize_preserves_pixels() -> void:
	var document = DocumentScript.new()
	document.reset(Vector2i(2, 2))
	document.frames[0][0] = Color("#ff0000")
	document.frames[0][3] = Color("#00ff00")
	document.sync_active_frames()
	document.resize_canvas(Vector2i(3, 3))
	_check(document.canvas_size == Vector2i(3, 3), "resize updates dimensions")
	_check(document.frames[0][0].is_equal_approx(Color("#ff0000")), "resize preserves top-left pixels")
	_check(document.frames[0][4].is_equal_approx(Color("#00ff00")), "resize preserves original row/column positions")
	_check(document.frames[0].size() == 9, "resize allocates the expected pixel count")

func _test_history_undo_redo() -> void:
	var document = DocumentScript.new()
	document.reset(Vector2i(2, 2), "History")
	var history = HistoryScript.new()
	var before: Dictionary = document.capture_state()
	history.push_snapshot(before)
	document.frames[0][0] = Color("#ff00ff")
	document.sync_active_frames()
	var edited: Dictionary = document.capture_state()
	var undone: Dictionary = history.undo(edited)
	document.restore_state(undone)
	_check(document.frames[0][0].a == 0.0, "undo restores the previous document")
	_check(history.can_redo(), "undo enables redo")
	var redone: Dictionary = history.redo(document.capture_state())
	document.restore_state(redone)
	_check(document.frames[0][0].is_equal_approx(Color("#ff00ff")), "redo restores the edited document")
	_check(history.can_undo(), "redo enables undo")
