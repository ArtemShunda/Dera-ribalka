class_name Boat
extends CharacterBody3D
## Player boat. The body moves flat across the sea; the Hull child bobs and tilts on the waves.

## The boat ran into something. "strength" goes from 0 to 1, and "blow" is the push the boat
## got, seen from the boat. Not solid means that the thing gave way.
signal crashed(strength: float, point: Vector3, blow: Vector3, is_solid: bool)

## The boat has gone down.
signal has_sunk

## Slower touches than this are not a crash.
const SOFT_TOUCH := 1.1
const HARDEST_CRASH := 9.0
## Slower than this the boat counts as lying still, so that one can fish.
const STILL := 0.8

## How far one sees at night, in metres from the boat, with the weakest and the strongest lamp of the fleet.
const NIGHT_VIEW := Vector2(20.0, 60.0)
## How far those two lamps reach.
const LAMP_REACH := Vector2(4.0, 25.0)
## Everything of the boat this close to a lantern's glass is the lantern itself, and lets the light out.
const LANTERN_SIZE := 0.36

## How far a full load presses the hull down, in metres, and how much of the lean on the page of the
## hold is seen at sea.
const LOAD_DEPTH := 0.13
const LOAD_LEAN := 0.5
## Seconds from the last blow until the boat is gone, and how deep it goes in that time.
const SINKING_TIME := 4.6
const SINKING_DEPTH := 2.6

## Which boat of the fleet this is.
@export var model: BoatModel
@export var reverse_speed := 3.0
## How quickly the boat slows when the throttle is released.
@export var drag := 1.8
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
## What lies on deck, and through it the hold.
var cargo: DeckCargo
## Moves the sails, ropes and whatever hangs on the boat.
var rigging: BoatRigging
## What crashes have done to the boat. HullTrouble shows it.
var damage: HullDamage
## Seconds since the boat began to sink, or -1.
var _sinking := -1.0
## The player has collapsed at the helm.
var _has_captain := true
## How the load presses the hull down and tilts it.
var _load_depth := 0.0
var _load_lean := 0.0
var _turn := 0.0
## How far the helm is over, from -1 to 1 for hard to port.
var _helm := 0.0
## Where the waves put the hull, before the jolts of a crash.
var _lift := 0.0
var _pitch := 0.0
var _roll := 0.0
## Being thrown back, spun and rocked by a crash. All of it dies down again.
var _shove := Vector3.ZERO
var _spin := 0.0
var _jolt := Vector2.ZERO
var _jolt_speed := Vector2.ZERO
var _calm_time := 0.0
## Hull points used to sample the waves.
var _half_length := 2.2
var _half_width := 1.0

@onready var _hull: Node3D = $Hull
@onready var _crew: Crew = $Hull/Crew
@onready var _rod: FishingRod = $Hull/FishingRod
@onready var _oars: Oars = $Hull/Oars
@onready var _sea: Sea = get_tree().get_first_node_in_group("sea")


func _ready() -> void:
	add_to_group("boat")
	if takes_chosen_model and Voyage.boat != null:
		model = Voyage.boat
	_fit_model()
	rigging = BoatRigging.new(self)
	rigging.lamp = $Hull/Lamp
	_hull.add_child(rigging)
	cargo = DeckCargo.new(self)
	_hull.add_child(cargo)
	damage = Voyage.damage_of(model)
	_hull.add_child(HullTrouble.new(self))
	_load_depth = cargo.hold.depth() * LOAD_DEPTH + damage.sinking()
	_load_lean = cargo.hold.lean() * LOAD_LEAN + damage.lean()
	if moored:
		for part: Node in [$Hull/FishingRod, $Audio, $Wake]:
			part.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		crashed.connect(_crew.stagger)
		_crew.rigging = rigging
		_crew.set_up(model, $Hull/FishingRod, _oars)
		Voyage.place_boat(self)


func _physics_process(delta: float) -> void:
	if not moored:
		_steer(delta)
	_float(delta)


## How far the hull reaches compared to the fishing cutter.
func reach() -> float:
	return size * model.hull_size.z / 5.4


## Height of the floor that the crew stands on.
func crew_floor() -> float:
	return model.crew_path[0].y


func is_sinking() -> bool:
	return _sinking >= 0.0


## Nobody steers any more.
func lose_captain() -> void:
	_has_captain = false
	_rod.bring_in()
	_crew.has_fallen = true


func helm() -> float:
	return _helm


func light_level() -> int:
	return clampi(Voyage.light_levels.get(model.title, 0), 0, model.light_reach.size() - 1)


## Upgrades the lamp, or puts an older one back.
func set_light_level(level: int) -> void:
	Voyage.light_levels[model.title] = level
	_fit_lamp()


## Beyond this everything is black at night. A better lamp shows more of the sea.
func night_view() -> float:
	var reach_now := clampf(model.light_reach[light_level()], LAMP_REACH.x, LAMP_REACH.y)
	return remap(reach_now, LAMP_REACH.x, LAMP_REACH.y, NIGHT_VIEW.x, NIGHT_VIEW.y) * size


func _fit_lamp() -> void:
	($Hull/Lamp as Lamp).set_reach(model.light_reach[light_level()] * size, model.light_energy)
	var has_stern_lamp := model.stern_lamp != Vector3.ZERO
	($Hull/SternLamp as Lamp).set_reach(model.light_reach[light_level()] * size * 0.7, model.light_energy * 0.5 if has_stern_lamp else 0.0)


## The boat's own cabin, mast and hull throw shadows in its lamplight. An invisible copy of the mesh
## does that, without the lanterns, which would shut the light in.
func _block_lamplight() -> void:
	$Hull/Mesh.layers = Lamp.NO_SHADOW_LAYER
	var corners: PackedVector3Array = model.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var kept := PackedVector3Array()
	for i in range(0, corners.size(), 3):
		var is_lantern := false
		for lantern: Vector3 in [model.lamp, model.stern_lamp]:
			var furthest := 0.0
			for c in 3:
				furthest = maxf(furthest, corners[i + c].distance_to(lantern))
			is_lantern = is_lantern or furthest < LANTERN_SIZE
		if not is_lantern:
			kept.append_array([corners[i], corners[i + 1], corners[i + 2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = kept
	var copy := ArrayMesh.new()
	copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var blocker := MeshInstance3D.new()
	blocker.mesh = copy
	blocker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_hull.add_child(blocker)


## Physics bodies must not be scaled, so the parts are.
func _fit_model() -> void:
	$Hull/Mesh.mesh = model.mesh
	$Hull/Lamp.position = model.lamp
	$Hull/SternLamp.position = model.stern_lamp
	_block_lamplight()
	_fit_lamp()
	$Hull/FishingRod.position = model.rod
	$Wake.stern_offset = model.stern
	$Wake.start_width = model.hull_size.x * 0.32
	if model.oar:
		_oars.set_up(model.oar, model.oarlock, moored)
		# Rowing stirs up less foam than a propeller.
		$Wake.start_width *= 0.7
		$Wake.spread *= 0.55
		$Wake.full_speed *= 1.5
	_hull.scale = Vector3.ONE * size
	_half_length = model.hull_size.z * 0.41 * size
	_half_width = model.hull_size.x * 0.455 * size
	var shape := BoxShape3D.new()
	shape.size = model.hull_size * size
	$CollisionShape3D.shape = shape
	$CollisionShape3D.position = Vector3(0, 0.4, model.hull_middle) * size


func _steer(delta: float) -> void:
	var throttle := Input.get_axis("move_back", "move_forward")
	var rudder := Input.get_axis("turn_right", "turn_left")
	if is_sinking() or not _has_captain:
		throttle = 0.0
		rudder = 0.0
	if _rod.state != FishingRod.State.IDLE:
		# Whoever fishes does not steer. The boat sets off as soon as the line is in.
		if not is_zero_approx(throttle):
			_rod.bring_in()
		throttle = 0.0
		rudder = 0.0
	_rod.is_boat_still = is_zero_approx(throttle) and absf(speed) < STILL
	var target := throttle * (model.max_speed if throttle > 0.0 else reverse_speed) * _oars.push() * damage.pace()
	speed = move_toward(speed, target, (drag if is_zero_approx(throttle) else model.acceleration) * delta)

	# The rudder only bites when water flows past it, and works backwards in reverse.
	_helm = move_toward(_helm, rudder, 3.0 * delta)
	_oars.row(delta, throttle, rudder, absf(speed) > 0.3)
	var bite := clampf(speed / (model.max_speed * 0.4), -1.0, 1.0)
	_turn = lerpf(_turn, rudder * bite, 1.0 - exp(-3.0 * delta))
	rotate_y(_turn * model.turn_speed * delta)

	_crew.act(delta, throttle, rudder)
	_shove *= exp(-2.6 * delta)
	_spin *= exp(-3.0 * delta)
	_calm_time -= delta
	rotate_y(_spin * delta)
	velocity = -global_basis.z * speed + _shove
	var before := velocity
	var speed_before := speed
	move_and_slide()
	# After hitting something, keep only the speed that is left.
	if get_slide_collision_count() > 0:
		var left := get_real_velocity().dot(-global_basis.z)
		speed = clampf(left, minf(speed, 0.0), maxf(speed, 0.0))
		_feel_collisions(before, speed_before)


func _feel_collisions(before: Vector3, speed_before: float) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var normal := (hit.get_normal() * Vector3(1, 0, 1)).normalized()
		var closing := -before.dot(normal)
		var thing := hit.get_collider() as FloatingThing
		if thing and closing > 0.0:
			# Light things give way, and heavy boats hardly notice them.
			var loss := clampf(thing.weight / _heaviness(), 0.0, 0.9)
			speed = speed_before * (1.0 - loss * closing / maxf(before.length(), 0.1))
			# It slips off to the side it was on, instead of being carried along by the bow.
			var offset := (thing.global_position - global_position).dot(global_basis.x)
			var aside := global_basis.x * (1.0 if offset >= 0.0 else -1.0)
			thing.push((aside * 0.6 - normal * 0.8) * closing)
			_crash(closing * loss, closing, normal, hit.get_position(), false)
		elif closing > SOFT_TOUCH:
			_crash(closing, closing, normal, hit.get_position(), true)


## "force" throws the boat about, "closing" is how fast the two met.
func _crash(force: float, closing: float, normal: Vector3, point: Vector3, is_solid: bool) -> void:
	if closing < SOFT_TOUCH or _calm_time > 0.0:
		return
	_calm_time = 0.35
	var strength := clampf(closing / HARDEST_CRASH, 0.0, 1.0)
	force /= sqrt(_heaviness())
	if is_solid:
		_shove = normal * force * 0.5
	_spin += clampf((point - global_position).cross(normal).y * force * 0.09, -1.4, 1.4)
	# The hull tips towards what it hit, then rocks back.
	var blow := global_basis.inverse() * normal * force
	_jolt_speed += Vector2(-blow.z, blow.x) * 0.24
	if is_solid and not is_sinking():
		damage.hit(strength, _hull.global_transform.affine_inverse() * point, global_basis.inverse() * -normal)
		if damage.is_sunk():
			_sinking = 0.0
	crashed.emit(strength, point, blow, is_solid)


## Weight compared to the fishing cutter.
func _heaviness() -> float:
	return model.hull_size.x * model.hull_size.z / 11.9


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
	var pitch := atan2(bow - stern, _half_length * 2.0) + 0.05 * speed / model.max_speed + 0.03 * _oars.beat()
	var roll := atan2(starboard - port, _half_width * 2.0) + _turn * turn_lean

	# Storm waves are quick: a sluggish hull would dive through them.
	var weight := 1.0 - exp(-float_response * (1.0 + 1.4 * _sea.chop) * delta)
	_lift = lerpf(_lift, height, weight)
	_pitch = lerp_angle(_pitch, pitch, weight)
	_roll = lerp_angle(_roll, roll, weight)
	_jolt_speed += (-_jolt * 45.0 - _jolt_speed * 4.5) * delta
	_jolt = (_jolt + _jolt_speed * delta).limit_length(0.45)
	_load_depth = lerpf(_load_depth, cargo.hold.depth() * LOAD_DEPTH + damage.sinking(), 1.0 - exp(-1.5 * delta))
	_load_lean = lerpf(_load_lean, cargo.hold.lean() * LOAD_LEAN + damage.lean(), 1.0 - exp(-1.5 * delta))
	_hull.position.y = _lift - _load_depth * size
	_hull.rotation.x = _pitch + _jolt.x
	_hull.rotation.z = _roll + _jolt.y - _load_lean
	if is_sinking():
		_go_down(delta)


## Slowly at first, over the stern and to the side that was hit.
func _go_down(delta: float) -> void:
	var before := _sinking
	_sinking += delta
	var share := clampf(_sinking / SINKING_TIME, 0.0, 1.0)
	_hull.position.y -= SINKING_DEPTH * share * share * size
	_hull.rotation.x += 0.42 * smoothstep(0.1, 1.0, share)
	_hull.rotation.z -= (0.35 if damage.lean() >= 0.0 else -0.35) * smoothstep(0.0, 0.9, share)
	if before < SINKING_TIME * 0.62 and _sinking >= SINKING_TIME * 0.62:
		has_sunk.emit()
