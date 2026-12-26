class_name HoldPage
extends CanvasLayer
## The hold of the boat, on a small page at the bottom right: the boat seen from behind and cut open.
## There are no slots. What the player drops in falls, slides and settles, and its weight makes the boat
## lean. Things can be packed into crates, which move as one, keep them in place and can be carried ashore.
## Everything here is also seen on deck, as both show the same CargoHold.
## The game goes on meanwhile: the player can steer, and the page leans with the real boat. So things may
## also come and go by themselves, see _sync.

const FONT := preload("res://assets/fonts/AlegreyaSansSC-ExtraBold.ttf")
const INK := MapPen.INK
const RED := Color(0.62, 0.16, 0.1)
const PAGE := Vector2(774, 650)
## How large the page is on the screen, and how far from its edges.
const SCALE := 0.52
const MARGIN := 16.0
## The part of the sheet with the boat, and the height of the calm sea in it.
const SEA := Rect2(34, 30, 706, 410)
const WATER := 245.0
## Where things lie that are still loose on deck.
const TRAY := Rect2(34, 484, 706, 86)
const SLOTS := 6
const HATCH := Rect2(34, 580, 330, 42)
const PULL := 900.0
## So long after it was let go, in seconds, something can still fall into a crate below.
const FALLING := 1.2
## Physics layers. What is in the hand passes over the crates, as it may be meant for one.
const WALLS := 1
const THINGS := 2
const CRATES := 4
const IN_HAND := 8
## The board across the front of a crate begins here, and is the place to grab it.
const BOARD := 10.0


## Something in the hold or on the tray.
class Item extends RigidBody2D:
	## One of the two is null.
	var cargo: Cargo
	var crate: CargoCrate
	## What is seen in the crate, from the bottom to the top.
	var contents: Array[Cargo] = []
	var heap: Array[Easel] = []
	var front: Easel
	var falling := 0.0
	var view := Easel.new()
	## Its place on the tray, or -1 when it is in the boat.
	var slot := -1
	## The player let go of it over the water, to be rid of it.
	var is_thrown := false
	var outline := PackedVector2Array()
	## Where it was in the last two physics steps. It is drawn between them.
	var before := Transform2D.IDENTITY
	var now := Transform2D.IDENTITY

	## What keeps its place in the hold.
	func thing() -> RefCounted:
		return crate if crate else cargo

	func title() -> String:
		return cargo.kind if cargo else "Crate of " + CargoCrate.describe(contents) if contents else "Empty crate"


## Calls a function to draw itself.
class Easel extends Node2D:
	var how: Callable
	func _draw() -> void:
		how.call(self)


var hold: CargoHold
var _boat: Boat
var _page := Control.new()
## Everything of the boat, moved and clipped to its frame.
var _window := Control.new()
var _water := Easel.new()
var _hull := Easel.new()
var _cover := Easel.new()
var _shelf := Node2D.new()
var _words := Easel.new()
var _world := Node2D.new()
var _walls: StaticBody2D
var _lid: CollisionPolygon2D
var _items: Array[Item] = []
var _held: Item
var _held_turn := 0.0
var _hovered: Item
## The thing under the mouse, in a crate or not, and the crate that what is in the hand would go into.
var _pointed: Cargo
var _target: Item
var _mouse := Vector2.ZERO
## The boat as physics sees it is upright and at rest. This is where it is drawn.
var _ship := Transform2D.IDENTITY
var _ship_before := Transform2D.IDENTITY
var _heel := 0.0
var _heel_speed := 0.0
var _sink := 0.0
var _time := 0.0
var _note := ""
var _note_time := 0.0
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _tween: Tween
## The player drags the view around, beside the page.
var _is_looking := false
var _was_paused := false
## Seconds until the crates on deck show what was moved, or 0 if nothing was.
var _until_shown := 0.0


func _ready() -> void:
	# Under the map and the window in which people talk.
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	_page.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_page.scale = Vector2.ONE * SCALE
	_page.offset_left = -PAGE.x * SCALE - MARGIN
	_page.offset_right = _page.offset_left + PAGE.x
	add_child(_page)
	var sheet := Easel.new()
	sheet.how = _draw_sheet
	_page.add_child(sheet)
	_window.position = SEA.position
	_window.size = SEA.size
	_window.clip_contents = true
	_page.add_child(_window)
	for part: Array in [[_water, _draw_water], [_hull, _draw_hull], [_cover, _draw_cover]]:
		part[0].how = part[1]
		_window.add_child(part[0])
	_water.position = -SEA.position
	_page.add_child(_shelf)
	_words.how = _draw_words
	_page.add_child(_words)
	add_child(_world)


func _input(event: InputEvent) -> void:
	# While the map or the menu is open, the page only lies there.
	if SceneChange.busy or event.is_echo() or get_tree().paused:
		return
	if visible and (event.is_action_pressed(GameInput.HOLD) or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not visible and event.is_action_pressed(GameInput.HOLD):
		get_viewport().set_input_as_handled()
		try_to_open()
	elif visible and event is InputEventMouse:
		get_viewport().set_input_as_handled()
		_mouse = _page.get_global_transform_with_canvas().affine_inverse() * event.position
		if event is InputEventMouseButton:
			_use_button(event)
		elif _is_looking and event is InputEventMouseMotion:
			_look_around(event.screen_relative)


## Opens the hold of the player's boat, if they are on it or beside it.
func try_to_open() -> void:
	var hud := get_parent() as Hud
	if hud and hud.is_talking():
		return
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	var level := get_tree().current_scene as IslandLevel
	if level and not level.is_at_boat():
		if hud:
			hud.tell("The hold is on the boat")
		return
	if boat and (level or not boat.moored):
		open(boat)


func open(boat: Boat) -> void:
	_boat = boat
	hold = boat.cargo.hold
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_is_looking = false
	_until_shown = 0.0
	hold.changed.connect(_sync)
	_heel = hold.lean()
	_heel_speed = 0.0
	_sink = hold.depth() * 40.0
	_note_time = 0.0
	_build_walls()
	_show_stowed()
	_fill_tray()
	_place_ship()
	_ship_before = _ship
	_show_shaken()
	_hull.queue_redraw()
	_cover.queue_redraw()
	_draw_everything(1.0)
	show()
	_make_room(PAGE.x * SCALE + MARGIN)
	_lift_page()


func close() -> void:
	hold.changed.disconnect(_sync)
	_let_go()
	for item: Item in _items.duplicate():
		if item.slot < 0 and item.is_thrown:
			_throw_away(item)
	for item in _items:
		if item.slot < 0 and _is_over_water(item):
			_set_stowed(item, false)
		elif item.slot < 0:
			_set_stowed(item, true)
			_write_place(item)
	for item in _items.duplicate():
		_remove(item)
	hold.update()
	_walls.free()
	_walls = null
	_hovered = null
	if _tween:
		_tween.kill()
	hide()
	_make_room(0.0)
	Input.mouse_mode = _mouse_mode


## Keeps the words at the bottom of the screen beside the page.
func _make_room(width: float) -> void:
	var hud := get_parent() as Hud
	if hud:
		hud.make_room(width)


## Whether the player has gone on to something else.
func _is_over() -> bool:
	var hud := get_parent() as Hud
	var level := get_tree().current_scene as IslandLevel
	return SceneChange.busy or hud and hud.is_talking() or level and not level.is_at_boat()


## The game goes on while the page is open: a crash or a storm takes things, ice melts, something is
## fetched from the water or carried ashore.
func _sync() -> void:
	for item: Item in _items.duplicate():
		if item.cargo and (item.cargo not in hold.things or item.cargo.crate) or item.crate and item.crate not in hold.crates:
			_remove(item)
		elif item.crate:
			_show_contents(item)
	_show_stowed()
	_fill_tray()


## Adds everything in the hold that is not shown yet.
func _show_stowed() -> void:
	for crate in hold.crates:
		if crate.is_stowed and _item_of(crate) == null:
			_window.add_child(_add_item(crate, Transform2D(crate.turn, crate.place)).view)
	for thing in hold.things:
		if thing.is_stowed and thing.crate == null and _item_of(thing) == null:
			_window.add_child(_add_item(thing, Transform2D(thing.turn, thing.place)).view)
	_window.move_child(_cover, -1)


func _item_of(thing: RefCounted) -> Item:
	for item in _items:
		if item.thing() == thing:
			return item
	return null


func _set_stowed(item: Item, is_stowed: bool) -> void:
	if item.crate:
		hold.stow_crate(item.crate, is_stowed)
	else:
		item.cargo.is_stowed = is_stowed


func _write_place(item: Item) -> void:
	if item.crate:
		item.crate.place = item.position
		item.crate.turn = item.rotation
	else:
		item.cargo.place = item.position
		item.cargo.turn = item.rotation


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


## After a crash, the load slides about, or is still sliding when the player looks.
func _show_shaken() -> void:
	if hold.shaken > 0.2 and not _items.is_empty():
		_heel_speed = 2.0 * hold.shaken
		for item in _items:
			if item.slot < 0:
				item.linear_velocity = Vector2(randf_range(60, 200), randf_range(-190, -60)) * hold.shaken
				item.angular_velocity = randf_range(-3, 3) * hold.shaken
		_say("The load has shifted.")
	hold.shaken = 0.0


# ---------------------------------------------------------------- the hold and what is in it

func _build_walls() -> void:
	_walls = StaticBody2D.new()
	_walls.physics_material_override = PhysicsMaterial.new()
	_walls.physics_material_override.friction = 0.5
	_world.add_child(_walls)
	var inside := hold.inside()
	var outside := hold.outside()
	for i in inside.size() - 1:
		_solid([inside[i], inside[i + 1], outside[i + 1], outside[i]])
	var wall := hold.model.hold_wall
	if wall > 0.0:
		var deep := hold.model.hold_size.y
		_solid([Vector2(-6, deep - wall), Vector2(6, deep - wall), Vector2(6, deep + 4), Vector2(-6, deep + 4)])
	_lid = _solid([inside[0] + Vector2(0, -24), inside[-1] + Vector2(0, -24), inside[-1] + Vector2(0, -2), inside[0] + Vector2(0, -2)])
	_lid.disabled = not hold.is_covered


func _solid(points: Array) -> CollisionPolygon2D:
	var shape := CollisionPolygon2D.new()
	shape.polygon = PackedVector2Array(points)
	_walls.add_child(shape)
	return shape


## It must be in its place before it joins the others: bodies that meet in one spot, even for a moment,
## throw each other apart.
func _add_item(thing: RefCounted, place: Transform2D, is_on_tray := false) -> Item:
	var item := Item.new()
	item.transform = place
	item.before = place
	item.now = place
	if is_on_tray:
		item.freeze = true
		item.process_mode = Node.PROCESS_MODE_DISABLED
	item.cargo = thing as Cargo
	item.crate = thing as CargoCrate
	item.gravity_scale = 0.0
	item.can_sleep = false
	item.linear_damp = 0.4
	item.angular_damp = 1.2
	item.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	item.physics_material_override = PhysicsMaterial.new()
	var cargo := item.cargo
	if cargo:
		item.mass = cargo.weight()
		item.physics_material_override.friction = 0.9 if cargo.kind == "Rope" else 0.12 if cargo.kind == "Ice" else 0.32
		item.outline = Cargo.outline_of(cargo.kind)
	else:
		item.physics_material_override.friction = 0.6
		item.outline = CargoCrate.outline()
	var body := CollisionPolygon2D.new()
	body.polygon = item.outline
	item.add_child(body)
	if cargo and cargo.is_fish():
		var size: Vector2 = cargo.look().size
		var tail := CollisionPolygon2D.new()
		tail.polygon = PackedVector2Array([Vector2(size.x * 0.24, 0), Vector2(size.x * 0.5, -size.y * 0.36), Vector2(size.x * 0.5, size.y * 0.36)])
		item.add_child(tail)
	_make_solid(item)
	_world.add_child(item)
	_items.append(item)
	if cargo:
		item.view.how = _draw_item.bind(cargo.kind)
	else:
		item.view.how = _draw_crate
		item.front = Easel.new()
		item.front.how = _draw_crate_front
		item.view.add_child(item.front)
		_show_contents(item)
	return item


## Lays the things into a crate that are in it now.
func _show_contents(item: Item) -> void:
	var things := hold.in_crate(item.crate)
	item.mass = CargoCrate.WEIGHT
	for thing in things:
		item.mass += thing.weight()
	if things == item.contents:
		return
	item.contents = things
	for easel in item.heap:
		easel.queue_free()
	item.heap.clear()
	for i in things.size():
		var easel := Easel.new()
		easel.how = _draw_item.bind(things[i].kind)
		easel.transform = CargoCrate.place_in(i, things[i])
		item.view.add_child(easel)
		item.heap.append(easel)
	item.view.move_child(item.front, -1)


## Shows what lies loose on deck, as far as there is room for it. Crates come first.
func _fill_tray() -> void:
	for crate in hold.crates:
		if crate.is_stowed or _item_of(crate):
			continue
		if _free_slot() < 0:
			_remove(_items.filter(func(item: Item) -> bool: return item.slot >= 0 and item.cargo)[-1])
		var item := _add_item(crate, Transform2D.IDENTITY, true)
		_shelf.add_child(item.view)
		_lay_on_tray(item, _free_slot())
	for thing in hold.loose():
		if _item_of(thing):
			continue
		var slot := _free_slot()
		if slot < 0:
			return
		var item := _add_item(thing, _slot_place(slot), true)
		_shelf.add_child(item.view)
		_lay_on_tray(item, slot)


func _free_slot() -> int:
	for slot in SLOTS:
		if not _items.any(func(item: Item) -> bool: return item.slot == slot):
			return slot
	return -1


func _lay_on_tray(item: Item, slot: int) -> void:
	item.slot = slot
	_set_stowed(item, false)
	item.freeze = true
	item.process_mode = Node.PROCESS_MODE_DISABLED
	item.transform = _slot_place(slot)
	if item.view.get_parent() != _shelf:
		item.view.reparent(_shelf, false)


func _slot_place(slot: int) -> Transform2D:
	return Transform2D(0.0, TRAY.position + Vector2((slot + 0.5) * TRAY.size.x / SLOTS, TRAY.size.y * 0.5))


func _back_to_tray(item: Item) -> void:
	_set_stowed(item, false)
	var slot := _free_slot()
	if slot < 0 and item.crate:
		_remove(item)
		_fill_tray()
	elif slot < 0:
		# It is still loose on deck, only not shown.
		_remove(item)
	else:
		_lay_on_tray(item, slot)


func _remove(item: Item) -> void:
	_items.erase(item)
	if _hovered == item:
		_hovered = null
	if _held == item:
		_held = null
	if _target == item:
		_target = null
	item.view.queue_free()
	item.free()


## Where an item is on the page. Very large ones are drawn smaller on the tray, or they would not fit.
func _place_of(item: Item, share := 1.0) -> Transform2D:
	if item.slot >= 0:
		return Transform2D(0.0, Vector2.ONE * minf(1.0, 104.0 / float(CargoCrate.SIZE.x if item.crate else item.cargo.look().size.x)), 0.0, item.position)
	return _ship_at(share) * item.before.interpolate_with(item.now, share)


func _ship_at(share: float) -> Transform2D:
	return _ship_before.interpolate_with(_ship, share)


func _place_ship() -> void:
	var rise := hold.model.hold_size.y * 0.42 + 2.0
	_ship = Transform2D(_heel, Vector2(SEA.get_center().x, WATER - rise + _sink + _wave(SEA.get_center().x) * 0.8))


## 0 in calm water, 1 in a storm. Jetties are sheltered.
func _roughness() -> float:
	return Climate.chop if _boat and not _boat.moored else 0.0


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if _is_over():
		close()
		return
	if get_tree().paused:
		_was_paused = true
		return
	if _was_paused:
		_was_paused = false
		_is_looking = false
		# The button was let go in the menu.
		if _held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_let_go()
	if hold.shaken > 0.2:
		_show_shaken()
	if _until_shown > 0.0:
		_until_shown -= delta
		if _until_shown <= 0.0:
			hold.update()
	_time += delta
	_note_time -= delta
	var weight := 0.0
	var moment := 0.0
	for item in _items:
		item.before = item.now
		item.now = item.transform
		if item.slot < 0 and item != _held:
			weight += item.mass
			moment += item.mass * item.position.x
			if item.thing().get("is_stowed") and not item.is_thrown:
				_write_place(item)
	var goal := clampf(moment / hold.steadiness(), -0.26, 0.26)
	# The waves, turns and blows that tilt the real boat. The page shows the lean from the load stronger.
	var hull := _boat.cargo.get_parent() as Node3D
	goal -= clampf(hull.rotation.z + hold.lean() * Boat.LOAD_LEAN, -0.5, 0.5)
	_heel_speed += ((goal - _heel) * 26.0 - _heel_speed * 6.5) * delta
	_heel += _heel_speed * delta
	_sink = lerpf(_sink, clampf(weight / hold.steadiness() * 4200.0, 0.0, 40.0), 1.0 - exp(-3.0 * delta))
	_ship_before = _ship
	_place_ship()
	# For the physics the boat stands still, and "down" leans instead.
	var down := Vector2(0, PULL).rotated(-_heel)
	down.x -= _heel_speed * 260.0
	for item: Item in _items.duplicate():
		if item.slot < 0:
			item.falling -= delta
			_move_item(item, down)
	_target = _crate_for(_held)


func _move_item(item: Item, down: Vector2) -> void:
	if item == _held:
		var way := _ship.affine_inverse() * _mouse - item.position
		item.linear_velocity = (way * 16.0).limit_length(1500.0)
		item.angular_velocity = clampf(wrapf(_held_turn - item.rotation, -PI, PI) * 14.0, -12.0, 12.0)
		# On its way from the tray it passes through the side of the boat. Over the hold, it can touch the others.
		if item.collision_layer == 0 and absf(item.position.x) < hold.model.hold_size.x - 30.0 and item.position.y < 0.0:
			_make_solid(item)
		return
	item.constant_force = down * item.mass
	if item.falling > 0.0 and not item.is_thrown and not (item.cargo and item.cargo.is_big()):
		var below := _crate_under(item)
		if below:
			_pack(item, below)
			return
	var spot := _ship * item.position
	var is_outside := not Geometry2D.is_point_in_polygon(item.position, hold.outside())
	if spot.y > WATER + _wave(spot.x) + 12.0 and is_outside:
		if item.is_thrown:
			_say("%s thrown overboard." % item.cargo.kind)
			_throw_away(item)
			_fill_tray()
		elif _roughness() > 0.15 and item.cargo:
			_say("%s went overboard!" % item.cargo.kind)
			_throw_away(item)
			_fill_tray()
		else:
			_say("The crate is back on deck." if item.crate else "That would have gone into the water.")
			_back_to_tray(item)
	elif item.position.length() > 1200.0:
		_back_to_tray(item)


## Over the side it goes, for good unless it is important.
func _throw_away(item: Item) -> void:
	var gone: Array[Cargo] = [item.cargo]
	var side := signf(item.position.x)
	_remove(item)
	hold.remove(gone)
	_boat.cargo.throw(gone, Vector3(-side, 0, 0))


## Whether it would fall past the boat from where it is.
func _is_over_water(item: Item) -> bool:
	var edge := hold.model.hold_size.x + CargoHold.WALL
	return absf(item.position.x) > edge or item.position.y > 0.0 and not Geometry2D.is_point_in_polygon(item.position, hold.outside())


func _make_solid(item: Item) -> void:
	if item == _held and item.cargo and not item.cargo.is_big():
		item.collision_layer = IN_HAND
		item.collision_mask = WALLS | THINGS
	else:
		item.collision_layer = CRATES if item.crate else THINGS
		item.collision_mask = WALLS | THINGS | CRATES | IN_HAND if item.cargo else WALLS | THINGS | CRATES


## The crate that something in the hand would go into: the one under the mouse, or one that it covers.
func _crate_for(item: Item) -> Item:
	if item == null or item.cargo == null or item.cargo.is_big():
		return null
	for other in _items:
		if other.crate and Geometry2D.is_point_in_polygon(_place_of(other).affine_inverse() * _mouse, _opening()):
			return other
	if _mouse.y > SEA.end.y or _is_over_water(item):
		return null
	var best: Item = null
	var nearest := INF
	for other in _items:
		var distance := other.position.distance_to(item.position)
		if other.crate and other.slot < 0 and distance < nearest \
				and not Geometry2D.intersect_polygons(item.transform * item.outline, other.transform * other.outline).is_empty():
			best = other
			nearest = distance
	return best


## A crate, and a little of the air over it.
func _opening() -> PackedVector2Array:
	var half := CargoCrate.SIZE * 0.5
	return PackedVector2Array([Vector2(-half.x, -half.y - 14), Vector2(half.x, -half.y - 14), half, Vector2(-half.x, half.y)])


## A crate with room that something is about to fall into from above.
func _crate_under(item: Item) -> Item:
	if item.crate:
		return null
	for other in _items:
		if other.crate == null or other.slot >= 0 or other.contents.size() >= CargoCrate.ROOM or absf(wrapf(other.rotation, -PI, PI)) > 0.8:
			continue
		var spot := other.transform.affine_inverse() * item.position
		if absf(spot.x) < CargoCrate.SIZE.x * 0.5 and spot.y > -CargoCrate.SIZE.y * 0.5 - 45.0 and spot.y < CargoCrate.SIZE.y * 0.5:
			return other
	return null


func _pack(item: Item, into: Item) -> void:
	var thing := item.cargo
	_remove(item)
	thing.crate = into.crate
	thing.is_stowed = into.crate.is_stowed
	# The last one in lies on top.
	hold.things.erase(thing)
	hold.things.append(thing)
	_show_contents(into)
	_until_shown = 0.1


func _wave(x: float) -> float:
	return (sin(x * 0.021 + _time * 1.9) * 13.0 + sin(x * 0.043 - _time * 1.3) * 6.0) * _roughness() + sin(x * 0.03 + _time * 0.8) * 2.0


# ---------------------------------------------------------------- the player's hand

func _use_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_is_looking = false
			_let_go()
		elif not Rect2(Vector2.ZERO, PAGE).has_point(_mouse):
			_is_looking = true
		elif HATCH.has_point(_mouse):
			_toggle_cover()
		else:
			_grab_at(_mouse)
	elif event.pressed and _held:
		_held_turn += { MOUSE_BUTTON_WHEEL_UP: -0.26, MOUSE_BUTTON_WHEEL_DOWN: 0.26, MOUSE_BUTTON_RIGHT: PI / 2 }.get(event.button_index, 0.0)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_is_looking = event.pressed and not Rect2(Vector2.ZERO, PAGE).has_point(_mouse)


## The mouse is free for the page, so the view is turned by dragging beside it.
func _look_around(pixels: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera is FollowCamera:
		camera.turn(pixels)
	elif camera and camera.get_parent() is Explorer:
		camera.get_parent().turn(pixels)


func _item_at(point: Vector2) -> Item:
	for i in range(_items.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(_place_of(_items[i]).affine_inverse() * point, _items[i].outline):
			return _items[i]
	return null


## Something in a crate that can be seen at this point, or null.
func _content_at(item: Item, point: Vector2) -> Cargo:
	var spot := _place_of(item).affine_inverse() * point
	if item.crate == null or spot.y > BOARD:
		return null
	for i in range(item.contents.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(item.heap[i].transform.affine_inverse() * spot, Cargo.outline_of(item.contents[i].kind)):
			return item.contents[i]
	return null


## Finds what is seen at a point: things may stick out over the edge of their crate.
func _find(point: Vector2) -> Array:
	var item := _item_at(point)
	if item:
		return [item, _content_at(item, point)]
	for other in _items:
		var thing := _content_at(other, point)
		if thing:
			return [other, thing]
	return [null, null]


func _grab_at(point: Vector2) -> void:
	var found := _find(point)
	var thing: Cargo = found[1]
	if thing == null or hold.is_covered:
		_grab(found[0])
		return
	# Out of its crate.
	var crate: Item = found[0]
	thing.crate = null
	thing.is_stowed = false
	_show_contents(crate)
	var item := _add_item(thing, _ship.affine_inverse() * Transform2D(0.0, point))
	item.collision_layer = 0
	item.collision_mask = 0
	_shelf.add_child(item.view)
	_grab(item)


func _grab(item: Item) -> void:
	if item == null:
		return
	if hold.is_covered:
		_say("Open the %s first." % _cover_name())
		return
	if item.slot >= 0:
		item.process_mode = Node.PROCESS_MODE_INHERIT
		item.freeze = false
		item.transform = _ship.affine_inverse() * Transform2D(0.0, item.position)
		item.before = item.transform
		item.now = item.transform
		item.slot = -1
		item.collision_layer = 0
		item.collision_mask = 0
	item.is_thrown = false
	# In the hand it is in front of everything, also beside the page.
	if item.view.get_parent() != _shelf:
		item.view.reparent(_shelf, false)
	_held = item
	_held_turn = item.rotation
	if item.collision_layer != 0:
		_make_solid(item)


func _let_go() -> void:
	if _held == null:
		return
	var item := _held
	_held = null
	_until_shown = 0.4
	item.falling = FALLING
	_make_solid(item)
	var crate := _crate_for(item)
	_target = null
	if crate:
		if crate.contents.size() < CargoCrate.ROOM:
			_pack(item, crate)
		else:
			_say("This crate is full.")
			_back_to_tray(item)
		_fill_tray()
		return
	# On the way over the side, or still inside of it: only what is in or above the hold falls in.
	var is_above := absf(item.position.x) < hold.model.hold_size.x and item.position.y < hold.model.hold_size.y * 0.5
	if _mouse.y < SEA.end.y and _is_over_water(item):
		if item.crate:
			_say("The crate is still needed.")
			_back_to_tray(item)
		elif item.cargo.is_important:
			_say("This is too important to throw away.")
			_back_to_tray(item)
		else:
			item.is_thrown = true
			# It may have been let go beside the page.
			var spot := _ship * item.position
			item.position = _ship.affine_inverse() * spot.clamp(SEA.position + Vector2(20, 0), SEA.end - Vector2(20, 0))
			item.linear_velocity = item.linear_velocity.limit_length(250.0)
			if item.view.get_parent() != _window:
				item.view.reparent(_window, false)
	elif TRAY.has_point(_mouse) or not is_above and not Geometry2D.is_point_in_polygon(item.position, hold.inside()):
		_back_to_tray(item)
	else:
		item.linear_velocity = item.linear_velocity.limit_length(250.0)
		_set_stowed(item, true)
		if item.view.get_parent() != _window:
			item.view.reparent(_window, false)
			_window.move_child(_cover, -1)
	_fill_tray()


func _cover_name() -> String:
	return "canvas" if hold.model.has_canvas else "hatch"


func _toggle_cover() -> void:
	if hold.is_covered:
		hold.is_covered = false
	else:
		for item in _items:
			if item.slot >= 0:
				continue
			for point in item.transform * item.outline:
				if point.y < -1.0:
					_say("The %s does not close: %s sticks out." % [_cover_name(), item.title().to_lower()])
					return
		hold.is_covered = true
		_say("Nothing can fall out now." if hold.loose().is_empty() else "What still lies on deck is not safe.")
	_until_shown = 0.1
	_lid.set_deferred("disabled", not hold.is_covered)
	_cover.queue_redraw()


func _say(words: String) -> void:
	_note = words
	_note_time = 4.0


# ---------------------------------------------------------------- drawing

func _process(_delta: float) -> void:
	if visible:
		_draw_everything(Engine.get_physics_interpolation_fraction())


## "share" is how much of the last physics step has passed.
func _draw_everything(share: float) -> void:
	var found := [_held, _held.cargo] if _held else _find(_mouse)
	_hovered = found[0]
	_pointed = found[1] if found[1] else _hovered.cargo if _hovered else null
	var ship := _ship_at(share).translated(-SEA.position)
	_hull.transform = ship
	_cover.transform = ship
	for item in _items:
		var place := _place_of(item, share)
		if item.view.get_parent() == _window:
			place = place.translated(-SEA.position)
		item.view.transform = place
		if item.cargo:
			item.view.modulate = _tint(item.cargo)
			continue
		for i in item.contents.size():
			item.heap[i].modulate = _tint(item.contents[i])
		var is_lit := item == _target or item == _hovered and _pointed == null
		item.view.self_modulate = Color.WHITE * (1.18 if is_lit else 1.0)
		item.front.modulate = item.view.self_modulate
	_water.queue_redraw()
	_words.queue_redraw()


func _tint(thing: Cargo) -> Color:
	var tint := Color.WHITE.lerp(Cargo.STALE, 1.0 - thing.freshness) if thing.is_fish() else Color.WHITE
	return tint * (1.12 if thing == _pointed else 1.0)


## The inside of a crate. Its front is only a low board, so that one sees what is in it.
func _draw_crate(on: Node2D) -> void:
	var pen := MapPen.new(on, 11)
	var half := CargoCrate.SIZE * 0.5
	pen.area([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)], Color(0.36, 0.25, 0.16))
	for y: float in [-half.y + 20.0, -half.y + 40.0]:
		pen.line([Vector2(-half.x, y), Vector2(half.x, y)], 1.4, Color(INK, 0.6))
	pen.line([-half, Vector2(half.x, -half.y)], 2.0)
	pen.finish()


func _draw_crate_front(on: Node2D) -> void:
	var pen := MapPen.new(on, 12)
	var half := CargoCrate.SIZE * 0.5
	var wood := Color(0.72, 0.55, 0.34)
	pen.area([Vector2(-half.x, BOARD), Vector2(half.x, BOARD), half, Vector2(-half.x, half.y)], wood)
	pen.line([Vector2(-half.x, BOARD), Vector2(half.x, BOARD)], 2.0)
	for side: float in [-1.0, 1.0]:
		var post := PackedVector2Array([Vector2(side * half.x, -half.y), Vector2(side * (half.x - 9), -half.y), Vector2(side * (half.x - 9), half.y), Vector2(side * half.x, half.y)])
		pen.area(post, wood * Color(0.86, 0.86, 0.86))
		pen.line(post, 2.0, INK, 0.4, true)
	pen.line([Vector2(-half.x, half.y), half], 2.4)
	pen.finish()


func _draw_sheet(on: Node2D) -> void:
	var pen := MapPen.new(on, 3)
	var edge := PAGE
	pen.area([Vector2(2, 6), Vector2(10, 0), Vector2(edge.x - 9, 2), Vector2(edge.x, 10), Vector2(edge.x - 3, edge.y - 8), Vector2(edge.x - 12, edge.y), Vector2(9, edge.y - 2), Vector2(0, edge.y - 12)], Color("5b3523"))
	pen.area([Vector2(10, 0), Vector2(edge.x - 9, 2), Vector2(edge.x - 16, 13), Vector2(15, 12)], Color("75482f"))
	var paper := Rect2(14, 13, edge.x - 28, edge.y - 27)
	pen.area([paper.position, Vector2(paper.end.x, 14), paper.end, Vector2(15, paper.end.y - 1)], Color("dfd3b6"))
	pen.area([paper.position, Vector2(300, 13), Vector2(150, 260), Vector2(14, 420)], Color("d8caaa"))
	pen.area([Vector2(paper.end.x, 250), paper.end, Vector2(430, paper.end.y)], Color("d9ccac"))
	pen.finish()


func _draw_water(on: Node2D) -> void:
	for layer in 3:
		var points := PackedVector2Array()
		for i in 60:
			var x := SEA.position.x + SEA.size.x * i / 59.0
			points.append(Vector2(x, WATER + _wave(x + layer * 60.0) + layer * layer * 34.0 + layer * 10.0))
		var surface := points.duplicate()
		points.append(SEA.end)
		points.append(Vector2(SEA.position.x, SEA.end.y))
		on.draw_colored_polygon(points, Color(0.22, 0.42, 0.45, 0.3))
		if layer == 0:
			on.draw_polyline(surface, INK, 2.0, true)


func _draw_hull(on: Node2D) -> void:
	var pen := MapPen.new(on, 5)
	var inside := hold.inside()
	var outside := hold.outside()
	pen.area(inside, Color(0.55, 0.42, 0.28))
	# Boards of the inner wall, seen from behind.
	var deep := inside[inside.size() / 2].y
	var y := 26.0
	while y < deep:
		var ends := PackedVector2Array()
		for i in inside.size() - 1:
			if (inside[i].y - y) * (inside[i + 1].y - y) <= 0.0 and inside[i].y != inside[i + 1].y:
				ends.append(inside[i].lerp(inside[i + 1], (y - inside[i].y) / (inside[i + 1].y - inside[i].y)))
		if ends.size() >= 2:
			pen.line([ends[0], ends[-1]], 1.3, Color(INK, 0.4))
		y += 27.0
	for x: float in [-0.55, 0.0, 0.55]:
		pen.line([Vector2(x * inside[-1].x, 4), Vector2(x * inside[-1].x * 0.96, deep * (1.0 - 0.28 * absf(x)))], 5.0, Color(0.36, 0.25, 0.16, 0.6))
	var ring := outside.duplicate()
	for i in range(inside.size() - 1, -1, -1):
		ring.append(inside[i])
	pen.area(ring, hold.model.hold_color)
	var keel := outside[outside.size() / 2]
	pen.area([keel + Vector2(-14, -4), keel + Vector2(14, -4), keel + Vector2(9, 22), keel + Vector2(-9, 22)], Color(0.24, 0.13, 0.12))
	pen.line(outside, 2.6)
	pen.line(inside, 2.0)
	for s in [0, -1]:
		var edge := (inside[s] + outside[s]) * 0.5
		pen.area([edge + Vector2(-16, -9), edge + Vector2(16, -9), edge + Vector2(16, 3), edge + Vector2(-16, 3)], Color(0.6, 0.43, 0.27))
		pen.line([edge + Vector2(-16, -9), edge + Vector2(16, -9), edge + Vector2(16, 3), edge + Vector2(-16, 3)], 1.8, INK, 0.5, true)
	var wall: float = hold.model.hold_wall
	if wall > 0.0:
		pen.area([Vector2(-6, deep - wall), Vector2(6, deep - wall), Vector2(6, deep), Vector2(-6, deep)], Color(0.42, 0.29, 0.18))
		pen.line([Vector2(-6, deep), Vector2(-6, deep - wall), Vector2(6, deep - wall), Vector2(6, deep)], 1.8)
	pen.finish()


func _draw_cover(on: Node2D) -> void:
	if not hold.is_covered:
		return
	var pen := MapPen.new(on, 9)
	var half := hold.inside()[-1].x + 6.0
	var is_canvas := hold.model.has_canvas
	var top := PackedVector2Array([Vector2(-half, 0), Vector2(-half * 0.95, -14), Vector2(half * 0.95, -14), Vector2(half, 0)])
	pen.area(top, Color(0.56, 0.52, 0.38) if is_canvas else Color(0.6, 0.43, 0.27))
	pen.line(top, 2.2, INK, 0.7, true)
	for i in range(1, 8):
		var x := lerpf(-half, half, i / 8.0)
		pen.line([Vector2(x, -13), Vector2(x, -1)], 1.4)
	pen.finish()


func _draw_item(on: Node2D, kind: String) -> void:
	var pen := MapPen.new(on, hash(kind))
	var look: Dictionary = Cargo.KINDS[kind]
	var half: Vector2 = look.size * 0.5
	var shape := Cargo.outline_of(kind)
	if kind == "Rope":
		pen.area(shape, look.back)
		for part: float in [1.0, 0.76, 0.52, 0.28]:
			pen.line(Transform2D(0.0, Vector2.ONE * part, 0.0, Vector2.ZERO) * shape, 1.8, INK, 0.7, true)
	elif kind == "Ice":
		pen.area(shape, look.back)
		pen.area([shape[0], shape[1], shape[2], Vector2(half.x * 0.3, -half.y * 0.35), Vector2(-half.x * 0.6, -half.y * 0.3)], Color(0.85, 0.92, 0.92))
		pen.line([Vector2(-half.x * 0.5, half.y * 0.5), Vector2(half.x * 0.1, half.y * 0.05)], 1.2)
		pen.line(shape, 2.0, INK, 0.6, true)
	else:
		var tail := PackedVector2Array([Vector2(half.x * 0.52, -half.y * 0.14), Vector2(half.x, -half.y * 0.74), Vector2(half.x * 0.84, 0), Vector2(half.x, half.y * 0.74), Vector2(half.x * 0.52, half.y * 0.14)])
		var fin := PackedVector2Array([Vector2(-half.x * 0.35, -half.y * 0.9), Vector2(half.x * 0.05, -half.y * 1.22), Vector2(half.x * 0.25, -half.y * 0.6)])
		for part: PackedVector2Array in [tail, fin]:
			pen.area(part, look.back * Color(0.82, 0.82, 0.82))
			pen.line(part, 1.7, INK, 0.5, true)
		pen.area(shape, look.belly)
		# The back is darker, down to a crooked line along the flank.
		pen.area([shape[0], shape[1], shape[2], shape[3], shape[4], Vector2(half.x * 0.6, 0), Vector2(0, half.y * 0.18), Vector2(-half.x * 0.5, half.y * 0.02)], look.back)
		pen.area([shape[1], shape[2], shape[3], Vector2(-half.x * 0.1, -half.y * 0.5)], (look.back as Color).lightened(0.12))
		if look.has("stripes"):
			for i in 6:
				var x := lerpf(-0.38, 0.42, i / 5.0) * half.x
				pen.line([Vector2(x, -half.y * lerpf(0.8, 0.4, i / 5.0)), Vector2(x + 4, -half.y * 0.05)], 2.0, Color(0.06, 0.12, 0.14))
		pen.line(shape, 2.2, INK, 0.5, true)
		pen.line([Vector2(-half.x * 0.52, -half.y * 0.66), Vector2(-half.x * 0.42, 0), Vector2(-half.x * 0.53, half.y * 0.66)], 1.5)
		pen.line([Vector2(-half.x * 0.36, half.y * 0.15), Vector2(-half.x * 0.12, half.y * 0.42), Vector2(-half.x * 0.32, half.y * 0.5)], 1.3)
		pen.dot(Vector2(-half.x * 0.73, -half.y * 0.13), maxf(half.y * 0.13, 2.4), Color(0.88, 0.82, 0.62))
		pen.dot(Vector2(-half.x * 0.73, -half.y * 0.13), maxf(half.y * 0.075, 1.5))
	pen.finish()


func _write(on: Node2D, words: String, at: Vector2, size: int, color := INK) -> void:
	on.draw_string(FONT, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_words(on: Node2D) -> void:
	if hold == null:
		return
	on.draw_rect(SEA, INK, false, 3.0)
	on.draw_rect(TRAY, Color(INK, 0.5), false, 2.0)
	_write(on, hold.model.title, Vector2(50, 70), 38)
	var weight := 0.0
	var shown := 0
	for item in _items:
		if item.slot < 0:
			weight += item.mass
		elif item.cargo:
			shown += 1
	_write(on, "Load: %d kg" % roundi(weight), Vector2(50, 102), 30)
	var hidden := hold.loose().size() - shown - (1 if _held and _held.cargo and not _held.cargo.is_stowed else 0)
	_write(on, "Loose on deck" + (", and %d more" % hidden if hidden > 0 else ""), Vector2(36, 473), 30)
	if _pointed:
		var words := "%s,  %d kg" % [_pointed.kind, roundi(_pointed.weight())]
		if _pointed.condition():
			words += ",  " + _pointed.condition()
		if _pointed.is_fish() and _pointed.is_iced(hold.things):
			words += ",  on ice"
		_write_right(on, words, 473, 30)
	elif _hovered:
		var words := "%s,  %d kg" % [_hovered.title(), roundi(_hovered.mass)]
		_write_right(on, words, 473, 30)
	else:
		_write_right(on, "Drag to move,  wheel to turn", 473, 26, Color(INK, 0.75))
	if _note_time > 0.0:
		_write(on, _note, Vector2(50, 426), 30, RED if "!" in _note else INK)
	var hatch := ("Open the " if hold.is_covered else "Close the ") + _cover_name()
	_write(on, hatch, HATCH.position + Vector2(2, 32), 34, RED if HATCH.has_point(_mouse) else INK)
	_write_right(on, "%s  –  Close" % GameInput.key_name(GameInput.HOLD), HATCH.position.y + 32, 30)


func _write_right(on: Node2D, words: String, y: float, size: int, color := INK) -> void:
	var width := FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_write(on, words, Vector2(SEA.end.x - 2.0 - width, y), size, color)
