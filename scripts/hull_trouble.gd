class_name HullTrouble
extends Node3D
## What one sees of a boat's damage: broken planks where it was hit, water in the bottom of an open boat, smoke from
## the engine and the pump that spits water over the side. A child of the hull, so it is as large as the boat.

const HOLE := Color(0.07, 0.05, 0.045)
const SPLINTER := Color(0.62, 0.47, 0.31)
const BILGE_WATER := Color(0.13, 0.25, 0.27)
## From this much damage on the engine smokes, and the pump runs.
const SMOKING := 0.45
const PUMPING := 0.2
## Seconds from one gush of the pump to the next, and how long each is.
const PUMP_REST := 8.5
const GUSH := 2.4

var _boat: Boat
var _damage: HullDamage
var _hull: TriangleMesh
var _broken := MeshInstance3D.new()
var _water := MeshInstance3D.new()
var _smoke: CPUParticles3D
var _gush: CPUParticles3D
var _gurgle := AudioStreamPlayer.new()
var _until_gush := 3.0


func _init(boat: Boat) -> void:
	_boat = boat
	_damage = Voyage.damage_of(boat.model)


func _ready() -> void:
	add_child(_broken)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	_damage.changed.connect(_show)
	_show()
	if _boat.moored:
		set_process(false)
		return
	if _boat.model.exhaust != Vector3.ZERO:
		_smoke = _puffs(Color(0.27, 0.26, 0.26), 0.17, 80, 2.0)
		_smoke.randomness = 0.6
		_smoke.lifetime_randomness = 0.5
		# Round and without light and shadow, like the smoke of the chimneys.
		var puff := SphereMesh.new()
		puff.radius = 0.5 * 0.17
		puff.height = 0.17
		puff.radial_segments = 7
		puff.rings = 3
		var soot := _smoke.mesh.surface_get_material(0) as StandardMaterial3D
		soot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		Climate.follow_daylight(soot)
		puff.material = soot
		_smoke.mesh = puff
		_smoke.scale_amount_min = 0.45
		_smoke.scale_amount_max = 1.4
		_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.position = _boat.model.exhaust
		_smoke.direction = Vector3(0, 1, 0.25)
		_smoke.spread = 24.0
		_smoke.gravity = Vector3(0.25, 0.5, 0.0)
		_smoke.initial_velocity_min = 0.5
		_smoke.initial_velocity_max = 1.5
		var swelling := Curve.new()
		swelling.max_value = 3.0
		swelling.add_point(Vector2(0, 0.5))
		swelling.add_point(Vector2(0.6, 2.4))
		swelling.add_point(Vector2(1, 0.0))
		_smoke.scale_amount_curve = swelling
	if not _boat.model.is_open:
		_gush = _puffs(Color(0.55, 0.68, 0.68), 0.035, 46, 0.75)
		var side := -signf(_boat.model.rod.x)
		var spot := _surface(Vector3(side * 3.0, 0.42, 0.9), Vector3(-side, 0, 0))
		_gush.position = spot.get("position", Vector3(side * _boat.model.hull_size.x * 0.5, 0.42, 0.9))
		_gush.direction = Vector3(side, 0.25, 0)
		_gush.spread = 7.0
		_gush.gravity = Vector3(0, -7.5, 0)
		_gush.initial_velocity_min = 1.5
		_gush.initial_velocity_max = 2.1
	_gurgle.stream = preload("res://assets/audio/bilge.ogg")
	_gurgle.volume_linear = 0.13
	SoundGroups.assign(_gurgle, SoundGroups.BOAT)
	add_child(_gurgle)


func _process(delta: float) -> void:
	var share := _damage.share()
	if _smoke:
		_smoke.emitting = share > SMOKING and not _boat.is_sinking()
	if _gush == null:
		return
	_until_gush -= delta
	if _until_gush < -GUSH or share < PUMPING:
		# The more water there is, the shorter the rests.
		_until_gush = PUMP_REST * lerpf(1.2, 0.35, share)
	var is_pumping := _until_gush < 0.0 and not _boat.is_sinking()
	if is_pumping and not _gush.emitting:
		_gurgle.pitch_scale = randf_range(0.9, 1.05)
		_gurgle.play()
	_gush.emitting = is_pumping


func _show() -> void:
	var is_whole := _damage.wounds.is_empty()
	_broken.visible = not is_whole
	_water.visible = _boat.model.is_open and _damage.share() > 0.0
	if not is_whole:
		var made := LowPoly.new(77)
		for wound in _damage.wounds:
			_break_planks(made, wound)
		_broken.mesh = made.build()
	if _water.visible:
		_water.mesh = _puddle(_boat.crew_floor() + 0.02 + 0.1 * _damage.share())


## The hull as it can be hit by a ray, made only for a boat that needs it.
func _surface(from: Vector3, way: Vector3) -> Dictionary:
	if _hull == null:
		_hull = _boat.model.mesh.generate_triangle_mesh()
	return _hull.intersect_ray(from, way)


## A ragged hole across the planks, with splinters around it and cracks along the grain. Every corner is laid on the
## hull by itself, so that nothing floats beside a curved bow.
func _break_planks(made: LowPoly, wound: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = wound.luck
	var way: Vector3 = wound.way
	var from: Vector3 = wound.place - way * 3.0
	var hit := {}
	# The box that bumps is higher and squarer than the hull.
	for height: float in [rng.randf_range(0.26, 0.46), 0.3, 0.2]:
		for goal: Vector3 in [wound.place + way, Vector3(0, 0, wound.place.z * 0.8), Vector3(0, 0, wound.place.z * 0.5)]:
			var start := Vector3(from.x, height, from.z)
			hit = _surface(start, (Vector3(goal.x, height, goal.z) - start).normalized())
			if hit:
				break
		if hit:
			break
	if hit.is_empty():
		return
	var out: Vector3 = hit.normal
	if out.dot(way) > 0.0:
		out = -out
	var along := Vector3.UP.cross(out).normalized()
	var up := out.cross(along).normalized()
	var middle: Vector3 = hit.position
	var size: float = wound.size
	var lay := func(x: float, y: float, off: float) -> Vector3:
		var spot := middle + along * x + up * y
		var under := _surface(spot + out * 0.25, -out)
		if under and (under.position as Vector3).distance_to(spot) < 0.2:
			spot = under.position
		return spot + out * off
	var rim := PackedVector3Array()
	var corners := 11
	for i in corners:
		var spoke := Vector2.from_angle(TAU * i / corners)
		# Long along the planks, and torn: every other corner reaches further.
		var reach := rng.randf_range(0.8, 1.15) if i % 2 else rng.randf_range(0.45, 0.7)
		rim.append(lay.call(spoke.x * 0.27 * size * reach, spoke.y * 0.115 * size * reach, 0.007))
	var centre: Vector3 = lay.call(0.0, 0.0, 0.007)
	for i in corners:
		made.triangle(centre, rim[i], rim[(i + 1) % corners], HOLE, out)
	for i in corners:
		if i % 2 == 0 and rng.randf() < 0.85:
			var tip := centre.lerp(rim[i], rng.randf_range(0.2, 0.55)) + out * rng.randf_range(0.02, 0.06)
			var wide := (rim[(i + 1) % corners] - rim[i]) * 0.5
			made.triangle(rim[i] - wide * 0.6, rim[i] + wide * 0.6, tip, SPLINTER * rng.randf_range(0.75, 1.1), out)
	for i in 4:
		var side := 1.0 if i % 2 else -1.0
		var y := rng.randf_range(-0.1, 0.1) * size
		var begin := side * 0.12 * size
		var end := side * rng.randf_range(0.34, 0.55) * size
		made.triangle(lay.call(begin, y - 0.012, 0.006), lay.call(begin, y + 0.012, 0.006), lay.call(end, y + rng.randf_range(-0.03, 0.03), 0.006), HOLE, out)


## Water in the bottom of an open boat, as wide as the boat is at that height.
func _puddle(height: float) -> Mesh:
	var made := LowPoly.new(78)
	made.shade_variation = 0.05
	var before := PackedVector3Array()
	var half := _boat.model.hull_size.z * 0.5
	for i in 25:
		var z := _boat.model.hull_middle + lerpf(-half, half, i / 24.0)
		var right := _surface(Vector3(0, height, z), Vector3.RIGHT)
		if right.is_empty() or right.position.x < 0.05:
			before = PackedVector3Array()
			continue
		var wide: float = right.position.x + 0.01
		var row := PackedVector3Array([Vector3(-wide, height, z), Vector3(0, height, z), Vector3(wide, height, z)])
		if before:
			for k in 2:
				made.quad(before[k], before[k + 1], row[k + 1], row[k], BILGE_WATER, Vector3.UP)
		before = row
	return made.build()


func _puffs(color: Color, size: float, amount: int, lifetime: float) -> CPUParticles3D:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	bit.material = material
	var puffs := CPUParticles3D.new()
	puffs.mesh = bit
	puffs.amount = amount
	puffs.lifetime = lifetime
	puffs.local_coords = false
	puffs.emitting = false
	puffs.angle_max = 180.0
	puffs.particle_flag_rotate_y = true
	puffs.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(puffs)
	return puffs
