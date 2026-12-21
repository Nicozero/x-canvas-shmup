extends Control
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
