class_name Hens
extends Node3D
## A few hens around their coop. They scratch and peck, run from the player, and go in when it
## gets dark or rains.

const CALLS: Array[AudioStream] = [preload("res://assets/audio/hen_1.ogg"), preload("res://assets/audio/hen_2.ogg"), preload("res://assets/audio/hen_3.ogg")]
const AWAKE := Vector2(5.8, 19.8)
const FLEEING_DISTANCE := 2.0
## They are not drawn from further away than this.
const SIGHT := 90.0

## One hen: its nodes and what it is up to.
class Hen:
	var node := Node3D.new()
	var head := MeshInstance3D.new()
	var goal := Vector2.ZERO
	var wait := 0.0
	var walked := 0.0
	var time := randf() * 9.0
	var is_running := false
	var is_inside := false

var _hens: Array[Hen] = []
## Free spots around the coop, relative to it, and the height of the ground there.
var _spots := PackedVector2Array()
var _height: Callable
var _hatch := Vector2.ZERO
var _call := AudioStreamPlayer3D.new()
var _next_call := randf_range(4.0, 12.0)
var _player := Vector3(0, -1000, 0)


## "height" tells the ground at a world position, "spots" are where they may go, in the world.
func _init(at: Transform3D, spots: PackedVector2Array, height: Callable, count := 4) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_height = height
	_spots = spots
	var hatch := at * Vector3(-0.17, 0, 1.25)
	_hatch = Vector2(hatch.x, hatch.z)
	for i in count:
		var hen := Hen.new()
		var body := MeshInstance3D.new()
		body.mesh = Animals.hen_body(i)
		body.visibility_range_end = SIGHT
		hen.head.mesh = Animals.hen_head(i)
		hen.head.position = Vector3(0, 0.25, -0.1)
		hen.head.visibility_range_end = SIGHT
		hen.node.add_child(body)
		hen.node.add_child(hen.head)
		hen.goal = _spots[randi() % _spots.size()]
		hen.is_inside = not _is_out()
		hen.node.visible = not hen.is_inside
		_place(hen, _hatch if hen.is_inside else hen.goal)
		add_child(hen.node)
		_hens.append(hen)
	_call.position = at.origin + Vector3.UP * 0.3
	_call.max_distance = 26.0
	_call.unit_size = 3.0
	_call.volume_db = -13.0
	add_child(_call)


func _ready() -> void:
	SoundGroups.assign(_call, SoundGroups.VILLAGE)


## Tells them where the player is.
func notice(player: Vector3) -> void:
	_player = player


func _is_out() -> bool:
	return Climate.hour > AWAKE.x and Climate.hour < AWAKE.y and Climate.rain < 0.25


func _process(delta: float) -> void:
	var is_out := _is_out()
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(_call.global_position) > SIGHT:
		return
	for hen in _hens:
		_live(hen, delta, is_out)
	_next_call -= delta
	if _next_call < 0.0:
		_next_call = randf_range(7.0, 24.0)
		if is_out:
			_cluck()


func _cluck() -> void:
	_call.stream = CALLS[randi() % CALLS.size()]
	_call.pitch_scale = randf_range(0.94, 1.1)
	_call.play()


func _live(hen: Hen, delta: float, is_out: bool) -> void:
	hen.time += delta
	var here := Vector2(hen.node.position.x, hen.node.position.z)
	if hen.is_inside:
		if is_out:
			hen.wait -= delta
			if hen.wait <= 0.0:
				hen.is_inside = false
				hen.node.visible = true
				_wander(hen)
		return
	var threat := here - Vector2(_player.x, _player.z)
	if not is_out:
		hen.goal = _hatch
		hen.wait = 0.0
	elif threat.length() < FLEEING_DISTANCE and absf(_player.y - hen.node.position.y) < 2.0 and not hen.is_running:
		hen.is_running = true
		hen.wait = 0.0
		if not _call.playing:
			_cluck()
		# To wherever is furthest from the player.
		for spot in _spots:
			if spot.distance_to(here + threat) < hen.goal.distance_to(here + threat):
				hen.goal = spot
	var pose := 0.0
	if hen.wait > 0.0:
		hen.wait -= delta
		# Peck, peck, look up.
		var beat := fmod(hen.time, 2.6)
		pose = pow(maxf(sin(beat * TAU * 1.25), 0.0), 0.6) * 1.75 if beat < 1.6 else -0.1 * sin(hen.time * 5.0)
		if hen.wait <= 0.0:
			_wander(hen)
	else:
		var way := hen.goal - here
		var speed := 2.6 if hen.is_running else (1.1 if not is_out else 0.42)
		var step := minf(speed * delta, way.length())
		if way.length() < 0.06:
			hen.is_running = false
			hen.wait = randf_range(2.0, 7.0)
			if not is_out:
				hen.is_inside = true
				hen.wait = randf_range(0.0, 6.0)
				hen.node.visible = false
		else:
			hen.walked += step
			hen.node.rotation.y = lerp_angle(hen.node.rotation.y, atan2(-way.x, -way.y), 1.0 - exp(-9.0 * delta))
			_place(hen, here + way.normalized() * step)
			pose = 0.12
	hen.node.rotation.z = sin(hen.walked * 26.0) * 0.07
	# The head jerks forward with every step.
	hen.head.position.z = -0.1 - 0.03 * absf(sin(hen.walked * 26.0))
	hen.head.rotation.x = lerpf(hen.head.rotation.x, -pose, 1.0 - exp(-22.0 * delta))


func _wander(hen: Hen) -> void:
	var here := Vector2(hen.node.position.x, hen.node.position.z)
	hen.goal = _spots[randi() % _spots.size()]
	# Mostly only a few steps.
	for attempt in 4:
		var other := _spots[randi() % _spots.size()]
		if other.distance_to(here) < hen.goal.distance_to(here) and other.distance_to(here) > 0.3:
			hen.goal = other


func _place(hen: Hen, spot: Vector2) -> void:
	hen.node.position = Vector3(spot.x, _height.call(spot.x, spot.y), spot.y)
