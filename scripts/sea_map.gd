class_name SeaMap
extends CanvasLayer
## The map in the player's journal. M opens and closes it, at sea and on the islands.
## On an island it shows the map of that island first, and a click on the ribbon turns to the sea.
## The game stands still meanwhile, as in the Esc menu, and the mouse is free to mark things (MapMarks).
## The wheel zooms, and a zoomed map is dragged along with the mouse.

const SHEET := preload("res://assets/ui/map_sheet.svg")
const SHEET_SIZE := Vector2(1200.0, 690.0)
## Where on the sheet the drawing goes.
const DRAWING := Rect2(66.0, 52.0, 1068.0, 540.0)
## The first of the signs to choose from, and the words beside them.
const SIGNS := Vector2(98.0, 624.0)
const HINT := "Click to mark or erase, wheel to zoom, drag to move"
const TURN_HINT := "Click the ribbon to turn to the map of %s"
## The middle of the ribbon with the title.
const TITLE := Vector2(970.0, 623.0)
const RIBBON := Vector2(260.0, 60.0)
## The drawing is made this many times larger, so that its lines stay clean on large screens.
const FINENESS := 2
const OPEN_TIME := 0.18
## The drawing is cut off this far inside its edge, along the inner line of the frame.
const FRAME := 6.0
const CLOSEST := 4.0
## How much closer one notch of the wheel gets.
const ZOOM_STEP := 1.3
## How quickly the map follows the wheel. Higher is quicker.
const ZOOM_SPEED := 14.0
## Pixels the mouse may move during a click before it counts as dragging.
const DRAG_START := 5.0
## The red ink that shows where the player is.
const MARK := Color(0.72, 0.16, 0.1)

var _page := Control.new()
var _dim := ColorRect.new()
## The map of the sea, that of the island the player is on, and the one that is open.
var _sea: _Sheet
var _own: _Sheet
var _open: _Sheet
## The player, and the boat when the player is not on it.
var _here := _Mark.new()
var _moored := _Mark.new()
var _tween: Tween
## Cuts off the red marks at the frame.
var _window := Control.new()
## Where the red marks are on the whole map.
var _here_at := Vector2.ZERO
var _moored_at := Vector2.ZERO
var _zoom := 1.0
var _zoom_goal := 1.0
## Where the corner of the zoomed drawing lies, in pixels from that of the frame.
var _offset := Vector2.ZERO
## The point that stays under the mouse while zooming.
var _anchor := Vector2.ZERO
var _is_pressed := false
var _is_dragging := false
var _pressed_at := Vector2.ZERO
var _mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	_dim.color = Color(0, 0.02, 0.04, 0.4)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_page.set_anchors_preset(Control.PRESET_CENTER)
	_page.pivot_offset = SHEET_SIZE * 0.5
	_page.offset_left = -SHEET_SIZE.x * 0.5
	_page.offset_right = SHEET_SIZE.x * 0.5
	add_child(_page)
	var sheet := TextureRect.new()
	sheet.texture = SHEET
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = SHEET_SIZE
	_page.add_child(sheet)
	_moored.is_boat = true
	_window.position = DRAWING.position + Vector2.ONE * FRAME
	_window.size = DRAWING.size - Vector2.ONE * FRAME * 2.0
	_window.clip_contents = true
	_page.add_child(_window)
	_window.add_child(_moored)
	_window.add_child(_here)


func _input(event: InputEvent) -> void:
	if SceneChange.busy or event.is_echo():
		return
	if visible and (event.is_action_pressed(GameInput.MAP) or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not visible and event.is_action_pressed(GameInput.MAP) and not get_tree().paused and _obstacles() != null:
		get_viewport().set_input_as_handled()
		open()
	elif visible and event is InputEventMouse:
		get_viewport().set_input_as_handled()
		_use_mouse(event)


func _use_mouse(event: InputEventMouse) -> void:
	var point := _page.get_global_transform_with_canvas().affine_inverse() * event.position
	var button := event as InputEventMouseButton
	if button and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_is_pressed = true
				_is_dragging = false
				_pressed_at = point
			MOUSE_BUTTON_RIGHT:
				_open.marks.erase(point)
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_at(point, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_at(point, 1.0 / ZOOM_STEP)
	elif button and button.button_index == MOUSE_BUTTON_LEFT and _is_pressed:
		# A click counts when the button is let go, as it may turn out to be a drag.
		_is_pressed = false
		if _is_dragging:
			_is_dragging = false
			_open.marks.hover(point)
		elif _is_on_ribbon(_pressed_at):
			_turn_page()
		else:
			_open.marks.click(_pressed_at)
	elif event is InputEventMouseMotion:
		_drag(point)
		if _is_dragging:
			_open.marks.stop_hovering()
		else:
			_open.marks.hover(point)
		_open.ribbon.self_modulate = Color(1.12, 1.12, 1.12) if _is_on_ribbon(point) else Color.WHITE
	_open.marks_easel.render_target_update_mode = SubViewport.UPDATE_ONCE


func _is_on_ribbon(point: Vector2) -> bool:
	return _own != null and Rect2(TITLE - RIBBON * 0.5, RIBBON).has_point(point)


func _turn_page() -> void:
	_show_sheet(_sea_sheet() if _open == _own else _own)


func _drag(point: Vector2) -> void:
	if not _is_pressed:
		return
	if not _is_dragging:
		if not DRAWING.has_point(_pressed_at) or point.distance_to(_pressed_at) < DRAG_START:
			return
		_is_dragging = true
	_offset += point - _pressed_at
	_pressed_at = point
	# Zooming goes on around the point that is being held.
	_anchor = point - DRAWING.position
	_show_view()


func _zoom_at(point: Vector2, times: float) -> void:
	if not DRAWING.has_point(point):
		return
	_anchor = point - DRAWING.position
	_zoom_goal = clampf(_zoom_goal * times, 1.0, CLOSEST)


func _process(delta: float) -> void:
	if not visible or _zoom == _zoom_goal:
		return
	var before := _zoom
	_zoom = lerpf(_zoom, _zoom_goal, 1.0 - exp(-ZOOM_SPEED * delta))
	if absf(_zoom - _zoom_goal) < 0.002:
		_zoom = _zoom_goal
	_offset = _anchor - (_anchor - _offset) * _zoom / before
	_show_view()
	if not _is_dragging:
		_open.marks.hover(_page.get_local_mouse_position())


## Moves everything on the map to where it is at this zoom. The drawing is inked again, so it stays sharp.
func _show_view() -> void:
	_offset = _offset.clamp(DRAWING.size * (1.0 - _zoom), Vector2.ZERO)
	var view := Transform2D(0.0, Vector2.ONE * _zoom, 0.0, _offset)
	_open.drawing.transform = view.translated(-Vector2.ONE * FRAME)
	_open.marks.show_view(view)
	_here.position = view * _here_at - Vector2.ONE * FRAME
	_moored.position = view * _moored_at - Vector2.ONE * FRAME
	_open.map_easel.render_target_update_mode = SubViewport.UPDATE_ONCE
	_open.marks_easel.render_target_update_mode = SubViewport.UPDATE_ONCE


func open() -> void:
	if _own == null and get_tree().current_scene is IslandLevel:
		_own = _island_sheet((get_tree().current_scene as IslandLevel).island)
	_show_sheet(_own if _own else _sea_sheet())
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_move(-SHEET_SIZE.y * 0.5 + 40.0, 0.0, -SHEET_SIZE.y * 0.5, 1.0)


func close() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode
	if _tween:
		_tween.kill()
	hide()


## A map opens with all of it in view.
func _show_sheet(sheet: _Sheet) -> void:
	if _open:
		_open.hide()
	_open = sheet
	_open.show()
	_open.ribbon.self_modulate = Color.WHITE
	_open.marks.stop_hovering()
	_place_marks()
	_zoom = 1.0
	_zoom_goal = 1.0
	_is_pressed = false
	_is_dragging = false
	_show_view()


## The page is lifted into view.
func _move(from: float, from_alpha: float, to: float, to_alpha: float) -> void:
	if _tween:
		_tween.kill()
	_page.offset_top = from
	_page.offset_bottom = from + SHEET_SIZE.y
	_page.modulate.a = from_alpha
	_dim.modulate.a = from_alpha
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_page, "offset_top", to, OPEN_TIME)
	_tween.tween_property(_page, "offset_bottom", to + SHEET_SIZE.y, OPEN_TIME)
	_tween.tween_property(_page, "modulate:a", to_alpha, OPEN_TIME)
	_tween.tween_property(_dim, "modulate:a", to_alpha, OPEN_TIME)


func _sea_sheet() -> _Sheet:
	if _sea == null:
		var chart := _obstacles().chart()
		_sea = _add_sheet(MapDrawing.new(chart, DRAWING.size), "sea_%d" % chart.layout_seed, "Dera Ribalka", _own.title if _own else "")
	return _sea


## The map of one island, or null if the island is not in this sea.
func _island_sheet(island: Island) -> _Sheet:
	var chart := _obstacles().chart()
	for land in chart.lands():
		if land.island == island:
			return _add_sheet(IslandDrawing.new(chart, land, DRAWING.size), "island_%d" % island.shape_seed, island.title, "the sea")
	return null


## "other" is what the other side shows, if there is one.
func _add_sheet(drawing: MapDrawing, section: String, title: String, other: String) -> _Sheet:
	var sheet := _Sheet.new()
	sheet.title = title
	sheet.drawing = drawing
	_page.add_child(sheet)
	# The red marks stay on top.
	_page.move_child(_window, -1)
	var inside := DRAWING.grow(-FRAME)
	var paper := Node2D.new()
	paper.add_child(drawing)
	sheet.map_easel = put_on_easel(sheet, paper, inside.position, inside.size)
	# With room for lines that stray over the edge.
	put_on_easel(sheet, _Frame.new(), DRAWING.position, DRAWING.size, 8.0)
	sheet.marks = MapMarks.new(section, drawing, DRAWING, FRAME, SIGNS)
	sheet.marks_easel = put_on_easel(sheet, sheet.marks, Vector2.ZERO, SHEET_SIZE)
	put_on_easel(sheet, _Title.new(title), TITLE - RIBBON * 0.5, RIBBON)
	sheet.ribbon = sheet.get_child(-1)
	var hint := Label.new()
	hint.text = HINT if other.is_empty() else HINT + "\n" + TURN_HINT % other
	hint.add_theme_font_override("font", MapDrawing.FONT)
	hint.add_theme_font_size_override("font_size", 20 if other.is_empty() else 18)
	hint.add_theme_constant_override("line_spacing", -4)
	hint.add_theme_color_override("font_color", Color(MapPen.INK, 0.8))
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.position = SIGNS + Vector2(MapMarks.STEP * MapMarks.Sign.size(), -24.0)
	hint.size.y = 48.0
	sheet.add_child(hint)
	return sheet


## Shows a node as a picture on the page, drawn finely and once. "spare" is room around it.
static func put_on_easel(page: Control, node: Node2D, at: Vector2, size: Vector2, spare := 0.0) -> SubViewport:
	# Otherwise things glide to their new places, and the picture, taken once, shows them halfway.
	# A viewport does not pass this on from its parents.
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.scale = Vector2.ONE * FINENESS
	node.position = Vector2.ONE * spare * FINENESS
	var easel := SubViewport.new()
	easel.size = Vector2i((size + Vector2.ONE * spare * 2.0) * FINENESS)
	easel.transparent_bg = true
	easel.disable_3d = true
	easel.msaa_2d = Viewport.MSAA_4X
	easel.render_target_update_mode = SubViewport.UPDATE_ONCE
	easel.add_child(node)
	page.add_child(easel)
	var picture := TextureRect.new()
	picture.texture = easel.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = at - Vector2.ONE * spare
	picture.size = size + Vector2.ONE * spare * 2.0
	# What was drawn on nothing is already multiplied by its transparency.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	picture.material = blend
	page.add_child(picture)
	return easel


func _place_marks() -> void:
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	var level := get_tree().current_scene as IslandLevel
	var explorer: Node3D = level.get_node("Explorer") if level else null
	_moored.visible = explorer != null and boat != null
	_here.is_boat = explorer == null
	if explorer:
		_here_at = _put(_here, explorer.global_position, explorer.get_node("Camera").global_basis)
	if boat:
		var at := _put(_moored if explorer else _here, boat.global_position, boat.global_basis)
		if explorer:
			_moored_at = at
		else:
			_here_at = at


## Turns a mark the right way, and returns where it belongs on the whole map.
func _put(mark: _Mark, spot: Vector3, facing: Basis) -> Vector2:
	var at := _open.drawing.on_paper(_obstacles().on_chart(spot))
	mark.rotation = Vector2(-facing.z.x, -facing.z.z).angle() + PI * 0.5
	mark.queue_redraw()
	# Whoever sails off the map is shown at its edge.
	return at.clamp(Vector2.ONE * 14.0, DRAWING.size - Vector2.ONE * 14.0)


func _obstacles() -> SeaObstacles:
	var found := get_tree().get_first_node_in_group("obstacles") as SeaObstacles
	return found if found and found.chart() else null


## One map with everything that belongs to it.
class _Sheet:
	extends Control

	var title := ""
	var drawing: MapDrawing
	var map_easel: SubViewport
	var marks: MapMarks
	var marks_easel: SubViewport
	var ribbon: CanvasItem


class _Frame:
	extends Node2D

	func _draw() -> void:
		var pen := MapPen.new(self, 9)
		MapDrawing.draw_frame(pen, DRAWING.size)
		pen.finish()


class _Title:
	extends Node2D

	var _title: String

	func _init(title: String) -> void:
		_title = title

	func _draw() -> void:
		var pen := MapPen.new(self, 5)
		MapDrawing.draw_ribbon(pen, Vector2(130.0, 28.0), _title)
		pen.finish()


## A sign in red ink, pointing up: a small boat seen from above, or a dot with a pointer for
## somebody on foot.
class _Mark:
	extends Node2D

	var is_boat := true

	func _draw() -> void:
		var shape := PackedVector2Array([Vector2(0, -12), Vector2(5, -4), Vector2(5.5, 4), Vector2(3.5, 10), Vector2(-3.5, 10), Vector2(-5.5, 4), Vector2(-5, -4)]) \
				if is_boat else _drop()
		var edge := shape.duplicate()
		edge.append(shape[0])
		draw_polyline(edge, MapPen.PAPER.lightened(0.3), 6.0, true)
		draw_colored_polygon(shape, MARK)
		draw_polyline(edge, MapPen.INK, 1.6, true)
		if is_boat:
			draw_polyline([Vector2(-3, 1), Vector2(3, 1), Vector2(3, 6), Vector2(-3, 6), Vector2(-3, 1)], MapPen.PAPER.lightened(0.3), 1.6, true)
		else:
			draw_circle(Vector2.ZERO, 2.2, MapPen.PAPER.lightened(0.3), true, -1.0, true)

	func _drop() -> PackedVector2Array:
		var points := PackedVector2Array([Vector2(0, -13)])
		for i in 13:
			points.append(Vector2.UP.rotated(lerpf(0.75, TAU - 0.75, i / 12.0)) * 6.0)
		return points
