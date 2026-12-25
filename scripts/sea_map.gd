class_name SeaMap
extends CanvasLayer
## The map in the player's journal. M opens and closes it, at sea and on the islands.
## The game stands still meanwhile, as in the Esc menu, and the mouse is free to mark things (MapMarks).

const SHEET := preload("res://assets/ui/map_sheet.svg")
const SHEET_SIZE := Vector2(1200.0, 690.0)
## Where on the sheet the drawing goes.
const DRAWING := Rect2(66.0, 52.0, 1068.0, 540.0)
## The first of the signs to choose from, and the words beside them.
const SIGNS := Vector2(98.0, 624.0)
const HINT := "Click to mark, click a mark to erase it"
## The middle of the ribbon with the title.
const TITLE := Vector2(970.0, 623.0)
## The drawing is made this many times larger, so that its lines stay clean on large screens.
const FINENESS := 2
const OPEN_TIME := 0.18
## The red ink that shows where the player is.
const MARK := Color(0.72, 0.16, 0.1)

var _page := Control.new()
var _dim := ColorRect.new()
var _drawing: MapDrawing
## The player, and the boat when the player is not on it.
var _here := _Mark.new()
var _moored := _Mark.new()
var _tween: Tween
var _marks: MapMarks
var _marks_easel: SubViewport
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
				_marks.click(point)
			MOUSE_BUTTON_RIGHT:
				_marks.erase(point)
			MOUSE_BUTTON_WHEEL_UP:
				_marks.choose_next(-1, point)
			MOUSE_BUTTON_WHEEL_DOWN:
				_marks.choose_next(1, point)
	elif event is InputEventMouseMotion:
		_marks.hover(point)
	_marks_easel.render_target_update_mode = SubViewport.UPDATE_ONCE


func open() -> void:
	if _drawing == null:
		_draw_map(_obstacles().chart())
	_place_marks()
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


func _draw_map(chart: SeaChart) -> void:
	_drawing = MapDrawing.new(chart, DRAWING.size)
	# With room for lines that stray over the edge.
	put_on_easel(_page, _drawing, DRAWING.position, DRAWING.size, 8.0)
	_marks = MapMarks.new(chart, _drawing, DRAWING, SIGNS)
	_marks_easel = put_on_easel(_page, _marks, Vector2.ZERO, SHEET_SIZE)
	put_on_easel(_page, _Title.new(), TITLE - Vector2(130.0, 30.0), Vector2(260.0, 60.0))
	var hint := Label.new()
	hint.text = HINT
	hint.add_theme_font_override("font", MapDrawing.FONT)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(MapPen.INK, 0.8))
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.position = SIGNS + Vector2(MapMarks.STEP * MapMarks.Sign.size(), -20.0)
	hint.size.y = 40.0
	_page.add_child(hint)
	_moored.is_boat = true
	_page.add_child(_moored)
	_page.add_child(_here)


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
		_put(_here, explorer.global_position, explorer.get_node("Camera").global_basis)
	if boat:
		_put(_moored if explorer else _here, boat.global_position, boat.global_basis)


func _put(mark: _Mark, spot: Vector3, facing: Basis) -> void:
	var at := _drawing.on_paper(_obstacles().on_chart(spot))
	# Whoever sails off the map is shown at its edge.
	mark.position = DRAWING.position + at.clamp(Vector2.ONE * 14.0, DRAWING.size - Vector2.ONE * 14.0)
	mark.rotation = Vector2(-facing.z.x, -facing.z.z).angle() + PI * 0.5
	mark.queue_redraw()


func _obstacles() -> SeaObstacles:
	var found := get_tree().get_first_node_in_group("obstacles") as SeaObstacles
	return found if found and found.chart() else null


class _Title:
	extends Node2D

	func _draw() -> void:
		var pen := MapPen.new(self, 5)
		MapDrawing.draw_ribbon(pen, Vector2(130.0, 28.0), "Dera Ribalka")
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
