extends SceneTree
## Goes through everything the player can do with the satchel, with real key and mouse events, and says what does
## not work. Takes pictures on the way if it has a window. The parts do not need each other: run them at the same time.
## Run with: --fixed-fps 60 --script tools/check_satchel.gd -- <folder> <finds|page|night|doors|lost|others>

var _level: IslandLevel
var _player: Explorer
var _page: SatchelPage
var _failures := 0


func _initialize() -> void:
	seed(3)
	Climate.hour = 11.0
	_level = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(_level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	_player = _level.get_node("Explorer")
	_player.capture_on_start = false
	root.add_child(_level)
	current_scene = _level
	await _wait(30)
	_page = (_level.get_node("Hud") as Hud)._satchel_page
	var part: String = OS.get_cmdline_user_args()[1]
	await call("_check_" + part)
	print("%s: %d failures" % [part, _failures])
	quit(1 if _failures else 0)


## What lies on the island.
func _check_finds() -> void:
	var satchel := _player.satchel
	var kinds := {}
	for body in _level.finds._bodies:
		kinds[body.thing.kind] = kinds.get(body.thing.kind, 0) + 1
	print("Lying about: ", kinds)
	_check(kinds.get("Letter", 0) == 1 and kinds.get("Shell", 0) > 5, "the island has its finds")
	for kind: String in ["Shell", "Glass", "Button", "Letter", "Coin"]:
		var body: SmallThingBody = _level.finds._bodies.filter(func(one: SmallThingBody) -> bool: return one.thing.kind == kind)[0]
		await _stand_before(body.global_position)
		await _picture("find_" + kind.to_lower())
		_check(_level._find == body, "the dot finds the " + kind)
		var count := satchel.things.size()
		await _press(GameInput.TAKE)
		_check(satchel.things.size() == count + 1 and body.thing in satchel.things if is_instance_valid(body) else satchel.things.size() == count + 1, "F takes the " + kind)


## Away from the boat, both keys open it.
func _check_page() -> void:
	var satchel := _player.satchel
	for kind: String in ["Shell", "Glass", "Button", "Letter", "Coin"]:
		satchel.add(SmallThing.new(kind))
	_level.visit(_level.landmarks()["The village square"])
	await _wait(40)
	await _press(GameInput.HOLD)
	_check(_page.visible, "Tab opens the satchel away from the boat")
	await _wait(150)
	_check(_page._items.size() == satchel.things.size() and _page._items.all(_page._is_inside), "everything fell into the bag")
	await _picture("page")
	await _click(_spot("Letter"))
	_check(_page._reading != null, "a click reads the letter")
	await _picture("letter")
	await _click(Vector2(280, 300))
	_check(_page._reading == null, "another click folds it up")
	await _click(_spot("Lantern"))
	_check(satchel.in_hand != null and satchel.in_hand.kind == "Lantern", "a click takes out the lantern")
	await _wait(40)
	await _picture("lantern_day")
	await _drag(_spot("Shell"), Vector2(-300, 200))
	_check(not satchel.things.any(func(one: SmallThing) -> bool: return one.kind == "Shell"), "dragged out, the shell is gone")
	await _wait(90)
	var dropped: Array = _level.finds._bodies.filter(func(one: SmallThingBody) -> bool: return one.global_position.distance_to(_player.global_position) < 3.0 and one.thing.kind == "Shell")
	_check(dropped.size() == 1 and dropped[0].global_position.y > _player.global_position.y - 1.0, "it lies on the ground")
	await _drag(_spot("Letter"), Vector2(-300, 200))
	await _wait(120)
	_check(_page._items.any(func(one: SatchelPage.Item) -> bool: return one.thing.kind == "Letter" and _page._is_inside(one)), "the letter cannot be thrown away")
	await _drag(_spot("Button"), SatchelPage.HAND.get_center())
	_check(satchel.in_hand.kind == "Button" and satchel.things.any(func(one: SmallThing) -> bool: return one.kind == "Lantern"), "dragged to the hand, the button changes places with the lantern")
	await _wait(120)
	await _picture("button_in_hand")
	await _click(SatchelPage.HAND.get_center())
	_check(satchel.in_hand == null, "a click on the hand puts it away")
	await _wait(120)
	_check(_page._items.size() == satchel.things.size() and _page._items.all(_page._is_inside), "everything is in the bag again")

	# Until it is full.
	var added := 0
	while added < 200:
		var more := SmallThing.new("Shell")
		if not satchel.has_room_for(more):
			break
		satchel.add(more)
		added += 1
	await _wait(400)
	print("Room for %d more shells" % added)
	_check(_page._items.all(_page._is_inside), "a full bag still holds everything")
	await _picture("full")
	for thing: SmallThing in satchel.things.duplicate():
		if thing.kind == "Shell":
			satchel.remove(thing)
	await _press(GameInput.SATCHEL)
	_check(not _page.visible, "I closes it")


func _check_night() -> void:
	var satchel := _player.satchel
	satchel.take_out(satchel.things.filter(func(one: SmallThing) -> bool: return one.kind == "Lantern")[0])
	Climate.hour = 23.0
	_level.visit(_level.landmarks()["The old mine"])
	await _wait(90)
	await _picture("lantern_night")
	Explorer.from_outside = true
	await _wait(60)
	await _picture("lantern_night_outside")
	Explorer.from_outside = false


## Beside the boat, Tab is for the hold, and only one of them is open. Houses, and the settings.
func _check_doors() -> void:
	_level.visit(_level.landmarks()["The jetty"])
	await _wait(60)
	await _press(GameInput.HOLD)
	var hold := (_level.get_node("Hud") as Hud)._hold_page
	_check(hold.visible and not _page.visible, "Tab opens the hold beside the boat")
	await _press(GameInput.SATCHEL)
	_check(_page.visible and not hold.visible, "I changes to the satchel")
	await _press(GameInput.HOLD)
	_check(not _page.visible and not hold.visible, "Tab closes the satchel")

	# Into a house with the page open, and out again.
	await _press(GameInput.SATCHEL)
	_player.satchel.put_away()
	var home: Home = _level._scenery.homes.values()[1]
	Voyage.go_inside(_level, home)
	await _until_done()
	_check(current_scene is HomeLevel, "in the house")
	var inside: Explorer = current_scene.get_node("Explorer")
	await _press(GameInput.HOLD)
	var there := (current_scene.get_node("Hud") as Hud)._satchel_page
	_check(there.visible and not _page.visible, "Tab opens the satchel in a house")
	inside.satchel.take_out(inside.satchel.things.filter(func(one: SmallThing) -> bool: return one.kind == "Lantern")[0])
	await _wait(120)
	await _picture("house")
	var level := current_scene
	Voyage.go_outside(level)
	await _until_done()
	_check(current_scene == _level and _player._prop.visible, "outside again with the lantern")

	# The settings page has room for its new row.
	var menu := _level.get_node("PauseMenu")
	menu.open()
	menu._show_page(menu._settings_page)
	var book := menu.get_node("SettingsPage/Book")
	book.open_page(book.get_node("Pages/Testing"))
	for f in 20:
		await process_frame
	await _picture("settings")
	menu.close()


## Things that fall on the boat or into the water.
func _check_lost() -> void:
	var satchel := _player.satchel
	var finds := _level.finds
	var before := finds._bodies.size()
	var on_boat := SmallThing.new("Coin")
	var boat: Boat = _level.get_node("Boat")
	finds._add(on_boat, Transform3D(Basis.IDENTITY, boat.global_position + Vector3.UP * 2.0)).freeze = false
	var in_sea := SmallThing.new("Shell")
	finds._add(in_sea, Transform3D(Basis.IDENTITY, boat.global_position + _level._jetty.basis.z.normalized() * 14.0 + Vector3.UP)).freeze = false
	await _wait(240)
	var left: Array = finds._bodies.map(func(body: SmallThingBody) -> SmallThing: return body.thing)
	_check(in_sea not in left, "a shell in the sea is lost")
	_check(on_boat in left, "a coin stays on the boat")
	finds.clear_deck()
	_check(on_boat in satchel.things and finds._bodies.size() == before, "it comes along in the satchel when the boat sails")
	_check(Voyage.finds[_level.island.title].size() == before, "the island remembers what lies there")


func _check_others() -> void:
	for title: String in ["pinewood_isle", "graymoor"]:
		_level.free()
		Voyage.island = load("res://islands/%s.tres" % title)
		_level = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
		_level.get_node("Explorer").capture_on_start = false
		root.add_child(_level)
		current_scene = _level
		await _wait(10)
		var kinds := {}
		for body in _level.finds._bodies:
			kinds[body.thing.kind] = kinds.get(body.thing.kind, 0) + 1
		print("Lying about on %s: %s" % [title, kinds])
		_check(kinds.get("Shell", 0) > 3, title + " has its finds")


func _check(is_right: bool, what: String) -> void:
	print("  ok    " if is_right else "  WRONG ", what)
	_failures += 0 if is_right else 1


func _wait(frames: int) -> void:
	for f in frames:
		await physics_frame


func _until_done() -> void:
	for f in 5:
		await process_frame
	while SceneChange.busy:
		await process_frame
	await _wait(20)


## In front of a thing, looking down at it.
func _stand_before(spot: Vector3) -> void:
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12)
		var from := spot - way * 1.5
		from.y = _level._terrain.surface_height(from.x, from.z) + 0.1
		if absf(from.y - spot.y) < 0.8 and _level.is_walkable(from):
			_player.place(from, atan2(-way.x, -way.z))
			await _wait(25)
			var eyes := _player.eyes()
			var there := spot - eyes
			_player._yaw = atan2(-there.x, -there.z)
			_player._pitch = atan2(there.y, Vector2(there.x, there.z).length())
			await process_frame
			await _wait(4)
			await process_frame
			await _wait(4)
			if _level._find:
				return


func _press(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = GameInput.KEYS[action]
		event.pressed = is_down
		Input.parse_input_event(event)
		await process_frame
		await _wait(3)


## A point of the page where only this thing is.
func _spot(kind: String) -> Vector2:
	for item in _page._items:
		if item.thing.kind == kind:
			for f in 60:
				var spot := _page._bag_at(1.0) * item.transform * (Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)) * (item.thing.look().size as Vector2))
				if _page._item_at(spot) == item:
					return spot
	return Vector2.ZERO


func _mouse(at: Vector2, is_down: Variant = null) -> void:
	var on_screen: Vector2 = root.get_final_transform() * _page._page.get_global_transform_with_canvas() * at
	var event: InputEventMouse = InputEventMouseMotion.new() if is_down == null else InputEventMouseButton.new()
	if is_down != null:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
	event.position = on_screen
	Input.parse_input_event(event)
	await process_frame
	await _wait(2)


func _click(at: Vector2) -> void:
	await _mouse(at)
	await _mouse(at, true)
	await _mouse(at, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from)
	await _mouse(from, true)
	for i in 12:
		await _mouse(from.lerp(to, (i + 1) / 12.0))
	await _wait(20)
	await _mouse(to, false)


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	for f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/satchel_%s.png" % [OS.get_cmdline_user_args()[0], title])
