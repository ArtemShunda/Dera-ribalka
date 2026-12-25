class_name SeaObstacles
extends Node3D
## Scatters things to steer around: rocks, sea stacks and wrecks that stop a boat, and floating
## things that it knocks aside. The same seed always gives the same sea.

@export var layout_seed := 7
@export var rock_fields := 34
@export var wrecks := 3
@export var drifters := 46
## Everything lies within this distance of the world's centre.
@export var spread := 520.0
## This share of everything lies nearer, so that there is something to see from the start.
@export_range(0.0, 1.0) var near_share := 0.25
@export var near_spread := 170.0
## Open water around the place where the game starts.
@export var start_clearance := 38.0
## Room kept free on both sides of the way to a jetty.
@export var fairway := 15.0

const ROCK := Color(0.4, 0.38, 0.39)
const WET_ROCK := Color(0.2, 0.22, 0.23)
const WEED := Color(0.27, 0.34, 0.22)
const OLD_WOOD := Color(0.4, 0.34, 0.29)

var _rng := RandomNumberGenerator.new()
## Everything that stops a boat: x, z and radius.
var _solid := PackedVector3Array()
## The straight ways that stay free of rocks, as pairs of points.
var _fairways: Array[PackedVector2Array] = []


func _ready() -> void:
	add_to_group("obstacles")
	_rng.seed = layout_seed
	for island: SeaIsland in get_tree().get_nodes_in_group("islands"):
		var berth := island.berth()
		var way_in := berth.basis.z.normalized() * 70.0
		if (berth.origin + way_in - island.global_position).length() < (berth.origin - way_in - island.global_position).length():
			way_in = -way_in
		_fairways.append(PackedVector2Array([_flat(berth.origin), _flat(berth.origin + way_in)]))
	# The first trip, to the nearest island, should be an easy one.
	var first: PackedVector2Array
	for way in _fairways:
		if first.is_empty() or way[0].length() < first[0].length():
			first = way
	if not first.is_empty():
		_fairways.append(PackedVector2Array([Vector2.ZERO, first[0]]))

	var fields: Array[Vector2] = []
	for i in rock_fields + wrecks:
		var spot := _find_spot(fields, 40.0, 11.0, i >= wrecks and i < wrecks + rock_fields * near_share)
		if spot == Vector2.INF:
			continue
		fields.append(spot)
		if i < wrecks:
			_add_wreck(spot, i)
		else:
			_add_rocks(spot, i)
	var taken: Array[Vector2] = []
	for i in drifters:
		var spot := _find_spot(taken, 16.0, 0.0, i < drifters * near_share)
		if spot == Vector2.INF or touches(Vector3(spot.x, 0, spot.y), 4.0):
			continue
		taken.append(spot)
		_add_drifter(spot, i)


## Whether a point (only x and z are used) is on a rock or wreck.
func contains(point: Vector3) -> bool:
	return touches(point, 0.3)


func touches(point: Vector3, margin: float) -> bool:
	for solid in _solid:
		if Vector2(point.x - solid.x, point.z - solid.y).length() < solid.z + margin:
			return true
	return false


## An open place at least "apart" from the others. Vector2.INF when there is none.
func _find_spot(others: Array[Vector2], apart: float, size: float, is_near: bool) -> Vector2:
	for attempt in 60:
		# The square root spreads them evenly instead of crowding the middle.
		var spot := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * (near_spread if is_near else spread)
		if spot.length() < start_clearance + size:
			continue
		if _is_open(spot, size) and others.all(func(other: Vector2) -> bool: return other.distance_to(spot) > apart):
			return spot
	return Vector2.INF


func _is_open(spot: Vector2, size: float) -> bool:
	for island: SeaIsland in get_tree().get_nodes_in_group("islands"):
		if _flat(island.global_position).distance_to(spot) < island.island.radius * 1.65 + size:
			return false
	for way in _fairways:
		if Geometry2D.get_closest_point_to_segment(spot, way[0], way[1]).distance_to(spot) < fairway + size:
			return false
	return true


func _add_rocks(spot: Vector2, index: int) -> void:
	var made := LowPoly.new(layout_seed * 100 + index)
	made.shade_variation = 0.05
	var body := _new_body(spot)
	var count := _rng.randi_range(2, 6)
	var is_stack := index % 4 == 0
	var tint := _rng.randf_range(0.88, 1.12)
	var reach := 0.0
	for i in count:
		var size := _rng.randf_range(0.9, 2.3) if i > 0 else _rng.randf_range(1.9, 3.1)
		var place := Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * i / count + _rng.randf_range(-0.5, 0.5)) * _rng.randf_range(3.0, 8.0)
		var tall := size * _rng.randf_range(0.75, 1.15)
		if is_stack and i == 0:
			tall = size * _rng.randf_range(2.6, 3.8)
		_add_rock(made, place, size, tall, tint)
		_add_wall(body, place, size, tall > 4.0)
		_solid.append(Vector3(spot.x + place.x, spot.y + place.y, size))
		reach = maxf(reach, place.length() + size)
	_show(body, made)
	# A lit buoy warns of the bigger fields.
	if count >= 4:
		var side := Vector2.from_angle(_rng.randf() * TAU) * (reach + 3.5)
		_add_buoy(spot + side, index)


## A jagged rock with its wet, weedy foot at the waterline.
func _add_rock(made: LowPoly, place: Vector2, size: float, tall: float, tint: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(place.x, 0, place.y))
	made.boulder(at.translated_local(Vector3(0, -0.6, 0)), Vector3(size * 1.02, 1.0, size * 1.02), WET_ROCK * tint, 0.12)
	made.boulder(at.translated_local(Vector3(0, 0.02, 0)), Vector3(size * 0.92, 0.42, size * 0.92), WEED * tint, 0.16)
	if tall > 4.0:
		# A sea stack: worn blocks on top of each other.
		var foot := Vector3(0, -0.2, 0)
		var width := size * 0.86
		for i in 5:
			var height := tall * _rng.randf_range(0.17, 0.25)
			var top := width * _rng.randf_range(0.74, 0.92)
			var turned := Basis(Vector3.UP, _rng.randf() * TAU)
			made.column(at * Transform3D(turned, foot), width, top, height, 7, ROCK * tint * [0.85, 1.0, 1.12, 0.94, 1.08][i])
			foot += Vector3(_rng.randf_range(-0.12, 0.12) * size, height, _rng.randf_range(-0.12, 0.12) * size)
			width = top * _rng.randf_range(0.84, 1.03)
		made.boulder(at.translated_local(foot), Vector3(width * 0.95, 0.45, width * 0.95), ROCK * tint * 1.1, 0.2)
		return
	# Slanted crags of different heights, leaning the same way.
	var lean := Vector2.from_angle(_rng.randf() * TAU) * 0.22
	for i in 4:
		var out := Vector2.from_angle(TAU * i / 3.0 + _rng.randf_range(-0.3, 0.3)) * size * (0.0 if i == 3 else 0.42)
		var height: float = tall * [0.95, 0.6, 0.42, 1.3][i]
		var slant := Basis.from_euler(Vector3(lean.x + _rng.randf_range(-0.1, 0.1), _rng.randf() * TAU, lean.y + _rng.randf_range(-0.1, 0.1)))
		var width: float = size * [0.5, 0.52, 0.5, 0.6][i]
		made.column(at * Transform3D(slant, Vector3(out.x, -0.3, out.y)), width, width * _rng.randf_range(0.32, 0.62), height + 0.3, 5,
				ROCK * tint * [1.0, 0.9, 1.12, 1.05][i])


## The back half of a fishing boat, thrown onto rocks.
func _add_wreck(spot: Vector2, index: int) -> void:
	var body := _new_body(spot)
	var made := BoatBuilder.new(layout_seed + index)
	made.shade_variation = 0.07
	for rock: Vector3 in [Vector3(-1.9, 1.7, 1.7), Vector3(1.7, -1.6, 1.9), Vector3(0.6, -5.0, 1.3)]:
		_add_rock(made, Vector2(rock.x, rock.y), rock.z, rock.z * 0.6, 1.0)
		_add_wall(body, Vector2(rock.x, rock.y), rock.z, false)
		_solid.append(Vector3(spot.x + rock.x, spot.y + rock.y, rock.z))
	made.base = Transform3D(Basis.from_euler(Vector3(-0.2, 0.25, 0.42)), Vector3(0, 0.55, 0))
	var paint: Color = [Color(0.45, 0.5, 0.5), Color(0.52, 0.34, 0.28), Color(0.42, 0.47, 0.38)][index % 3]
	made.hull([[3.3, 1.1, 1.1, 0.95, -0.5], [1.9, 1.38, 1.0, 1.2, -0.65], [0.2, 1.42, 1.05, 1.22, -0.7], [-1.2, 1.38, 1.15, 1.15, -0.7]],
			0.55, paint, OLD_WOOD, WET_ROCK)
	# Bare ribs where the bow was torn off.
	for i in 4:
		var z := -1.5 - i * 0.55
		var half := 1.3 - i * 0.2
		for side: float in [-1.0, 1.0]:
			var top := 1.15 + i * 0.1 - (0.5 if (i + int(side)) % 3 == 0 else 0.0)
			made.beam(Vector3(side * half * 0.35, -0.6, z), Vector3(side * half * 0.92, 0.1, z), 0.07, OLD_WOOD, 0.065, 5)
			made.beam(Vector3(side * half * 0.92, 0.1, z), Vector3(side * half, top, z), 0.065, OLD_WOOD, 0.04, 5)
	made.beam(Vector3(0, -0.68, -1.0), Vector3(0, -0.5, -3.6), 0.1, OLD_WOOD, 0.07, 5)
	# What is left of the cabin and the mast.
	made.box(_at(0, 0.95, 1.4), Vector3(1.5, 0.8, 1.5), OLD_WOOD * 1.25)
	made.box(_at(-0.55, 1.6, 1.4), Vector3(0.12, 0.6, 1.4), OLD_WOOD * 1.15)
	made.beam(Vector3(0, 0.5, 0.2), Vector3(0.35, 3.7, -0.35), 0.09, OLD_WOOD, 0.06, 6)
	made.beam(Vector3(-0.6, 2.9, -0.1), Vector3(1.15, 2.6, -0.35), 0.045, OLD_WOOD, 0.03, 5)
	made.base = Transform3D.IDENTITY
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 6.0, 7.2)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = Vector3(0.1, 0, -0.2)
	node.rotation.y = 0.25
	body.add_child(node)
	for z: float in [-2.4, 0.0, 2.4]:
		_solid.append(Vector3(spot.x + sin(0.25) * z, spot.y + z, 1.6))
	_show(body, made)
	_add_buoy(spot + Vector2(7.5, 4.0), index)
	body.rotation.y = 0.0


func _add_drifter(spot: Vector2, index: int) -> void:
	var made := BoatBuilder.new(layout_seed * 10 + index)
	var thing := FloatingThing.new()
	var shape: Shape3D
	match index % 4:
		0:
			made.base = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0.0)), Vector3(0, -0.05, -0.34))
			made.barrel(Vector3.ZERO, 1.25, [BoatBuilder.WOOD, Color(0.62, 0.24, 0.16), Color(0.24, 0.38, 0.42)][_rng.randi() % 3])
			shape = _pillar(0.42)
			thing.weight = 0.12
		1:
			made.crate(Transform3D(Basis.from_euler(Vector3(0.1, 0.3, 0.07)), Vector3(0, -0.32, 0)), Vector3(0.85, 0.6, 0.7))
			shape = _pillar(0.5)
			thing.weight = 0.16
		2:
			# A drifting log with the stump of a branch.
			made.base = Transform3D(Basis.IDENTITY, Vector3(0, -0.07, 0))
			made.beam(Vector3(-0.03, 0.02, -1.6), Vector3(0.05, 0.04, 1.5), 0.25, OLD_WOOD * 0.85, 0.19, 7)
			made.beam(Vector3(0, 0.1, 0.5), Vector3(0.35, 0.5, 0.85), 0.08, OLD_WOOD * 0.85, 0.05, 5)
			made.beam(Vector3(-0.032, 0.02, -1.63), Vector3(-0.03, 0.02, -1.59), 0.19, OLD_WOOD * 1.5, -1.0, 7)
			var box := BoxShape3D.new()
			box.size = Vector3(0.5, 2.0, 3.2)
			shape = box
			thing.weight = 0.38
			thing.reach = 1.2
			thing.size = 1.5
		3:
			# A lost net float with a tangle of rope.
			made.buoy(Vector3(0, -0.2, 0), [BoatBuilder.FLOAT, BoatBuilder.RED, Color(0.8, 0.62, 0.24)][_rng.randi() % 3], 2.1)
			shape = _pillar(0.32)
			thing.weight = 0.06
	thing.set_up(made.build(), shape)
	thing.position = Vector3(spot.x, 0, spot.y)
	thing.rotation.y = _rng.randf() * TAU
	add_child(thing)


## An anchored iron buoy with a lamp that is always lit.
func _add_buoy(spot: Vector2, index: int) -> void:
	var made := BoatBuilder.new(index + 1)
	var paint := BoatBuilder.RED if index % 2 else Color(0.2, 0.42, 0.3)
	made.column(_at(0, -0.6, 0), 0.5, 0.72, 0.6, 9, BoatBuilder.IRON)
	made.column(_at(0, 0.0, 0), 0.72, 0.72, 0.3, 9, paint)
	made.column(_at(0, 0.3, 0), 0.72, 0.3, 0.16, 9, paint)
	for i in 4:
		var spoke := Vector2.from_angle(TAU * (i + 0.5) / 4.0)
		made.beam(Vector3(spoke.x * 0.46, 0.38, spoke.y * 0.46), Vector3(spoke.x * 0.17, 1.75, spoke.y * 0.17), 0.035, paint, 0.028, 4)
	for y: float in [0.85, 1.3]:
		made.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0)), 0.52 - y * 0.2, 0.022, [paint], 8)
	made.column(_at(0, 0.98, 0), 0.15, 0.06, 0.2, 7, BoatBuilder.BRASS)
	made.column(_at(0, 1.72, 0), 0.25, 0.25, 0.06, 8, BoatBuilder.CREAM)
	made.ship_lamp(Vector3(0, 1.76, 0), 0.24)
	var thing := FloatingThing.new()
	thing.set_up(made.build(), _pillar(0.75))
	thing.weight = 0.5
	thing.is_anchored = true
	thing.reach = 0.8
	thing.size = 1.0
	thing.position = Vector3(spot.x, 0, spot.y)
	add_child(thing)


func _new_body(spot: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = Vector3(spot.x, 0, spot.y)
	add_child(body)
	return body


## An upright wall around a rock, so that boats cannot ride up on it.
func _add_wall(body: StaticBody3D, place: Vector2, radius: float, is_tall: bool) -> void:
	var node := CollisionShape3D.new()
	node.shape = _pillar(radius * 0.95)
	node.position = Vector3(place.x, 0, place.y)
	body.add_child(node)
	if is_tall:
		# Tall ones should not hide the boat from the camera.
		body.collision_layer |= SeaIsland.CAMERA_LAYER


func _show(body: Node3D, made: LowPoly) -> void:
	var model := MeshInstance3D.new()
	model.mesh = made.build()
	body.add_child(model)


static func _pillar(radius: float) -> CylinderShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 8.0
	return shape


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
