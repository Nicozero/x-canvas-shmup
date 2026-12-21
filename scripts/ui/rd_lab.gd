extends Control

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#08111f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)

	var top := HBoxContainer.new()
	layout.add_child(top)
	var heading := Label.new()
	heading.text = "X-CANVAS  /  R&D LAB"
	heading.add_theme_font_size_override("font_size", 22)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var home := Button.new()
	home.text = "MAIN MENU"
	home.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	top.add_child(home)

	var subtitle := Label.new()
	subtitle.text = "DESIGN • EXPERIMENT • BUILD"
	subtitle.add_theme_color_override("font_color", Color("#75c9ee"))
	layout.add_child(subtitle)

	var intro := Label.new()
	intro.text = "Your workshop for ship artwork, projectile sprites, and reusable designs."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(intro)

	_add_tool(layout, "ASSET LIBRARY", "Browse ship and bullet atlases. Select sprite regions for editing.", "res://scenes/atlas_library.tscn")
	_add_tool(layout, "SPRITE STUDIO", "Lightweight pixel drawing with PNG import and export.", "res://scenes/sprite_studio.tscn")
	_add_tool(layout, "BULLET WORKSHOP", "Create projectile blueprints with movement and firing settings.", "res://scenes/bullet_workshop.tscn")

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	var footer := Label.new()
	footer.text = "R&D TOOLS • LOCAL BLUEPRINT STORAGE"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_color_override("font_color", Color("#7890a8"))
	layout.add_child(footer)

func _add_tool(parent: VBoxContainer, title_text: String, description: String, scene_path: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#14243a")
	style.border_color = Color("#294b68")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 17)
	content.add_child(title)
	var detail := Label.new()
	detail.text = description
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(detail)
	var open := Button.new()
	open.text = "OPEN  →"
	open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open.pressed.connect(func(): get_tree().change_scene_to_file(scene_path))
	content.add_child(open)
