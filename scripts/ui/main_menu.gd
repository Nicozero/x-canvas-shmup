extends Control

const GAME_SCENE: PackedScene = preload("res://scenes/game.tscn")

func _ready() -> void:
	_build_menu()

func _build_menu() -> void:
	var background := ColorRect.new()
	background.color = Color(0.025, 0.035, 0.075)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layout.position = Vector2(-150.0, -190.0)
	layout.size = Vector2(300.0, 380.0)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 16)
	add_child(layout)

	var title := Label.new()
	title.text = "X-CANVAS\nSHMUP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "DESIGN YOUR SHIP. OWN THE SKY."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 11)
	layout.add_child(subtitle)

	_add_menu_button(layout, "START GAME", _start_game)
	_add_menu_button(layout, "PIXEL & VFX EDITOR", _open_pixel_editor)
	_add_menu_button(layout, "HANGAR", _show_coming_soon.bind("Hangar"))
	_add_menu_button(layout, "SAVED DESIGNS", _show_coming_soon.bind("Saved Designs"))
	_add_menu_button(layout, "SETTINGS", _show_coming_soon.bind("Settings"))

	var footer := Label.new()
	footer.text = "GODOT 4.7 • DEVELOPMENT BUILD"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 10)
	layout.add_child(footer)

func _add_menu_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(280.0, 42.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(callback)
	parent.add_child(button)

func _start_game() -> void:
	get_tree().change_scene_to_packed(GAME_SCENE)

func _open_pixel_editor() -> void:
	get_tree().change_scene_to_file("res://scenes/pixel_editor.tscn")

func _show_coming_soon(feature_name: String) -> void:
	print("%s is planned for a later milestone." % feature_name)
