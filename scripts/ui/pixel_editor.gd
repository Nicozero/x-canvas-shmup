extends Control

const RadialToolSelector = preload("res://scripts/ui/editor_components/radial_tool_selector.gd")
const GameplayPreview = preload("res://scripts/ui/editor_components/gameplay_preview.gd")
const PixelCanvas = preload("res://scripts/ui/editor_components/pixel_canvas.gd")

var canvas_size := Vector2i(32, 32)
var frames: Array[PackedColorArray] = []
var layers: Array[Dictionary] = []
var active_layer := 0
var layer_list: ItemList
var layer_dock: PanelContainer
var document_name := "Untitled Ship"
var frame_index := 0
var undo_stack: Array[PackedColorArray] = []
var redo_stack: Array[PackedColorArray] = []
var current_color := Color("#55d6ff")
var tool := "Pencil"
var canvas_view: Control
var status_label: Label
var color_picker: ColorPickerButton
var radial_selector: Control
var ship_preview: TextureRect
var gameplay_preview: Control
var tool_button: Button


func _ready() -> void:
	var staged := "user://pixel_project.json"
	if FileAccess.file_exists(staged) and _load_project_file(staged):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(staged))
	else:
		var atlas_import := Image.load_from_file("user://atlas_selection.png")
		if atlas_import != null:
			atlas_import.convert(Image.FORMAT_RGBA8)
			canvas_size = Vector2i(atlas_import.get_width(), atlas_import.get_height())
			var imported_pixels := PackedColorArray()
			imported_pixels.resize(canvas_size.x * canvas_size.y)
			for y in canvas_size.y:
				for x in canvas_size.x:
					imported_pixels[y * canvas_size.x + x] = atlas_import.get_pixel(x, y)
			frames.append(imported_pixels)
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://atlas_selection.png"))
		else:
			frames.append(_blank_pixels(canvas_size))
		layers = [{"name": "Base", "visible": true, "locked": false, "frames": frames}]
		frames = layers[0].frames
	_build_ui()
	_update_canvas()
	_refresh_layer_list()

func _load_project_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY: return false
	canvas_size = Vector2i(int(parsed.get("width", 32)), int(parsed.get("height", 32)))
	document_name = str(parsed.get("name", "Untitled Ship"))
	layers.clear()
	var saved_layers = parsed.get("layers", [])
	if typeof(saved_layers) == TYPE_ARRAY and not saved_layers.is_empty():
		for saved in saved_layers:
			var layer_frames: Array[PackedColorArray] = []
			for colors in saved.get("frames", []):
				var pixels := PackedColorArray()
				for hex in colors: pixels.append(Color.html(str(hex)))
				layer_frames.append(pixels)
			if layer_frames.is_empty(): layer_frames.append(_blank_pixels(canvas_size))
			layers.append({"name": str(saved.get("name", "Layer")), "visible": bool(saved.get("visible", true)), "locked": bool(saved.get("locked", false)), "frames": layer_frames})
	else:
		var old_frames: Array[PackedColorArray] = []
		for colors in parsed.get("frames", []):
			var pixels := PackedColorArray()
			for hex in colors: pixels.append(Color.html(str(hex)))
			old_frames.append(pixels)
		if old_frames.is_empty(): old_frames.append(_blank_pixels(canvas_size))
		layers.append({"name": "Base", "visible": true, "locked": false, "frames": old_frames})
	active_layer = clampi(int(parsed.get("active_layer", 0)), 0, layers.size() - 1)
	frames = layers[active_layer].frames
	frame_index = clampi(int(parsed.get("frame_index", 0)), 0, frames.size() - 1)
	return true

func _blank_pixels(dim: Vector2i) -> PackedColorArray:
	var data := PackedColorArray()
	data.resize(dim.x * dim.y)
	data.fill(Color.TRANSPARENT)
	return data

func _build_ui() -> void:
	# Compact mobile-first studio: header, tools, large artboard, then preview/layers.
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 5)
	root.add_theme_constant_override("margin_left", 7)
	root.add_theme_constant_override("margin_right", 7)
	root.add_theme_constant_override("margin_top", 6)
	root.add_theme_constant_override("margin_bottom", 6)
	add_child(root)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _panel_style(Color("#10172d"), Color("#485b9b")))
	root.add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 7)
	header.add_child(header_row)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(_styled_label("X-CANVAS  /  PIXEL EDITOR", 14, Color("#f2f5ff")))
	brand.add_child(_styled_label(document_name, 9, Color("#8da5d8")))
	header_row.add_child(brand)
	_add_button(header_row, "LIBRARY", func(): get_tree().change_scene_to_file("res://scenes/blueprint_library.tscn"))
	_add_button(header_row, "SAVE", _save_project)

	var toolbar := PanelContainer.new()
	toolbar.add_theme_stylebox_override("panel", _panel_style(Color("#151d38"), Color("#394b83")))
	root.add_child(toolbar)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	toolbar.add_child(tools)
	tool_button = _make_button("✥  PENCIL  ▾", Vector2(112, 38))
	tool_button.pressed.connect(_toggle_radial_menu)
	tools.add_child(tool_button)
	_add_button(tools, "↶", _undo)
	_add_button(tools, "↷", _redo)
	_add_button(tools, "IMPORT", _import_png)
	_add_button(tools, "EXPORT", _export_png)

	var artboard_panel := PanelContainer.new()
	artboard_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	artboard_panel.add_theme_stylebox_override("panel", _panel_style(Color("#0b1225"), Color("#4b5f9b")))
	root.add_child(artboard_panel)
	var artboard := VBoxContainer.new()
	artboard.add_theme_constant_override("separation", 3)
	artboard_panel.add_child(artboard)
	var art_header := HBoxContainer.new()
	artboard.add_child(art_header)
	art_header.add_child(_styled_label("ARTBOARD", 10, Color("#d5e1ff")))
	var info := _styled_label("%d × %d PX   •   %s" % [canvas_size.x, canvas_size.y, tool.to_upper()], 9, Color("#80dfff"))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	art_header.add_child(info)
	canvas_view = PixelCanvas.new()
	canvas_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_view.custom_minimum_size = Vector2(240, 300)
	canvas_view.pixels_changed.connect(_on_pixels_changed)
	canvas_view.stroke_started.connect(_push_undo)
	artboard.add_child(canvas_view)
	var zoom_row := HBoxContainer.new()
	artboard.add_child(zoom_row)
	_add_button(zoom_row, "−", func(): canvas_view.zoom_level = maxf(4.0, canvas_view.zoom_level - 2.0); canvas_view.queue_redraw())
	var zoom_hint := _styled_label("PINCH / SCROLL TO ZOOM  •  DRAG TO DRAW", 9, Color("#8196c5"))
	zoom_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zoom_row.add_child(zoom_hint)
	_add_button(zoom_row, "+", func(): canvas_view.zoom_level = minf(40.0, canvas_view.zoom_level + 2.0); canvas_view.queue_redraw())
	_add_button(zoom_row, "FIT", func(): canvas_view.pan_offset = Vector2.ZERO; canvas_view.zoom_level = 12.0; canvas_view.queue_redraw())

	var lower := HBoxContainer.new()
	lower.custom_minimum_size.y = 174
	lower.add_theme_constant_override("separation", 5)
	root.add_child(lower)

	var color_panel := PanelContainer.new()
	color_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_panel.size_flags_stretch_ratio = 1.0
	color_panel.add_theme_stylebox_override("panel", _panel_style(Color("#141d38"), Color("#394b83")))
	lower.add_child(color_panel)
	var color_col := VBoxContainer.new()
	color_col.add_theme_constant_override("separation", 4)
	color_panel.add_child(color_col)
	color_col.add_child(_styled_label("COLOR + PALETTE", 10, Color("#e9efff")))
	color_picker = ColorPickerButton.new()
	color_picker.color = current_color
	color_picker.custom_minimum_size = Vector2(0, 38)
	color_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_picker.color_changed.connect(func(c):
		current_color = c
		_update_canvas()
	)
	color_col.add_child(color_picker)
	var palette_grid := GridContainer.new()
	palette_grid.columns = 5
	palette_grid.add_theme_constant_override("h_separation", 4)
	palette_grid.add_theme_constant_override("v_separation", 4)
	color_col.add_child(palette_grid)
	for hex in ["#F4F5FF", "#FF4D63", "#2779F5", "#FFD15C", "#39B98A", "#8748F5", "#C54DC8", "#9BAED0", "#25314D", "#0B1020"]:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(25, 25)
		swatch.tooltip_text = hex
		swatch.add_theme_stylebox_override("normal", _color_style(Color(hex)))
		swatch.pressed.connect(func():
			current_color = Color(hex)
			color_picker.color = current_color
			_update_canvas()
		)
		palette_grid.add_child(swatch)
	var size_picker := OptionButton.new()
	size_picker.custom_minimum_size.y = 32
	size_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in ["16 × 16", "32 × 32", "64 × 64", "128 × 128"]:
		size_picker.add_item(label)
	var size_index := 0
	for i in [16, 32, 64, 128]:
		if canvas_size == Vector2i(i, i): size_index = [16, 32, 64, 128].find(i)
	size_picker.select(size_index)
	size_picker.item_selected.connect(_resize_canvas)
	color_col.add_child(size_picker)

	var preview_layers := HBoxContainer.new()
	preview_layers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_layers.size_flags_stretch_ratio = 1.25
	preview_layers.add_theme_constant_override("separation", 4)
	lower.add_child(preview_layers)
	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_stretch_ratio = 0.8
	preview_panel.add_theme_stylebox_override("panel", _panel_style(Color("#0a1530"), Color("#5964bd")))
	preview_layers.add_child(preview_panel)
	var preview_col := VBoxContainer.new()
	preview_col.add_theme_constant_override("separation", 2)
	preview_panel.add_child(preview_col)
	var preview_head := HBoxContainer.new()
	preview_col.add_child(preview_head)
	preview_head.add_child(_styled_label("GAMEPLAY SCALE", 10, Color("#e8efff")))
	var preview_note := _styled_label("480 × 854", 8, Color("#83cfff"))
	preview_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	preview_head.add_child(preview_note)
	gameplay_preview = GameplayPreview.new()
	gameplay_preview.custom_minimum_size = Vector2(92, 126)
	gameplay_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gameplay_preview.ship_image = _frame_to_image(_composite_frame(frame_index))
	preview_col.add_child(gameplay_preview)

	layer_dock = PanelContainer.new()
	layer_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer_dock.size_flags_stretch_ratio = 1.2
	layer_dock.add_theme_stylebox_override("panel", _panel_style(Color("#141d38"), Color("#394b83")))
	preview_layers.add_child(layer_dock)
	var layer_col := VBoxContainer.new()
	layer_col.add_theme_constant_override("separation", 2)
	layer_dock.add_child(layer_col)
	var layer_head := HBoxContainer.new()
	layer_col.add_child(layer_head)
	layer_head.add_child(_styled_label("LAYERS", 10, Color("#e9efff")))
	var layer_spacer := Control.new()
	layer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer_head.add_child(layer_spacer)
	_add_button(layer_head, "+", _add_layer)
	_add_button(layer_head, "−", _delete_layer)
	layer_list = ItemList.new()
	layer_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layer_list.custom_minimum_size.y = 46
	layer_list.max_columns = 1
	layer_list.select_mode = ItemList.SELECT_SINGLE
	layer_list.item_selected.connect(_select_layer)
	layer_col.add_child(layer_list)
	var layer_ops := HBoxContainer.new()
	layer_col.add_child(layer_ops)
	_add_button(layer_ops, "↑", func(): _move_layer(-1))
	_add_button(layer_ops, "↓", func(): _move_layer(1))
	_add_button(layer_ops, "LOCK", _toggle_layer_lock)
	_add_button(layer_ops, "VIS", _toggle_layer_visibility)

	var timeline := PanelContainer.new()
	timeline.add_theme_stylebox_override("panel", _panel_style(Color("#121a32"), Color("#394b83")))
	root.add_child(timeline)
	var timeline_row := HBoxContainer.new()
	timeline_row.add_theme_constant_override("separation", 5)
	timeline.add_child(timeline_row)
	timeline_row.add_child(_styled_label("FRAMES", 9, Color("#aebfe7")))
	_add_button(timeline_row, "◀", func(): _change_frame(-1))
	var frame_label := _styled_label("%02d / %02d" % [frame_index + 1, frames.size()], 9, Color("#e9efff"))
	frame_label.name = "FrameCounter"
	frame_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timeline_row.add_child(frame_label)
	_add_button(timeline_row, "▶", func(): _change_frame(1))
	_add_button(timeline_row, "+ FRAME", _add_frame)
	_add_button(timeline_row, "CLEAR", _clear_frame)

	status_label = _styled_label("READY  •  %s" % document_name, 9, Color("#91a5c9"))
	root.add_child(status_label)

	radial_selector = RadialToolSelector.new()
	radial_selector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	radial_selector.visible = false
	radial_selector.tool_selected.connect(_set_tool)
	add_child(radial_selector)

func _panel_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _styled_label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _make_button(caption: String, minimum: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = minimum
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("#e6edff"))
	button.add_theme_stylebox_override("normal", _panel_style(Color("#222d49"), Color("#465982")))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#303e68"), Color("#8a63ff")))
	return button

func _color_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#91a8c8")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style

func _toggle_radial_menu() -> void:
	if radial_selector == null:
		return
	radial_selector.visible = not radial_selector.visible
	radial_selector.queue_redraw()

func _label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	return label

func _add_button(parent: Control, caption: String, action: Callable) -> void:
	var button := _make_button(caption, Vector2(0, 36))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)

func _set_tool(value: String) -> void:
	tool = value
	if tool_button != null:
		tool_button.text = "✥  " + value.to_upper() + "  ▾"
	if radial_selector != null:
		radial_selector.visible = false
	_update_canvas()
	_set_status("Tool: " + value)

func _update_canvas() -> void:
	if canvas_view == null or layers.is_empty(): return
	canvas_view.paint_color = current_color
	canvas_view.active_tool = tool if not layers[active_layer].locked else "Locked"
	canvas_view.mouse_filter = Control.MOUSE_FILTER_STOP if not layers[active_layer].locked and layers[active_layer].visible else Control.MOUSE_FILTER_IGNORE
	if canvas_view.dimensions != canvas_size or canvas_view.pixels.size() != frames[frame_index].size() or canvas_view.pixels != frames[frame_index]:
		canvas_view.dimensions = canvas_size
		canvas_view.sync_pixels(frames[frame_index])
	canvas_view.set_layer_context(_composite_range(0, active_layer), _composite_range(active_layer + 1, layers.size()))
	_refresh_ship_preview()

func _on_pixels_changed() -> void:
	frames[frame_index] = canvas_view.pixels
	layers[active_layer].frames = frames
	canvas_view.set_layer_context(_composite_range(0, active_layer), _composite_range(active_layer + 1, layers.size()))
	_refresh_ship_preview()
	if tool == "Eyedropper":
		current_color = canvas_view.paint_color
		color_picker.color = current_color

func _refresh_ship_preview() -> void:
	if frames.is_empty():
		return
	var image := _frame_to_image(_composite_frame(frame_index))
	if gameplay_preview != null:
		gameplay_preview.set_ship_image(image)

func _push_undo() -> void:
	if layers[active_layer].locked:
		return
	undo_stack.append(frames[frame_index].duplicate())
	if undo_stack.size() > 40: undo_stack.pop_front()
	redo_stack.clear()

func _undo() -> void:
	if undo_stack.is_empty(): return
	redo_stack.append(frames[frame_index].duplicate())
	frames[frame_index] = undo_stack.pop_back()
	_update_canvas()

func _redo() -> void:
	if redo_stack.is_empty(): return
	undo_stack.append(frames[frame_index].duplicate())
	frames[frame_index] = redo_stack.pop_back()
	_update_canvas()

func _clear_frame() -> void:
	if layers[active_layer].locked: return
	_push_undo()
	frames[frame_index] = _blank_pixels(canvas_size)
	_update_canvas()

func _resize_canvas(index: int) -> void:
	_push_undo()
	var values := [16, 32, 64, 128]
	var new_size := Vector2i(values[index], values[index])
	var old_size := canvas_size
	canvas_size = new_size
	for layer in layers:
		for frame_id in layer.frames.size():
			var old_pixels: PackedColorArray = layer.frames[frame_id]
			var resized := _blank_pixels(canvas_size)
			for y in mini(old_size.y, canvas_size.y):
				for x in mini(old_size.x, canvas_size.x):
					resized[y * canvas_size.x + x] = old_pixels[y * old_size.x + x]
			layer.frames[frame_id] = resized
	frames = layers[active_layer].frames
	_update_canvas()

func _add_frame() -> void:
	for layer in layers:
		layer.frames.insert(frame_index + 1, layer.frames[frame_index].duplicate())
	frames = layers[active_layer].frames
	frame_index += 1
	_update_canvas()
	_set_status("Frame %d / %d" % [frame_index + 1, frames.size()])

func _change_frame(delta: int) -> void:
	frame_index = clampi(frame_index + delta, 0, frames.size() - 1)
	_update_canvas()
	_set_status("Frame %d / %d" % [frame_index + 1, frames.size()])

func _set_status(message: String) -> void:
	if status_label: status_label.text = message

func _frame_to_image(data: PackedColorArray) -> Image:
	var image := Image.create(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
	for y in canvas_size.y:
		for x in canvas_size.x:
			image.set_pixel(x, y, data[y * canvas_size.x + x])
	return image

func _export_png() -> void:
	var path := "user://pixel_art_%d.png" % Time.get_ticks_msec()
	var err := _frame_to_image(_composite_frame(frame_index)).save_png(path)
	_set_status("PNG: " + path if err == OK else "PNG export failed")

func _import_png() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.png", "PNG Images")
	add_child(dialog)
	dialog.file_selected.connect(func(path):
		var image := Image.load_from_file(path)
		if image == null: _set_status("Could not load image"); return
		image.convert(Image.FORMAT_RGBA8)
		_push_undo()
		canvas_size = Vector2i(image.get_width(), image.get_height())
		var data := PackedColorArray()
		data.resize(canvas_size.x * canvas_size.y)
		for y in canvas_size.y:
			for x in canvas_size.x:
				data[y * canvas_size.x + x] = image.get_pixel(x, y)
		frames[frame_index] = data
		_update_canvas()
		_set_status("PNG imported")
	)
	dialog.popup_centered(Vector2i(600, 500))

func _save_project() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Save Blueprint"
	dialog.dialog_text = "Blueprint name:"
	var name_input := LineEdit.new()
	name_input.text = document_name
	name_input.placeholder_text = "Blueprint name"
	dialog.add_child(name_input)
	name_input.position = Vector2(16, 38)
	name_input.size = Vector2(320, 36)
	add_child(dialog)
	dialog.confirmed.connect(func():
		var clean := name_input.text.strip_edges()
		if clean.is_empty(): clean = "Untitled Ship"
		document_name = clean
		_save_blueprint(clean)
		dialog.queue_free()
	)
	dialog.canceled.connect(func(): dialog.queue_free())
	dialog.popup_centered(Vector2i(360, 150))

func _save_blueprint(name: String) -> void:
	var dir := "user://blueprints"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var safe_name := name.to_lower().replace(" ", "_").validate_filename()
	var base := dir + "/" + safe_name
	var payload := {"schema_version": 2, "name": name, "width": canvas_size.x, "height": canvas_size.y, "frame_index": frame_index, "active_layer": active_layer, "layers": []}
	for layer in layers:
		var layer_data := {"name": layer.name, "visible": layer.visible, "locked": layer.locked, "frames": []}
		for frame in layer.frames:
			var colors: Array[String] = []
			for c in frame: colors.append(c.to_html(true))
			layer_data.frames.append(colors)
		payload.layers.append(layer_data)
	var file := FileAccess.open(base + ".json", FileAccess.WRITE)
	if file == null:
		_set_status("Could not save blueprint")
		return
	file.store_string(JSON.stringify(payload))
	var composite := _composite_frame(frame_index)
	_frame_to_image(composite).save_png(base + ".png")
	var index_path := dir + "/index.json"
	var entries: Array = []
	if FileAccess.file_exists(index_path):
		var index_file := FileAccess.open(index_path, FileAccess.READ)
		if index_file:
			var parsed = JSON.parse_string(index_file.get_as_text())
			if typeof(parsed) == TYPE_ARRAY: entries = parsed
	var found := false
	for i in entries.size():
		if entries[i].get("file", "") == safe_name + ".json":
			entries[i] = {"name": name, "file": safe_name + ".json", "preview": safe_name + ".png"}
			found = true
	if not found: entries.append({"name": name, "file": safe_name + ".json", "preview": safe_name + ".png"})
	var index_file := FileAccess.open(index_path, FileAccess.WRITE)
	if index_file: index_file.store_string(JSON.stringify(entries, "\\t"))
	_set_status("Blueprint saved: " + name)

func _composite_range(first: int, last: int) -> PackedColorArray:
	var result := _blank_pixels(canvas_size)
	for layer_index in range(first, last):
		var layer: Dictionary = layers[layer_index]
		if not layer.visible or frame_index >= layer.frames.size(): continue
		var pixels: PackedColorArray = layer.frames[frame_index]
		for i in mini(result.size(), pixels.size()):
			if pixels[i].a > 0.0: result[i] = pixels[i]
	return result

func _composite_frame(index: int) -> PackedColorArray:
	var result := _blank_pixels(canvas_size)
	for layer in layers:
		if not layer.visible or index >= layer.frames.size(): continue
		var pixels: PackedColorArray = layer.frames[index]
		for i in mini(result.size(), pixels.size()):
			if pixels[i].a > 0.0: result[i] = pixels[i]
	return result

func _open_project() -> void:
	get_tree().change_scene_to_file("res://scenes/blueprint_library.tscn")

func _refresh_layer_list() -> void:
	if layer_list == null: return
	layer_list.clear()
	for i in layers.size():
		var layer: Dictionary = layers[i]
		var icon := "◉" if layer.visible else "○"
		var lock_text := "  🔒" if layer.locked else ""
		layer_list.add_item("%s  %s%s" % [icon, layer.name, lock_text])
		if i == active_layer: layer_list.select(i)

func _select_layer(index: int) -> void:
	if index < 0 or index >= layers.size(): return
	layers[active_layer].frames = frames
	active_layer = index
	frames = layers[active_layer].frames
	_update_canvas()
	_refresh_layer_list()
	_set_status("Active layer: " + str(layers[active_layer].name))

func _add_layer() -> void:
	var new_frames: Array[PackedColorArray] = []
	for i in frames.size(): new_frames.append(_blank_pixels(canvas_size))
	layers.append({"name": "Layer %d" % (layers.size() + 1), "visible": true, "locked": false, "frames": new_frames})
	_select_layer(layers.size() - 1)

func _duplicate_layer() -> void:
	var source: Dictionary = layers[active_layer]
	var copied: Array[PackedColorArray] = []
	for frame in source.frames: copied.append(frame.duplicate())
	layers.insert(active_layer + 1, {"name": str(source.name) + " Copy", "visible": true, "locked": false, "frames": copied})
	_select_layer(active_layer + 1)

func _delete_layer() -> void:
	if layers.size() <= 1:
		_set_status("At least one layer is required")
		return
	layers.remove_at(active_layer)
	active_layer = clampi(active_layer - 1, 0, layers.size() - 1)
	frames = layers[active_layer].frames
	_update_canvas()
	_refresh_layer_list()

func _toggle_layer_visibility() -> void:
	layers[active_layer].visible = not layers[active_layer].visible
	_update_canvas()
	_refresh_layer_list()

func _toggle_layer_lock() -> void:
	layers[active_layer].locked = not layers[active_layer].locked
	_update_canvas()
	_refresh_layer_list()
	_set_status("Layer locked" if layers[active_layer].locked else "Layer unlocked")

func _rename_layer() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Rename layer"
	var field := LineEdit.new()
	field.text = str(layers[active_layer].name)
	dialog.add_child(field)
	add_child(dialog)
	dialog.confirmed.connect(func():
		if not field.text.strip_edges().is_empty():
			layers[active_layer].name = field.text.strip_edges()
			_refresh_layer_list()
		dialog.queue_free()
	)
	dialog.canceled.connect(func(): dialog.queue_free())
	dialog.popup_centered(Vector2i(340, 140))

func _move_layer(direction: int) -> void:
	var target := active_layer + direction
	if target < 0 or target >= layers.size(): return
	var item: Dictionary = layers[active_layer]
	layers.remove_at(active_layer)
	layers.insert(target, item)
	active_layer = target
	_update_canvas()
	_refresh_layer_list()

func _toggle_layer_panel() -> void:
	if layer_dock: layer_dock.visible = not layer_dock.visible

