extends RefCounted
class_name EditorDocument

## Authoritative editor document state and deterministic pixel operations.

var canvas_size: Vector2i = Vector2i(32, 32)
var frames: Array[PackedColorArray] = []
var layers: Array[Dictionary] = []
var active_layer: int = 0
var frame_index: int = 0
var document_name: String = "Untitled Ship"

func reset(dimensions: Vector2i = Vector2i(32, 32), name: String = "Untitled Ship") -> void:
	canvas_size = dimensions
	document_name = name
	active_layer = 0
	frame_index = 0
	frames = [blank_pixels(canvas_size)]
	layers = [{"name": "Base", "visible": true, "locked": false, "frames": frames}]

func sync_active_frames() -> void:
	if active_layer >= 0 and active_layer < layers.size():
		layers[active_layer].frames = frames

func select_layer(index: int) -> bool:
	if index < 0 or index >= layers.size():
		return false
	sync_active_frames()
	active_layer = index
	frames = layers[active_layer].frames
	frame_index = clampi(frame_index, 0, frames.size() - 1)
	return true

func ensure_valid() -> void:
	if layers.is_empty():
		reset(canvas_size, document_name)
	active_layer = clampi(active_layer, 0, layers.size() - 1)
	var active_frames: Array = layers[active_layer].get("frames", [])
	if active_frames.is_empty():
		active_frames = [blank_pixels(canvas_size)]
		layers[active_layer].frames = active_frames
	frames = layers[active_layer].frames
	frame_index = clampi(frame_index, 0, frames.size() - 1)

func blank_pixels(dimensions: Vector2i) -> PackedColorArray:
	var pixels := PackedColorArray()
	pixels.resize(maxi(0, dimensions.x * dimensions.y))
	pixels.fill(Color.TRANSPARENT)
	return pixels

static func frame_to_image(dimensions: Vector2i, pixels: PackedColorArray) -> Image:
	if dimensions.x <= 0 or dimensions.y <= 0:
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	var count := mini(pixels.size(), dimensions.x * dimensions.y)
	for index in count:
		var x := index % dimensions.x
		var y := int(index / dimensions.x)
		image.set_pixel(x, y, pixels[index])
	return image

static func composite_range(dimensions: Vector2i, layers: Array[Dictionary], frame_index: int, first: int, last: int) -> PackedColorArray:
	var result := blank_pixels(dimensions)
	for layer_index in range(clampi(first, 0, layers.size()), clampi(last, 0, layers.size())):
		var layer: Dictionary = layers[layer_index]
		if not bool(layer.get("visible", true)):
			continue
		var layer_frames: Array = layer.get("frames", [])
		if frame_index < 0 or frame_index >= layer_frames.size():
			continue
		var pixels: PackedColorArray = layer_frames[frame_index]
		for pixel_index in mini(result.size(), pixels.size()):
			if pixels[pixel_index].a > 0.0:
				result[pixel_index] = pixels[pixel_index]
	return result

static func composite_frame(dimensions: Vector2i, layers: Array[Dictionary], frame_index: int) -> PackedColorArray:
	return composite_range(dimensions, layers, frame_index, 0, layers.size())

static func resize_layers(layers: Array[Dictionary], old_size: Vector2i, new_size: Vector2i) -> void:
	for layer in layers:
		var layer_frames: Array = layer.get("frames", [])
		for frame_id in layer_frames.size():
			var old_pixels: PackedColorArray = layer_frames[frame_id]
			var resized := blank_pixels(new_size)
			var copy_width := mini(old_size.x, new_size.x)
			var copy_height := mini(old_size.y, new_size.y)
			for y in copy_height:
				for x in copy_width:
					var old_index := y * old_size.x + x
					var new_index := y * new_size.x + x
					if old_index < old_pixels.size():
						resized[new_index] = old_pixels[old_index]
			layer_frames[frame_id] = resized
		layer.frames = layer_frames

static func duplicate_layers(source_layers: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for source in source_layers:
		var copied: Dictionary = source.duplicate()
		var copied_frames: Array[PackedColorArray] = []
		for frame in source.get("frames", []):
			var pixels: PackedColorArray = frame
			copied_frames.append(pixels.duplicate())
		copied["frames"] = copied_frames
		result.append(copied)
	return result

func resize_canvas(new_size: Vector2i) -> void:
	sync_active_frames()
	resize_layers(layers, canvas_size, new_size)
	canvas_size = new_size
	ensure_valid()

func composite_active_range(first: int, last: int) -> PackedColorArray:
	sync_active_frames()
	return composite_range(canvas_size, layers, frame_index, first, last)

func composite_active_frame(index: int = -1) -> PackedColorArray:
	sync_active_frames()
	var target_frame := frame_index if index < 0 else index
	return composite_frame(canvas_size, layers, target_frame)

func capture_state() -> Dictionary:
	sync_active_frames()
	return {
		"canvas_size": canvas_size,
		"layers": duplicate_layers(layers),
		"active_layer": active_layer,
		"frame_index": frame_index,
		"document_name": document_name
	}

func restore_state(state: Dictionary) -> void:
	canvas_size = state.get("canvas_size", Vector2i(32, 32))
	var saved_layers: Array[Dictionary] = state.get("layers", [])
	layers = duplicate_layers(saved_layers)
	active_layer = int(state.get("active_layer", 0))
	frame_index = int(state.get("frame_index", 0))
	document_name = str(state.get("document_name", "Untitled Ship"))
	ensure_valid()


## JSON conversion is kept in the document model so the UI coordinator
## does not need to know the on-disk schema.
func to_dictionary() -> Dictionary:
	sync_active_frames()
	ensure_valid()
	var saved_layers: Array[Dictionary] = []
	for layer in layers:
		var saved_frames: Array = []
		var layer_frames: Array = layer.get("frames", [])
		for frame_data in layer_frames:
			var colors: Array[String] = []
			var pixels: PackedColorArray = frame_data
			for color in pixels:
				colors.append(color.to_html(true))
			saved_frames.append(colors)
		saved_layers.append({
			"name": str(layer.get("name", "Layer")),
			"visible": bool(layer.get("visible", true)),
			"locked": bool(layer.get("locked", false)),
			"frames": saved_frames
		})
	return {
		"schema_version": 2,
		"name": document_name,
		"width": canvas_size.x,
		"height": canvas_size.y,
		"frame_index": frame_index,
		"active_layer": active_layer,
		"layers": saved_layers
	}

func load_dictionary(data: Dictionary) -> bool:
	var width := int(data.get("width", 32))
	var height := int(data.get("height", 32))
	if width < 1 or height < 1 or width > 2048 or height > 2048:
		return false
	canvas_size = Vector2i(width, height)
	document_name = str(data.get("name", "Untitled Ship"))
	var loaded_layers: Array[Dictionary] = []
	var saved_layers = data.get("layers", [])
	if saved_layers is Array and not saved_layers.is_empty():
		for saved in saved_layers:
			if not (saved is Dictionary):
				continue
			var decoded_frames: Array[PackedColorArray] = []
			var frame_list = saved.get("frames", [])
			if frame_list is Array:
				for color_list in frame_list:
					decoded_frames.append(_decode_frame(color_list))
			if decoded_frames.is_empty():
				decoded_frames.append(blank_pixels(canvas_size))
			loaded_layers.append({
				"name": str(saved.get("name", "Layer")),
				"visible": bool(saved.get("visible", true)),
				"locked": bool(saved.get("locked", false)),
				"frames": decoded_frames
			})
	else:
		# Legacy format stored frames directly at the document root.
		var legacy_frames: Array[PackedColorArray] = []
		var old_frames = data.get("frames", [])
		if old_frames is Array:
			for color_list in old_frames:
				legacy_frames.append(_decode_frame(color_list))
		if not legacy_frames.is_empty():
			loaded_layers.append({
				"name": "Base",
				"visible": true,
				"locked": false,
				"frames": legacy_frames
			})
	if loaded_layers.is_empty():
		loaded_layers.append({
			"name": "Base",
			"visible": true,
			"locked": false,
			"frames": [blank_pixels(canvas_size)]
		})
	layers = loaded_layers
	active_layer = clampi(int(data.get("active_layer", 0)), 0, layers.size() - 1)
	frames = layers[active_layer].frames
	frame_index = clampi(int(data.get("frame_index", 0)), 0, frames.size() - 1)
	ensure_valid()
	return true

func _decode_frame(color_list: Variant) -> PackedColorArray:
	var pixels := blank_pixels(canvas_size)
	if not (color_list is Array):
		return pixels
	var count := mini(color_list.size(), pixels.size())
	for index in count:
		pixels[index] = Color.html(str(color_list[index]))
	return pixels
