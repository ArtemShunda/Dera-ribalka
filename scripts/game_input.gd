class_name GameInput
## Controls added after the first ones. They are created in code because an open editor
## overwrites project.godot, and the input map with it, when it holds an older copy.

const INTERACT := &"interact"
const JUMP := &"jump"
const RUN := &"run"
const MAP := &"map"
const VIEW := &"change_view"
const TAKE := &"take"
const HOLD := &"hold"
const SATCHEL := &"satchel"
## The left mouse button.
const THROW := &"throw"
const KEYS := { INTERACT: KEY_E, JUMP: KEY_SPACE, RUN: KEY_SHIFT, MAP: KEY_M, VIEW: KEY_V, TAKE: KEY_F, HOLD: KEY_TAB, SATCHEL: KEY_I }


static func ensure() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, event)
	if not InputMap.has_action(THROW):
		InputMap.add_action(THROW)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event(THROW, click)


## Name of an action's key on the player's own keyboard layout.
static func key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var label := DisplayServer.keyboard_get_label_from_physical(event.physical_keycode)
			return OS.get_keycode_string(label if label != KEY_NONE else event.physical_keycode)
	return "Click" if action == THROW else ""
