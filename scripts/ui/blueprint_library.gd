extends Control

const BLUEPRINT_DIR := "user://blueprints"
var entries: Array[Dictionary] = []
var list: ItemList
var preview: TextureRect
var details: Label

func _ready() -> void:
	_load_index()
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	root.add_theme_constant_override("margin_left", 12)
	root.add_theme_constant_override("margin_right", 12)
	root.add_theme_constant_override("margin_top", 10)
	root.add_theme_constant_override("margin_bottom", 10)
	add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "X-CANVAS  /  BLUEPRINT ARCHIVE"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "← EDITOR"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn"))
	header.add_child(back)
	var subtitle := Label.new()
	subtitle.text = "Saved ship artwork • layered projects • local storage"
	subtitle.add_theme_color_override("font_color", Color("#8ca6c8"))
	root.add_child(subtitle)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	list = ItemList.new()
	list.custom_minimum_size.x = 150
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(_select_entry)
	body.add_child(list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	preview = TextureRect.new()
	preview.custom_minimum_size = Vector2(180, 180)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right.add_child(preview)
	details = Label.new()
	details.text = "Choose a blueprint to preview its artwork and details."
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(details)
	var actions := HBoxContainer.new()
	root.add_child(actions)
	var open := Button.new()
	open.text = "OPEN IN EDITOR"
	open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open.pressed.connect(_open_selected)
	actions.add_child(open)
	var remove := Button.new()
	remove.text = "DELETE"
	remove.pressed.connect(_delete_selected)
	actions.add_child(remove)

func _load_index() -> void:
	entries.clear()
	var path := BLUEPRINT_DIR + "/index.json"
	if not FileAccess.file_exists(path): return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for item in parsed:
			if typeof(item) == TYPE_DICTIONARY and FileAccess.file_exists(BLUEPRINT_DIR + "/" + str(item.get("file", ""))):
				entries.append(item)

func _refresh() -> void:
	list.clear()
	for item in entries:
		list.add_item(str(item.get("name", "Unnamed Blueprint")))
	if entries.is_empty():
		details.text = "No saved blueprints yet. Return to the editor and choose SAVE BLUEPRINT."
		preview.texture = null
	elif list.item_count > 0:
		list.select(0)
		_select_entry(0)

func _select_entry(index: int) -> void:
	if index < 0 or index >= entries.size(): return
	var item := entries[index]
	var image_path := BLUEPRINT_DIR + "/" + str(item.get("preview", ""))
	if FileAccess.file_exists(image_path):
		var image := Image.load_from_file(image_path)
		if image:
			preview.texture = ImageTexture.create_from_image(image)
	details.text = "%s\nLocal blueprint • layered project JSON + PNG preview" % str(item.get("name", "Blueprint"))

func _open_selected() -> void:
	var selected := list.get_selected_items()
	if selected.is_empty(): return
	var path := BLUEPRINT_DIR + "/" + str(entries[selected[0]].get("file", ""))
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		details.text = "Could not read this blueprint."
		return
	var destination := FileAccess.open("user://pixel_project.json", FileAccess.WRITE)
	if destination == null:
		details.text = "Could not stage the blueprint for the editor."
		return
	destination.store_string(source.get_as_text())
	get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn")

func _delete_selected() -> void:
	var selected := list.get_selected_items()
	if selected.is_empty(): return
	var item := entries[selected[0]]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BLUEPRINT_DIR + "/" + str(item.get("file", ""))))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BLUEPRINT_DIR + "/" + str(item.get("preview", ""))))
	entries.remove_at(selected[0])
	var file := FileAccess.open(BLUEPRINT_DIR + "/index.json", FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(entries, "\t"))
	_refresh()
