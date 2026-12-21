extends PanelContainer
signal radial_requested
signal undo_requested
signal redo_requested
signal import_requested
signal export_requested

var tool_button: Button

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#151d38")
	style.border_color = Color("#394b83")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	tool_button = _add(row, "✥  PENCIL  ▾", radial_requested.emit, Vector2(112, 38))
	_add(row, "↶", undo_requested.emit)
	_add(row, "↷", redo_requested.emit)
	_add(row, "IMPORT", import_requested.emit)
	_add(row, "EXPORT", export_requested.emit)

func set_active_tool(value: String) -> void:
	if tool_button != null:
		tool_button.text = "✥  " + value.to_upper() + "  ▾"

func _add(parent: Control, caption: String, callback: Callable, minimum := Vector2.ZERO) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = minimum
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
