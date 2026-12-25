class_name AppearancePage
extends Control
## The page of the Esc menu where players change their clothes, hair and colours.
## Drag the figure to turn it.

const FIGURE_SIZE := Vector2i(460, 640)
## Seconds between two movements of the figure.
const SHOW_OFF := 5.0

var _look: PlayerLook
var _rows := {}
var _body := FolkBody.dressed(PlayerLook.mine())
var _turn := 0.35
var _time := 0.0


func _ready() -> void:
	_look = PlayerLook.mine()
	var list := VBoxContainer.new()
	# Anchored, because the page has no size yet while it is hidden.
	list.anchor_top = 0.5
	list.offset_left = 76
	list.offset_top = -316
	list.add_theme_constant_override("separation", 4)
	add_child(list)
	for part: String in PlayerLook.PARTS:
		var row := ChoiceRow.new(PlayerLook.PARTS[part][0], PlayerLook.options(part))
		row.chosen.connect(_on_chosen.bind(part))
		list.add_child(row)
		_rows[part] = row
	var space := Control.new()
	space.custom_minimum_size.y = 12
	list.add_child(space)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 44)
	list.add_child(buttons)
	_add_button(buttons, "Surprise me", _look.shuffle)
	_add_button(buttons, "Reset", _look.reset)
	_add_figure()
	_update_rows()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_body.rotation.y = lerp_angle(_body.rotation.y, PI + _turn, 1.0 - exp(-10.0 * delta))
	var part := fmod(_time, SHOW_OFF) / SHOW_OFF
	var gesture := int(_time / SHOW_OFF) % BodyPose.GESTURES
	var amount := smoothstep(0.3, 0.42, part) * (1.0 - smoothstep(0.82, 0.95, part))
	_body.apply(BodyPose.mix(BodyPose.stand(_time), BodyPose.gesture(gesture, _time), amount))


func _add_figure() -> void:
	var frame := SubViewportContainer.new()
	frame.gui_input.connect(_on_figure_input)
	frame.mouse_default_cursor_shape = Control.CURSOR_DRAG
	add_child(frame)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = 70
	frame.offset_right = 70 + FIGURE_SIZE.x
	frame.offset_top = -FIGURE_SIZE.y * 0.5
	frame.offset_bottom = FIGURE_SIZE.y * 0.5
	var view := SubViewport.new()
	view.size = FIGURE_SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	frame.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 24.0
	var world := Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color(0, 0, 0, 0)
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color(0.66, 0.74, 0.82)
	world.ambient_light_energy = 0.75
	camera.environment = world
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.15, 5.0), Vector3(0, 0.96, 0))
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.76)
	sun.light_energy = 1.1
	view.add_child(sun)
	sun.rotation = Vector3(-0.7, 0.75, 0)
	view.add_child(_body)
	_body.rotation.y = PI + _turn


func _on_figure_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn += motion.relative.x * 0.012


func _on_chosen(choice: int, part: String) -> void:
	_look.choose(part, choice)
	_dress()


func _dress() -> void:
	_look.save()
	_update_rows()
	get_tree().call_group("my_body", "wear", _look)
	_body.wear(_look)


func _update_rows() -> void:
	for part: String in _rows:
		_rows[part].show_choice(_look.choices[part])


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button := TextButton.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 32)
	button.add_theme_constant_override("shadow_offset_x", 2)
	button.add_theme_constant_override("shadow_offset_y", 2)
	button.pressed.connect(func() -> void:
		action.call()
		_dress())
	parent.add_child(button)
