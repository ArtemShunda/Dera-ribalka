class_name Hens
extends Node3D
## A few hens around their coop. They scratch and peck, run from the player, and go in when it
## gets dark or rains.

const CALLS: Array[AudioStream] = [preload("res://assets/audio/hen_1.ogg"), preload("res://assets/audio/hen_2.ogg"), preload("res://assets/audio/hen_3.ogg")]
const AWAKE := Vector2(5.8, 19.8)
const FLEEING_DISTANCE := 2.0
## Two hens never come closer to each other than this, from middle to middle.
const ROOM := 0.6
## The hips, and the point around which the body tips.
const HIP := Vector3(0.036, 0.15, 0.012)
const ANKLE := 0.012
## They are not drawn from further away than this.
const SIGHT := 90.0

## One hen: its nodes and what it is up to.
class Hen:
	var node := Node3D.new()
	## Everything but the legs. It tips forward when the hen pecks.
	var trunk := Node3D.new()
	var head := MeshInstance3D.new()
	var legs: Array[Animals.Leg] = []
	var open_eyes: ArrayMesh
	var shut_eyes: ArrayMesh
	## Strides so far, how long they are, and how much it is walking (0 to 1).
	var strides := 0.0
	var stride := 0.24
	var going := 0.0
	var goal := Vector2.ZERO
	var wait := 0.0
	var time := randf() * 9.0
	var is_running := false
	## The side on which it walks around others, and for how long something has been in its way.
	var side := 1.0
	var held_up := 0.0
	var is_inside := false

var _hens: Array[Hen] = []
## Free spots around the coop, relative to it, and the height of the ground there.
var _spots := PackedVector2Array()
## The outline of those spots.
var _yard := PackedVector2Array()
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
	_yard = Geometry2D.convex_hull(spots)
	var hatch := at * Vector3(-0.17, 0, 1.25)
	_hatch = Vector2(hatch.x, hatch.z)
	for i in count:
		var hen := Hen.new()
		var body := MeshInstance3D.new()
		body.mesh = Animals.hen_body(i)
		body.visibility_range_end = SIGHT
		hen.open_eyes = Animals.hen_head(i)
		hen.shut_eyes = Animals.hen_head(i, true)
		hen.head.mesh = hen.open_eyes
		hen.head.position = Vector3(0, 0.25, -0.1)
		hen.head.visibility_range_end = SIGHT
		hen.trunk.add_child(body)
		hen.trunk.add_child(hen.head)
		hen.node.add_child(hen.trunk)
		var parts := Animals.hen_leg(i)
		for s: float in [-1.0, 1.0]:
			var leg := Animals.Leg.new(parts, Animals.HEN_LEG, -1.0, SIGHT)
			hen.node.add_child(leg)
			hen.legs.append(leg)
		_move(hen, 0.0, 0.0, 0.0)
		var free := _free_spots(hen)
		hen.goal = free[randi() % free.size()] if free else _hatch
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
			# One after the other.
			if hen.wait <= 0.0 and _has_room(hen, here, here):
				hen.is_inside = false
				hen.node.visible = true
				_wander(hen)
		return
	var threat := here - Vector2(_player.x, _player.z)
	if not is_out:
		hen.goal = _way_in(hen, here)
		hen.wait = 0.0
	elif threat.length() < FLEEING_DISTANCE and absf(_player.y - hen.node.position.y) < 2.0 and not hen.is_running:
		hen.is_running = true
		hen.wait = 0.0
		if not _call.playing:
			_cluck()
		# To wherever is furthest from the player, but each to a spot of its own.
		for spot in _free_spots(hen):
			if spot.distance_to(here + threat) < hen.goal.distance_to(here + threat):
				hen.goal = spot
	var pose := 0.0
	var walked := 0.0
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
			hen.held_up = 0.0
			hen.wait = randf_range(2.0, 7.0)
			if not is_out and hen.goal == _hatch:
				hen.is_inside = true
				hen.wait = randf_range(0.0, 6.0)
				hen.node.visible = false
		else:
			var move := _way_around(hen, here, way.normalized() * step)
			if move:
				walked = move.length()
				hen.node.rotation.y = lerp_angle(hen.node.rotation.y, atan2(-move.x, -move.y), 1.0 - exp(-9.0 * delta))
				_place(hen, here + move)
				pose = 0.12
			if move.is_equal_approx(way.normalized() * step):
				hen.held_up = 0.0
			else:
				hen.held_up += delta
				if hen.held_up > 2.5 and is_out:
					hen.held_up = 0.0
					_wander(hen)
	_move(hen, walked, pose, delta)


## Sets the hen's legs, body and head. "pose" is how far the head is down.
func _move(hen: Hen, walked: float, pose: float, delta: float) -> void:
	hen.stride = lerpf(hen.stride, 0.36 if hen.is_running else 0.24, 1.0 - exp(-8.0 * delta))
	hen.strides += walked / hen.stride
	hen.going = move_toward(hen.going, 1.0 if walked > 0.0 else 0.0, delta * 6.0)
	hen.head.rotation.x = lerpf(hen.head.rotation.x, -pose, 1.0 - exp(-22.0 * delta))
	var down := maxf(-hen.head.rotation.x, 0.0) / 1.75
	hen.trunk.rotation = Vector3(-0.42 * down, 0, sin(hen.strides * TAU) * 0.06 * hen.going)
	hen.trunk.position = HIP * Vector3(0, 1, 1) - hen.trunk.basis * (HIP * Vector3(0, 1, 1))
	# While the body moves on, the head stays where it is, and then catches up.
	var beat := fposmod(hen.strides * 2.0, 1.0)
	var lag := lerpf(-1.0, 1.0, beat / 0.7) if beat < 0.7 else lerpf(1.0, -1.0, smoothstep(0.7, 1.0, beat))
	hen.head.position = Vector3(0, 0.25 - 0.035 * down, -0.1 + 0.022 * lag * hen.going)
	hen.head.mesh = hen.shut_eyes if Animals.is_blinking(hen.time) else hen.open_eyes
	for i in 2:
		var side := i * 2.0 - 1.0
		var foot := Animals.step(hen.strides + 0.5 * i)
		var hip := Vector3(side * HIP.x, HIP.y, HIP.z)
		hen.legs[i].reach(hip, Vector3(hip.x, ANKLE + foot.y * 0.05 * hen.going, 0.005 - foot.x * hen.stride * 0.25 * hen.going), foot.y * 0.8 * hen.going)


func _wander(hen: Hen) -> void:
	var here := Vector2(hen.node.position.x, hen.node.position.z)
	var free := _free_spots(hen)
	if free.is_empty():
		hen.goal = here
		return
	hen.goal = free[randi() % free.size()]
	# Mostly only a few steps.
	for attempt in 4:
		var other := free[randi() % free.size()]
		if other.distance_to(here) < hen.goal.distance_to(here) and other.distance_to(here) > 0.3:
			hen.goal = other


## Where to go to get into the coop. The nearest goes first and the others keep the hatch clear,
## or they would stand in each other's way for good.
func _way_in(hen: Hen, here: Vector2) -> Vector2:
	var distance := here.distance_to(_hatch)
	var is_first := true
	for other in _hens:
		if other != hen and not other.is_inside:
			var place := Vector2(other.node.position.x, other.node.position.z)
			is_first = is_first and distance <= place.distance_to(_hatch)
	if is_first or distance > ROOM * 2.0:
		return _hatch
	if distance > ROOM * 1.5:
		return here
	var aside := here
	for spot in _spots:
		if spot.distance_to(_hatch) > ROOM * 1.5 and (aside == here or spot.distance_to(here) < aside.distance_to(here)):
			aside = spot
	return aside


## The spots where no other hen stands or is going.
func _free_spots(hen: Hen) -> PackedVector2Array:
	var free := PackedVector2Array()
	for spot in _spots:
		var is_free := true
		for other in _hens:
			if other != hen and not other.is_inside and other.goal.distance_to(spot) < ROOM:
				is_free = false
				break
		if is_free:
			free.append(spot)
	return free


## Whether a hen can step from "here" to "there" without getting too close to another.
func _has_room(hen: Hen, here: Vector2, there: Vector2) -> bool:
	for other in _hens:
		if other == hen or other.is_inside:
			continue
		var place := Vector2(other.node.position.x, other.node.position.z)
		var distance := place.distance_to(there)
		# Those who are too close already may still walk apart.
		if distance < ROOM and (here == there or distance < place.distance_to(here)):
			return false
	return true


## The step it can take instead of "step" if another hen is in the way, or zero to stand and wait.
func _way_around(hen: Hen, here: Vector2, step: Vector2) -> Vector2:
	if _has_room(hen, here, here + step):
		return step
	for turn in range(15, 106, 15):
		for side: float in [hen.side, -hen.side]:
			var other := step.rotated(deg_to_rad(turn) * side)
			if Geometry2D.is_point_in_polygon(here + other, _yard) and _has_room(hen, here, here + other):
				hen.side = side
				return other
	return Vector2.ZERO


func _place(hen: Hen, spot: Vector2) -> void:
	hen.node.position = Vector3(spot.x, _height.call(spot.x, spot.y), spot.y)
