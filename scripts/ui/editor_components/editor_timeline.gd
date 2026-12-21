extends PanelContainer
signal frame_changed(delta: int)
signal frame_added
signal frame_cleared

var counter: Label

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#121a32")
	style.border_color = Color("#394b83")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	add_child(row)
	var title := Label.new()
	title.text = "FRAMES"
	row.add_child(title)
	_add(row, "◀", func(): frame_changed.emit(-1))
	counter = Label.new()
	counter.text = "01 / 01"
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(counter)
	_add(row, "▶", func(): frame_changed.emit(1))
	_add(row, "+ FRAME", frame_added.emit)
	_add(row, "CLEAR", frame_cleared.emit)

func set_frame_count(index: int, total: int) -> void:
	if counter != null:
		counter.text = "%02d / %02d" % [index + 1, total]

func _add(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
