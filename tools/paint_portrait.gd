extends SceneTree
## Paints a drawn portrait at a high resolution, with brush strokes that follow its shapes: broad
## ones first, and finer ones wherever there is more to see. The drawing keeps its clean edges:
## the strokes only lie over it like a glaze. What is empty in the drawing stays see-through.
## Run with: --script tools/paint_portrait.gd -- old_fisherman

const SIZE := Vector2i(2400, 3000)
## How much of the strokes shows.
## Then: the width of the strokes in pixels, how much their colours differ, how opaque they are, and
## how much a broader brush must have left out before this one is used.
const GLAZE := 0.2
const LAYERS := [[92.0, 0.05, 0.95, 0.0], [46.0, 0.05, 0.9, 0.05], [24.0, 0.045, 0.9, 0.06], [12.0, 0.03, 0.9, 0.08], [6.5, 0.02, 0.92, 0.12]]

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var title: String = OS.get_cmdline_user_args()[0]
	var folder := "res://assets/portraits/"
	var person := Image.new()
	person.load_svg_from_string(FileAccess.get_file_as_string(folder + title + ".svg"), SIZE.x / 800.0)
	person.convert(Image.FORMAT_RGBA8)
	var drawing := _spread(person)
	drawing.blend_rect(person, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	_rng.seed = 5
	var easel := SubViewport.new()
	easel.size = SIZE
	easel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(easel)
	var ground := Sprite2D.new()
	ground.centered = false
	ground.texture = ImageTexture.create_from_image(drawing)
	easel.add_child(ground)
	var brush := _brush()
	var coarser: Image = null
	for layer: Array in LAYERS:
		var seen := _soften(drawing, layer[0] * 0.55)
		easel.add_child(_strokes(seen, coarser, layer, brush))
		coarser = seen
	for f in 12:
		await process_frame
	var painting := easel.get_texture().get_image()
	painting.convert(Image.FORMAT_RGBA8)
	drawing.blend_rect(_thin(painting), Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	painting = drawing
	painting = _cut_out(painting, person)
	painting.save_webp(folder + title + ".webp", true, 0.93)
	print("painted ", painting.get_size())
	quit()


## The person's own colours, spread over the empty parts. Painted on plain nothing, the edges would turn dark.
func _spread(person: Image) -> Image:
	var spread: Image = person.duplicate()
	spread.premultiply_alpha()
	spread.resize(60, 75, Image.INTERPOLATE_TRILINEAR)
	var before: Image = spread.duplicate()
	for y in 75:
		for x in 60:
			var sum := Color(0, 0, 0, 0)
			# Whatever is near counts most.
			for reach: int in [0, 1, 2, 4, 8, 16, 32]:
				for v in range(maxi(y - reach, 0), mini(y + reach, 74) + 1, maxi(reach, 1)):
					for u in range(maxi(x - reach, 0), mini(x + reach, 59) + 1, maxi(reach, 1)):
						sum += before.get_pixel(u, v)
				if sum.a > 0.5:
					break
			var share := maxf(sum.a, 0.001)
			spread.set_pixel(x, y, Color(sum.r / share, sum.g / share, sum.b / share))
	spread.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	return spread


func _cut_out(painting: Image, person: Image) -> Image:
	painting.convert(Image.FORMAT_RGBA8)
	var data := painting.get_data()
	var shape := person.get_data()
	for i in range(3, data.size(), 4):
		data[i] = shape[i]
	return Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, data)


func _thin(painting: Image) -> Image:
	var data := painting.get_data()
	var opacity := int(GLAZE * 255.0)
	for i in range(3, data.size(), 4):
		data[i] = opacity
	return Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, data)


## The picture as seen through half-closed eyes, small enough to look things up quickly.
func _soften(picture: Image, blur: float) -> Image:
	var seen: Image = picture.duplicate()
	var share := clampf(2.0 / blur, 0.02, 0.5)
	seen.resize(int(SIZE.x * share), int(SIZE.y * share), Image.INTERPOLATE_TRILINEAR if share < 0.5 else Image.INTERPOLATE_BILINEAR)
	return seen


func _look(seen: Image, place: Vector2) -> Color:
	var last := seen.get_size() - Vector2i.ONE
	var spot := (place / Vector2(SIZE) * Vector2(seen.get_size()) - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(last))
	var low := Vector2i(spot)
	var high := (low + Vector2i.ONE).min(last)
	var share := spot - Vector2(low)
	return seen.get_pixelv(low).lerp(seen.get_pixel(high.x, low.y), share.x).lerp(seen.get_pixel(low.x, high.y).lerp(seen.get_pixelv(high), share.x), share.y)


func _strokes(seen: Image, coarser: Image, layer: Array, brush: Texture2D) -> MultiMeshInstance2D:
	var width: float = layer[0]
	var drift := FastNoiseLite.new()
	drift.frequency = 0.0012
	var places := []
	var step := width * 0.42
	for y in int(SIZE.y / step) + 1:
		for x in int(SIZE.x / step) + 1:
			var place := Vector2(x + _rng.randf_range(-0.6, 0.6), y + _rng.randf_range(-0.6, 0.6)) * step
			var color := _look(seen, place)
			if coarser:
				# Only where the broader brush left something out.
				var before := _look(coarser, place)
				var missing := absf(color.r - before.r) + absf(color.g - before.g) + absf(color.b - before.b)
				if missing < layer[3] and (width < 20.0 or _rng.randf() > 0.06):
					continue
			places.append([place, color])
	# Painted in no particular order, or the rows would show.
	for i in range(places.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: Array = places[i]
		places[i] = places[j]
		places[j] = swap
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var strokes := MultiMesh.new()
	strokes.transform_format = MultiMesh.TRANSFORM_2D
	strokes.use_colors = true
	strokes.mesh = quad
	strokes.instance_count = places.size()
	for i in places.size():
		var place: Vector2 = places[i][0]
		var color: Color = places[i][1]
		var reach := width * 0.9
		var slope := Vector2.ZERO
		for way: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(0.7, 0.7), Vector2(0.7, -0.7)]:
			slope += way * (_look(seen, place + way * reach).get_luminance() - _look(seen, place - way * reach).get_luminance())
		var clear := slope.length()
		# Along the edges of things; on plain areas, in calm slanted sweeps.
		var angle := slope.angle() + PI * 0.5 if clear > 0.03 else -0.7 + drift.get_noise_2dv(place) * 1.6
		var long := width * (_rng.randf_range(2.2, 3.4) if clear < 0.25 else _rng.randf_range(1.5, 2.4))
		strokes.set_instance_transform_2d(i, Transform2D(angle + _rng.randf_range(-0.12, 0.12), Vector2(long, width * _rng.randf_range(0.8, 1.15)), 0.0, place))
		var tone: float = 1.0 + _rng.randf_range(-1.0, 1.0) * layer[1]
		var warmth: float = _rng.randf_range(-0.5, 0.5) * layer[1]
		strokes.set_instance_color(i, Color(color.r * (tone + warmth), color.g * tone, color.b * (tone - warmth), layer[2]))
	var made := MultiMeshInstance2D.new()
	made.multimesh = strokes
	made.texture = brush
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	print(width, " px: ", places.size(), " strokes")
	return made


## One stroke of a bristle brush: streaks along it, and a ragged end.
func _brush() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var made := Image.create(256, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		var v := absf(y / 95.0 * 2.0 - 1.0)
		var bristle := noise.get_noise_2d(7.0, y * 5.0)
		for x in 256:
			var u := x / 255.0
			var fine := noise.get_noise_2d(x * 0.12, y * 6.0 + 300.0)
			var start := smoothstep(0.0, 0.07, u - 0.03 - 0.05 * absf(bristle))
			var end := smoothstep(0.0, 0.2, 1.0 - u - 0.18 * absf(bristle) - 0.08 * absf(fine))
			var side := 1.0 - smoothstep(0.72, 0.96, v + fine * 0.15)
			var light := 1.0 - 0.13 * maxf(0.0, fine + bristle * 0.6)
			made.set_pixel(x, y, Color(light, light, light, start * end * side * (0.86 + 0.14 * fine)))
	made.generate_mipmaps()
	return ImageTexture.create_from_image(made)
