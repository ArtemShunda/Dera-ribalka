class_name MapMarks
extends Node2D
## What the player has marked on the map: signs in blue ink. A row of signs under the map shows what
## there is to choose from. Marks are kept in the sea's own metres and saved in a file.

enum Sign { CROSS, FISH, SKULL, ANCHOR, STAR, QUESTION }

const FONT := preload("res://assets/fonts/game_font.tres")
const BLUE := Color(0.1, 0.19, 0.42)
## Pixels between the signs to choose from.
const STEP := 46.0
## How close to a mark a click has to be.
const REACH := 13.0
## No sign may touch the frame.
const EDGE := 14.0

## Tests use another file, so that they never touch the player's marks.
static var path := "user://map_marks.cfg"

var _chart: SeaChart
var _drawing: MapDrawing
var _map: Rect2
var _row: Vector2
## Cuts off the marks at the frame.
var _window := Control.new()
## From the whole map to the part in view.
var _view := Transform2D.IDENTITY
var _chosen := Sign.CROSS
## Each one is x, z and Sign.
var _marks := PackedVector3Array()
## The drawn sign of each mark, in the same order.
var _drawn: Array[_Ink] = []
var _choices: Array[_Ink] = []
var _ring := _Ink.new(-1, 3)
## The sign that would be drawn here.
var _ghost: _Ink


## "map" is where the drawing lies on the sheet, "frame" how wide its frame is, and "row" where the first
## sign to choose from lies.
func _init(chart: SeaChart, drawing: MapDrawing, map: Rect2, frame: float, row: Vector2) -> void:
	_chart = chart
	_drawing = drawing
	_map = map
	_row = row
	_window.position = map.position + Vector2.ONE * frame
	_window.size = map.size - Vector2.ONE * frame * 2.0
	_window.clip_contents = true
	add_child(_window)
	for sign_id: int in Sign.values():
		var choice := _Ink.new(sign_id, sign_id + 10)
		choice.position = _row + Vector2(STEP * sign_id, 0)
		add_child(choice)
		_choices.append(choice)
	add_child(_ring)
	_load()
	_choose(_chosen)


## Follows the mouse. Points are in pixels on the sheet.
func hover(point: Vector2) -> void:
	var found := _mark_at(point)
	for i in _drawn.size():
		_drawn[i].scale = Vector2.ONE * (1.25 if i == found else 1.0)
	var choice := _choice_at(point)
	for i in _choices.size():
		_choices[i].scale = Vector2.ONE * (1.15 if i == choice else 1.0)
	_ghost.visible = found < 0 and _is_on_map(point)
	_ghost.position = point


func stop_hovering() -> void:
	_ghost.hide()


## Moves the marks to where they are on a zoomed map. They keep their size.
func show_view(view: Transform2D) -> void:
	_view = view
	for i in _drawn.size():
		_drawn[i].position = _place_of(_marks[i])


## Chooses a sign, erases the mark under the mouse, or draws a new one.
func click(point: Vector2) -> void:
	var choice := _choice_at(point)
	if choice >= 0:
		_choose(choice)
	elif _mark_at(point) >= 0:
		erase(point)
		return
	elif _is_on_map(point):
		var spot := _drawing.off_paper(_view.affine_inverse() * (point - _map.position))
		_marks.append(Vector3(spot.x, spot.y, _chosen))
		_draw_mark(_marks[-1])
		_save()
	hover(point)


func erase(point: Vector2) -> void:
	var found := _mark_at(point)
	if found < 0:
		return
	_marks.remove_at(found)
	_drawn[found].queue_free()
	_drawn.remove_at(found)
	_save()
	hover(point)


func _choose(sign_id: int) -> void:
	_chosen = sign_id as Sign
	_ring.position = _choices[sign_id].position
	if _ghost:
		_ghost.queue_free()
	_ghost = _Ink.new(sign_id, 1)
	_ghost.modulate.a = 0.45
	_ghost.hide()
	add_child(_ghost)


func _draw_mark(mark: Vector3) -> void:
	var ink := _Ink.new(int(mark.z), hash(mark))
	ink.position = _place_of(mark)
	_window.add_child(ink)
	_drawn.append(ink)


func _place_of(mark: Vector3) -> Vector2:
	return _map.position - _window.position + _view * _drawing.on_paper(Vector2(mark.x, mark.y))


func _is_on_map(point: Vector2) -> bool:
	return _map.grow(-EDGE).has_point(point)


## The nearest mark within reach, or -1.
func _mark_at(point: Vector2) -> int:
	var found := -1
	var nearest := REACH
	if not _map.has_point(point):
		return -1
	for i in _drawn.size():
		var away := (_drawn[i].position + _window.position).distance_to(point)
		if away < nearest:
			nearest = away
			found = i
	return found


func _choice_at(point: Vector2) -> int:
	for i in _choices.size():
		if _choices[i].position.distance_to(point) < STEP * 0.5:
			return i
	return -1


## Every sea has marks of its own.
func _section() -> String:
	return "sea_%d" % _chart.layout_seed


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var saved: Variant = file.get_value(_section(), "marks", PackedVector3Array())
	if saved is PackedVector3Array:
		for mark: Vector3 in saved:
			if mark.is_finite() and mark.z >= 0.0 and mark.z < Sign.size():
				_marks.append(mark)
				_draw_mark(mark)


func _save() -> void:
	var file := ConfigFile.new()
	# Keeps the marks of other seas. There may be no file yet.
	file.load(path)
	file.set_value(_section(), "marks", _marks)
	var error := file.save(path)
	if error != OK:
		push_warning("The marks on the map could not be saved: %s" % error_string(error))


## One sign, drawn by hand around its middle. -1 is the ring around the chosen one.
class _Ink:
	extends Node2D

	var _sign: int
	var _luck: int

	func _init(sign_id: int, luck: int) -> void:
		_sign = sign_id
		_luck = luck

	func _draw() -> void:
		var pen := MapPen.new(self, _luck)
		match _sign:
			-1:
				# Drawn in one go, so the ends do not quite meet.
				var ring := PackedVector2Array()
				for i in 27:
					ring.append(Vector2.from_angle(-1.2 + TAU * i / 25.0) * (18.0 + i * 0.09))
				pen.line(ring, 1.8, BLUE, 0.7)
			Sign.CROSS:
				_strokes(pen, [[Vector2(-8, -9), Vector2(8, 8)], [Vector2(8, -8), Vector2(-9, 9)]], 3.2)
			Sign.FISH:
				_strokes(pen, [[Vector2(12, -6), Vector2(5, 1), Vector2(-3, 6), Vector2(-10, 4), Vector2(-13, 0),
						Vector2(-10, -4), Vector2(-3, -6), Vector2(5, -1), Vector2(12, 6), Vector2(10, 0), Vector2(12, -6)]], 2.1)
				pen.dot(Vector2(-7.5, -0.6), 1.3, BLUE)
			Sign.SKULL:
				var skull := PackedVector2Array([Vector2(-4, 4), Vector2(-7.5, 1), Vector2(-8, -4), Vector2(-5, -9), Vector2(0, -10.5),
						Vector2(5, -9), Vector2(8, -4), Vector2(7.5, 1), Vector2(4, 4), Vector2(4, 9), Vector2(-4, 9)])
				pen.area(skull, MapPen.PAPER.lightened(0.2))
				pen.line(skull, 1.9, BLUE, 0.4, true)
				pen.dot(Vector2(-3.3, -2.5), 2.1, BLUE)
				pen.dot(Vector2(3.3, -2.5), 2.1, BLUE)
				pen.line([Vector2(-1.3, 5), Vector2(-1.3, 9)], 1.2, BLUE, 0.1)
				pen.line([Vector2(1.5, 5), Vector2(1.5, 9)], 1.2, BLUE, 0.1)
			Sign.ANCHOR:
				_strokes(pen, [[Vector2(0, -6), Vector2(0, 10)], [Vector2(-4.5, -3), Vector2(4.5, -3)],
						[Vector2(-9, 3), Vector2(-6.5, 7.5), Vector2(0, 10), Vector2(6.5, 7.5), Vector2(9, 3)]], 2.2)
				var eye := PackedVector2Array()
				for i in 10:
					eye.append(Vector2(0, -8.5) + Vector2.from_angle(TAU * i / 10.0) * 2.6)
				pen.line(eye, 1.6, BLUE, 0.2, true)
			Sign.STAR:
				var star := PackedVector2Array()
				for i in 10:
					star.append(Vector2.UP.rotated(TAU * i / 10.0) * (11.0 if i % 2 == 0 else 4.8))
				pen.area(star, Color(BLUE, 0.35))
				pen.line(star, 1.8, BLUE, 0.4, true)
			Sign.QUESTION:
				pen.write("?", Vector2.ZERO, FONT, 30, BLUE)
		pen.finish()

	## With bare paper around it, so that it stands out from the drawing.
	func _strokes(pen: MapPen, lines: Array[Array], width: float) -> void:
		for points in lines:
			pen.line(points, width + 3.5, Color(MapPen.PAPER, 0.75), 0.0)
		for points in lines:
			pen.line(points, width, BLUE, 0.5)
