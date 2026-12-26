class_name BoatDeck
extends AnimatableBody3D
## Makes the boat at a jetty solid, so that one can walk on it and things can lie there, and lays a
## gangplank across. It moves with the hull. Its own scale stays 1, as physics bodies need that.

const PLANK_WIDTH := 0.55
## What begins higher above the deck than this (booms, sails, roofs) does not stop the player's head.
const HEADROOM := 1.0

var boat: Boat
## Everything below is measured as at sea.
var _model: BoatModel
var _size := 1.0
## Where the gangplank touches the jetty, the rail and the deck.
var _planks := PackedVector3Array()


func _init(of_boat: Boat) -> void:
	boat = of_boat
	_model = boat.model
	_size = boat.size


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
	_box(Transform3D(Basis.IDENTITY, Vector3(0, deck - 0.16, _model.hull_middle + _model.hull_size.z * 0.12)), Vector3(_model.hull_size.x * 0.78, 0.3, _model.hull_size.z * 0.62))
	var place := _model.storage_place
	var stand := Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y, place.z))
	for wall: Array in DeckStorage.walls(_model):
		_box(stand * (wall[0] as Transform3D), wall[1])
	_lay_planks()


func _physics_process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	global_transform = place()


## Where the hull is just now, without its scale.
func place() -> Transform3D:
	return (boat.cargo.get_parent() as Node3D).global_transform.orthonormalized()


## A point of the world as the boat sees it, at the size it has at sea.
func local(point: Vector3) -> Vector3:
	return global_transform.affine_inverse() * point / _size


func is_aboard(point: Vector3) -> bool:
	var spot := local(point)
	return absf(spot.x) < _model.hull_size.x * 0.5 and absf(spot.z - _model.hull_middle) < _model.hull_size.z * 0.5 and spot.y > 0.1


## Where the player may walk: also on the gangplank.
func is_walkable(point: Vector3) -> bool:
	var spot := local(point)
	return is_aboard(point) or spot.y > 0.2 and absf(spot.z - _model.boarding) < PLANK_WIDTH * 0.62 and spot.x > 0.0 and spot.x < _planks[0].x + 0.2


## Whether a point is in the container with the catch.
func is_in_storage(point: Vector3) -> bool:
	var place := _model.storage_place
	var spot := Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y, place.z)).affine_inverse() * local(point)
	var half := _model.storage_size * 0.5
	return absf(spot.x) < half.x and absf(spot.z) < half.z and spot.y > 0.0 and spot.y < half.y * 2.0 + 0.2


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
	while x > 0.2:
		var height := _height_at(near, x)
		if height > rail.y and height < 1.3:
			rail = Vector3(x, height, rail.z)
		elif rail.y > 0.3 and height < rail.y - 0.12 and height > 0.1:
			deck = height
			break
		x -= 0.03
	# The jetty's edge, see IslandScenery.berth.
	var jetty := Vector3(1.6 + 0.25, Island.DECK_HEIGHT + 0.03, rail.z)
	_planks = [jetty, rail + Vector3(-0.03, 0.03, 0), Vector3(x - 0.6, deck + 0.01, rail.z)]


func _height_at(faces: PackedVector3Array, x: float) -> float:
	var highest := -1.0
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 1.3, _model.boarding + 0.013), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			highest = maxf(highest, hit.y)
	return highest


func _lay_planks() -> void:
	var made := LowPoly.new(4)
	made.shade_variation = 0.05
	for i in 2:
		var from := _planks[i]
		var to := _planks[i + 1]
		var middle := (from + to) * 0.5
		var along := (to - from).normalized()
		var up := along.cross(Vector3.BACK)
		if up.y < 0.0:
			up = -up
		var at := Transform3D(Basis(along, up, along.cross(up)), middle)
		var long := from.distance_to(to) + 0.04
		_box(at * Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)), Vector3(long, 0.06, PLANK_WIDTH))
		for k in 3:
			made.box(at * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, (k - 1) * PLANK_WIDTH / 3.0)), Vector3(long, 0.04, PLANK_WIDTH / 3.0 - 0.012), BoatBuilder.PALE_WOOD * (0.8 if k % 2 else 0.7))
		for k in maxi(roundi(long / 0.28), 1):
			made.box(at * Transform3D(Basis.IDENTITY, Vector3((k + 0.5) * 0.28 - long * 0.5, 0.008, 0)), Vector3(0.035, 0.016, PLANK_WIDTH), BoatBuilder.DARK_WOOD)
	var shown := MeshInstance3D.new()
	shown.mesh = made.build()
	shown.scale = Vector3.ONE * _size
	add_child(shown)
