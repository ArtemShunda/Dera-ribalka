class_name LoadingPage
extends Control
## The page of the journal that is shown while a level is built: where the player is going, and a
## small boat that sails there along a dashed line as the work gets done.

const SIZE := SeaMap.SHEET_SIZE
const ROUTE_FROM := Vector2(250.0, 470.0)
const ROUTE_TO := Vector2(950.0, 470.0)
const HINTS: Array[String] = [
	"%s opens the map, where you can mark things down.",
	"Yellow buoys warn of rocks.",
	"Coming in from the sea, red buoys are on the left and green ones on the right.",
	"The waves are calmer near the islands.",
	"The better the lamp, the further you see at night.",
	"Every island looks different from the other side.",
]

## How much is done, from 0 to 1. The boat follows it smoothly.
var progress := 0.0
var _shown := 0.0
var _time := 0.0
var _boat := _Boat.new()
var _needle := _Needle.new()


func _init(title: String, subtitle: String) -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = -SIZE.y * 0.5
	offset_bottom = SIZE.y * 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sheet := TextureRect.new()
	sheet.texture = SeaMap.SHEET
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = SIZE
	add_child(sheet)
	var drawing := _Drawing.new()
	drawing.title = title
	SeaMap.put_on_easel(self, drawing, Vector2.ZERO, SIZE)
	_add_text(subtitle, 372.0, 26, 0.75)
	_add_text(HINTS.pick_random().replace("%s", GameInput.key_name(GameInput.MAP)), 560.0, 22, 0.75)
	_needle.position = _Drawing.COMPASS
	add_child(_needle)
	add_child(_boat)


func _process(delta: float) -> void:
	_time += delta
	_shown = minf(lerpf(_shown, progress, 1.0 - exp(-5.0 * delta)) + delta * 0.02, 1.0)
	_boat.position = route_at(_shown) + Vector2(0.0, sin(_time * 2.2) * 1.5)
	_boat.rotation = (route_at(_shown + 0.01) - route_at(_shown - 0.01)).angle() + PI * 0.5
	_needle.rotation = sin(_time * 1.1) * 0.35 + sin(_time * 2.3) * 0.12


static func route_at(part: float) -> Vector2:
	return ROUTE_FROM.lerp(ROUTE_TO, part) + Vector2(0.0, sin(part * TAU) * 24.0)


func _add_text(text: String, y: float, font_size: int, strength: float) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", MapDrawing.FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(MapPen.INK, strength))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(100.0, y - 25.0)
	label.size = Vector2(SIZE.x - 200.0, 50.0)
	add_child(label)


class _Drawing:
	extends Node2D

	const COMPASS := Vector2(600.0, 190.0)
	var title := ""

	func _draw() -> void:
		var pen := MapPen.new(self, 9)
		for ring: float in [74.0, 81.0]:
			var circle := PackedVector2Array()
			for i in 48:
				circle.append(COMPASS + Vector2.from_angle(TAU * i / 48.0) * ring)
			pen.line(circle, 1.8, MapPen.INK, 0.7, true)
		for i in 32:
			var way := Vector2.from_angle(TAU * i / 32.0)
			pen.line([COMPASS + way * (62.0 if i % 8 == 0 else 67.0 if i % 4 == 0 else 70.0), COMPASS + way * 74.0], 1.4, MapPen.INK, 0.2)
		for i in 4:
			pen.write("NESW"[i], COMPASS + Vector2.UP.rotated(TAU * i / 4.0) * 48.0, MapDrawing.FONT, 22)
		pen.write(title, Vector2(600.0, 324.0), MapDrawing.FONT, 54)
		var route := PackedVector2Array()
		for i in 61:
			route.append(LoadingPage.route_at(i / 60.0))
		pen.dashes(route, 9.0, 8.0, 2.0, Color(MapDrawing.RED, 0.8))
		pen.dot(LoadingPage.ROUTE_FROM, 4.5)
		# A cross marks the goal.
		var goal := LoadingPage.ROUTE_TO + Vector2(4.0, 0.0)
		pen.line([goal + Vector2(-9, -10), goal + Vector2(9, 9)], 3.6, MapDrawing.RED)
		pen.line([goal + Vector2(9, -9), goal + Vector2(-10, 10)], 3.6, MapDrawing.RED)
		for i in 14:
			var spot := Vector2(pen.between(130.0, 1070.0), 505.0 if i % 2 == 0 else 428.0) + Vector2(0.0, pen.between(-8.0, 8.0))
			var wave := PackedVector2Array()
			for step in 13:
				wave.append(spot + Vector2(step * 2.0, absf(sin(step / 12.0 * TAU)) * 4.0))
			pen.line(wave, 1.3, Color(MapDrawing.SEA.darkened(0.25), 0.7), 0.3)
		pen.finish()


class _Boat:
	extends Node2D

	func _draw() -> void:
		var hull := PackedVector2Array([Vector2(0, -20), Vector2(8, -7), Vector2(9, 7), Vector2(6, 17), Vector2(-6, 17), Vector2(-9, 7), Vector2(-8, -7)])
		var edge := hull.duplicate()
		edge.append(hull[0])
		draw_polyline(edge, MapPen.PAPER.lightened(0.3), 8.0, true)
		draw_colored_polygon(hull, SeaMap.MARK)
		draw_polyline(edge, MapPen.INK, 2.4, true)
		draw_polyline([Vector2(-5, 2), Vector2(5, 2), Vector2(5, 10), Vector2(-5, 10), Vector2(-5, 2)], MapPen.PAPER.lightened(0.3), 2.2, true)


class _Needle:
	extends Node2D

	func _draw() -> void:
		for end: Array in [[-1.0, MapDrawing.RED], [1.0, MapPen.INK]]:
			var half := PackedVector2Array([Vector2(-6, 0), Vector2(0, end[0] * 34.0), Vector2(6, 0)])
			draw_colored_polygon(half, end[1])
			draw_polyline(half, MapPen.INK, 1.8, true)
		draw_circle(Vector2.ZERO, 4.0, MapPen.INK, true, -1.0, true)
