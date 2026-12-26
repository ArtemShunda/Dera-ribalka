extends SceneTree
## Checks the Controls page and crouching, and takes pictures if it has a window. With --headless it uses real
## key events. The parts do not need each other: run them at the same time.
## It keeps settings files of its own, so the player's stays as it is.
## Run with: --fixed-fps 60 --script tools/check_controls.gd -- <folder> <keys|page|crouch|load|water>

## Windows take the focus from each other, which lets go of keys. There the actions are pressed directly.
const HELD := { KEY_CTRL: GameInput.CROUCH, KEY_W: GameInput.FORWARD, KEY_SHIFT: GameInput.RUN, KEY_SPACE: GameInput.JUMP }

var PATH := "user://check_controls_%s_%d.cfg" % [OS.get_cmdline_user_args()[1], OS.get_process_id()]

var _level: IslandLevel
var _player: Explorer
var _failures := 0


func _initialize() -> void:
	DirAccess.remove_absolute(PATH)
	GameInput.path = PATH
	Climate.hour = 11.0
	_level = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(_level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	_player = _level.get_node("Explorer")
	_player.capture_on_start = false
	root.add_child(_level)
	current_scene = _level
	await _wait(30)
	await call("_check_" + OS.get_cmdline_user_args()[1])
	DirAccess.remove_absolute(PATH)
	print("%s: %d failures" % [OS.get_cmdline_user_args()[1], _failures])
	quit(1 if _failures else 0)


func _check_keys() -> void:
	_check(GameInput.keys_of(GameInput.CROUCH) == [KEY_CTRL, KEY_C], "Ctrl and C crouch")
	_check(GameInput.choose(GameInput.JUMP, KEY_E) and GameInput.keys_of(GameInput.INTERACT)[0] == KEY_SPACE, "taken keys change places")
	_check(GameInput.keys_of(GameInput.CAST) == [-1], "casting gives up Space when that is needed at sea")
	_check(_no_clash(), "no key does two things in one place")
	GameInput.reset()
	_check(not GameInput.choose(GameInput.THROW, KEY_M) and GameInput.keys_of(GameInput.MAP)[0] == KEY_M, "the map never lands on the mouse")
	GameInput.choose(GameInput.VIEW, KEY_C)
	_check(GameInput.keys_of(GameInput.CROUCH) == [KEY_CTRL], "a second key gives way")
	seed(5)
	var keys: Array = GameInput.KEYS.values() + GameInput.MORE_KEYS.values() + [KEY_Q, KEY_R, -2]
	var clashes := 0
	for i in 2000:
		GameInput.choose(GameInput.KEYS.keys().pick_random(), keys.pick_random())
		clashes += 0 if _no_clash() else 1
	_check(clashes == 0, "2000 random changes never clash")
	GameInput.mouse_speed = 1.7
	GameInput.is_crouch_switched = true
	GameInput.save()
	var before := GameInput._keys.duplicate()
	GameInput.reset()
	GameInput.load_choices()
	_check(GameInput._keys == before and is_equal_approx(GameInput.mouse_speed, 1.7) and GameInput.is_crouch_switched, "everything is kept")
	GameInput.reset()
	GameInput.save()
	var config := ConfigFile.new()
	config.load(PATH)
	_check(not Array(config.get_section_keys("controls")).any(func(key: String) -> bool: return key.begins_with("key_")), "usual keys are not written down")


func _no_clash() -> bool:
	for place in [GameInput.Place.AT_SEA, GameInput.Place.ASHORE]:
		var seen := {}
		for action: StringName in GameInput.KEYS:
			if GameInput.PLACES.get(action, 3) & place:
				for event in InputMap.action_get_events(action):
					var key := GameInput.key_of(event)
					if seen.has(key):
						return false
					seen[key] = true
	return true


func _check_page() -> void:
	var menu: Node = _level.find_children("PauseMenu", "", true, false)[0]
	var page: Control = menu.get_node("SettingsPage/Book/Pages/Controls")
	menu.open()
	menu._show_page(menu.get_node("SettingsPage"))
	menu.get_node("SettingsPage/Book").open_page(page)
	await _wait(30)
	await _picture("page")
	var button: Button = page._buttons[GameInput.RUN]
	await _click(button)
	_check(page._waiting == GameInput.RUN, "a click on a key waits for another")
	await _picture("waiting")
	await _tap(KEY_ESCAPE)
	_check(menu.visible and page._waiting == &"" and page.is_visible_in_tree(), "Esc only ends the waiting")
	await _click(button)
	await _tap(KEY_R)
	_check(GameInput.keys_of(GameInput.RUN)[0] == KEY_R and button.text == "R", "the new key is taken")
	await _click(button)
	await _click(button)
	_check(GameInput.keys_of(GameInput.RUN)[0] == -1 and GameInput.keys_of(GameInput.THROW)[0] == KEY_R, "a mouse button works too")
	var scroll: ScrollContainer = page.get_child(0)
	scroll.scroll_vertical = 10000
	await _wait(5)
	await _picture("page_end")
	_check(scroll.scroll_vertical > 0, "the page scrolls")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	_check(not menu.visible and not paused, "Esc leaves the menu")
	var config := ConfigFile.new()
	config.load(PATH)
	_check(config.get_value("controls", "key_run", 0) == -1, "the choice is on disk")
	GameInput.reset()


func _check_crouch() -> void:
	_level.visit(_level.landmarks()["The village square"])
	await _wait(60)
	var high := _player._camera.global_position.y
	var before := _player.global_position.y
	await _hold(KEY_CTRL, true)
	await _wait(40)
	_check(_player.is_crouching and absf(high - _player._camera.global_position.y - Explorer.CROUCH_DROP) < 0.08, "Ctrl brings the eyes down by %.2f" % (high - _player._camera.global_position.y))
	_check(absf(_player.global_position.y - before) < 0.05 and _player.is_on_floor(), "the feet stay on the ground")
	await _picture("eyes")
	await _hold(KEY_W, true)
	await _hold(KEY_SHIFT, true)
	await _wait(60)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check(speed > 1.5 and speed < 2.4, "one creeps at %.1f m/s, also with Shift" % speed)
	await _hold(KEY_SPACE, true)
	_check(_player.velocity.y < 1.0, "no jump out of a crouch")
	await _hold(KEY_SPACE, false)
	await _hold(KEY_SHIFT, false)
	Explorer.from_outside = true
	await _wait(50)
	await _picture("outside")
	await _hold(KEY_W, false)
	await _wait(50)
	await _picture("outside_still")
	Explorer.from_outside = false
	# A board overhead.
	var board := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3, 0.1, 3)
	board.add_child(shape)
	_level.add_child(board)
	board.global_position = _player.global_position + Vector3.UP * 1.4
	await _wait(3)
	await _hold(KEY_CTRL, false)
	await _wait(30)
	_check(_player.is_crouching, "no standing up under something low")
	board.free()
	await _wait(40)
	_check(not _player.is_crouching and absf(_player._camera.global_position.y - _player.global_position.y - _player.eye_height) < 0.08, "up again once it is gone")
	GameInput.is_crouch_switched = true
	await _tap(KEY_C)
	await _wait(30)
	_check(_player.is_crouching, "one press crouches")
	await _tap(KEY_C)
	await _wait(30)
	_check(not _player.is_crouching, "another gets up")
	await _tap(KEY_C)
	await _tap(KEY_SPACE)
	await _wait(20)
	_check(not _player.is_crouching and _player.is_on_floor(), "Space gets up as well, without a jump")
	GameInput.is_crouch_switched = false


## With a load and with the lantern.
func _check_load() -> void:
	_level.visit(_level.landmarks()["The village square"])
	await _wait(40)
	for kind: String in ["crate", "fish", "lantern"]:
		if kind == "lantern":
			_player.satchel.take_out(_player.satchel.things.filter(func(one: SmallThing) -> bool: return one.kind == "Lantern")[0])
		else:
			var bundle := CargoLoad.new()
			bundle.is_crate = kind == "crate"
			if kind == "fish":
				bundle.things.append(Cargo.new("Cod"))
			_player.take(Burden.new(bundle))
		await _hold(KEY_CTRL, true)
		await _wait(50)
		await _picture(kind + "_eyes")
		Explorer.from_outside = true
		await _wait(50)
		await _picture(kind + "_outside")
		Explorer.from_outside = false
		await _hold(KEY_CTRL, false)
		if _player.burden:
			_player.let_go()
		await _wait(30)


## In the water the eyes stay dry.
func _check_water() -> void:
	var sea := _level.get_node("Ocean/Water") as Sea
	var spot := Vector3.INF
	for i in 720:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 720.0)
		for metres in range(20, 400, 1):
			var point := way * metres
			var ground: float = _level._terrain.sample(point.x, point.z).x
			var is_lake := _level.island.has_lake() and _level.island.lake_depth(Vector2(point.x, point.z) / Island.ACROSS) > 0.0
			if ground < -0.75 and ground > -0.88 and not is_lake and not _level.is_on_jetty(point):
				spot = Vector3(point.x, ground + 0.05, point.z)
				break
		if spot != Vector3.INF:
			break
	_player.place(spot, 0.0)
	await _hold(KEY_CTRL, true)
	var driest := INF
	for i in 300:
		await physics_frame
		if i > 30:
			var eye := _player._camera.global_position
			driest = minf(driest, eye.y - sea.get_drawn_height(eye))
	print("In the water at %s: crouched to %.2f" % [spot, _player._crouch])
	_check(driest > 0.1, "the eyes stay %.2f m above the waves" % driest)
	await _picture("water")
	await _hold(KEY_CTRL, false)


func _check(is_right: bool, what: String) -> void:
	print("ok      " if is_right else "FAILED  ", what)
	_failures += 0 if is_right else 1


func _wait(frames: int) -> void:
	for f in frames:
		await physics_frame
	await process_frame


func _hold(key: Key, is_down: bool) -> void:
	if DisplayServer.get_name() == "headless":
		await _key(key, is_down)
		return
	if is_down:
		Input.action_press(HELD[key])
	else:
		Input.action_release(HELD[key])
	await _wait(3)


func _key(key: Key, is_down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = is_down
	Input.parse_input_event(event)
	await process_frame
	await _wait(3)


func _tap(key: Key) -> void:
	await _key(key, true)
	await _key(key, false)


func _click(on: Control) -> void:
	for is_down: Variant in [null, true, false]:
		var event: InputEventMouse = InputEventMouseMotion.new() if is_down == null else InputEventMouseButton.new()
		if is_down != null:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = is_down
		event.position = root.get_final_transform() * on.get_global_transform_with_canvas() * (on.size * 0.5)
		Input.parse_input_event(event)
		await process_frame
		await _wait(3)


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/controls_%s.png" % [OS.get_cmdline_user_args()[0], title])
