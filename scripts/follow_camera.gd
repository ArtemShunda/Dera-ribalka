extends Camera3D
## Smoothly follows behind a target.

@export var target: Node3D
@export var distance := 11.0
@export var height := 5.5
## Point above the target that the camera looks at.
@export var look_height := 1.2
@export var turn_smoothing := 2.0
@export var move_smoothing := 6.0

var _yaw := 0.0
var _focus := Vector3.ZERO


func _ready() -> void:
	_yaw = target.global_rotation.y
	_focus = target.global_position
	_place()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_yaw = lerp_angle(_yaw, target.global_rotation.y, 1.0 - exp(-turn_smoothing * delta))
	_focus = _focus.lerp(target.global_position, 1.0 - exp(-move_smoothing * delta))
	_place()


func _place() -> void:
	global_position = _focus + Vector3(0.0, height, distance).rotated(Vector3.UP, _yaw)
	look_at(_focus + Vector3.UP * look_height)
