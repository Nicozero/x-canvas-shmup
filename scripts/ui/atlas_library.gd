extends Control

const ATLAS_ENTRIES: Array[Dictionary] = [
	{"id":"ships_human", "label":"Human Ships", "path":"res://assets/ship_parts/atlases/ships_human.png"},
	{"id":"ships_asteroids", "label":"Asteroid Ships", "path":"res://assets/ship_parts/atlases/ships_asteroids.png"},
	{"id":"ships_biomech", "label":"Biomechanical Ships", "path":"res://assets/ship_parts/atlases/ships_biomech.png"},
	{"id":"ships_saucer", "label":"Saucer Ships", "path":"res://assets/ship_parts/atlases/ships_saucer.png"},
	{"id":"ships_void", "label":"Void Ships", "path":"res://assets/ship_parts/atlases/ships_void.png"},
	{"id":"modular_ships", "label":"Modular Ship Parts", "path":"res://assets/ship_parts/atlases/modular_ships.webp"},
	{"id":"bullet_collection_1", "label":"Bullet Collection 1", "path":"res://assets/bullet_parts/atlases/M484BulletCollection1.png"}
]

class AtlasPreview extends Control:
	signal selection_changed(rect: Rect2i)
	var texture: Texture2D
	var selection := Rect2i()
	var dragging := false
	var drag_start := Vector2i.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _image_rect() -> Rect2:
		if texture == null:
			return Rect2()
		var factor := minf(size.x / texture.get_width(), size.y / texture.get_height())
		var drawn := Vector2(texture.get_size()) * factor
		return Rect2((size - drawn) * 0.5, drawn)

	func _to_image(pos: Vector2) -> Vector2i:
		var target := _image_rect()
		if target.size.x <= 0.0 or target.size.y <= 0.0:
			return Vector2i.ZERO
		var local := (pos - target.position) / target.size
		return Vector2i(
			clampi(roundi(local.x * texture.get_width()), 0, texture.get_width()),
			clampi(roundi(local.y * texture.get_height()), 0, texture.get_height())
		)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111827"))
		if texture == null:
			return
		var target := _image_rect()
		draw_texture_rect(texture, target, false)
		if selection.size.x > 0 and selection.size.y > 0:
			var scale_factor := target.size / Vector2(texture.get_size())
			var shown := Rect2(target.position + Vector2(selection.position) * scale_factor, Vector2(selection.size) * scale_factor)
			draw_rect(shown, Color(0.2, 0.85, 1.0, 0.18), true)
			draw_rect(shown, Color("#55d6ff"), false, 2.0)

	func _gui_input(event: InputEvent) -> void:
		if texture == null:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				drag_start = _to_image(event.position)
				selection = Rect2i(drag_start, Vector2i.ONE)
			else:
				dragging = false
				selection_changed.emit(selection)
			queue_redraw()
		elif event is InputEventMouseMotion and dragging:
			var finish := _to_image(event.position)
			var left := mini(drag_start.x, finish.x)
			var top := mini(drag_start.y, finish.y)
			var right := maxi(drag_start.x, finish.x)
			var bottom := maxi(drag_start.y, finish.y)
			selection = Rect2i(left, top, maxi(1, right - left), maxi(1, bottom - top))
			queue_redraw()

var preview: AtlasPreview
var atlas_picker: OptionButton
var info_label: Label
var selected_index := 0

func _ready() -> void:
	_build_ui()
	_load_atlas(0)

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	root.add_theme_constant_override("margin_left", 10)
	root.add_theme_constant_override("margin_right", 10)
	root.add_theme_constant_override("margin_top", 10)
	root.add_theme_constant_override("margin_bottom", 10)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "R&D LAB  /  ASSET LIBRARY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	header.add_child(title)
	var back := Button.new()
	back.text = "← R&D LAB"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/rd_lab.tscn"))
	header.add_child(back)

	atlas_picker = OptionButton.new()
	for entry in ATLAS_ENTRIES:
		atlas_picker.add_item(entry.label)
	atlas_picker.item_selected.connect(_load_atlas)
	root.add_child(atlas_picker)

	var hint := Label.new()
	hint.text = "Browse ship and projectile artwork. Select an atlas, then drag across a sprite to crop it into the Pixel Editor."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)

	preview = AtlasPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(260, 340)
	preview.selection_changed.connect(_on_selection_changed)
	root.add_child(preview)

	info_label = Label.new()
	info_label.text = "No region selected"
	root.add_child(info_label)

	var workshop := Button.new()
	workshop.text = "BULLET WORKSHOP  →"
	workshop.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/bullet_workshop.tscn"))
	root.add_child(workshop)

	var actions := HBoxContainer.new()
	root.add_child(actions)
	var clear := Button.new()
	clear.text = "CLEAR SELECTION"
	clear.pressed.connect(func(): preview.selection = Rect2i(); preview.queue_redraw(); info_label.text = "No region selected")
	actions.add_child(clear)
	var use := Button.new()
	use.text = "OPEN SELECTION IN PIXEL EDITOR"
	use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	use.pressed.connect(_use_selection)
	actions.add_child(use)
	var editor := Button.new()
	editor.text = "PIXEL EDITOR"
	editor.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn"))
	root.add_child(editor)

func _load_atlas(index: int) -> void:
	selected_index = index
	var entry: Dictionary = ATLAS_ENTRIES[index]
	var loaded := load(entry.path) as Texture2D
	preview.texture = loaded
	preview.selection = Rect2i()
	preview.queue_redraw()
	info_label.text = "%s  •  %s" % [entry.id, str(loaded.get_size()) if loaded != null else "missing texture"]

func _on_selection_changed(rect: Rect2i) -> void:
	info_label.text = "Region: x=%d  y=%d  w=%d  h=%d" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func _use_selection() -> void:
	if preview.texture == null or preview.selection.size.x < 2 or preview.selection.size.y < 2:
		info_label.text = "Select a sprite region first."
		return
	var image := preview.texture.get_image()
	var crop := image.get_region(preview.selection)
	var error := crop.save_png("user://atlas_selection.png")
	if error != OK:
		info_label.text = "Could not export selected region."
		return
	get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn")
