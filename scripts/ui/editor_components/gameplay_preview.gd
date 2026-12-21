extends Control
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
			var c: Vector2 = origin + (p as Vector2) * scale_factor
			draw_circle(c, 13.0 * scale_factor, Color("#303b5b"))
			draw_arc(c, 13.0 * scale_factor, 0.0, TAU, 20, Color("#7183ad"), maxf(0.5, scale_factor))
		for x in [190.0, 290.0]:
			var bullet := origin + Vector2(x, 650.0) * scale_factor
			draw_rect(Rect2(bullet - Vector2(1.5, 13.0) * scale_factor, Vector2(3.0, 26.0) * scale_factor), Color("#51dfff"))
		for x in [105.0, 240.0, 365.0]:
			var enemy := origin + Vector2(x, 170.0) * scale_factor
			draw_colored_polygon(PackedVector2Array([enemy + Vector2(0, 17) * scale_factor, enemy + Vector2(-17, -10) * scale_factor, enemy + Vector2(0, -15) * scale_factor, enemy + Vector2(17, -10) * scale_factor]), Color("#ed536d"))
		if ship_image != null and ship_texture != null:
			var ship_rect := Rect2(origin + Vector2(218.0, 742.0) * scale_factor, Vector2(44.0, 50.0) * scale_factor)
			draw_texture_rect(ship_texture, ship_rect, false, Color.WHITE)
		draw_rect(rect, Color("#6479bd"), false, maxf(1.0, scale_factor * 2.0))

	func set_ship_image(value: Image) -> void:
		ship_image = value
		ship_texture = ImageTexture.create_from_image(value) if value != null else null
		queue_redraw()

