class_name ChoiceRow
extends Control
## One line of the appearance page: a label, and names or colours to choose from.
## Works with the mouse, and with left and right on the keyboard.

signal chosen(choice: int)

const LABEL_WIDTH := 220.0
const SWATCH := 26.0
const GAP := 9.0
const VALUE_WIDTH := 230.0
const FONT_SIZE := 27

var _label := ""
var _options := []
var _choice := 0


func _init(label: String, options: Array) -> void:
	_label = label
	_options = options
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(LABEL_WIDTH + 400.0, 45.0)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_choice(choice: int) -> void:
	_choice = choice
	queue_redraw()


func _draw() -> void:
	var middle := size.y * 0.5
	_write(_label, Vector2(0, middle), LABEL_WIDTH, HORIZONTAL_ALIGNMENT_LEFT, 1.0 if has_focus() else 0.8)
	if _options[0] is Color:
		for i in _options.size():
			var spot := _swatch(i)
			if i == _choice:
				draw_rect(spot.grow(5), Color(0, 0, 0, 0.35))
				draw_rect(spot.grow(4), Color.WHITE)
				draw_rect(spot.grow(1.5), Color(0.05, 0.08, 0.1))
			draw_rect(spot, _options[i])
		return
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(LABEL_WIDTH + (6.0 if side < 0.0 else VALUE_WIDTH - 6.0), middle)
		var arrow := PackedVector2Array([tip, tip + Vector2(-side * 11, -9), tip + Vector2(-side * 11, 9)])
		draw_colored_polygon(arrow, Color(1, 1, 1, 1.0 if has_focus() else 0.7))
	_write(_options[_choice], Vector2(LABEL_WIDTH + 24, middle), VALUE_WIDTH - 48, HORIZONTAL_ALIGNMENT_CENTER, 1.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if _options[0] is Color:
			for i in _options.size():
				if _swatch(i).grow(GAP * 0.5).has_point(click.position):
					_choose(i)
		elif click.position.x > LABEL_WIDTH and click.position.x < LABEL_WIDTH + VALUE_WIDTH:
			_choose(_choice + (1 if click.position.x > LABEL_WIDTH + VALUE_WIDTH * 0.5 else -1))
		accept_event()
	elif event.is_action_pressed("ui_left", true):
		_choose(_choice - 1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		_choose(_choice + 1)
		accept_event()


func _choose(choice: int) -> void:
	show_choice(posmod(choice, _options.size()))
	chosen.emit(_choice)


func _swatch(index: int) -> Rect2:
	return Rect2(LABEL_WIDTH + 6 + index * (SWATCH + GAP), (size.y - SWATCH) * 0.5, SWATCH, SWATCH)


func _write(text: String, at: Vector2, width: float, alignment: HorizontalAlignment, strength: float) -> void:
	var font := get_theme_default_font()
	at.y += (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
	draw_string(font, at + Vector2(2, 2), text, alignment, width, FONT_SIZE, Color(0, 0, 0, 0.45 * strength))
	draw_string(font, at, text, alignment, width, FONT_SIZE, Color(1, 1, 1, strength))
