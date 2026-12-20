extends Node2D

@export var move_speed: float = 320.0
@export var playfield_margin: float = 20.0

const HUMAN_ATLAS: Texture2D = preload("res://assets/ship_parts/atlases/ships_human.png")
const HUMAN_RED_SHIP_REGION := Rect2(0, 32, 32, 48)

func _ready() -> void:
	var ship_sprite := Sprite2D.new()
	ship_sprite.name = "ShipSprite"
	ship_sprite.texture = HUMAN_ATLAS
	ship_sprite.region_enabled = true
	ship_sprite.region_rect = HUMAN_RED_SHIP_REGION
	ship_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ship_sprite.scale = Vector2(2.0, 2.0)
	add_child(ship_sprite)

func _process(delta: float) -> void:
	var input_vector := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	position += input_vector * move_speed * delta
	var bounds := get_viewport_rect().size
	position.x = clampf(position.x, playfield_margin, bounds.x - playfield_margin)
	position.y = clampf(position.y, playfield_margin, bounds.y - playfield_margin)
