class_name SatchelPage
extends CanvasLayer
## The player's satchel, cut open, on a small page at the bottom right like the hold (HoldPage). There are no
## slots: things fall in and settle, and the player rummages with the mouse. A click takes a thing into the hand
## or reads it, and what is dropped beside the page falls on the ground. The game goes on meanwhile.

const FONT := HoldPage.FONT
const INK := MapPen.INK
const PAGE := Vector2(560, 650)
const SCALE := HoldPage.SCALE
const MARGIN := HoldPage.MARGIN
## The part of the sheet with the bag, and the middle of the bag's mouth in it.
const FRAME := Rect2(30, 30, 500, 446)
const MOUTH := Vector2(280, 122)
## The inside of the bag, from one end of the mouth to the other.
const INSIDE: Array[Vector2] = [Vector2(-150, 0), Vector2(-170, 90), Vector2(-178, 190), Vector2(-158, 268), Vector2(-100, 306),
		Vector2(0, 316), Vector2(100, 306), Vector2(158, 268), Vector2(178, 190), Vector2(170, 90), Vector2(150, 0)]
const LEATHER := Color(0.45, 0.29, 0.18)
const LINING := Color(0.33, 0.24, 0.17)
const HAND := Rect2(30, 522, 124, 98)
const PULL := 1100.0
## A press that moves less than this (pixels of the page) is a click.
const CLICK := 14.0
const WALLS := 2


class Item extends RigidBody2D:
	var thing: SmallThing
	var view := HoldPage.Easel.new()
	var outline := PackedVector2Array()
	## Where it was in the last two physics steps. It is drawn between them.
	var before := Transform2D.IDENTITY
	var now := Transform2D.IDENTITY


## Null at sea.
var _explorer: Explorer
var _is_at_sea := false
var _satchel: Satchel
var _page := Control.new()
var _window := Control.new()
var _bag := HoldPage.Easel.new()
var _shelf := Node2D.new()
var _in_hand := HoldPage.Easel.new()
var _words := HoldPage.Easel.new()
var _letter := HoldPage.Easel.new()
var _world := Node2D.new()
var _walls: StaticBody2D
var _items: Array[Item] = []
var _held: Item
var _held_turn := 0.0
var _pressed_at := Vector2.ZERO
var _has_moved := false
var _was_in_hand := false
var _hovered: Item
var _mouse := Vector2.ZERO
var _reading: SmallThing
var _is_looking := false
## The bag swings a little while the player walks.
var _lean := 0.0
var _lean_before := 0.0
var _swing := 0.0
var _note := ""
var _note_time := 0.0
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _tween: Tween


## How much room there is inside.
static func space() -> float:
	var sum := 0.0
	for i in INSIDE.size():
		sum += INSIDE[i].cross(INSIDE[(i + 1) % INSIDE.size()])
	return absf(sum) * 0.5


func _ready() -> void:
	layer = 7
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	_page.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_page.scale = Vector2.ONE * SCALE
	_page.offset_left = -PAGE.x * SCALE - MARGIN
	_page.offset_right = _page.offset_left + PAGE.x
	add_child(_page)
	var sheet := HoldPage.Easel.new()
	sheet.how = _draw_sheet
	_page.add_child(sheet)
	_window.position = FRAME.position
	_window.size = FRAME.size
	_window.clip_contents = true
	_page.add_child(_window)
	_bag.how = _draw_bag
	_window.add_child(_bag)
	_words.how = _draw_words
	_page.add_child(_words)
	_in_hand.how = _draw_in_hand
	_page.add_child(_in_hand)
	_page.add_child(_shelf)
	_letter.how = _draw_letter
	_page.add_child(_letter)
	add_child(_world)


func _exit_tree() -> void:
	# The player goes through a door with the page open.
	if visible:
		close()


func _input(event: InputEvent) -> void:
	if SceneChange.busy or event.is_echo():
		return
	if visible and (event.is_action_pressed(GameInput.SATCHEL) or event.is_action_pressed(GameInput.HOLD) or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not visible and event.is_action_pressed(GameInput.SATCHEL):
		get_viewport().set_input_as_handled()
		try_to_open()
	elif visible and event is InputEventMouse:
		get_viewport().set_input_as_handled()
		_mouse = _page.get_global_transform_with_canvas().affine_inverse() * event.position
		if event is InputEventMouseButton:
			_use_button(event)
		elif _is_looking and event is InputEventMouseMotion:
			HoldPage.turn_view(get_viewport().get_camera_3d(), event.screen_relative)


func try_to_open() -> void:
	var explorer := get_tree().get_first_node_in_group("explorer") as Explorer
	var hud := get_parent() as Hud
	if hud and hud.is_talking():
		return
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	# At sea it lies beside the helm. There one can only eat and read.
	if explorer and explorer.lying() <= 0.0 and not explorer.has_collapsed() or explorer == null and boat and not boat.moored and not boat.is_sinking():
		if hud:
			hud.close_hold()
		open(explorer)


func open(explorer: Explorer) -> void:
	_explorer = explorer
	_satchel = explorer.satchel if explorer else Voyage.satchel
	_is_at_sea = explorer == null
	_satchel.changed.connect(_sync)
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_is_looking = false
	_reading = null
	_note_time = 0.0
	_lean = 0.0
	_lean_before = 0.0
	_build_walls()
	_sync()
	_bag.queue_redraw()
	_draw_everything(1.0)
	show()
	_make_room(PAGE.x * SCALE + MARGIN)
	_lift_page()


func close() -> void:
	_satchel.changed.disconnect(_sync)
	if _held:
		# Nothing is dropped by closing the page.
		_held.thing.is_settled = false
		_remove(_held)
	for item: Item in _items.duplicate():
		# What is still falling does so again next time.
		if _is_inside(item):
			_remember(item)
		_remove(item)
	_walls.free()
	_walls = null
	if _tween:
		_tween.kill()
	hide()
	_make_room(0.0)
	Input.mouse_mode = _mouse_mode


func _make_room(width: float) -> void:
	var hud := get_parent() as Hud
	if hud:
		hud.make_room(width)


func _lift_page() -> void:
	if _tween:
		_tween.kill()
	_page.modulate.a = 0.0
	var top := -PAGE.y * SCALE - MARGIN
	_page.offset_top = top + 30.0
	_page.offset_bottom = _page.offset_top + PAGE.y
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_page, "offset_top", top, SeaMap.OPEN_TIME)
	_tween.tween_property(_page, "offset_bottom", top + PAGE.y, SeaMap.OPEN_TIME)
	_tween.tween_property(_page, "modulate:a", 1.0, SeaMap.OPEN_TIME)


# ---------------------------------------------------------------- the bag and what is in it

## Unseen, the walls go on above the mouth, so that whatever falls lands in the bag.
func _build_walls() -> void:
	_walls = StaticBody2D.new()
	_walls.collision_layer = WALLS
	_walls.collision_mask = 0
	_world.add_child(_walls)
	var way := INSIDE.duplicate()
	way.push_front(INSIDE[0] + Vector2(0, -2400))
	way.push_back(INSIDE[-1] + Vector2(0, -2400))
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var out := (b - a).normalized().orthogonal()
		# Away from the middle of the bag.
		if out.dot((a + b) * 0.5 - Vector2(0, 150 if a.y >= 0.0 and b.y >= 0.0 else -1200)) < 0.0:
			out = -out
		var shape := CollisionPolygon2D.new()
		shape.polygon = PackedVector2Array([a, b, b + out * 60.0, a + out * 60.0])
		_walls.add_child(shape)


## Things come and go while the page is open.
func _sync() -> void:
	for item: Item in _items.duplicate():
		if item.thing not in _satchel.things and item != _held:
			_remove(item)
	for thing in _satchel.things:
		if _items.any(func(item: Item) -> bool: return item.thing == thing):
			continue
		_add_item(thing, Transform2D(thing.turn, thing.place) if thing.is_settled else _above_the_mouth(thing))
	if _satchel.in_hand:
		# Large things are drawn smaller there.
		var room := (HAND.size - Vector2(16, 12)) / (_satchel.in_hand.look().size as Vector2)
		_in_hand.transform = Transform2D(0.0, Vector2.ONE * minf(1.0, minf(room.x, room.y)), 0.0, HAND.get_center())
	_in_hand.queue_redraw()


## Above everything that is falling already: bodies that meet in one spot throw each other apart.
func _above_the_mouth(thing: SmallThing) -> Transform2D:
	var size: Vector2 = thing.look().size
	var highest := 0.0
	for item in _items:
		if item != _held and item.thing != thing:
			highest = minf(highest, item.position.y - item.thing.look().size.length() * 0.5)
	return Transform2D(randf_range(-0.5, 0.5), Vector2(randf_range(-60, 60), highest - size.length() * 0.5 - 12.0))


func _add_item(thing: SmallThing, at: Transform2D) -> Item:
	var item := Item.new()
	item.thing = thing
	item.transform = at
	item.before = at
	item.now = at
	item.mass = maxf(thing.look().weight, 0.2)
	item.gravity_scale = 0.0
	item.can_sleep = false
	item.collision_layer = 1
	item.collision_mask = 1 | WALLS
	item.linear_damp = 0.4
	item.angular_damp = 1.5
	item.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	item.physics_material_override = PhysicsMaterial.new()
	item.physics_material_override.friction = 0.5
	item.outline = SmallThing.outline_of(thing.kind)
	var body := CollisionPolygon2D.new()
	body.polygon = item.outline
	item.add_child(body)
	_world.add_child(item)
	_items.append(item)
	item.view.how = func(on: Node2D) -> void: SmallThing.draw(on, thing.kind)
	_window.add_child(item.view)
	return item


func _remove(item: Item) -> void:
	_items.erase(item)
	if _hovered == item:
		_hovered = null
	if _held == item:
		_held = null
	item.view.queue_free()
	item.free()


func _remember(item: Item) -> void:
	item.thing.is_settled = true
	item.thing.place = item.position
	item.thing.turn = item.rotation


## Whether all of it is in the bag, or sticks out of the mouth only. What leans on the leather sinks into it a little.
func _is_inside(item: Item) -> bool:
	var room := Geometry2D.offset_polygon(PackedVector2Array(INSIDE), 7.0)[0]
	for point in item.transform * item.outline:
		if point.y < -40.0 or not Geometry2D.is_point_in_polygon(Vector2(point.x, maxf(point.y, 1.0)), room):
			return false
	return true


## Whether the player has gone on to something else.
func _is_over() -> bool:
	var hud := get_parent() as Hud
	return SceneChange.busy or hud and hud.is_talking() or not _is_at_sea and (not is_instance_valid(_explorer) or _explorer.lying() > 0.0)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if _is_over():
		close()
		return
	# The button was let go in the menu or on the map.
	if _held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_let_go()
	_note_time -= delta
	_lean_before = _lean
	_lean = lerpf(_lean, _wanted_lean(delta), 1.0 - exp(-8.0 * delta))
	var down := Vector2(0, PULL).rotated(-_lean * 2.0)
	for item: Item in _items.duplicate():
		item.before = item.now
		item.now = item.transform
		if item == _held:
			var goal := _bag_at(1.0).affine_inverse() * _mouse
			item.linear_velocity = ((goal - item.position) * 16.0).limit_length(1500.0)
			item.angular_velocity = clampf(wrapf(_held_turn - item.rotation, -PI, PI) * 14.0, -12.0, 12.0)
			_has_moved = _has_moved or _mouse.distance_to(_pressed_at) > CLICK
			continue
		item.constant_force = down * item.mass
		if item.position.y > 380.0 or item.position.y > 0.0 and absf(item.position.x) > 200.0:
			# Squeezed through the leather.
			_drop_in(item)


## It swings with the player's steps, or with the boat.
func _wanted_lean(delta: float) -> float:
	if _is_at_sea:
		var boat := get_tree().get_first_node_in_group("boat") as Boat
		return clampf(-(boat.cargo.get_parent() as Node3D).rotation.z * 0.6, -0.15, 0.15) if boat else 0.0
	var speed := Vector2(_explorer.velocity.x, _explorer.velocity.z).length()
	_swing += delta * PI * speed / _explorer.step_length
	return sin(_swing) * minf(speed * 0.011, 0.08)


func _bag_at(share: float) -> Transform2D:
	return Transform2D(lerpf(_lean_before, _lean, share), MOUTH)


## Lets it fall in from above, with a new body: the old one would remember where it was.
func _drop_in(item: Item) -> void:
	var thing := item.thing
	thing.is_settled = false
	_remove(item)
	_add_item(thing, _above_the_mouth(thing))


# ---------------------------------------------------------------- the player's hand

func _use_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_is_looking = false
			_let_go()
		elif _reading:
			_reading = null
			_letter.queue_redraw()
		elif not Rect2(Vector2.ZERO, PAGE).has_point(_mouse):
			_is_looking = true
		elif HAND.has_point(_mouse) and _satchel.in_hand:
			_grab_from_hand()
		else:
			_grab(_item_at(_mouse))
	elif event.pressed and _held:
		_held_turn += { MOUSE_BUTTON_WHEEL_UP: -0.26, MOUSE_BUTTON_WHEEL_DOWN: 0.26, MOUSE_BUTTON_RIGHT: PI / 2 }.get(event.button_index, 0.0)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_is_looking = event.pressed and not Rect2(Vector2.ZERO, PAGE).has_point(_mouse)


func _item_at(point: Vector2) -> Item:
	if not FRAME.has_point(point):
		return null
	for i in range(_items.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon((_bag_at(1.0) * _items[i].transform).affine_inverse() * point, _items[i].outline):
			return _items[i]
	return null


## It still pushes the others about, but comes out through the side of the bag.
func _grab(item: Item) -> void:
	if item == null:
		return
	_held = item
	_held_turn = item.rotation
	_pressed_at = _mouse
	_has_moved = false
	_was_in_hand = false
	item.collision_mask = 1
	item.view.reparent(_shelf, false)


func _grab_from_hand() -> void:
	var thing := _satchel.in_hand
	var item := _add_item(thing, Transform2D(0.0, _bag_at(1.0).affine_inverse() * _mouse))
	_grab(item)
	_was_in_hand = true
	_satchel.in_hand = null
	_satchel.things.append(thing)
	_satchel.changed.emit()


func _let_go() -> void:
	if _held == null:
		return
	var item := _held
	_held = null
	var thing := item.thing
	item.collision_mask = 1 | WALLS
	item.view.reparent(_window, false)
	if not _has_moved:
		if _was_in_hand:
			_drop_in(item)
		elif thing.is_edible():
			_eat(item)
		elif thing.text():
			_reading = thing
			_letter.queue_redraw()
			_settle(item)
		else:
			_take_out(item)
	elif HAND.has_point(_mouse):
		_take_out(item)
	elif not Rect2(Vector2.ZERO, PAGE).has_point(_mouse):
		_drop_outside(item)
	else:
		_settle(item)


func _eat(item: Item) -> void:
	var thing := item.thing
	var condition := Voyage.condition
	if not condition.can_use(thing.look().get("food", 0.0), thing.look().get("cure", 0.0)):
		_say("I am not hungry." if thing.food() > 0.0 else "Nothing hurts. I'll keep it.")
		_settle(item)
		return
	_remove(item)
	_satchel.remove(thing)
	condition.eat(thing.food(), thing.cure())
	_say("Ugh. That was not good any more." if thing.is_bad() else "That was good." if thing.food() > 0.0 else "Bitter. But it helps.")


func _settle(item: Item) -> void:
	if _is_inside(item):
		item.linear_velocity = item.linear_velocity.limit_length(250.0)
	else:
		_drop_in(item)


func _take_out(item: Item) -> void:
	var thing := item.thing
	if _is_at_sea:
		_say("I need my hands for the boat.")
		_settle(item)
		return
	if _explorer.burden:
		_say("Your hands are full.")
		_settle(item)
		return
	_remove(item)
	_satchel.take_out(thing)


func _drop_outside(item: Item) -> void:
	var level := get_tree().current_scene as IslandLevel
	if item.thing.is_important():
		_say("I may still need this.")
		_drop_in(item)
	elif level == null:
		_say("Not out here." if _is_at_sea else "Not in here.")
		_drop_in(item)
	else:
		var thing := item.thing
		_remove(item)
		_satchel.remove(thing)
		level.finds.drop(thing)


func _say(words: String) -> void:
	_note = words
	_note_time = 3.5


# ---------------------------------------------------------------- drawing

func _process(_delta: float) -> void:
	if visible:
		_draw_everything(Engine.get_physics_interpolation_fraction())


func _draw_everything(share: float) -> void:
	_hovered = _held if _held else null if _reading else _item_at(_mouse)
	var bag := _bag_at(share)
	_bag.transform = bag.translated(-FRAME.position)
	for item in _items:
		var place := bag * item.before.interpolate_with(item.now, share)
		if item.view.get_parent() == _window:
			place = place.translated(-FRAME.position)
		item.view.transform = place
		item.view.modulate = Color.WHITE * (1.12 if item == _hovered else 1.0)
	_words.queue_redraw()


func _draw_sheet(on: Node2D) -> void:
	var pen := MapPen.new(on, 4)
	var edge := PAGE
	pen.area([Vector2(2, 6), Vector2(10, 0), Vector2(edge.x - 9, 2), Vector2(edge.x, 10), Vector2(edge.x - 3, edge.y - 8), Vector2(edge.x - 12, edge.y), Vector2(9, edge.y - 2), Vector2(0, edge.y - 12)], Color("5b3523"))
	pen.area([Vector2(10, 0), Vector2(edge.x - 9, 2), Vector2(edge.x - 16, 13), Vector2(15, 12)], Color("75482f"))
	var paper := Rect2(14, 13, edge.x - 28, edge.y - 27)
	pen.area([paper.position, Vector2(paper.end.x, 14), paper.end, Vector2(15, paper.end.y - 1)], Color("dfd3b6"))
	pen.area([paper.position, Vector2(260, 13), Vector2(130, 260), Vector2(14, 420)], Color("d8caaa"))
	pen.area([Vector2(paper.end.x, 280), paper.end, Vector2(330, paper.end.y)], Color("d9ccac"))
	pen.finish()


## Seen from the front and cut open, with the flap thrown back and the strap going up.
func _draw_bag(on: Node2D) -> void:
	var pen := MapPen.new(on, 6)
	var inside := PackedVector2Array(INSIDE)
	var outside := PackedVector2Array()
	for point in INSIDE:
		outside.append(point + (point - Vector2(0, 130)).normalized() * 17.0 * Vector2(1, 1.0 if point.y > 0.0 else 0.0))
	for s: float in [-1.0, 1.0]:
		var strap := PackedVector2Array([Vector2(s * 164, 14), Vector2(s * 142, 14), Vector2(s * 88, -130), Vector2(s * 108, -130)])
		pen.area(strap, LEATHER * Color(0.8, 0.8, 0.8))
		pen.line(strap, 1.8, INK, 0.6, true)
	var flap := PackedVector2Array([Vector2(-152, 4), Vector2(-146, -34), Vector2(-118, -52), Vector2(118, -52), Vector2(146, -34), Vector2(152, 4)])
	pen.area(flap, LEATHER * Color(0.88, 0.88, 0.88))
	pen.line(flap, 2.2)
	pen.dashes([Vector2(-138, 0), Vector2(-134, -28), Vector2(-112, -42), Vector2(112, -42), Vector2(134, -28), Vector2(138, 0)], 8.0, 6.0, 1.4, Color(0.78, 0.64, 0.42))
	pen.area(inside, LINING)
	pen.area([INSIDE[0], INSIDE[1], INSIDE[2], INSIDE[3], Vector2(-70, 180), Vector2(-90, 0)], LINING.lightened(0.05))
	for fold: Array in [[Vector2(-60, 20), Vector2(-74, 130), Vector2(-52, 240)], [Vector2(84, 30), Vector2(96, 150), Vector2(70, 270)], [Vector2(16, 200), Vector2(8, 290)]]:
		pen.line(PackedVector2Array(fold), 1.4, Color(INK, 0.45))
	var ring := outside.duplicate()
	for i in range(inside.size() - 1, -1, -1):
		ring.append(inside[i])
	pen.area(ring, LEATHER)
	pen.line(outside, 2.6)
	pen.line(inside, 2.0)
	var seam := PackedVector2Array()
	for i in INSIDE.size():
		seam.append(inside[i].lerp(outside[i], 0.5))
	pen.dashes(seam, 8.0, 6.0, 1.5, Color(0.78, 0.64, 0.42))
	pen.finish()


func _draw_in_hand(on: Node2D) -> void:
	if _satchel and _satchel.in_hand:
		SmallThing.draw(on, _satchel.in_hand.kind)


func _draw_letter(on: Node2D) -> void:
	if _reading == null:
		return
	var pen := MapPen.new(on, 12)
	var sheet := PackedVector2Array([Vector2(48, 44), Vector2(510, 52), Vector2(504, 470), Vector2(56, 462)])
	pen.area(Transform2D(0.0, Vector2(5, 7)) * sheet, Color(0.1, 0.06, 0.04, 0.35))
	pen.area(sheet, Color(0.87, 0.8, 0.64))
	pen.area([sheet[0], Vector2(280, 48), Vector2(280, 466), sheet[3]], Color(0.84, 0.765, 0.6))
	pen.line(sheet, 2.0, INK, 0.8, true)
	pen.line([Vector2(52, 254), Vector2(507, 260)], 1.0, Color(INK, 0.35))
	pen.finish()
	on.draw_multiline_string(FONT, Vector2(82, 100), _reading.text(), HORIZONTAL_ALIGNMENT_LEFT, 396, 30, -1, Color(0.19, 0.17, 0.25))


func _write(on: Node2D, words: String, at: Vector2, size: int, color := INK) -> void:
	on.draw_string(FONT, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_words(on: Node2D) -> void:
	if _satchel == null:
		return
	on.draw_rect(FRAME, INK, false, 3.0)
	on.draw_rect(HAND, Color(INK, 0.5), false, 2.0)
	_write(on, "Satchel", Vector2(42, 60), 30)
	# How the player is, as there are no bars.
	var line := 0
	for state in Voyage.condition.describe().split(",  ", false):
		var state_width := FONT.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		_write(on, state, Vector2(FRAME.end.x - 2.0 - state_width, 552 + 27 * line), 27, INK if state == "Well fed" else HoldPage.RED)
		line += 1
	var about := _hovered.thing if _hovered else _satchel.in_hand if HAND.has_point(_mouse) else null
	var words := "Click to use,  drag out to drop"
	if _note_time > 0.0:
		words = _note
	elif _reading:
		words = "Click to fold it up again"
	elif about:
		words = "%s,  %s" % [about.title().capitalize(), about.note()]
	_write(on, words, Vector2(32, 509), 28, INK if about or _note_time > 0.0 else Color(INK, 0.75))
	_write(on, "In your hand", Vector2(170, 556), 28, Color(INK, 0.75))
	_write(on, _satchel.in_hand.title().capitalize() if _satchel.in_hand else "Nothing", Vector2(170, 588), 30)
	var hint := "%s  –  Close" % GameInput.key_name(GameInput.SATCHEL)
	var width := FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_write(on, hint, Vector2(FRAME.end.x - 2.0 - width, 618), 30)
