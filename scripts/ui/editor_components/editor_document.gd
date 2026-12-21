extends RefCounted
class_name EditorDocument

## Shared pixel-document operations. The UI coordinator owns the live document
## state; this class owns deterministic data transformations and compositing.

static func blank_pixels(dimensions: Vector2i) -> PackedColorArray:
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
