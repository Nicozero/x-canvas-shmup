extends Control

const BULLET_ATLAS: Texture2D = preload("res://assets/bullet_parts/atlases/M484BulletCollection1.png")
const SAVE_PATH := "user://bullet_blueprints.json"

class AtlasPicker extends Control:
	signal region_changed(rect: Rect2i)
	var texture: Texture2D
	var region := Rect2i()
	var dragging := false
	var start := Vector2i.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _image_rect() -> Rect2:
		if texture == null: return Rect2()
		var scale := minf(size.x / texture.get_width(), size.y / texture.get_height())
		var drawn := Vector2(texture.get_size()) * scale
		return Rect2((size - drawn) * 0.5, drawn)

	func _to_image(p: Vector2) -> Vector2i:
		var r := _image_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0: return Vector2i.ZERO
		var v := (p - r.position) / r.size
		return Vector2i(clampi(floori(v.x * texture.get_width()), 0, texture.get_width()), clampi(floori(v.y * texture.get_height()), 0, texture.get_height()))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#101827"))
		if texture == null: return
		var r := _image_rect()
		draw_texture_rect(texture, r, false)
		if region.size.x > 0 and region.size.y > 0:
			var scale := r.size / Vector2(texture.get_size())
			var shown := Rect2(r.position + Vector2(region.position) * scale, Vector2(region.size) * scale)
			draw_rect(shown, Color(0.1, 0.85, 1.0, 0.22), true)
			draw_rect(shown, Color("#55d6ff"), false, 2.0)

	func _gui_input(event: InputEvent) -> void:
		if texture == null: return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				start = _to_image(event.position)
				region = Rect2i(start, Vector2i.ONE)
			else:
				dragging = false
				region_changed.emit(region)
			queue_redraw()
		elif event is InputEventMouseMotion and dragging:
			var p := _to_image(event.position)
			var l := mini(start.x, p.x)
			var t := mini(start.y, p.y)
			region = Rect2i(l, t, maxi(1, absi(p.x - start.x)), maxi(1, absi(p.y - start.y)))
			queue_redraw()

var picker: AtlasPicker
var name_field: LineEdit
var type_picker: OptionButton
var behavior_picker: OptionButton
var trigger_picker: OptionButton
var speed_slider: HSlider
var damage_slider: HSlider
var preview_label: Label
var saved_picker: OptionButton
var status_label: Label
var blueprints: Array[Dictionary] = []

func _ready() -> void:
	_load_blueprints()
	_build_ui()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 7)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "R&D LAB  /  BULLET WORKSHOP"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "← ATLAS LIBRARY"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/atlas_library.tscn"))
	header.add_child(back)

	var hint := Label.new()
	hint.text = "Select a projectile sprite from the source sheet, then define its reusable blueprint. Source art remains untouched."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)

	picker = AtlasPicker.new()
	picker.texture = BULLET_ATLAS
	picker.custom_minimum_size = Vector2(280, 240)
	picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker.region_changed.connect(_on_region_changed)
	root.add_child(picker)

	preview_label = Label.new()
	preview_label.text = "No projectile region selected"
	root.add_child(preview_label)

	var name_row := HBoxContainer.new()
	root.add_child(name_row)
	name_field = LineEdit.new()
	name_field.placeholder_text = "Blueprint name (e.g. Cyan Needle)"
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_field)

	type_picker = _add_option(root, "PROJECTILE TYPE", ["Orb", "Bolt", "Laser", "Missile", "Blade", "Mine"])
	behavior_picker = _add_option(root, "BEHAVIOR", ["Straight", "Homing", "Spread", "Spiral", "Returning", "Stationary"])
	trigger_picker = _add_option(root, "FIRE MODE", ["Auto", "Charge", "Cooldown", "Burst"])

	var speed_row := HBoxContainer.new()
	root.add_child(speed_row)
	var speed_label := Label.new()
	speed_label.text = "SPEED"
	speed_label.custom_minimum_size.x = 65
	speed_row.add_child(speed_label)
	speed_slider = HSlider.new()
	speed_slider.min_value = 1
	speed_slider.max_value = 20
	speed_slider.value = 8
	speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(speed_slider)

	var damage_row := HBoxContainer.new()
	root.add_child(damage_row)
	var damage_label := Label.new()
	damage_label.text = "DAMAGE"
	damage_label.custom_minimum_size.x = 65
	damage_row.add_child(damage_label)
	damage_slider = HSlider.new()
	damage_slider.min_value = 1
	damage_slider.max_value = 10
	damage_slider.value = 1
	damage_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	damage_row.add_child(damage_slider)

	var actions := HBoxContainer.new()
	root.add_child(actions)
	var save := Button.new()
	save.text = "SAVE BLUEPRINT"
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(_save_blueprint)
	actions.add_child(save)
	var clear := Button.new()
	clear.text = "CLEAR REGION"
	clear.pressed.connect(func(): picker.region = Rect2i(); picker.queue_redraw(); _on_region_changed(Rect2i()))
	actions.add_child(clear)

	saved_picker = OptionButton.new()
	saved_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saved_picker.item_selected.connect(_load_selected_blueprint)
	root.add_child(saved_picker)
	_refresh_saved_list()
	status_label = Label.new()
	status_label.text = "Blueprints are stored locally on this device."
	root.add_child(status_label)

func _add_option(parent: Control, caption: String, choices: Array) -> OptionButton:
	var column := VBoxContainer.new()
	parent.add_child(column)
	var label := Label.new()
	label.text = caption
	column.add_child(label)
	var option := OptionButton.new()
	for choice in choices: option.add_item(choice)
	option.select(0)
	column.add_child(option)
	return option

func _on_region_changed(rect: Rect2i) -> void:
	preview_label.text = "Atlas region  x:%d  y:%d  w:%d  h:%d" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y] if rect.size.x > 0 and rect.size.y > 0 else "No projectile region selected"

func _save_blueprint() -> void:
	if picker.region.size.x < 2 or picker.region.size.y < 2:
		status_label.text = "Select a projectile sprite first."
		return
	var title := name_field.text.strip_edges()
	if title.is_empty(): title = "Projectile %d" % (blueprints.size() + 1)
	var data := {
		"id": "bullet_%d" % Time.get_ticks_msec(),
		"name": title,
		"atlas_id": "bullet_collection_1",
		"source_rect": {"x": picker.region.position.x, "y": picker.region.position.y, "width": picker.region.size.x, "height": picker.region.size.y},
		"projectile_type": type_picker.get_item_text(type_picker.selected),
		"behavior": behavior_picker.get_item_text(behavior_picker.selected),
		"fire_mode": trigger_picker.get_item_text(trigger_picker.selected),
		"speed": int(speed_slider.value),
		"damage": int(damage_slider.value)
	}
	blueprints.append(data)
	_write_blueprints()
	_refresh_saved_list()
	status_label.text = "Saved: " + title

func _load_selected_blueprint(index: int) -> void:
	if index < 0 or index >= blueprints.size(): return
	var data: Dictionary = blueprints[index]
	name_field.text = str(data.get("name", ""))
	var rect: Dictionary = data.get("source_rect", {})
	picker.region = Rect2i(int(rect.get("x", 0)), int(rect.get("y", 0)), int(rect.get("width", 0)), int(rect.get("height", 0)))
	picker.queue_redraw()
	_on_region_changed(picker.region)
	_select_option(type_picker, str(data.get("projectile_type", "Orb")))
	_select_option(behavior_picker, str(data.get("behavior", "Straight")))
	_select_option(trigger_picker, str(data.get("fire_mode", "Auto")))
	speed_slider.value = int(data.get("speed", 8))
	damage_slider.value = int(data.get("damage", 1))
	status_label.text = "Loaded: " + str(data.get("name", ""))

func _select_option(option: OptionButton, value: String) -> void:
	for i in option.item_count:
		if option.get_item_text(i) == value:
			option.select(i)
			return

func _load_blueprints() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for item in parsed:
			if typeof(item) == TYPE_DICTIONARY: blueprints.append(item)

func _write_blueprints() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		status_label.text = "Could not write blueprint file."
		return
	file.store_string(JSON.stringify(blueprints, "\t"))

func _refresh_saved_list() -> void:
	if saved_picker == null: return
	saved_picker.clear()
	for item in blueprints: saved_picker.add_item(str(item.get("name", "Unnamed")))
