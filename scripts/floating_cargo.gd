class_name FloatingCargo
extends Node3D
## Something that went overboard. It bobs for a moment, sinks, and is lost for good. Only important
## things stay afloat, and the player gets them back by bringing the boat alongside.

const FLOATING_TIME := 3.0
## Important things drift this long, and then stay where they are, or they would never be found.
const DRIFTING_TIME := 20.0
const SINKING_TIME := 6.0
## How close the boat's side must come, in metres.
const REACH := 1.3
## Not right after it fell.
const SHORTEST_BATH := 3.0

var thing: Cargo
var _speed := Vector3.ZERO
var _spin := Vector3(randf_range(-2.5, 2.5), randf_range(-1, 1), randf_range(-2.5, 2.5))
var _drift := Vector3.ZERO
var _time := 0.0
var _is_afloat := false
var _sea: Sea


## "size" is that of the boat it fell from: everything is larger ashore.
func _init(what: Cargo, from: Vector3, speed: Vector3, size := 1.0) -> void:
	scale = Vector3.ONE * size
	thing = what
	position = from
	_speed = speed
	_drift = Vector3(speed.x, 0, speed.z).normalized() * 0.25


func _ready() -> void:
	add_to_group("floating_cargo")
	_sea = get_tree().get_first_node_in_group("sea")
	add_child(CargoModels.lying(thing))
	reset_physics_interpolation()
	if thing.is_important:
		Voyage.adrift[thing] = global_position


func _physics_process(delta: float) -> void:
	_time += delta
	var level := _sea.get_height(global_position)
	if not _is_afloat:
		_speed.y -= 9.8 * delta
		global_position += _speed * delta
		rotation += _spin * delta
		if global_position.y < level:
			_is_afloat = true
			_time = 0.0
		return
	var next := global_position + _drift * delta
	if not _sea.is_land(next) and _time < DRIFTING_TIME:
		global_position = next
	var sinking := 0.0 if thing.is_important else maxf(_time - FLOATING_TIME, 0.0)
	if thing.is_important:
		Voyage.adrift[thing] = global_position
	global_position.y = lerpf(global_position.y, level + 0.02 - sinking * 0.5, 1.0 - exp(-5.0 * delta))
	rotation = rotation.lerp(Vector3(0.12 * sin(_time * 1.3), rotation.y, 0.16 * sin(_time)), 1.0 - exp(-2.0 * delta))
	if sinking > SINKING_TIME:
		queue_free()
	elif thing.is_important and _time > SHORTEST_BATH:
		_look_for_boat()


func _look_for_boat() -> void:
	for node in get_tree().get_nodes_in_group("boat"):
		var boat := node as Boat
		if boat.moored:
			continue
		var half := boat.model.hull_size * 0.5
		var spot := boat.to_local(global_position) - Vector3(0, 0, boat.model.hull_middle)
		var gap := Vector2(maxf(absf(spot.x) - half.x, 0.0), maxf(absf(spot.z) - half.z, 0.0))
		if gap.length() < REACH:
			Voyage.adrift.erase(thing)
			boat.cargo.hold.add(thing)
			var hud := get_tree().get_first_node_in_group("hud") as Hud
			if hud:
				hud.tell("Back on board: " + thing.kind.to_lower())
			queue_free()
			return
