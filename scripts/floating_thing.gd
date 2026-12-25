class_name FloatingThing
extends CharacterBody3D
## Something light that floats: it bobs on the waves and boats push it aside.

const DRAG := 0.55
## How far an anchored thing can be pushed.
const CHAIN := 3.5

## Boats further away than this are not worth moving for.
var awake_distance := 130.0
## How much a boat is slowed by hitting it: 0 is nothing, 1 is a wall.
var weight := 0.2
var is_anchored := false
## Half the distance over which it follows the slope of the waves.
var reach := 0.4
## Rough radius, for the water around it.
var size := 0.6

var _home := Vector3.ZERO
var _model := MeshInstance3D.new()
var _wobble := Vector2.ZERO
var _wobble_speed := Vector2.ZERO
var _spin := 0.0
var _is_awake := false
var _check_time := 0.0
var _sea: Sea


func set_up(mesh: Mesh, shape: Shape3D, enlarged := 1.0) -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_model.mesh = mesh
	_model.scale = Vector3.ONE * enlarged
	add_child(_model)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.scale = Vector3.ONE * enlarged
	add_child(node)


func _ready() -> void:
	add_to_group("floating")
	_home = global_position
	_check_time = randf()
	_sea = get_tree().get_first_node_in_group("sea")


## A boat ran into it. "blow" is the speed of the hit, in the direction of the hit.
func push(blow: Vector3) -> void:
	velocity += blow * lerpf(1.35, 0.9, weight)
	velocity.y = 0.0
	var local := global_basis.inverse() * blow
	_wobble_speed += Vector2(local.z, -local.x) * 0.45
	_spin += randf_range(-0.35, 0.35) * blow.length()


func _physics_process(delta: float) -> void:
	_check_time -= delta
	if _check_time <= 0.0:
		_check_time = 1.0
		_is_awake = _is_boat_near()
	if not _is_awake or _sea == null:
		return
	if is_anchored:
		var away := _home - global_position
		velocity += away * maxf(away.length() / CHAIN, 0.15) * 2.2 * delta
	velocity *= exp(-DRAG * delta * (2.0 if is_anchored else 1.0))
	if velocity.length_squared() > 0.0004:
		move_and_slide()
		global_position.y = 0.0
	_spin *= exp(-0.8 * delta)
	rotate_y(_spin * delta)

	# Rides the waves, and rocks after a hit.
	_wobble_speed += (-_wobble * 22.0 - _wobble_speed * 1.6) * delta
	_wobble += _wobble_speed * delta
	_wobble = _wobble.limit_length(0.9)
	var here := global_position
	var ahead := global_basis.z * reach
	var aside := global_basis.x * reach
	_model.position.y = _sea.get_height(here)
	_model.rotation.x = atan2(_sea.get_height(here - ahead) - _sea.get_height(here + ahead), reach * 2.0) + _wobble.x
	_model.rotation.z = atan2(_sea.get_height(here + aside) - _sea.get_height(here - aside), reach * 2.0) + _wobble.y


func _is_boat_near() -> bool:
	for boat: Node3D in get_tree().get_nodes_in_group("boat"):
		if boat.global_position.distance_to(global_position) < awake_distance:
			return true
	return false
