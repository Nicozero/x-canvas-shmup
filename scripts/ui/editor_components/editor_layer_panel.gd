extends PanelContainer
signal layer_selected(index: int)
signal add_requested
signal delete_requested
signal move_requested(direction: int)
signal lock_requested
signal visibility_requested

var items: ItemList

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141d38")
	style.border_color = Color("#394b83")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "LAYERS"
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_add(head, "+", add_requested.emit)
	_add(head, "−", delete_requested.emit)
	items = ItemList.new()
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.custom_minimum_size.y = 46
	items.max_columns = 1
	items.select_mode = ItemList.SELECT_SINGLE
	items.item_selected.connect(func(index: int): layer_selected.emit(index))
	col.add_child(items)
	var ops := HBoxContainer.new()
	col.add_child(ops)
	_add(ops, "↑", func(): move_requested.emit(-1))
	_add(ops, "↓", func(): move_requested.emit(1))
	_add(ops, "LOCK", lock_requested.emit)
	_add(ops, "VIS", visibility_requested.emit)

func set_layers(names: Array[String], selected: int) -> void:
	if items == null: return
	items.clear()
	for layer_name in names:
		items.add_item(layer_name)
	if selected >= 0 and selected < items.item_count:
		items.select(selected)

func _add(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
