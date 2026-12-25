class_name Boat
extends CharacterBody3D
## Player boat. The body moves flat across the sea; the Hull child bobs and tilts on the waves.

## Which boat of the fleet this is.
@export var model: BoatModel
@export var max_speed := 9.0
@export var reverse_speed := 3.0
@export var acceleration := 3.0
## How quickly the boat slows when the throttle is released.
@export var drag := 1.8
@export var turn_speed := 1.1
## How far the hull leans into a turn, in radians.
@export var turn_lean := 0.12
## How quickly the hull settles onto the water. Lower feels heavier.
@export var float_response := 5.0

## Tied up at a jetty: it only floats, and ignores the controls.
@export var moored := false
## Becomes the boat the player chose to sail.
@export var takes_chosen_model := true
## Size compared to the boat at sea.
@export var size := 1.0

var speed := 0.0
var _turn := 0.0
## Hull points used to sample the waves.
var _half_length := 2.2
var _half_width := 1.0

@onready var _hull: Node3D = $Hull
@onready var _sea: Sea = get_tree().get_first_node_in_group("sea")


func _ready() -> void:
	add_to_group("boat")
	if takes_chosen_model and Voyage.boat != null:
		model = Voyage.boat
	_fit_model()
	if moored:
		for part: Node in [$Hull/FishingRod, $Audio, $Wake]:
			part.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		Voyage.place_boat(self)


func _physics_process(delta: float) -> void:
	if not moored:
		_steer(delta)
	_float(delta)


## How far the hull reaches compared to the fishing cutter.
func reach() -> float:
	return size * model.hull_size.z / 5.4


## Physics bodies must not be scaled, so the parts are.
func _fit_model() -> void:
	$Hull/Mesh.mesh = model.mesh
	$Hull/Lamp.position = model.lamp
	$Hull/FishingRod.position = model.rod
	$Wake.stern_offset = model.stern
	$Wake.start_width = model.hull_size.x * 0.32
	_hull.scale = Vector3.ONE * size
	_half_length = model.hull_size.z * 0.41 * size
	_half_width = model.hull_size.x * 0.455 * size
	var shape := BoxShape3D.new()
	shape.size = model.hull_size * size
	$CollisionShape3D.shape = shape
	$CollisionShape3D.position = Vector3(0, 0.4, model.hull_middle) * size


func _steer(delta: float) -> void:
	var throttle := Input.get_axis("move_back", "move_forward")
	var target := throttle * (max_speed if throttle > 0.0 else reverse_speed)
	speed = move_toward(speed, target, (drag if is_zero_approx(throttle) else acceleration) * delta)

	# The rudder only bites when water flows past it, and works backwards in reverse.
	var rudder := Input.get_axis("turn_right", "turn_left")
	var bite := clampf(speed / (max_speed * 0.4), -1.0, 1.0)
	_turn = lerpf(_turn, rudder * bite, 1.0 - exp(-3.0 * delta))
	rotate_y(_turn * turn_speed * delta)

	velocity = -global_basis.z * speed
	move_and_slide()
	# After hitting something, keep only the speed that is left.
	if get_slide_collision_count() > 0:
		var left := get_real_velocity().dot(-global_basis.z)
		speed = clampf(left, minf(speed, 0.0), maxf(speed, 0.0))


func _float(delta: float) -> void:
	if _sea == null:
		return
	var forward := -global_basis.z
	var right := global_basis.x
	var bow := _sea.get_height(global_position + forward * _half_length)
	var stern := _sea.get_height(global_position - forward * _half_length)
	var starboard := _sea.get_height(global_position + right * _half_width)
	var port := _sea.get_height(global_position - right * _half_width)

	var height := (bow + stern + starboard + port) / 4.0 - global_position.y
	var pitch := atan2(bow - stern, _half_length * 2.0) + 0.05 * speed / max_speed
	var roll := atan2(starboard - port, _half_width * 2.0) + _turn * turn_lean

	var weight := 1.0 - exp(-float_response * delta)
	_hull.position.y = lerpf(_hull.position.y, height, weight)
	_hull.rotation.x = lerp_angle(_hull.rotation.x, pitch, weight)
	_hull.rotation.z = lerp_angle(_hull.rotation.z, roll, weight)
