extends Node2D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player_ship.tscn")

func _ready() -> void:
	var player := PLAYER_SCENE.instantiate()
	player.position = Vector2(240.0, 700.0)
	add_child(player)

func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	for x in range(24, int(viewport_size.x), 48):
		draw_line(Vector2(x, 0), Vector2(x, viewport_size.y), Color(0.12, 0.17, 0.28, 0.25), 1.0)
	for y in range(24, int(viewport_size.y), 48):
		draw_line(Vector2(0, y), Vector2(viewport_size.x, y), Color(0.12, 0.17, 0.28, 0.25), 1.0)
