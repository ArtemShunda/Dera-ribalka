class_name GameInput
## All controls of the game, and what the player chose on the Controls page of the settings.
## They are set up in code because an open editor overwrites project.godot, and the input map
## with it, when it holds an older copy.

const FORWARD := &"move_forward"
const BACK := &"move_back"
const LEFT := &"turn_left"
const RIGHT := &"turn_right"
const CAST := &"cast"
const INTERACT := &"interact"
const JUMP := &"jump"
const RUN := &"run"
const CROUCH := &"crouch"
const MAP := &"map"
const VIEW := &"change_view"
const TAKE := &"take"
const HOLD := &"hold"
const SATCHEL := &"satchel"
const THROW := &"throw"

## Where an action is used. Two actions can share a key if they are never used in the same place.
enum Place { AT_SEA = 1, ASHORE = 2, EVERYWHERE = 3 }

## The usual key of each action. Mouse buttons are negative: -1 is the left one. In the order of the Controls page.
const KEYS := {
	FORWARD: KEY_W, BACK: KEY_S, LEFT: KEY_A, RIGHT: KEY_D,
	RUN: KEY_SHIFT, JUMP: KEY_SPACE, CROUCH: KEY_CTRL,
	INTERACT: KEY_E, TAKE: KEY_F, THROW: -MOUSE_BUTTON_LEFT, CAST: -MOUSE_BUTTON_LEFT,
	HOLD: KEY_TAB, SATCHEL: KEY_I, MAP: KEY_M, VIEW: KEY_V,
}
## A second key that works too, as long as the player does not use it for something else.
const MORE_KEYS := { FORWARD: KEY_UP, BACK: KEY_DOWN, LEFT: KEY_LEFT, RIGHT: KEY_RIGHT, CROUCH: KEY_C, CAST: KEY_SPACE }
const PLACES := {
	RUN: Place.ASHORE, JUMP: Place.ASHORE, CROUCH: Place.ASHORE, TAKE: Place.ASHORE, THROW: Place.ASHORE,
	SATCHEL: Place.ASHORE, VIEW: Place.ASHORE, CAST: Place.AT_SEA,
}
## The mouse is busy on the pages that these open.
const ONLY_KEYS: Array[StringName] = [HOLD, SATCHEL, MAP]

const SECTION := "controls"
const MOUSE_SPEEDS := Vector2(0.2, 3.0)

## Where the choices are kept, together with the other settings.
static var path := "user://settings.cfg"
## How much faster than usual the mouse turns the view.
static var mouse_speed := 1.0
static var is_y_inverted := false
## Whether one press crouches and another gets up, instead of holding the key.
static var is_crouch_switched := false
static var _keys := {}


static func ensure() -> void:
	if _keys.is_empty():
		load_choices()


static func load_choices() -> void:
	var config := ConfigFile.new()
	config.load(path)  # Fails harmlessly on first launch.
	mouse_speed = clampf(float(config.get_value(SECTION, "mouse_speed", 1.0)), MOUSE_SPEEDS.x, MOUSE_SPEEDS.y)
	is_y_inverted = bool(config.get_value(SECTION, "invert_y", false))
	is_crouch_switched = bool(config.get_value(SECTION, "switch_crouch", false))
	_keys = KEYS.duplicate()
	for action: StringName in KEYS:
		_keys[action] = int(config.get_value(SECTION, "key_" + action, KEYS[action]))
	_apply()


static func save() -> void:
	var config := ConfigFile.new()
	config.load(path)  # Keep whatever other settings tabs have stored.
	config.set_value(SECTION, "mouse_speed", mouse_speed)
	config.set_value(SECTION, "invert_y", is_y_inverted)
	config.set_value(SECTION, "switch_crouch", is_crouch_switched)
	for action: StringName in KEYS:
		# Only what the player changed, so that the usual keys can still be changed later. Null removes the entry.
		config.set_value(SECTION, "key_" + action, _keys[action] if _keys[action] != KEYS[action] else null)
	if config.save(path) != OK:
		push_warning("Could not save settings to %s" % path)


static func reset() -> void:
	mouse_speed = 1.0
	is_y_inverted = false
	is_crouch_switched = false
	_keys = KEYS.duplicate()
	_apply()


## The key or mouse button of an event, as in KEYS, or 0 if it cannot be used for an action.
static func key_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		return -event.button_index
	return 0


## Gives an action another key. If that is taken, the two keys change places everywhere, so that every
## action keeps a key of its own. Returns false, and changes nothing, if a page would end up on the mouse.
static func choose(action: StringName, key: int) -> bool:
	var before: int = _keys[action]
	var chosen := _keys.duplicate()
	chosen[action] = key
	if _keys.keys().any(func(other: StringName) -> bool: return other != action and _keys[other] == key and _meet(action, other)):
		for other: StringName in _keys:
			if _keys[other] == key:
				chosen[other] = before
			elif _keys[other] == before:
				chosen[other] = key
	if ONLY_KEYS.any(func(page: StringName) -> bool: return chosen[page] < 0):
		return false
	_keys = chosen
	_apply()
	return true


static func _meet(a: StringName, b: StringName) -> bool:
	return PLACES.get(a, Place.EVERYWHERE) & PLACES.get(b, Place.EVERYWHERE) != 0


## Every key of an action, the player's own first.
static func keys_of(action: StringName) -> Array[int]:
	ensure()
	var keys: Array[int] = [_keys[action]]
	var more: int = MORE_KEYS.get(action, 0)
	if more and not _keys.keys().any(func(other: StringName) -> bool: return _keys[other] == more and _meet(action, other)):
		keys.append(more)
	return keys


static func _apply() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action)
		for key in keys_of(action):
			if key < 0:
				var click := InputEventMouseButton.new()
				click.button_index = -key as MouseButton
				InputMap.action_add_event(action, click)
			else:
				var event := InputEventKey.new()
				event.physical_keycode = key as Key
				InputMap.action_add_event(action, event)


## Name of an action's key on the player's own keyboard layout.
static func key_name(action: StringName) -> String:
	return name_of(keys_of(action)[0])


static func name_of(key: int) -> String:
	if key < 0:
		return { MOUSE_BUTTON_LEFT: "Click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click" }.get(-key, "Mouse %d" % (-key - 4))
	# Tests without a window have no keyboard layout.
	var label := KEY_NONE if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_label_from_physical(key as Key)
	return OS.get_keycode_string(label if label != KEY_NONE else key as Key)
