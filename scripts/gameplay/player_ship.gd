extends Node2D

@export var move_speed: float = 320.0
@export var playfield_margin: float = 20.0

func _process(delta: float) -> void:
	var input_vector := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	position += input_vector * move_speed * delta
	var bounds := get_viewport_rect().size
	position.x = clampf(position.x, playfield_margin, bounds.x - playfield_margin)
	position.y = clampf(position.y, playfield_margin, bounds.y - playfield_margin)
	queue_redraw()

func _draw() -> void:
	var hull := PackedVector2Array([
		Vector2(0, -22), Vector2(13, 15), Vector2(0, 9), Vector2(-13, 15)
	])
	draw_colored_polygon(hull, Color(0.25, 0.82, 1.0))
	draw_line(Vector2(0, -15), Vector2(0, 5), Color(0.85, 0.97, 1.0), 2.0)
	draw_circle(Vector2(0, 15), 4.0, Color(1.0, 0.55, 0.2))
