extends Control

const CATALOG_PATH := "user://asset_library.json"
const ATLAS_ENTRIES: Array[Dictionary] = [
	{"id":"ships_human", "label":"Human Ships", "path":"res://assets/ship_parts/atlases/ships_human.png", "suggested_category":"Ships"},
	{"id":"ships_asteroids", "label":"Asteroid Ships", "path":"res://assets/ship_parts/atlases/ships_asteroids.png", "suggested_category":"Ships"},
	{"id":"ships_biomech", "label":"Biomechanical Ships", "path":"res://assets/ship_parts/atlases/ships_biomech.png", "suggested_category":"Ships"},
	{"id":"ships_saucer", "label":"Saucer Ships", "path":"res://assets/ship_parts/atlases/ships_saucer.png", "suggested_category":"Ships"},
	{"id":"ships_void", "label":"Void Ships", "path":"res://assets/ship_parts/atlases/ships_void.png", "suggested_category":"Ships"},
	{"id":"modular_ships", "label":"Modular Ship Parts", "path":"res://assets/ship_parts/atlases/modular_ships.png", "suggested_category":"Ship Parts"},
	{"id":"bullet_collection_1", "label":"Bullet Collection 1", "path":"res://assets/bullet_parts/atlases/M484BulletCollection1.png", "suggested_category":"Bullets"}
]
const CATEGORIES := ["Ships", "Ship Parts", "Weapons", "Bullets", "Engines", "Effects", "Animations", "Misc"]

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
		return Vector2i(clampi(floori(local.x * texture.get_width()), 0, texture.get_width() - 1), clampi(floori(local.y * texture.get_height()), 0, texture.get_height() - 1))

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
			selection = Rect2i(left, top, maxi(1, right - left + 1), maxi(1, bottom - top + 1))
			queue_redraw()

var preview: AtlasPreview
var atlas_picker: OptionButton
var category_picker: OptionButton
var filter_picker: OptionButton
var search_field: LineEdit
var name_field: LineEdit
var tags_field: LineEdit
var asset_list: ItemList
var info_label: Label
var count_label: Label
var selected_index := 0
var assets: Array[Dictionary] = []

func _ready() -> void:
	_load_catalog()
	_build_ui()
	_load_atlas(0)
	_refresh_asset_list()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	root.add_theme_constant_override("margin_left", 10)
	root.add_theme_constant_override("margin_right", 10)
	root.add_theme_constant_override("margin_top", 8)
	root.add_theme_constant_override("margin_bottom", 8)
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

	var browser := HBoxContainer.new()
	browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser.add_theme_constant_override("separation", 8)
	root.add_child(browser)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 150
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser.add_child(left)
	var search_title := Label.new()
	search_title.text = "SEARCH ASSETS"
	left.add_child(search_title)
	search_field = LineEdit.new()
	search_field.placeholder_text = "Name or tag..."
	search_field.text_changed.connect(func(_value): _refresh_asset_list())
	left.add_child(search_field)
	filter_picker = OptionButton.new()
	filter_picker.add_item("All Categories")
	for category in CATEGORIES:
		filter_picker.add_item(category)
	filter_picker.item_selected.connect(func(_index): _refresh_asset_list())
	left.add_child(filter_picker)
	count_label = Label.new()
	left.add_child(count_label)
	asset_list = ItemList.new()
	asset_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	asset_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asset_list.item_selected.connect(_open_asset_entry)
	left.add_child(asset_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser.add_child(right)
	atlas_picker = OptionButton.new()
	for entry in ATLAS_ENTRIES:
		atlas_picker.add_item(entry.label)
	atlas_picker.item_selected.connect(_load_atlas)
	right.add_child(atlas_picker)

	var hint := Label.new()
	hint.text = "Select an atlas and drag around one sprite. Name it, assign a category and tags, then add it to your searchable library."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 10)
	right.add_child(hint)

	preview = AtlasPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(220, 220)
	preview.selection_changed.connect(_on_selection_changed)
	right.add_child(preview)

	info_label = Label.new()
	info_label.text = "No region selected"
	info_label.add_theme_font_size_override("font_size", 10)
	right.add_child(info_label)

	name_field = LineEdit.new()
	name_field.placeholder_text = "Asset name (e.g. Human Fighter A)"
	right.add_child(name_field)
	category_picker = OptionButton.new()
	for category in CATEGORIES:
		category_picker.add_item(category)
	right.add_child(category_picker)
	tags_field = LineEdit.new()
	tags_field.placeholder_text = "Tags, comma separated (e.g. fighter, red, player)"
	right.add_child(tags_field)

	var add_button := Button.new()
	add_button.text = "+ ADD SELECTED REGION TO LIBRARY"
	add_button.pressed.connect(_add_selected_asset)
	right.add_child(add_button)
	var use_button := Button.new()
	use_button.text = "OPEN SELECTED REGION IN PIXEL EDITOR"
	use_button.pressed.connect(_use_selection)
	right.add_child(use_button)

	var footer := HBoxContainer.new()
	root.add_child(footer)
	var workshop := Button.new()
	workshop.text = "BULLET WORKSHOP"
	workshop.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/bullet_workshop.tscn"))
	footer.add_child(workshop)
	var editor := Button.new()
	editor.text = "PIXEL EDITOR"
	editor.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn"))
	footer.add_child(editor)
	var remove_button := Button.new()
	remove_button.text = "REMOVE SAVED ENTRY"
	remove_button.pressed.connect(_remove_selected_asset)
	footer.add_child(remove_button)

func _load_atlas(index: int) -> void:
	selected_index = clampi(index, 0, ATLAS_ENTRIES.size() - 1)
	var entry: Dictionary = ATLAS_ENTRIES[selected_index]
	var loaded := load(entry.path) as Texture2D
	preview.texture = loaded
	preview.selection = Rect2i()
	preview.queue_redraw()
	info_label.text = "%s  •  %s" % [entry.id, str(loaded.get_size()) if loaded != null else "missing texture"]
	if category_picker != null:
		var category_index := CATEGORIES.find(entry.suggested_category)
		category_picker.select(maxi(0, category_index))

func _on_selection_changed(rect: Rect2i) -> void:
	info_label.text = "Region: x=%d  y=%d  w=%d  h=%d" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	if name_field.text.strip_edges().is_empty():
		name_field.text = "%s Asset %d" % [ATLAS_ENTRIES[selected_index].label, assets.size() + 1]

func _add_selected_asset() -> void:
	if preview.texture == null or preview.selection.size.x < 2 or preview.selection.size.y < 2:
		info_label.text = "Select a sprite region first."
		return
	var asset_name := name_field.text.strip_edges()
	if asset_name.is_empty():
		info_label.text = "Give this asset a name first."
		return
	var tags: Array[String] = []
	for tag in tags_field.text.split(","):
		var clean := tag.strip_edges().to_lower()
		if not clean.is_empty():
			tags.append(clean)
	var atlas: Dictionary = ATLAS_ENTRIES[selected_index]
	var entry := {
		"id": "asset_%d" % (Time.get_ticks_usec()),
		"name": asset_name,
		"category": category_picker.get_item_text(category_picker.selected),
		"tags": tags,
		"atlas_id": atlas.id,
		"atlas_path": atlas.path,
		"rect": {"x": preview.selection.position.x, "y": preview.selection.position.y, "w": preview.selection.size.x, "h": preview.selection.size.y}
	}
	assets.append(entry)
	_save_catalog()
	_refresh_asset_list()
	info_label.text = "Saved: %s  •  %s" % [asset_name, entry.category]
	name_field.clear()
	tags_field.clear()

func _refresh_asset_list() -> void:
	if asset_list == null:
		return
	asset_list.clear()
	var query := search_field.text.strip_edges().to_lower() if search_field != null else ""
	var category_filter := filter_picker.get_item_text(filter_picker.selected) if filter_picker != null else "All Categories"
	var visible_count := 0
	for entry in assets:
		if category_filter != "All Categories" and entry.get("category", "Misc") != category_filter:
			continue
		var tag_text := ""
		for tag in entry.get("tags", []):
			tag_text += " " + str(tag)
		var searchable := (str(entry.get("name", "")) + " " + str(entry.get("category", "")) + tag_text).to_lower()
		if not query.is_empty() and not searchable.contains(query):
			continue
		asset_list.add_item("%s  [%s]" % [entry.get("name", "Unnamed"), entry.get("category", "Misc")])
		asset_list.set_item_metadata(asset_list.item_count - 1, entry)
		visible_count += 1
	count_label.text = "%d / %d assets" % [visible_count, assets.size()]

func _open_asset_entry(list_index: int) -> void:
	var entry: Dictionary = asset_list.get_item_metadata(list_index)
	var atlas_index := -1
	for i in ATLAS_ENTRIES.size():
		if ATLAS_ENTRIES[i].id == entry.get("atlas_id", ""):
			atlas_index = i
			break
	if atlas_index < 0:
		info_label.text = "The source atlas for this entry is missing."
		return
	atlas_picker.select(atlas_index)
	_load_atlas(atlas_index)
	var region: Dictionary = entry.get("rect", {})
	preview.selection = Rect2i(int(region.get("x", 0)), int(region.get("y", 0)), int(region.get("w", 1)), int(region.get("h", 1)))
	preview.queue_redraw()
	name_field.text = str(entry.get("name", ""))
	var saved_tags := PackedStringArray()
	for tag in entry.get("tags", []):
		saved_tags.append(str(tag))
	tags_field.text = ", ".join(saved_tags)
	var cat_index := CATEGORIES.find(str(entry.get("category", "Misc")))
	category_picker.select(maxi(0, cat_index))
	info_label.text = "%s  •  %s" % [entry.get("name", "Asset"), entry.get("category", "Misc")]

func _remove_selected_asset() -> void:
	var selected_items := asset_list.get_selected_items()
	if selected_items.is_empty():
		info_label.text = "Choose a saved entry to remove."
		return
	var selected_entry: Dictionary = asset_list.get_item_metadata(selected_items[0])
	for i in assets.size():
		if assets[i].get("id", "") == selected_entry.get("id", ""):
			assets.remove_at(i)
			break
	_save_catalog()
	_refresh_asset_list()
	info_label.text = "Saved library entry removed. Source atlas is unchanged."

func _load_catalog() -> void:
	assets.clear()
	if not FileAccess.file_exists(CATALOG_PATH):
		return
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY and typeof(parsed.get("assets", [])) == TYPE_ARRAY:
		for entry in parsed.assets:
			if typeof(entry) == TYPE_DICTIONARY:
				assets.append(entry)

func _save_catalog() -> void:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.WRITE)
	if file == null:
		info_label.text = "Could not write local asset library."
		return
	file.store_string(JSON.stringify({"schema_version": 1, "assets": assets}, "\t"))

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
