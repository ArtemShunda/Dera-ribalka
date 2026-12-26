class_name BoatDeck
extends AnimatableBody3D
## Makes the boat at a jetty solid, so that one can walk on it and things can lie there, and lays a
## gangplank across. It moves with the hull. Its own scale stays 1, as physics bodies need that.

const PLANK_WIDTH := 0.55
const PLANK_THICKNESS := 0.04
## What begins higher above the deck than this (booms, sails, roofs) does not stop the player's head.
const HEADROOM := 1.0
## How far below the feet there must be something to stand on. More than the player jumps.
const FOOTING := 1.8
## Physics layer of slopes that only the player feels.
const STEPS_LAYER := 8
## How far a slope reaches out from a bench.
const STEP_RUN := 0.3
## How deep the player sinks into an open hatch, and how far in from its rim.
const HOLLOW := 0.13
const HOLLOW_RUN := 0.28

var boat: Boat
## What the catch lies in.
var storages: Array[DeckStorage] = []
## The one that is sunk into the deck, or null.
var hatch: DeckStorage
var _lid := CollisionShape3D.new()
var _hollow := CollisionShape3D.new()
## Everything below is measured as at sea.
var _model: BoatModel
var _size := 1.0
## Where the jetty's edge is, seen from the middle of the boat.
var _jetty := 1.6
## Where the gangplank touches the jetty, the rail and the deck.
var _planks := PackedVector3Array()
## The outer part of the gangplank. One end lies on the jetty, the other one goes up and down with the rail.
var _gangplank := AnimatableBody3D.new()
var _gangplank_shape := BoxShape3D.new()
var _gangplank_collider := CollisionShape3D.new()
var _gangplank_model := MeshInstance3D.new()
## Unseen slopes over the benches.
var _steps := AnimatableBody3D.new()
## An unseen slope up to its end, as the player cannot climb steps.
var _slope := CollisionShape3D.new()


func _init(of_boat: Boat) -> void:
	boat = of_boat
	_model = boat.model
	storages = DeckStorage.of(_model)
	for storage in storages:
		if storage.kind == DeckStorage.Kind.HATCH:
			hatch = storage
	_size = boat.size
	_jetty = _model.jetty_distance()


func _ready() -> void:
	(boat.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	_follow()
	var faces: PackedVector3Array = _model.mesh.get_faces()
	_find_way(faces)
	var solid := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if minf(faces[i].y, minf(faces[i + 1].y, faces[i + 2].y)) < _planks[2].y + HEADROOM:
			solid.append_array([faces[i] * _size, faces[i + 1] * _size, faces[i + 2] * _size])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid)
	_add(shape, Transform3D.IDENTITY)
	# Under the thin planks of the deck, so that nothing falls through.
	var deck := _planks[2].y
	var middle := Vector2(0, _model.hull_middle + _model.hull_size.z * 0.12)
	var under := Rect2(middle, Vector2.ZERO).grow_individual(_model.hull_size.x * 0.39, _model.hull_size.z * 0.31, _model.hull_size.x * 0.39, _model.hull_size.z * 0.31)
	for part in _around_hatch(under):
		_box(Transform3D(Basis.IDENTITY, Vector3(part.get_center().x, deck - 0.16, part.get_center().y)), Vector3(part.size.x, 0.3, part.size.y))
	for container in storages:
		for wall: Array in container.walls():
			_box(container.stand() * (wall[0] as Transform3D), wall[1])
	_lay_planks()
	_lay_steps()
	if hatch:
		_lay_hatch()


## The ground under the deck, without the opening of the hatch.
func _around_hatch(whole: Rect2) -> Array[Rect2]:
	if hatch == null:
		return [whole]
	var hole := Rect2(hatch.place.x - hatch.size.x * 0.5, hatch.place.z - hatch.size.z * 0.5, hatch.size.x, hatch.size.z)
	return [
		Rect2(whole.position, Vector2(whole.size.x, hole.position.y - whole.position.y)),
		Rect2(whole.position.x, hole.end.y, whole.size.x, whole.end.y - hole.end.y),
		Rect2(whole.position.x, hole.position.y, hole.position.x - whole.position.x, hole.size.y),
		Rect2(hole.end.x, hole.position.y, whole.end.x - hole.end.x, hole.size.y),
	]


## Shut, the hatch is a floor for everything. Open, only the player feels a shallow hollow in it, so that they
## step down a little among the fish and always get out again.
func _lay_hatch() -> void:
	var size := hatch.size * _size
	var lid := BoxShape3D.new()
	lid.size = Vector3(size.x, 0.08, size.z)
	_lid.shape = lid
	var stand := hatch.stand()
	stand.origin *= _size
	_lid.transform = stand * Transform3D(Basis.IDENTITY, Vector3(0, (hatch.size.y + 0.008 + DeckStorage.LEAF * 0.5) * _size - 0.04, 0))
	add_child(_lid)
	var rim: Array[Vector3] = []
	var low: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		rim.append(Vector3(corner.x * size.x * 0.5, size.y + 0.01, corner.y * size.z * 0.5))
		low.append(Vector3(corner.x * (size.x * 0.5 - HOLLOW_RUN * _size), size.y - HOLLOW * _size, corner.y * (size.z * 0.5 - HOLLOW_RUN * _size)))
	var faces := PackedVector3Array([low[0], low[1], low[2], low[0], low[2], low[3]])
	for i in 4:
		var k := (i + 1) % 4
		faces.append_array([rim[i], rim[k], low[k], rim[i], low[k], low[i]])
	var hollow := ConcavePolygonShape3D.new()
	hollow.backface_collision = true
	hollow.set_faces(faces)
	_hollow.shape = hollow
	_hollow.transform = stand
	_steps.add_child(_hollow)
	set_hatch(true)


func set_hatch(is_open: bool) -> void:
	_lid.disabled = is_open
	_hollow.disabled = not is_open


func _physics_process(_delta: float) -> void:
	_follow()
	_lean_gangplank()


func _follow() -> void:
	global_transform = place()
	if _steps.is_inside_tree():
		_steps.global_transform = place()


## Where the hull is just now, without its scale.
func place() -> Transform3D:
	return (boat.cargo.get_parent() as Node3D).global_transform.orthonormalized()


## A point of the world as the boat sees it, at the size it has at sea.
func local(point: Vector3) -> Vector3:
	return global_transform.affine_inverse() * point / _size


func is_aboard(point: Vector3) -> bool:
	var spot := local(point)
	return absf(spot.x) < _model.hull_size.x * 0.5 and absf(spot.z - _model.hull_middle) < _model.hull_size.z * 0.5 and spot.y > 0.1


## Whether the boat or its gangplank is under a point, not far down. Between them and the jetty is water.
func is_walkable(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * FOOTING, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return false
	return hit.collider == self or hit.collider == _gangplank or hit.collider is CrateBody and is_aboard(point)


## Whether a point is in one of the containers with the catch.
func is_in_storage(point: Vector3) -> bool:
	if _model.storage == DeckStorage.Kind.CRATES:
		return false
	var spot := local(point)
	return storages.any(func(container: DeckStorage) -> bool: return container.holds(spot))


func _add(shape: Shape3D, at: Transform3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = at
	add_child(collider)


func _box(at: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size * _size
	_add(shape, Transform3D(at.basis, at.origin * _size))


## Feels its way in from the starboard side: over the rail and down to the deck.
func _find_way(faces: PackedVector3Array) -> void:
	var near := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var low := minf(faces[i].z, minf(faces[i + 1].z, faces[i + 2].z))
		var high := maxf(faces[i].z, maxf(faces[i + 1].z, faces[i + 2].z))
		if low <= _model.boarding and high >= _model.boarding and maxf(faces[i].x, maxf(faces[i + 1].x, faces[i + 2].x)) > 0.0:
			near.append_array([faces[i], faces[i + 1], faces[i + 2]])
	var rail := Vector3(_model.hull_size.x * 0.5, 0, _model.boarding)
	var x := _model.hull_size.x * 0.5 + 0.2
	var deck := 0.0
	var before := INF
	while x > 0.2:
		var height := _height_at(near, x)
		if height > rail.y and height < 1.3:
			rail = Vector3(x, height, rail.z)
		elif rail.y > 0.3 and height < rail.y - 0.12 and height > 0.1:
			deck = height
			# The inside of the hull slants down to the deck, which is level.
			if absf(height - before) < 0.002:
				break
		before = height
		x -= 0.03
	var jetty := Vector3(_jetty + 0.25, Island.DECK_HEIGHT + 0.03, rail.z)
	_planks = [jetty, rail + Vector3(-0.03, 0.03, 0), Vector3(x - 0.6, deck + 0.01, rail.z)]


func _height_at(faces: PackedVector3Array, x: float) -> float:
	var highest := -1.0
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 1.3, _model.boarding + 0.013), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			highest = maxf(highest, hit.y)
	return highest


func _lay_steps() -> void:
	_steps.top_level = true
	_steps.sync_to_physics = true
	_steps.collision_layer = STEPS_LAYER
	_steps.collision_mask = 0
	_steps.physics_material_override = physics_material_override
	for bench in _model.benches:
		var points := PackedVector3Array()
		for x: float in [-bench.z, bench.z]:
			for s: float in [-1.0, 1.0]:
				points.append(Vector3(x, bench.y + 0.004, bench.x + s * bench.w) * _size)
				points.append(Vector3(x, _planks[2].y - 0.01, bench.x + s * (bench.w + STEP_RUN)) * _size)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collider := CollisionShape3D.new()
		collider.shape = shape
		_steps.add_child(collider)
	add_child(_steps)
	_steps.global_transform = place()


func _lay_planks() -> void:
	# From the rail down to the deck. This part belongs to the hull.
	var along := _planks[1] - _planks[2]
	var long := along.length() + 0.04
	var at := _lying_along(_planks[2], _planks[1])
	at.origin = (_planks[1] + _planks[2]) * 0.5
	_box(at * Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)), Vector3(long, 0.06, PLANK_WIDTH))
	var shown := MeshInstance3D.new()
	shown.mesh = _board(long)
	shown.transform = Transform3D(at.basis * _size, at.origin * _size)
	add_child(shown)

	_gangplank.top_level = true
	_gangplank.sync_to_physics = true
	_gangplank.collision_layer = 1
	_gangplank.collision_mask = 0
	_gangplank.physics_material_override = physics_material_override
	_gangplank_collider.shape = _gangplank_shape
	_gangplank_model.mesh = _board(1.0)
	_slope.shape = BoxShape3D.new()
	(_slope.shape as BoxShape3D).size = Vector3(0.4, 0.04, PLANK_WIDTH) * _size
	for part: Node in [_gangplank_collider, _gangplank_model, _slope]:
		_gangplank.add_child(part)
	add_child(_gangplank)
	_lean_gangplank()


## Lays the gangplank from the jetty to where the rail is now.
func _lean_gangplank() -> void:
	# The boat itself keeps its place, only its hull rocks.
	var berth := boat.global_transform.orthonormalized()
	var rail := berth.affine_inverse() * place() * (_planks[1] * _size) / _size
	var top := Island.DECK_HEIGHT + 0.02
	# With the rail below the jetty the board leans on the jetty's edge, and reaches less far over it.
	var over := lerpf(0.1, 0.3, smoothstep(-0.15, 0.1, rail.y - top))
	var end := Vector3(_jetty + over, top + PLANK_THICKNESS, _model.boarding)
	var drop := (end.y - rail.y) / (end.x - rail.x)
	if drop > 0.0:
		# So high that it just clears the edge.
		var run := _jetty - 0.04 - rail.x
		end.y = rail.y + (top + PLANK_THICKNESS * 1.1 - rail.y) * (end.x - rail.x) / run
	var at := _lying_along(rail, end)
	at.origin = (rail + end) * 0.5
	var long := rail.distance_to(end) + 0.03
	_gangplank.global_transform = berth * Transform3D(at.basis, at.origin * _size)
	_gangplank_shape.size = Vector3(long, PLANK_THICKNESS, PLANK_WIDTH) * _size
	_gangplank_collider.position.y = -PLANK_THICKNESS * 0.5 * _size
	_gangplank_model.scale = Vector3(long, 1.0, 1.0) * _size
	var foot := Vector3(end.x + 0.32, top - 0.02, end.z)
	var slope := _lying_along(end, foot)
	slope.origin = ((end + foot) * 0.5 - slope.basis.y * 0.02) * _size
	_slope.transform = Transform3D(at.basis, at.origin * _size).affine_inverse() * slope


## A turn with its x from one point to the other, and its y up.
func _lying_along(from: Vector3, to: Vector3) -> Transform3D:
	var along := (to - from).normalized()
	var across := along.cross(Vector3.UP).normalized()
	return Transform3D(Basis(along, across.cross(along), across), Vector3.ZERO)


## Three planks with battens across, so long, with the top at the height of its middle.
func _board(long: float) -> ArrayMesh:
	var made := LowPoly.new(4)
	made.shade_variation = 0.05
	for k in 3:
		made.box(Transform3D(Basis.IDENTITY, Vector3(0, -PLANK_THICKNESS * 0.5, (k - 1) * PLANK_WIDTH / 3.0)), Vector3(long, PLANK_THICKNESS, PLANK_WIDTH / 3.0 - 0.012), BoatBuilder.PALE_WOOD * (0.8 if k % 2 else 0.7))
	var battens := maxi(roundi(long / 0.28), 1)
	for k in battens:
		made.box(Transform3D(Basis.IDENTITY, Vector3(((k + 0.5) / battens - 0.5) * long, 0.008, 0)), Vector3(0.035, 0.016, PLANK_WIDTH), BoatBuilder.DARK_WOOD)
	return made.build()
