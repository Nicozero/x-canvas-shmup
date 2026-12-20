extends Control

var canvas_size := Vector2i(32, 32)
var frames: Array[PackedColorArray] = []
var frame_index := 0
var undo_stack: Array[PackedColorArray] = []
var redo_stack: Array[PackedColorArray] = []
var current_color := Color("#55d6ff")
var tool := "Pencil"
var canvas_view: PixelCanvas
var status_label: Label
var color_picker: ColorPickerButton
var radial_selector: RadialToolSelector
var ship_preview: TextureRect
var tool_button: Button

class RadialToolSelector extends Control:
	signal tool_selected(tool_name: String)
	const TOOLS := ["Pencil", "Eraser", "Eyedropper", "Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse", "Fill", "Replace"]
	var selected := 0
	var tracking := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 100
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.05, 0.72))
		var center := size * 0.5
		draw_circle(center, 118.0, Color("#111c30"))
		draw_arc(center, 118.0, 0.0, TAU, 64, Color("#55d6ff"), 2.0)
		for i in TOOLS.size():
			var angle := -PI * 0.5 + TAU * float(i) / float(TOOLS.size())
			var point := center + Vector2(cos(angle), sin(angle)) * 82.0
			draw_circle(point, 37.0, Color("#28506c") if i == selected else Color("#263449"))
			draw_arc(point, 37.0, 0.0, TAU, 32, Color("#8ce7ff") if i == selected else Color("#536982"), 2.0)
			draw_string(ThemeDB.fallback_font, point + Vector2(-33, 4), TOOLS[i], HORIZONTAL_ALIGNMENT_CENTER, 66, 9, Color.WHITE)
		draw_circle(center, 38.0, Color("#0b1322"))
		draw_string(ThemeDB.fallback_font, center + Vector2(-25, 4), "TOOLS", HORIZONTAL_ALIGNMENT_CENTER, 50, 12, Color("#8ce7ff"))

	func _pick(pos: Vector2) -> void:
		var delta := pos - size * 0.5
		if delta.length() < 40.0 or delta.length() > 132.0:
			return
		var angle := atan2(delta.y, delta.x) + PI * 0.5
		if angle < 0.0:
			angle += TAU
		selected = posmod(roundi(angle / TAU * TOOLS.size()), TOOLS.size())
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed:
				tracking = true
				_pick(event.position)
			elif tracking:
				tracking = false
				tool_selected.emit(TOOLS[selected])
				visible = false
		elif event is InputEventScreenDrag and tracking:
			_pick(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				tracking = true
				_pick(event.position)
			elif tracking:
				tracking = false
				tool_selected.emit(TOOLS[selected])
				visible = false
		elif event is InputEventMouseMotion and tracking:
			_pick(event.position)

class PixelCanvas extends Control:
	signal pixels_changed
	signal stroke_started
	var pixels := PackedColorArray()
	var dimensions := Vector2i(32, 32)
	var paint_color := Color.WHITE
	var active_tool := "Pencil"
	var zoom_level := 12.0
	var drawing := false
	var pan_offset := Vector2.ZERO
	var pan_origin := Vector2.ZERO
	var panning := false
	var last_pixel := -1
	var shape_start_pos := Vector2.ZERO
	var pixel_image: Image
	var pixel_texture: ImageTexture
	var checker_texture: ImageTexture

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(280, 280)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_rebuild_textures()

	func _rebuild_textures() -> void:
		pixel_image = Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
		for y in dimensions.y:
			for x in dimensions.x:
				pixel_image.set_pixel(x, y, pixels[y * dimensions.x + x] if pixels.size() == dimensions.x * dimensions.y else Color.TRANSPARENT)
		pixel_texture = ImageTexture.create_from_image(pixel_image)
		var checker := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
		for y in dimensions.y:
			for x in dimensions.x:
				var shade := Color("#273449") if ((x / 4) + (y / 4)) % 2 == 0 else Color("#1c293b")
				checker.set_pixel(x, y, shade)
		checker_texture = ImageTexture.create_from_image(checker)
		queue_redraw()

	func sync_pixels(source: PackedColorArray) -> void:
		pixels = source
		_rebuild_textures()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111827"))
		var cell := minf(minf((size.x - 24.0) / dimensions.x, (size.y - 24.0) / dimensions.y), zoom_level)
		var origin := (size - Vector2(dimensions) * cell) * 0.5 + pan_offset
		var target := Rect2(origin, Vector2(dimensions) * cell)
		if checker_texture != null:
			draw_texture_rect(checker_texture, target, false)
		if pixel_texture != null:
			draw_texture_rect(pixel_texture, target, false)

	func _pixel_at(pos: Vector2) -> int:
		var cell := minf(minf((size.x - 24.0) / dimensions.x, (size.y - 24.0) / dimensions.y), zoom_level)
		var origin := (size - Vector2(dimensions) * cell) * 0.5 + pan_offset
		var local := (pos - origin) / cell
		var x := floori(local.x)
		var y := floori(local.y)
		if x < 0 or y < 0 or x >= dimensions.x or y >= dimensions.y:
			return -1
		return y * dimensions.x + x

	func _paint_index(index: int) -> bool:
		if index < 0 or index >= pixels.size():
			return false
		if active_tool == "Eyedropper":
			paint_color = pixels[index]
			return false
		var next_color := Color.TRANSPARENT if active_tool == "Eraser" else paint_color
		if pixels[index].is_equal_approx(next_color):
			return false
		pixels[index] = next_color
		var x := index % dimensions.x
		var y := floori(float(index) / float(dimensions.x))
		pixel_image.set_pixel(x, y, next_color)
		return true

	func _apply_at(pos: Vector2) -> void:
		var index := _pixel_at(pos)
		if index < 0:
			last_pixel = -1
			return
		if active_tool == "Eyedropper":
			_paint_index(index)
			pixels_changed.emit()
			return
		if active_tool == "Replace":
			if _replace_color(index):
				pixel_texture.update(pixel_image)
				pixels_changed.emit()
				queue_redraw()
			return
		if active_tool == "Fill":
			if _flood_fill(index):
				pixel_texture.update(pixel_image)
				pixels_changed.emit()
				queue_redraw()
			return
		var changed := false
		if last_pixel < 0:
			changed = _paint_index(index)
		else:
			var x0 := last_pixel % dimensions.x
			var y0 := floori(float(last_pixel) / float(dimensions.x))
			var x1 := index % dimensions.x
			var y1 := floori(float(index) / float(dimensions.x))
			var dx := absi(x1 - x0)
			var sx := 1 if x0 < x1 else -1
			var dy := -absi(y1 - y0)
			var sy := 1 if y0 < y1 else -1
			var err := dx + dy
			while true:
				if _paint_index(y0 * dimensions.x + x0):
					changed = true
				if x0 == x1 and y0 == y1:
					break
				var twice := 2 * err
				if twice >= dy:
					err += dy
					x0 += sx
				if twice <= dx:
					err += dx
					y0 += sy
		last_pixel = index
		if changed:
			pixel_texture.update(pixel_image)
			pixels_changed.emit()
			queue_redraw()

	func _replace_color(start_index: int) -> bool:
		if start_index < 0 or start_index >= pixels.size():
			return false
		var target := pixels[start_index]
		if target.is_equal_approx(paint_color):
			return false
		var changed := false
		for i in pixels.size():
			if pixels[i].is_equal_approx(target):
				changed = _paint_index(i) or changed
		return changed

	func _flood_fill(start_index: int) -> bool:
		if start_index < 0 or start_index >= pixels.size(): return false
		var target := pixels[start_index]
		if target.is_equal_approx(paint_color): return false
		var visited := PackedByteArray()
		visited.resize(pixels.size())
		var stack: Array[int] = [start_index]
		var changed := false
		while not stack.is_empty():
			var index: int = stack.pop_back()
			if index < 0 or index >= pixels.size() or visited[index] == 1: continue
			visited[index] = 1
			if not pixels[index].is_equal_approx(target): continue
			changed = _paint_index(index) or changed
			var x := index % dimensions.x
			var y := floori(float(index) / float(dimensions.x))
			if x > 0: stack.append(index - 1)
			if x + 1 < dimensions.x: stack.append(index + 1)
			if y > 0: stack.append(index - dimensions.x)
			if y + 1 < dimensions.y: stack.append(index + dimensions.x)
		return changed

	func _draw_shape(start_pos: Vector2, end_pos: Vector2) -> void:
		var start_index := _pixel_at(start_pos)
		var end_index := _pixel_at(end_pos)
		if start_index < 0 or end_index < 0: return
		var x0 := start_index % dimensions.x
		var y0 := floori(float(start_index) / float(dimensions.x))
		var x1 := end_index % dimensions.x
		var y1 := floori(float(end_index) / float(dimensions.x))
		var changed := false
		if start_index == end_index:
			changed = _paint_index(start_index)
		elif active_tool == "Line":
			var dx := absi(x1 - x0)
			var sx := 1 if x0 < x1 else -1
			var dy := -absi(y1 - y0)
			var sy := 1 if y0 < y1 else -1
			var err := dx + dy
			while true:
				changed = _paint_index(y0 * dimensions.x + x0) or changed
				if x0 == x1 and y0 == y1: break
				var twice := 2 * err
				if twice >= dy:
					err += dy
					x0 += sx
				if twice <= dx:
					err += dx
					y0 += sy
		else:
			var left := mini(x0, x1)
			var right := maxi(x0, x1)
			var top := mini(y0, y1)
			var bottom := maxi(y0, y1)
			if active_tool in ["Rectangle", "Filled Rect"]:
				for y in range(top, bottom + 1):
					for x in range(left, right + 1):
						if active_tool == "Filled Rect" or x == left or x == right or y == top or y == bottom:
							changed = _paint_index(y * dimensions.x + x) or changed
			else:
				var rx := maxf(0.5, float(right - left) * 0.5)
				var ry := maxf(0.5, float(bottom - top) * 0.5)
				var cx := (float(left) + float(right)) * 0.5
				var cy := (float(top) + float(bottom)) * 0.5
				for y in range(top, bottom + 1):
					for x in range(left, right + 1):
						var nx := (float(x) - cx) / rx
						var ny := (float(y) - cy) / ry
						var edge := nx * nx + ny * ny
						if edge <= 1.0 and (active_tool == "Filled Ellipse" or edge >= 0.65):
							changed = _paint_index(y * dimensions.x + x) or changed
		if changed:
			pixel_texture.update(pixel_image)
			pixels_changed.emit()
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				zoom_level = minf(zoom_level + 2.0, 40.0)
				queue_redraw()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				zoom_level = maxf(zoom_level - 2.0, 4.0)
				queue_redraw()
			elif event.button_index == MOUSE_BUTTON_MIDDLE:
				panning = event.pressed
				pan_origin = event.position - pan_offset
			elif event.button_index == MOUSE_BUTTON_LEFT:
				drawing = event.pressed
				if drawing:
					last_pixel = -1
					shape_start_pos = event.position
					if active_tool != "Eyedropper": stroke_started.emit()
					if active_tool in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
						return
					_apply_at(event.position)
				else:
					if active_tool in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
						_draw_shape(shape_start_pos, event.position)
					last_pixel = -1
		elif event is InputEventMouseMotion:
			if panning:
				pan_offset = event.position - pan_origin
				queue_redraw()
			elif drawing and active_tool not in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
				_apply_at(event.position)
		elif event is InputEventScreenTouch:
			if event.pressed:
				drawing = true
				last_pixel = -1
				shape_start_pos = event.position
				if active_tool != "Eyedropper": stroke_started.emit()
				if active_tool not in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
					_apply_at(event.position)
			else:
				if drawing and active_tool in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
					_draw_shape(shape_start_pos, event.position)
				drawing = false
				last_pixel = -1
		elif event is InputEventScreenDrag and drawing and active_tool not in ["Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse"]:
			_apply_at(event.position)

func _ready() -> void:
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
	_build_ui()
	_update_canvas()

func _blank_pixels(dim: Vector2i) -> PackedColorArray:
	var data := PackedColorArray()
	data.resize(dim.x * dim.y)
	data.fill(Color.TRANSPARENT)
	return data

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	root.add_theme_constant_override("margin_left", 10)
	root.add_theme_constant_override("margin_right", 10)
	root.add_theme_constant_override("margin_top", 8)
	root.add_theme_constant_override("margin_bottom", 8)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "X-CANVAS  /  PIXEL LAB"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	header.add_child(title)
	_add_button(header, "← LAB", func(): get_tree().change_scene_to_file("res://scenes/rd_lab.tscn"))

	var action_row := HBoxContainer.new()
	root.add_child(action_row)
	tool_button = Button.new()
	tool_button.text = "✥  PENCIL  ▾"
	tool_button.custom_minimum_size = Vector2(124, 42)
	tool_button.pressed.connect(_toggle_radial_menu)
	action_row.add_child(tool_button)
	_add_button(action_row, "UNDO", _undo)
	_add_button(action_row, "REDO", _redo)

	var workspace := HBoxContainer.new()
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation", 8)
	root.add_child(workspace)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_child(center)
	var hint := Label.new()
	hint.text = "DRAW  •  PINCH/SCROLL TO ZOOM  •  DRAG TO PAN"
	hint.add_theme_font_size_override("font_size", 10)
	center.add_child(hint)
	canvas_view = PixelCanvas.new()
	canvas_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_view.custom_minimum_size = Vector2(220, 260)
	canvas_view.pixels_changed.connect(_on_pixels_changed)
	canvas_view.stroke_started.connect(_push_undo)
	center.add_child(canvas_view)

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 112
	side.add_theme_constant_override("separation", 5)
	workspace.add_child(side)
	side.add_child(_label("COLOR STUDIO"))
	color_picker = ColorPickerButton.new()
	color_picker.color = current_color
	color_picker.custom_minimum_size = Vector2(104, 42)
	color_picker.color_changed.connect(func(c): current_color = c; _update_canvas())
	side.add_child(color_picker)

	var chips := HBoxContainer.new()
	side.add_child(chips)
	var foreground := Button.new()
	foreground.text = "FG"
	foreground.custom_minimum_size = Vector2(48, 32)
	foreground.add_theme_color_override("font_color", Color.BLACK)
	foreground.add_theme_color_override("font_hover_color", Color.BLACK)
	foreground.add_theme_stylebox_override("normal", _color_style(current_color))
	chips.add_child(foreground)
	var background := Button.new()
	background.text = "BG"
	background.custom_minimum_size = Vector2(48, 32)
	background.add_theme_color_override("font_color", Color.WHITE)
	background.add_theme_stylebox_override("normal", _color_style(Color("#172338")))
	background.pressed.connect(func(): current_color = Color("#172338"); color_picker.color = current_color; _update_canvas())
	chips.add_child(background)

	side.add_child(_label("QUICK PALETTE"))
	for hex in ["#55d6ff", "#ffffff", "#18233f", "#ff5470", "#ffcc4d", "#7bdf9e", "#a78bfa", "#000000", "#ff8a3d", "#4d6bff", "#a4b3c7", "#583c7a"]:
		var swatch := Button.new()
		swatch.text = " "
		swatch.custom_minimum_size = Vector2(30, 27)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.add_theme_stylebox_override("normal", _color_style(Color(hex)))
		swatch.pressed.connect(func(): current_color = Color(hex); color_picker.color = current_color; _update_canvas())
		side.add_child(swatch)

	side.add_child(_label("CANVAS"))
	var sizes := OptionButton.new()
	for label in ["16 × 16", "32 × 32", "64 × 64", "128 × 128"]:
		sizes.add_item(label)
	sizes.select(1)
	sizes.item_selected.connect(_resize_canvas)
	side.add_child(sizes)
	_add_button(side, "CLEAR", _clear_frame)
	_add_button(side, "+ FRAME", _add_frame)
	_add_button(side, "‹ FRAME", func(): _change_frame(-1))
	_add_button(side, "FRAME ›", func(): _change_frame(1))

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size.y = 116
	root.add_child(preview_panel)
	var preview_column := VBoxContainer.new()
	preview_panel.add_child(preview_column)
	var preview_header := Label.new()
	preview_header.text = "LIVE SHIP PREVIEW  •  CURRENT ARTWORK"
	preview_header.add_theme_font_size_override("font_size", 11)
	preview_column.add_child(preview_header)
	ship_preview = TextureRect.new()
	ship_preview.custom_minimum_size = Vector2(100, 78)
	ship_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ship_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ship_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_column.add_child(ship_preview)

	var footer := HBoxContainer.new()
	root.add_child(footer)
	_add_button(footer, "ASSETS", func(): get_tree().change_scene_to_file("res://scenes/atlas_library.tscn"))
	_add_button(footer, "IMPORT", _import_png)
	_add_button(footer, "EXPORT", _export_png)
	_add_button(footer, "SAVE", _save_project)
	_add_button(footer, "OPEN", _open_project)
	status_label = Label.new()
	status_label.text = "FRAME 1 / 1  •  32 × 32"
	root.add_child(status_label)

	radial_selector = RadialToolSelector.new()
	radial_selector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	radial_selector.visible = false
	radial_selector.tool_selected.connect(_set_tool)
	add_child(radial_selector)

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
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 34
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
	if canvas_view == null: return
	canvas_view.paint_color = current_color
	canvas_view.active_tool = tool
	if canvas_view.dimensions != canvas_size or canvas_view.pixels.size() != frames[frame_index].size() or canvas_view.pixels != frames[frame_index]:
		canvas_view.dimensions = canvas_size
		canvas_view.sync_pixels(frames[frame_index])
	_refresh_ship_preview()

func _on_pixels_changed() -> void:
	frames[frame_index] = canvas_view.pixels
	_refresh_ship_preview()
	if tool == "Eyedropper":
		current_color = canvas_view.paint_color
		color_picker.color = current_color

func _refresh_ship_preview() -> void:
	if ship_preview == null or frames.is_empty():
		return
	var image := _frame_to_image(frames[frame_index])
	var texture := ImageTexture.create_from_image(image)
	ship_preview.texture = texture

func _push_undo() -> void:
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
	_push_undo()
	frames[frame_index] = _blank_pixels(canvas_size)
	_update_canvas()

func _resize_canvas(index: int) -> void:
	_push_undo()
	var values := [16, 32, 64, 128]
	var new_size := Vector2i(values[index], values[index])
	var old := frames[frame_index]
	var old_size := canvas_size
	canvas_size = new_size
	var resized := _blank_pixels(canvas_size)
	for y in mini(old_size.y, canvas_size.y):
		for x in mini(old_size.x, canvas_size.x):
			resized[y * canvas_size.x + x] = old[y * old_size.x + x]
	frames[frame_index] = resized
	_update_canvas()

func _add_frame() -> void:
	frames.insert(frame_index + 1, frames[frame_index].duplicate())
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
	var err := _frame_to_image(frames[frame_index]).save_png(path)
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
	var payload := {"width": canvas_size.x, "height": canvas_size.y, "frames": []}
	for frame in frames:
		var colors: Array[String] = []
		for c in frame: colors.append(c.to_html(true))
		payload.frames.append(colors)
	var file := FileAccess.open("user://pixel_project.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(payload))
	_set_status("Saved user://pixel_project.json")

func _open_project() -> void:
	var file := FileAccess.open("user://pixel_project.json", FileAccess.READ)
	if file == null:
		_set_status("No saved project found")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY: return
	canvas_size = Vector2i(int(parsed.width), int(parsed.height))
	frames.clear()
	for colors in parsed.frames:
		var data := PackedColorArray()
		for hex in colors: data.append(Color.html(hex))
		frames.append(data)
	if frames.is_empty(): frames.append(_blank_pixels(canvas_size))
	frame_index = 0
	_update_canvas()
	_set_status("Project opened")
