extends Node2D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player_ship.tscn")
const FIELD := Vector2(480.0, 854.0)
const PLAYER_SPEED := 340.0
const PLAYER_SHOT_INTERVAL := 0.16
const MAX_ENEMIES := 12
const MAX_PLAYER_SHOTS := 48
const MAX_ENEMY_SHOTS := 64

var player: Node2D
var player_shots: Array[Vector2] = []
var enemy_shots: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var stars: Array[Vector3] = []
var score := 0
var lives := 3
var elapsed := 0.0
var spawn_clock := 0.0
var fire_clock := 0.0
var enemy_fire_clock := 0.0
var hit_flash := 0.0
var is_paused := false
var is_game_over := false
var touch_active := false
var touch_position := Vector2.ZERO
var last_touch_position := Vector2.ZERO
var hud_label: Label
var status_label: Label
var pause_button: Button
var overlay: ColorRect
var overlay_title: Label
var overlay_button: Button

func _ready() -> void:
	randomize()
	for i in range(64):
		stars.append(Vector3(randf_range(0.0, FIELD.x), randf_range(0.0, FIELD.y), randf_range(24.0, 110.0)))
	player = PLAYER_SCENE.instantiate()
	player.position = Vector2(FIELD.x * 0.5, FIELD.y - 112.0)
	add_child(player)
	_build_hud()
	_update_hud()
	queue_redraw()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top := HBoxContainer.new()
	top.position = Vector2(14, 12)
	top.size = Vector2(452, 42)
	top.add_theme_constant_override("separation", 12)
	layer.add_child(top)
	hud_label = Label.new()
	hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_label.add_theme_font_size_override("font_size", 18)
	top.add_child(hud_label)
	pause_button = Button.new()
	pause_button.text = "Ⅱ"
	pause_button.custom_minimum_size = Vector2(48, 40)
	pause_button.pressed.connect(_toggle_pause)
	top.add_child(pause_button)
	status_label = Label.new()
	status_label.text = "DRAG TO MOVE  •  AUTO FIRE"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.anchor_left = 0.0
	status_label.anchor_right = 1.0
	status_label.anchor_top = 1.0
	status_label.anchor_bottom = 1.0
	status_label.offset_top = -34
	status_label.offset_bottom = -10
	status_label.add_theme_font_size_override("font_size", 12)
	layer.add_child(status_label)
	overlay = ColorRect.new()
	overlay.color = Color(0.015, 0.025, 0.065, 0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	layer.add_child(overlay)
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-145, -90)
	panel.size = Vector2(290, 180)
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_theme_constant_override("separation", 18)
	overlay.add_child(panel)
	overlay_title = Label.new()
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_title.add_theme_font_size_override("font_size", 30)
	panel.add_child(overlay_title)
	var detail := Label.new()
	detail.text = "X-CANVAS SHMUP"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(detail)
	overlay_button = Button.new()
	overlay_button.custom_minimum_size = Vector2(220, 48)
	overlay_button.pressed.connect(_overlay_action)
	panel.add_child(overlay_button)

func _process(delta: float) -> void:
	if is_paused or is_game_over:
		return
	elapsed += delta
	spawn_clock += delta
	fire_clock += delta
	enemy_fire_clock += delta
	hit_flash = maxf(0.0, hit_flash - delta)
	_update_stars(delta)
	_move_player(delta)
	_update_player_shots(delta)
	_update_enemies(delta)
	_update_enemy_shots(delta)
	_check_collisions()
	if spawn_clock >= maxf(0.48, 1.05 - elapsed * 0.006) and enemies.size() < MAX_ENEMIES:
		spawn_clock = 0.0
		_spawn_enemy()
	if enemy_fire_clock >= 1.15:
		enemy_fire_clock = 0.0
		_enemy_fire()
	if fire_clock >= PLAYER_SHOT_INTERVAL and player_shots.size() < MAX_PLAYER_SHOTS:
		fire_clock = 0.0
		player_shots.append(player.position + Vector2(-10, -30))
		player_shots.append(player.position + Vector2(10, -30))
	_check_collisions()
	_update_hud()
	queue_redraw()

func _update_stars(delta: float) -> void:
	for i in range(stars.size()):
		var star: Vector3 = stars[i]
		star.y += star.z * delta
		if star.y > FIELD.y:
			star.y = 0.0
			star.x = randf_range(0.0, FIELD.x)
		stars[i] = star

func _move_player(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction.length_squared() > 0.0:
		player.position += direction.normalized() * PLAYER_SPEED * delta
	elif touch_active:
		var drag := touch_position - last_touch_position
		player.position += drag
		last_touch_position = touch_position
	player.position.x = clampf(player.position.x, 24.0, FIELD.x - 24.0)
	player.position.y = clampf(player.position.y, 80.0, FIELD.y - 48.0)

func _update_player_shots(delta: float) -> void:
	for i in range(player_shots.size() - 1, -1, -1):
		player_shots[i].y -= 720.0 * delta
		if player_shots[i].y < -24.0:
			player_shots.remove_at(i)

func _spawn_enemy() -> void:
	var x := randf_range(38.0, FIELD.x - 38.0)
	enemies.append({"pos": Vector2(x, -34), "speed": randf_range(105.0, 165.0) + elapsed * 0.35, "phase": randf() * TAU, "hp": 2})

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		var pos: Vector2 = enemy.pos
		enemy.phase += delta * 1.6
		pos.y += float(enemy.speed) * delta
		pos.x += sin(float(enemy.phase)) * 38.0 * delta
		enemy.pos = pos
		enemies[i] = enemy
		if pos.y > FIELD.y + 40.0:
			enemies.remove_at(i)

func _enemy_fire() -> void:
	if enemies.is_empty() or enemy_shots.size() >= MAX_ENEMY_SHOTS:
		return
	var target := player.position
	for enemy in enemies:
		var origin: Vector2 = enemy.pos
		var velocity := (target - origin).normalized() * 245.0
		enemy_shots.append({"pos": origin + Vector2(0, 16), "vel": velocity})
		if enemy_shots.size() >= MAX_ENEMY_SHOTS:
			break

func _update_enemy_shots(delta: float) -> void:
	for i in range(enemy_shots.size() - 1, -1, -1):
		var shot: Dictionary = enemy_shots[i]
		var pos: Vector2 = shot.pos + shot.vel * delta
		shot.pos = pos
		enemy_shots[i] = shot
		if pos.y > FIELD.y + 20.0 or pos.x < -20.0 or pos.x > FIELD.x + 20.0:
			enemy_shots.remove_at(i)

func _check_collisions() -> void:
	for s in range(player_shots.size() - 1, -1, -1):
		var shot := player_shots[s]
		var hit_index := -1
		for e in range(enemies.size() - 1, -1, -1):
			var enemy: Dictionary = enemies[e]
			if shot.distance_squared_to(enemy.pos) < 26.0 * 26.0:
				hit_index = e
				break
		if hit_index >= 0:
			player_shots.remove_at(s)
			var target: Dictionary = enemies[hit_index]
			target.hp = int(target.hp) - 1
			if int(target.hp) <= 0:
				enemies.remove_at(hit_index)
				score += 100
			else:
				enemies[hit_index] = target
	for i in range(enemy_shots.size() - 1, -1, -1):
		var shot: Dictionary = enemy_shots[i]
		if hit_flash <= 0.0 and Vector2(shot.pos).distance_squared_to(player.position) < 22.0 * 22.0:
			enemy_shots.remove_at(i)
			_damage_player()
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		if hit_flash <= 0.0 and Vector2(enemy.pos).distance_squared_to(player.position) < 30.0 * 30.0:
			enemies.remove_at(i)
			_damage_player()

func _damage_player() -> void:
	lives -= 1
	hit_flash = 1.0
	if lives <= 0:
		lives = 0
		is_game_over = true
		overlay_title.text = "SHIP LOST"
		overlay_button.text = "PLAY AGAIN"
		overlay.visible = true
		status_label.text = "FINAL SCORE  %06d" % score

func _update_hud() -> void:
	hud_label.text = "SCORE  %06d     HULL  %d" % [score, lives]

func _toggle_pause() -> void:
	if is_game_over:
		return
	is_paused = not is_paused
	overlay.visible = is_paused
	overlay_title.text = "PAUSED" if is_paused else ""
	overlay_button.text = "RESUME"
	pause_button.text = "▶" if is_paused else "Ⅱ"

func _overlay_action() -> void:
	if is_game_over:
		get_tree().reload_current_scene()
	else:
		_toggle_pause()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_active = true
			touch_position = _screen_to_field(event.position)
			last_touch_position = touch_position
		else:
			touch_active = false
	elif event is InputEventScreenDrag:
		touch_position = _screen_to_field(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touch_active = event.pressed
		touch_position = _screen_to_field(event.position)
		last_touch_position = touch_position
	elif event is InputEventMouseMotion and touch_active:
		touch_position = _screen_to_field(event.position)

func _screen_to_field(point: Vector2) -> Vector2:
	var viewport := get_viewport_rect().size
	var scale_factor := minf(viewport.x / FIELD.x, viewport.y / FIELD.y)
	var offset := (viewport - FIELD * scale_factor) * 0.5
	return (point - offset) / scale_factor

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.018, 0.027, 0.075))
	for star in stars:
		var p := Vector2(star.x, star.y)
		draw_circle(p, 1.0 if star.z < 65.0 else 1.6, Color(0.52, 0.72, 1.0, 0.45))
	for y in range(0, int(FIELD.y), 96):
		draw_line(Vector2(0, y), Vector2(FIELD.x, y), Color(0.12, 0.20, 0.34, 0.13), 1.0)
	for shot in player_shots:
		draw_rect(Rect2(shot - Vector2(2, 12), Vector2(4, 20)), Color(0.35, 0.9, 1.0))
		draw_circle(shot, 4.0, Color(0.35, 0.9, 1.0, 0.28))
	for shot in enemy_shots:
		draw_circle(shot.pos, 5.0, Color(1.0, 0.32, 0.28))
		draw_circle(shot.pos, 8.0, Color(1.0, 0.24, 0.2, 0.18))
	for enemy in enemies:
		var p: Vector2 = enemy.pos
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, 18), p + Vector2(-20, -12), p + Vector2(-8, -8), p + Vector2(0, -18), p + Vector2(8, -8), p + Vector2(20, -12)]), Color(1.0, 0.28, 0.34))
		draw_line(p + Vector2(-10, 0), p + Vector2(10, 0), Color(1.0, 0.82, 0.7), 2.0)
	if player and hit_flash <= 0.0:
		var p := player.position
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -30), p + Vector2(-22, 20), p + Vector2(-7, 14), p + Vector2(0, 20), p + Vector2(7, 14), p + Vector2(22, 20)]), Color(0.28, 0.78, 1.0))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -18), p + Vector2(-7, 12), p + Vector2(0, 8), p + Vector2(7, 12)]), Color(0.85, 0.96, 1.0))
		draw_circle(p + Vector2(0, 22), 5.0, Color(1.0, 0.56, 0.2, 0.8))
