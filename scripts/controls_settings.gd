extends VBoxContainer
## Controls tab: the mouse, how to crouch, and a key for every action. Click a key and press another one.
## The choices themselves are in GameInput.

const TEXT_BUTTON := preload("res://scripts/text_button.gd")
const TITLES := {
	GameInput.FORWARD: "Forward", GameInput.BACK: "Back", GameInput.LEFT: "Left", GameInput.RIGHT: "Right",
	GameInput.RUN: "Run", GameInput.JUMP: "Jump", GameInput.CROUCH: "Crouch",
	GameInput.INTERACT: "Talk, enter, sail", GameInput.TAKE: "Pick up, put down", GameInput.THROW: "Throw", GameInput.CAST: "Cast the line",
	GameInput.HOLD: "Hold of the boat", GameInput.SATCHEL: "Satchel", GameInput.MAP: "Map", GameInput.VIEW: "Change the view",
}
const ROW_HEIGHT := 32.0
const INK := Color(0.23, 0.14, 0.09)

var _rows := VBoxContainer.new()
var _speed := HSlider.new()
var _percent := Label.new()
var _invert: Button
var _crouch: Button
var _buttons := {}
## What the next key is for, or nothing.
var _waiting := &""
var _changed := false


func _ready() -> void:
	GameInput.ensure()
	add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_style(scroll.get_v_scroll_bar())
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(margin)
	_rows.add_theme_constant_override("separation", 2)
	margin.add_child(_rows)

	var row := _add_row("Mouse speed")
	_speed.min_value = GameInput.MOUSE_SPEEDS.x * 100.0
	_speed.max_value = GameInput.MOUSE_SPEEDS.y * 100.0
	_speed.step = 5.0
	_speed.custom_minimum_size.x = 130.0
	_speed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The wheel moves the page, not the slider that happens to be under the mouse.
	_speed.scrollable = false
	_speed.mouse_filter = Control.MOUSE_FILTER_PASS
	_speed.value_changed.connect(func(value: float) -> void:
		GameInput.mouse_speed = value / 100.0
		_changed = true
		_refresh())
	_percent.custom_minimum_size.x = 56.0
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_speed)
	row.add_child(_percent)
	_invert = _add_button("Up and down", func() -> void:
		GameInput.is_y_inverted = not GameInput.is_y_inverted
		_changed = true)
	_crouch = _add_button("To crouch", func() -> void:
		GameInput.is_crouch_switched = not GameInput.is_crouch_switched
		_changed = true)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12.0
	_rows.add_child(gap)
	for action: StringName in GameInput.KEYS:
		_buttons[action] = _add_button(TITLES[action], func() -> void: _waiting = action)

	var reset := _make_button()
	reset.text = "Reset"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.add_theme_font_size_override("font_size", 24)
	reset.pressed.connect(func() -> void:
		GameInput.reset()
		_changed = true
		_refresh())
	add_child(reset)
	visibility_changed.connect(_on_visibility_changed)
	_refresh()


func _exit_tree() -> void:
	_save()


# Before the menu hears of it, so that Esc only ends the waiting.
func _input(event: InputEvent) -> void:
	if _waiting.is_empty() or not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var action := _waiting
	if event.is_action_pressed("ui_cancel"):
		_waiting = &""
		_refresh()
		return
	var key := GameInput.key_of(event)
	if key == 0:
		return
	_waiting = &""
	var is_done := GameInput.choose(action, key)
	_changed = _changed or is_done
	_refresh()
	if not is_done:
		_buttons[action].text = "Not on the mouse"


func _refresh() -> void:
	_speed.set_value_no_signal(GameInput.mouse_speed * 100.0)
	_percent.text = "%d%%" % roundi(GameInput.mouse_speed * 100.0)
	_invert.text = "Inverted" if GameInput.is_y_inverted else "Normal"
	_crouch.text = "Press once" if GameInput.is_crouch_switched else "Hold the key"
	for action: StringName in _buttons:
		_buttons[action].text = "Press a key" if action == _waiting else "  /  ".join(GameInput.keys_of(action).map(GameInput.name_of))


func _add_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_rows.add_child(row)
	return row


## A row with something to click on the right.
func _add_button(title: String, action: Callable) -> Button:
	var button := _make_button()
	button.pressed.connect(func() -> void:
		action.call()
		_refresh())
	_add_row(title).add_child(button)
	return button


func _make_button() -> Button:
	var button := Button.new()
	button.set_script(TEXT_BUTTON)
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	return button


## A thin line of ink instead of the usual grey bar.
func _style(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 6.0
	for part: Array in [["scroll", 0.18], ["scroll_focus", 0.18], ["grabber", 0.6], ["grabber_highlight", 0.8], ["grabber_pressed", 0.9]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(INK, part[1])
		box.content_margin_left = 3.0
		box.content_margin_right = 3.0
		bar.add_theme_stylebox_override(part[0], box)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_waiting = &""
		_save()
	_refresh()


func _save() -> void:
	if _changed:
		GameInput.save()
		_changed = false
