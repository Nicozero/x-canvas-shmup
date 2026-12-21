extends PanelContainer
signal color_selected(color: Color)
signal resize_requested(index: int)

const COLORS := ["#F4F5FF", "#FF4D63", "#2779F5", "#FFD15C", "#39B98A", "#8748F5", "#C54DC8", "#9BAED0", "#25314D", "#0B1020"]
var picker: ColorPickerButton

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141d38")
	style.border_color = Color("#394b83")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	var heading := Label.new()
	heading.text = "COLOR + PALETTE"
	col.add_child(heading)
	picker = ColorPickerButton.new()
	picker.color = Color("#55d6ff")
	picker.custom_minimum_size.y = 38
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.color_changed.connect(func(c: Color): color_selected.emit(c))
	col.add_child(picker)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	for hex in COLORS:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(25, 25)
		swatch.tooltip_text = hex
		var box := StyleBoxFlat.new()
		box.bg_color = Color(hex)
		box.set_corner_radius_all(4)
		swatch.add_theme_stylebox_override("normal", box)
		swatch.pressed.connect(func():
			picker.color = Color(hex)
			color_selected.emit(Color(hex))
		)
		grid.add_child(swatch)
	var size_picker := OptionButton.new()
	size_picker.custom_minimum_size.y = 32
	size_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in ["16 × 16", "32 × 32", "64 × 64", "128 × 128"]:
		size_picker.add_item(label)
	size_picker.select(1)
	size_picker.item_selected.connect(func(index: int): resize_requested.emit(index))
	col.add_child(size_picker)

func set_current_color(value: Color) -> void:
	if picker != null:
		picker.color = value
