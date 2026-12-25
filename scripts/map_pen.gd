class_name MapPen
extends RefCounted
## Draws like a hand with ink and watercolour: lines tremble and swell, letters do not quite line up.
## Everything goes into one list of triangles, in the order it was drawn.

const INK := Color(0.23, 0.14, 0.09)
const PAPER := Color(0.873, 0.819, 0.7)
## Letters are drawn this many times larger and shrunk, or they would blur on a zoomed map.
const LETTER_FINENESS := 4

## Everything but letters is drawn through this.
var base := Transform2D.IDENTITY

var _rng := RandomNumberGenerator.new()
var _shake := FastNoiseLite.new()
## Every line trembles in its own way.
var _lines := 0
var _canvas: CanvasItem
var _points := PackedVector2Array()
var _colors := PackedColorArray()


func _init(canvas: CanvasItem, luck: int) -> void:
	_canvas = canvas
	_rng.seed = luck
	_shake.seed = luck
	_shake.frequency = 0.045


func chance() -> float:
	return _rng.randf()


func between(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## A line through some points. "tremble" is how far it strays, in pixels.
func line(points: PackedVector2Array, width := 1.4, color := INK, tremble := 0.8, closed := false) -> void:
	_lines += 1
	var way := _resample(points, closed)
	if way.size() < 2:
		return
	var count := way.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in count:
		var before := way[posmod(i - 1, count) if closed else maxi(i - 1, 0)]
		var after := way[posmod(i + 1, count) if closed else mini(i + 1, count - 1)]
		var side := (after - before).normalized().orthogonal()
		var spot := way[i] + Vector2(_noise(way[i], 0.0), _noise(way[i], 400.0)) * tremble * 2.0
		var half := width * 0.5 * (1.0 + _noise(way[i], 800.0) * 0.9)
		if not closed:
			# The pen is put down and lifted.
			half *= lerpf(0.45, 1.0, clampf(minf(i, count - 1 - i) / 2.0, 0.0, 1.0))
		left.append(spot + side * half)
		right.append(spot - side * half)
	for i in count if closed else count - 1:
		var next := (i + 1) % count
		_triangle(left[i], right[i], left[next], color)
		_triangle(right[i], right[next], left[next], color)


func dashes(points: PackedVector2Array, dash: float, gap: float, width := 1.3, color := INK) -> void:
	var way := _resample(points, false, 2.0)
	var steps := maxi(roundi((dash + gap) / 2.0), 2)
	var drawn := maxi(roundi(dash / 2.0), 1)
	for i in range(0, way.size() - drawn, steps):
		line(way.slice(i, i + drawn + 1), width * between(0.8, 1.15), color, 0.4)


func dot(spot: Vector2, radius: float, color := INK) -> void:
	area(blob(spot, radius, 0.15), color)


## A flat colour inside an outline.
func area(points: PackedVector2Array, color: Color) -> void:
	var corners := Geometry2D.triangulate_polygon(points)
	for i in range(0, corners.size(), 3):
		_triangle(points[corners[i]], points[corners[i + 1]], points[corners[i + 2]], color)


## A flat colour on a small shape without dents. Quicker than area().
func facet(points: PackedVector2Array, color: Color) -> void:
	for i in range(1, points.size() - 1):
		_triangle(points[0], points[i], points[i + 1], color)


## Watercolour: it misses the outline a little, and dries darker in some places.
func wash(points: PackedVector2Array, color: Color, slip := 2.0) -> void:
	var off := Vector2.from_angle(between(0.0, TAU)) * slip
	area(Transform2D(0.0, off) * points, color)
	for part in Geometry2D.offset_polygon(points, -4.0):
		if not Geometry2D.is_polygon_clockwise(part):
			area(Transform2D(0.0, -off) * part, Color(color, color.a * 0.45))


## An uneven round shape.
func blob(middle: Vector2, radius: float, uneven := 0.2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := clampi(int(radius * 1.6), 7, 40)
	for i in count:
		points.append(middle + Vector2.from_angle(TAU * i / count) * radius * between(1.0 - uneven, 1.0 + uneven))
	return points


## Width of a word written with write().
func width_of(text: String, font: Font, size: int, spacing := 1.0) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing * (text.length() - 1)


## Writes a word around its middle, letter by letter. It covers what is behind it with paper.
func write(text: String, middle: Vector2, font: Font, size: int, color := INK, tilt := 0.0, spacing := 1.0) -> void:
	finish()
	var letters: Array[Transform2D] = []
	var along := -width_of(text, font, size, spacing) * 0.5
	for i in text.length():
		var start := along + font.get_string_size(text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing * i
		var place := Transform2D(between(-0.035, 0.035), Vector2(start, size * 0.32 + between(-0.7, 0.7)))
		letters.append(Transform2D(tilt, middle) * place * Transform2D.IDENTITY.scaled(Vector2.ONE / LETTER_FINENESS))
	for outlined: bool in [true, false]:
		for i in text.length():
			_canvas.draw_set_transform_matrix(letters[i])
			if outlined:
				_canvas.draw_char_outline(font, Vector2.ZERO, text[i], size * LETTER_FINENESS, 7 * LETTER_FINENESS, PAPER)
			else:
				_canvas.draw_char(font, Vector2.ZERO, text[i], size * LETTER_FINENESS, color)
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Hands everything drawn so far to the canvas.
func finish() -> void:
	if _points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(_canvas.get_canvas_item(), PackedInt32Array(range(_points.size())), _points, _colors)
	_points.clear()
	_colors.clear()


func _triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_points.append_array([base * a, base * b, base * c])
	_colors.append_array([color, color, color])


func _noise(at: Vector2, salt: float) -> float:
	return _shake.get_noise_3d(at.x, at.y, _lines * 37.0 + salt)


## Points at even distances along a line.
func _resample(points: PackedVector2Array, closed: bool, step := 4.0) -> PackedVector2Array:
	var way := PackedVector2Array()
	var count := points.size()
	for i in count if closed else count - 1:
		var from := points[i]
		var to := points[(i + 1) % count]
		var parts := maxi(roundi(from.distance_to(to) / step), 1)
		for j in parts:
			way.append(from.lerp(to, float(j) / parts))
	if not closed and count > 0:
		way.append(points[count - 1])
	return way
