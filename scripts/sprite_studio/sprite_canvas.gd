extends Control
## Compact pixel canvas, independent from the archived editor.
signal image_changed
var image: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
var active_color := Color.WHITE
var active_tool := "PENCIL"
var _drawing := false
var _undo: Array[Image] = []
var _redo: Array[Image] = []
var _scale := 1.0
var _origin := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(260, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw() -> void:
	var available := size - Vector2(24, 24)
	_scale = maxf(1.0, floorf(minf(available.x / image.get_width(), available.y / image.get_height())))
	var extent := Vector2(image.get_width(), image.get_height()) * _scale
	_origin = (size - extent) * 0.5
	var tile := maxf(4.0, _scale * 2.0)
	for y in range(ceili(extent.y / tile)):
		for x in range(ceili(extent.x / tile)):
			var shade := Color("#263448") if (x + y) % 2 == 0 else Color("#1d2a3b")
			draw_rect(Rect2(_origin + Vector2(x, y) * tile, Vector2(tile, tile)), shade)
	draw_texture_rect(ImageTexture.create_from_image(image), Rect2(_origin, extent), false)
	if _scale >= 7.0:
		var grid := Color(0.04, 0.07, 0.10, 0.45)
		for x in range(image.get_width() + 1):
			var px := _origin.x + x * _scale
			draw_line(Vector2(px, _origin.y), Vector2(px, _origin.y + extent.y), grid)
		for y in range(image.get_height() + 1):
			var py := _origin.y + y * _scale
			draw_line(Vector2(_origin.x, py), Vector2(_origin.x + extent.x, py), grid)
	draw_rect(Rect2(_origin, extent), Color("#75c9ee"), false, 1.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var p := _to_pixel(event.position)
			if _inside(p):
				_push_undo()
				_drawing = true
				_paint(p)
		else:
			_drawing = false
	elif event is InputEventMouseMotion and _drawing:
		var p := _to_pixel(event.position)
		if _inside(p):
			_paint(p)

func _to_pixel(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - _origin.x) / _scale), floori((point.y - _origin.y) / _scale))

func _inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < image.get_width() and p.y < image.get_height()

func _paint(p: Vector2i) -> void:
	match active_tool:
		"PENCIL": image.set_pixel(p.x, p.y, active_color)
		"ERASER": image.set_pixel(p.x, p.y, Color.TRANSPARENT)
		"FILL":
			_flood_fill(p, image.get_pixelv(p), active_color)
			_drawing = false
	queue_redraw()
	image_changed.emit()

func _flood_fill(start: Vector2i, target: Color, replacement: Color) -> void:
	if target.is_equal_approx(replacement):
		return
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		var p: Vector2i = pending.pop_back()
		if not _inside(p) or not image.get_pixelv(p).is_equal_approx(target):
			continue
		image.set_pixelv(p, replacement)
		pending.append(p + Vector2i.LEFT)
		pending.append(p + Vector2i.RIGHT)
		pending.append(p + Vector2i.UP)
		pending.append(p + Vector2i.DOWN)

func set_tool(value: String) -> void:
	active_tool = value
	_drawing = false

func set_color(value: Color) -> void:
	active_color = value

func resize_canvas(dimensions: int) -> void:
	var next := Image.create(dimensions, dimensions, false, Image.FORMAT_RGBA8)
	var w := mini(dimensions, image.get_width())
	var h := mini(dimensions, image.get_height())
	next.blit_rect(image, Rect2i(0, 0, w, h), Vector2i.ZERO)
	image = next
	_undo.clear()
	_redo.clear()
	queue_redraw()
	image_changed.emit()

func undo() -> void:
	if _undo.is_empty(): return
	_redo.append(image.duplicate())
	image = _undo.pop_back()
	queue_redraw()
	image_changed.emit()

func redo() -> void:
	if _redo.is_empty(): return
	_undo.append(image.duplicate())
	image = _redo.pop_back()
	queue_redraw()
	image_changed.emit()

func load_png(path: String) -> Error:
	var loaded := Image.load_from_file(path)
	if loaded == null or loaded.is_empty() or loaded.get_width() > 256 or loaded.get_height() > 256:
		return ERR_INVALID_DATA
	_push_undo()
	loaded.convert(Image.FORMAT_RGBA8)
	image = loaded
	queue_redraw()
	image_changed.emit()
	return OK

func save_png(path: String) -> Error:
	return image.save_png(path)

func _push_undo() -> void:
	_undo.append(image.duplicate())
	if _undo.size() > 24: _undo.pop_front()
	_redo.clear()
