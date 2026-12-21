extends Control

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
var canvas_view: PixelCanvas
var status_label: Label
var color_picker: ColorPickerButton
var radial_selector: RadialToolSelector
var ship_preview: TextureRect
var gameplay_preview: GameplayPreview
var tool_button: Button

class RadialToolSelector extends Control:
	signal tool_selected(tool_name: String)
	const TOOLS := ["Pencil", "Eraser", "Eyedropper", "Line", "Rectangle", "Filled Rect", "Ellipse", "Filled Ellipse", "Fill", "Replace"]
	var selected := 0
	var tracking := false

	
class GameplayPreview extends Control:
	var ship_image: Image
	var ship_texture: ImageTexture

	func _draw() -> void:
		var field := Vector2(480.0, 854.0)
		var scale_factor := minf(size.x / field.x, size.y / field.y)
		if scale_factor <= 0.0: return
		var origin := (size - field * scale_factor) * 0.5
		var rect := Rect2(origin, field * scale_factor)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#080d1d"))
		draw_rect(rect, Color("#07142e"))
		for i in range(46):
			var x := fposmod(float(i * 97 + 31), field.x)
			var y := fposmod(float(i * 173 + 19), field.y)
			var p := origin + Vector2(x, y) * scale_factor
			draw_circle(p, maxf(0.55, scale_factor * 1.15), Color(0.45, 0.68, 1.0, 0.55))
		for p in [Vector2(95, 245), Vector2(380, 340), Vector2(72, 560), Vector2(405, 690)]:
			var c := origin + p * scale_factor
			draw_circle(c, 13.0 * scale_factor, Color("#303b5b"))
			draw_arc(c, 13.0 * scale_factor, 0.0, TAU, 20, Color("#7183ad"), maxf(0.5, scale_factor))
		for x in [190.0, 290.0]:
			var bullet := origin + Vector2(x, 650.0) * scale_factor
			draw_rect(Rect2(bullet - Vector2(1.5, 13.0) * scale_factor, Vector2(3.0, 26.0) * scale_factor), Color("#51dfff"))
		for x in [105.0, 240.0, 365.0]:
			var enemy := origin + Vector2(x, 170.0) * scale_factor
			draw_colored_polygon(PackedVector2Array([enemy + Vector2(0, 17) * scale_factor, enemy + Vector2(-17, -10) * scale_factor, enemy + Vector2(0, -15) * scale_factor, enemy + Vector2(17, -10) * scale_factor]), Color("#ed536d"))
		if ship_image != null:
			if ship_texture == null or ship_texture.get_size() != Vector2(ship_image.get_size()):
				ship_texture = ImageTexture.create_from_image(ship_image)
			# Gameplay draws the player into a 44x50 logical-pixel footprint.
			var ship_rect := Rect2(origin + Vector2(218.0, 742.0) * scale_factor, Vector2(44.0, 50.0) * scale_factor)
			draw_texture_rect(ship_texture, ship_rect, false, Color.WHITE)
		draw_rect(rect, Color("#6479bd"), false, maxf(1.0, scale_factor * 2.0))

	func set_ship_image(value: Image) -> void:
		ship_image = value
		ship_texture = ImageTexture.create_from_image(value) if value != null else null
		queue_redraw()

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
	var underlay_texture: ImageTexture
	var overlay_texture: ImageTexture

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

	func set_layer_context(underlay: PackedColorArray, overlay: PackedColorArray) -> void:
		underlay_texture = _texture_from_pixels(underlay)
		overlay_texture = _texture_from_pixels(overlay)
		queue_redraw()

	func _texture_from_pixels(source: PackedColorArray) -> ImageTexture:
		var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
		for i in mini(source.size(), dimensions.x * dimensions.y):
			image.set_pixel(i % dimensions.x, floori(float(i) / float(dimensions.x)), source[i])
		return ImageTexture.create_from_image(image)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111827"))
		var cell := minf(minf((size.x - 24.0) / dimensions.x, (size.y - 24.0) / dimensions.y), zoom_level)
		var origin := (size - Vector2(dimensions) * cell) * 0.5 + pan_offset
		var target := Rect2(origin, Vector2(dimensions) * cell)
		if checker_texture != null:
			draw_texture_rect(checker_texture, target, false)
		if underlay_texture != null:
			draw_texture_rect(underlay_texture, target, false)
		if pixel_texture != null:
			draw_texture_rect(pixel_texture, target, false)
		if overlay_texture != null:
			draw_texture_rect(overlay_texture, target, false)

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
	var texture := ImageTexture.create_from_image(image)
	ship_preview.texture = texture if ship_preview != null else null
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

