class_name FollowCamera
extends Camera3D
## Orbits the boat with the mouse and follows it smoothly.
## The cursor is locked while playing. The Esc menu frees it, see pause_menu.gd.

@export var target: Node3D
@export var distance := 11.8
## Point above the target that the camera looks at.
@export var look_height := 1.2
@export var move_smoothing := 6.0
@export var capture_on_start := true

## How far a hard crash shakes the view, in radians.
@export var max_shake := 0.022

@export_group("Mouse")
## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.15
@export var invert_y := false
## How far down and up the camera can go, in degrees above the horizon.
@export var min_pitch := 8.0
@export var max_pitch := 65.0

@export_group("Auto center")
## Swing back behind the boat when it is moving and the mouse has been still for a while.
@export var auto_center := true
@export var center_delay := 3.0
@export var center_smoothing := 1.5
@export var center_min_speed := 1.0

var _yaw := 0.0
var _pitch := deg_to_rad(21.0)
var _idle_time := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0
var _shake_time := 0.0

@onready var _sea: Sea = get_tree().get_first_node_in_group("sea")


## Turns the camera at once. The angle is the heading it looks along.
func look_from(yaw: float) -> void:
	_yaw = yaw
	_place()


func _ready() -> void:
	_yaw = target.global_rotation.y
	_idle_time = center_delay
	_focus = target.global_position
	_place()
	if target is Boat:
		target.crashed.connect(_on_crashed)
	if capture_on_start:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and locked:
		turn(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed and not locked \
			and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# This click only locks the cursor; it should not cast as well.
		get_viewport().set_input_as_handled()


# Runs every drawn frame (not every physics tick) so mouse movement feels immediate.
func _process(delta: float) -> void:
	var target_transform := target.get_global_transform_interpolated()
	_idle_time += delta
	if auto_center and _idle_time >= center_delay and _target_speed() >= center_min_speed:
		var behind := target_transform.basis.get_euler().y
		_yaw = lerp_angle(_yaw, behind, 1.0 - exp(-center_smoothing * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.9)
	_shake_time += delta
	_focus = _focus.lerp(target_transform.origin, 1.0 - exp(-move_smoothing * delta))
	_place()


## Turns the camera by a mouse movement in pixels.
func turn(pixels: Vector2) -> void:
	var angle := pixels * deg_to_rad(sensitivity) * GameInput.mouse_speed
	_yaw = wrapf(_yaw - angle.x, -PI, PI)
	_pitch += -angle.y if invert_y != GameInput.is_y_inverted else angle.y
	_pitch = clampf(_pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	_idle_time = 0.0


func _target_speed() -> float:
	var body := target as CharacterBody3D
	return body.velocity.length() if body else 0.0


func _place() -> void:
	var look_at_point := _focus + Vector3.UP * look_height
	var wanted := look_at_point + Basis.from_euler(Vector3(-_pitch, _yaw, 0.0)) * Vector3(0.0, 0.0, distance)
	global_position = _keep_out_of_hills(look_at_point, wanted)
	# Storm waves reach higher than the lowest view.
	if _sea:
		global_position.y = maxf(global_position.y, _sea.get_drawn_height(global_position) + 0.8)
	look_at(look_at_point)
	if _shake > 0.0:
		var amount := _shake * _shake * max_shake
		rotate_object_local(Vector3.RIGHT, sin(_shake_time * 47.0) * amount)
		rotate_object_local(Vector3.BACK, sin(_shake_time * 39.0 + 1.0) * amount)


func _on_crashed(strength: float, _point: Vector3, _blow: Vector3, is_solid: bool) -> void:
	_shake = maxf(_shake, strength * (1.0 if is_solid else 0.35))


## Moves closer to the boat when an island is in the way.
func _keep_out_of_hills(from: Vector3, to: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(from, to, SeaIsland.CAMERA_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return to
	return from + (hit.position - from) * 0.88
