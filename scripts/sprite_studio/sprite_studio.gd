extends Control
## Standalone lightweight editor. No dependency on archived editor scripts.
const CanvasView = preload("res://scripts/sprite_studio/sprite_canvas.gd")
const SWATCHES: Array[Color] = [
	Color("#f4f7fb"), Color("#a8b8cc"), Color("#52677f"), Color("#17283d"),
	Color("#ff647c"), Color("#ffad5c"), Color("#f4d35e"), Color("#76d6a5"),
	Color("#4fc3dc"), Color("#6295ff"), Color("#a58bff"), Color("#e78bd2")
]
var canvas: Control
var status_label: Label
var size_picker: OptionButton
var tool_buttons: Dictionary = {}
var import_dialog: FileDialog
var export_dialog: FileDialog

func _ready() -> void:
	_build_interface()
	_select_tool("PENCIL")
	_select_color(SWATCHES[0])

func _build_interface() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#08111f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "X-CANVAS  /  SPRITE STUDIO"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "BACK"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/rd_lab.tscn"))
	header.add_child(back)

	var actions := HBoxContainer.new()
	layout.add_child(actions)
	_add_action(actions, "UNDO", func(): canvas.undo())
	_add_action(actions, "REDO", func(): canvas.redo())
	_add_action(actions, "IMPORT", _open_import)
	_add_action(actions, "EXPORT PNG", _open_export)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#111f31")
	panel_style.border_color = Color("#294b68")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	layout.add_child(panel)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(center)
	canvas = CanvasView.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(canvas)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	layout.add_child(tools)
	for name in ["PENCIL", "ERASER", "FILL"]:
		var b := Button.new()
		b.text = name
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_select_tool.bind(name))
		tools.add_child(b)
		tool_buttons[name] = b

	var palette_header := HBoxContainer.new()
	layout.add_child(palette_header)
	var palette_label := Label.new()
	palette_label.text = "PALETTE"
	palette_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_header.add_child(palette_label)
	size_picker = OptionButton.new()
	for dimensions in [16, 32, 48, 64, 96, 128]:
		size_picker.add_item("%d × %d" % [dimensions, dimensions], dimensions)
	size_picker.select(1)
	size_picker.item_selected.connect(_on_size_selected)
	palette_header.add_child(size_picker)

	var palette := GridContainer.new()
	palette.columns = 6
	palette.add_theme_constant_override("h_separation", 5)
	palette.add_theme_constant_override("v_separation", 5)
	layout.add_child(palette)
	for color in SWATCHES:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(0, 28)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.tooltip_text = color.to_html()
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(4)
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, style)
		swatch.pressed.connect(_select_color.bind(color))
		palette.add_child(swatch)

	status_label = Label.new()
	status_label.text = "32 × 32  •  Transparent PNG"
	status_label.add_theme_color_override("font_color", Color("#83a2bd"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(status_label)
	canvas.image_changed.connect(_update_status)

	import_dialog = FileDialog.new()
	import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	import_dialog.add_filter("*.png", "PNG Images")
	import_dialog.file_selected.connect(_import_png)
	add_child(import_dialog)
	export_dialog = FileDialog.new()
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.add_filter("*.png", "PNG Images")
	export_dialog.file_selected.connect(_export_png)
	add_child(export_dialog)

func _add_action(parent: HBoxContainer, caption: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	parent.add_child(b)

func _select_tool(name: String) -> void:
	canvas.set_tool(name)
	for key in tool_buttons: tool_buttons[key].button_pressed = key == name

func _select_color(color: Color) -> void:
	canvas.set_color(color)

func _on_size_selected(index: int) -> void:
	canvas.resize_canvas(size_picker.get_item_id(index))
	_update_status()

func _open_import() -> void:
	import_dialog.popup_centered(Vector2i(600, 420))

func _open_export() -> void:
	export_dialog.current_file = "sprite.png"
	export_dialog.popup_centered(Vector2i(600, 420))

func _import_png(path: String) -> void:
	var result: Error = canvas.load_png(path)
	status_label.text = "Imported PNG" if result == OK else "Could not import PNG (max 256 × 256)"

func _export_png(path: String) -> void:
	var target := path if path.to_lower().ends_with(".png") else path + ".png"
	var result: Error = canvas.save_png(target)
	status_label.text = "PNG exported" if result == OK else "PNG export failed"

func _update_status() -> void:
	status_label.text = "%d × %d  •  Transparent PNG" % [canvas.image.get_width(), canvas.image.get_height()]
