extends Control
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

