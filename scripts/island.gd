class_name Island
extends Resource
## The recipe for one island. The small island seen from the boat and the large one the player
## walks on are both built from it, so they always have the same coast, hills and landmark.
##
## All positions and sizes here are in "sea size" metres. Ashore everything is stretched
## by ACROSS and UP, and the dock by DOCK.

enum Sight { NONE, LIGHTHOUSE, CABIN, STONE_CIRCLE, WRECK, CAMP }

## How many times wider and higher the island is when walking on it.
const ACROSS := 2.75
const UP := 1.6
## The boat and the jetty grow by the same amount as heights, so they keep the size they
## have next to each other at sea.
const DOCK := UP
## Height of the jetty's deck above still water, at sea size.
const DECK_HEIGHT := 0.8
const BEACH_WIDTH := 0.13
const BEACH_HEIGHT := 1.2
const PATH_STEPS := 18
## How trodden the open ground around a landmark is: too much for trees, but grass grows.
const CLEARING := 0.4
## Sizes of a village: its square, and the level ground for the houses.
const SQUARE_RADIUS := 3.7
const VILLAGE_RADIUS := 11.5
## Half the width and depth of the largest house with everything beside it.
const HOUSE_HALF := Vector2(1.75, 1.5)
## Free space kept in front of every house.
const YARD := 0.9
## From the middle of the square, and of a road, to the middle of a house.
const SQUARE_SETBACK := 5.7
const ROAD_SETBACK := 2.75
## Directions of the side streets, in degrees from the hall.
const VILLAGE_LANES: Array[float] = [-68.0, 88.0]
## Level ground around the landmark.
const LANDMARK_RADIUS := 4.6

@export var title := "Island"
@export var shape_seed := 1

@export_group("Shape")
@export var radius := 36.0
@export var peak := 17.0
## How far the coast strays from a circle.
@export_range(0.0, 0.5) var ragged_coast := 0.3
## 0 gives rolling hills, 1 gives rocky steps.
@export_range(0.0, 1.0) var terraces := 0.7
@export var sea_stacks := 6

@export_group("Places")
## Direction of the landing cove, in degrees from +X towards +Z.
@export var dock_angle := 90.0
@export var landmark := Sight.LIGHTHOUSE
## Angle from the dock in degrees, and distance from the centre (1 is the shore).
@export var landmark_spot := Vector2(150.0, 0.3)
@export var second_sight := Sight.CAMP
@export var second_spot := Vector2(-60.0, 0.55)

## Houses around a square, just inland from the jetty.
@export var village := false

@export_group("Nature")
## Share of the island covered by trees.
@export_range(0.0, 1.0) var forest := 0.5
@export_range(0.0, 1.0) var dead_trees := 0.1
@export var grass_color := Color(0.33, 0.38, 0.22)
@export var tree_color := Color(0.16, 0.27, 0.21)
@export var rock_color := Color(0.42, 0.38, 0.37)
@export var sand_color := Color(0.66, 0.56, 0.42)
@export var path_color := Color(0.5, 0.4, 0.29)

var _noise: FastNoiseLite
var _paths: Array[PackedVector3Array] = []
var _pads := PackedVector3Array()
var _square := Vector3.ZERO
var _houses := PackedVector3Array()


## Height of the ground (x) and how trodden it is from 0 to 1 (y) at a point around the centre.
func sample(point: Vector2) -> Vector2:
	_prepare()
	var ground := _wild_height(point)
	if ground < 0.0:
		return Vector2(ground, 0.0)
	var trodden := 0.0
	# Next to the water the ground keeps its natural slope, so no trail ends in a wall there.
	var dry := smoothstep(0.0, 0.7, ground)
	# Level ground under the landmarks, then the trails that lead to them.
	if village:
		var from_square := point.distance_to(Vector2(_square.x, _square.z))
		var level := (1.0 - smoothstep(VILLAGE_RADIUS, VILLAGE_RADIUS * 1.45, from_square)) * dry
		ground = lerpf(ground, _square.y, level)
		trodden = maxf(level * CLEARING, (1.0 - smoothstep(SQUARE_RADIUS, SQUARE_RADIUS + 0.8, from_square)) * dry)
	for i in _pads.size():
		var pad := _pads[i]
		var pad_radius := LANDMARK_RADIUS if i == 0 else 2.8
		var away := point.distance_to(Vector2(pad.x, pad.z))
		if away < pad_radius + 3.3:
			var weight := (1.0 - smoothstep(pad_radius, pad_radius + 3.3, away)) * dry
			ground = lerpf(ground, pad.y, weight)
			trodden = maxf(trodden, weight * CLEARING)
	for path in _paths:
		var nearest := _nearest_on_path(path, point)
		if nearest.x < 3.4:
			ground = lerpf(ground, nearest.y, (1.0 - smoothstep(1.0, 3.4, nearest.x)) * dry)
			trodden = maxf(trodden, (1.0 - smoothstep(0.45, 0.85, nearest.x)) * dry)
	return Vector2(ground, trodden)


## Distance from the centre to the shore in a direction (radians).
func shore_radius(angle: float) -> float:
	_prepare()
	var on_circle := Vector2.from_angle(angle)
	var broad := _noise.get_noise_2dv(on_circle * 90.0)
	var fine := _noise.get_noise_2dv(on_circle * 330.0 + Vector2(500.0, 0.0))
	return radius * (1.0 + broad * ragged_coast + fine * ragged_coast * 0.3)


## 0 in the landing cove, 1 where cliffs meet the sea.
func wildness(angle: float) -> float:
	var from_dock := absf(angle_difference(deg_to_rad(dock_angle), angle))
	return smoothstep(0.5, 1.0, from_dock)


func dock_direction() -> Vector2:
	return Vector2.from_angle(deg_to_rad(dock_angle))


## Where the waterline meets the jetty.
func dock_shore() -> Vector2:
	return dock_direction() * shore_radius(deg_to_rad(dock_angle))


func landmark_place() -> Vector3:
	_prepare()
	return _pads[0]


func second_place() -> Vector3:
	_prepare()
	return _pads[1]


## Trails as points on the ground. The first one leads from the jetty to the landmark,
## the second to the other sight. The streets of a village follow.
func paths() -> Array[PackedVector3Array]:
	_prepare()
	return _paths


## Middle of the village square.
func square_place() -> Vector3:
	_prepare()
	return _square


func trail_distance(point: Vector2) -> float:
	var best := INF
	for path in paths():
		best = minf(best, _nearest_on_path(path, point).x)
	return best


## Where houses stand: x and z, and the direction of the front door in radians.
## The first one is the hall, which looks over the square to the sea. The others line the
## square and the trails, always with a free way from the door to the road.
func house_places() -> PackedVector3Array:
	_prepare()
	if not village or not _houses.is_empty():
		return _houses
	var center := Vector2(_square.x, _square.z)
	for step: int in [0, 1, -1, 2, -2]:
		var side := -dock_direction().rotated(step * TAU / 6.0)
		_try_house(center + side * SQUARE_SETBACK, -side)
	for path in _paths:
		var walked := 0.0
		var next := SQUARE_SETBACK + HOUSE_HALF.x
		for i in path.size() - 1:
			var here := Vector2(path[i].x, path[i].z)
			var step := Vector2(path[i + 1].x, path[i + 1].z) - here
			if here.distance_to(center) < 0.1:
				walked = 0.0
			while walked + step.length() > next:
				var spot := here + step.normalized() * (next - walked)
				# Not before the trail has passed the square.
				if spot.distance_to(center) > SQUARE_RADIUS + 1.5 and spot.distance_to(center) < VILLAGE_RADIUS:
					var side := step.normalized().orthogonal()
					for way: Vector2 in [side, -side]:
						_try_house(spot + way * ROAD_SETBACK, -way)
				next += 0.5
			walked += step.length()
	return _houses


## Whether something at a point would stand between a house and the road.
func blocks_door(point: Vector2, margin: float) -> bool:
	for house in house_places():
		var local := (point - Vector2(house.x, house.y)).rotated(house.z)
		if absf(local.x) < 0.6 + margin and local.y > 0.0 and local.y < HOUSE_HALF.y + 1.6 + margin:
			return true
	return false


func _try_house(spot: Vector2, front: Vector2) -> void:
	var out := dock_direction()
	var shed := Vector2(_paths[0][0].x, _paths[0][0].z) - out.orthogonal() * 3.4 - out * 0.8
	# The waterfront stays open: a roof there would hide the boat when it leaves.
	if (spot - Vector2(_square.x, _square.z)).dot(out) > 6.0 or spot.distance_to(shed) < 4.2:
		return
	var side := front.orthogonal()
	for x: float in [-1.0, 0.0, 1.0]:
		for y: float in [-1.0, 0.0, 1.0]:
			var corner := spot + side * x * HOUSE_HALF.x + front * y * HOUSE_HALF.y
			if trail_distance(corner) < 0.95 or 1.0 - corner.length() / shore_radius(corner.angle()) < BEACH_WIDTH * 0.7:
				return
	# Neither above nor below the road.
	if absf(sample(spot).x - sample(spot + front * ROAD_SETBACK).x) > 0.3:
		return
	var yaw := atan2(front.x, front.y)
	for other in _houses:
		if _overlap(spot, yaw, Vector2(other.x, other.y), other.z):
			return
	_houses.append(Vector3(spot.x, spot.y, yaw))


## Whether two houses, each with a free yard in front, are in each other's way.
func _overlap(a: Vector2, a_yaw: float, b: Vector2, b_yaw: float) -> bool:
	var outline := func(spot: Vector2, yaw: float) -> PackedVector2Array:
		var corners := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var local := corner * (HOUSE_HALF + Vector2(0.2, 0.2))
			if corner.y > 0.0:
				local.y += YARD
			corners.append(spot + local.rotated(-yaw))
		return corners
	return not Geometry2D.intersect_polygons(outline.call(a, a_yaw), outline.call(b, b_yaw)).is_empty()


## Rock spires standing in the water: x, z, and size.
func stack_places() -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 77
	var places := PackedVector3Array()
	for i in sea_stacks:
		var angle := deg_to_rad(dock_angle) + rng.randf_range(1.0, TAU - 1.0)
		var spot := Vector2.from_angle(angle) * shore_radius(angle) * rng.randf_range(1.07, 1.3)
		places.append(Vector3(spot.x, spot.y, rng.randf_range(1.3, 3.0)))
	return places


func _prepare() -> void:
	if _noise:
		return
	_noise = FastNoiseLite.new()
	_noise.seed = shape_seed
	_noise.frequency = 0.01
	_noise.fractal_octaves = 1
	var dock := deg_to_rad(dock_angle)
	var start := dock_direction() * shore_radius(dock) * (1.0 - BEACH_WIDTH * 0.8)
	var stops := PackedVector3Array([Vector3(start.x, _wild_height(start), start.y)])
	if village:
		var middle := dock_direction() * (shore_radius(dock) - BEACH_WIDTH * radius - 8.5)
		_square = Vector3(middle.x, BEACH_HEIGHT * 1.35, middle.y)
		stops.append(_square)
	for spot: Vector2 in [landmark_spot, second_spot]:
		var angle := dock + deg_to_rad(spot.x)
		var place := Vector2.from_angle(angle) * shore_radius(angle) * spot.y
		_pads.append(Vector3(place.x, _wild_height(place), place.y))
		_paths.append(_make_path(stops, _pads[-1]))
	if village:
		# Side streets, left and right of the square.
		for turn: float in VILLAGE_LANES:
			var end := -dock_direction().rotated(deg_to_rad(turn)) * VILLAGE_RADIUS
			_paths.append(_make_path(PackedVector3Array([_square]), _square + Vector3(end.x, 0, end.y)))


## A curved trail that climbs evenly from the beach.
## All stops but the last are crossed in a straight line.
func _make_path(stops: PackedVector3Array, goal: Vector3) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in stops.size() - 1:
		for step in 5:
			path.append(stops[i].lerp(stops[i + 1], step / 5.0))
	var start := Vector2(stops[-1].x, stops[-1].z)
	var end := Vector2(goal.x, goal.z)
	var bend := start.lerp(end, 0.5) + (end - start).orthogonal() * 0.22
	var from_height := stops[-1].y
	for i in PATH_STEPS + 1:
		var t := float(i) / PATH_STEPS
		var spot := start.lerp(bend, t).lerp(bend.lerp(end, t), t)
		# Roads stay level until they have left the village.
		var climb := maxf(t - 0.35, 0.0) / 0.65 if village else t
		path.append(Vector3(spot.x, lerpf(from_height, goal.y, climb), spot.y))
	return path


## Distance to a trail (x) and the trail's height there (y).
func _nearest_on_path(path: PackedVector3Array, point: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in path.size() - 1:
		var a := Vector2(path[i].x, path[i].z)
		var step := Vector2(path[i + 1].x, path[i + 1].z) - a
		var t := clampf((point - a).dot(step) / maxf(step.length_squared(), 0.0001), 0.0, 1.0)
		var away := point.distance_to(a + step * t)
		if away < best.x:
			best = Vector2(away, lerpf(path[i].y, path[i + 1].y, t))
	return best


## The land as nature made it, without trails.
func _wild_height(point: Vector2) -> float:
	var angle := point.angle()
	var inland := 1.0 - point.length() / shore_radius(angle)
	if inland <= 0.0:
		return maxf(inland * radius * 0.5, -4.0)

	var beach := minf(inland / BEACH_WIDTH, 1.0) * BEACH_HEIGHT
	# A narrow ledge at the waterline, then a wall of rock.
	var wall := peak * (0.24 + 0.2 * _noise.get_noise_2dv(point * 7.0))
	var cliff := minf(inland / 0.025, 1.0) * 0.25 + wall * smoothstep(0.025, 0.085, inland)
	var edge := lerpf(beach, cliff, wildness(angle))

	var rise := smoothstep(0.1, 0.8, inland)
	var lumps := 0.62 + 0.75 * _noise.get_noise_2dv(point * 5.0 + Vector2(900.0, 0.0))
	var hill := peak * 0.85 * rise * maxf(lumps, 0.1)
	var step := peak * 0.2
	var level := floorf(hill / step)
	var stepped := (level + smoothstep(0.55, 0.95, hill / step - level)) * step
	# Steps fade in and out, which leaves natural ramps between the ledges.
	var strength := clampf(0.55 + 1.6 * _noise.get_noise_2dv(point * 4.0 - Vector2(700.0, 0.0)), 0.0, 1.0)
	return edge + lerpf(hill, stepped, strength * terraces)
