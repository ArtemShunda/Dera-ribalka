class_name Island
extends Resource
## The recipe for one island. The small island seen from the boat and the large one the player
## walks on are both built from it, so they always have the same coast, hills and landmark.
##
## All positions and sizes here are in "sea size" metres. Ashore everything is stretched
## by ACROSS and UP, and the dock by DOCK.

enum Sight { NONE, LIGHTHOUSE, CABIN, STONE_CIRCLE, WRECK, CAMP, LAKE, MINE, CHAPEL, LOOKOUT }

## How many times wider and higher the island is when walking on it.
const ACROSS := 2.75
const UP := 1.6
## The boat and the jetty grow by the same amount as heights, so they keep the size they
## have next to each other at sea.
const DOCK := UP
## Height of the jetty's deck above still water, at sea size.
const DECK_HEIGHT := 0.8
## Width of the beach, as a share of the radius. Large islands have the same beach in metres.
const BEACH_WIDTH := 0.13
const WIDEST_BEACH := 6.5
const BEACH_HEIGHT := 1.2
const PATH_STEPS := 18
## Trails longer than this follow the hills.
const LONG_TRAIL := 55.0
## How trodden the open ground around a landmark is: too much for trees, but grass grows.
const CLEARING := 0.4
## Size of a village's square.
const SQUARE_RADIUS := 3.7
## Half the width and depth of the largest house with everything beside it.
const HOUSE_HALF := Vector2(1.75, 1.5)
## Free space kept in front of every house.
const YARD := 0.9
## From the middle of the square, and of a road, to the middle of a house.
const SQUARE_SETBACK := 5.7
const ROAD_SETBACK := 2.75
## Level ground around the landmark.
const LANDMARK_RADIUS := 4.6
## The keeper's house stands beside the lighthouse and needs more.
const LIGHTHOUSE_RADIUS := 6.2
const SIGHT_RADIUS := 2.8
## Level ground under a shed: half its width and depth, with the yard in front.
const SHED_HALF := Vector2(1.3, 1.6)
## Level ground on the beach for a shipyard: half its width and depth.
const YARD_HALF := Vector2(3.6, 3.0)
## Depth in the middle of a lake, how far the ground around lies above the water, and how wide that bank is.
const LAKE_DEPTH := 2.5
const LAKE_BANK := 0.3
const LAKE_BANK_WIDTH := 2.6
## How far the pier at a lake reaches over the water.
const LAKE_PIER := 4.6
## A stream: half its width, how deep it is in the middle, and how wide its banks are.
const STREAM_HALF := 0.8
const STREAM_DEPTH := 0.4
const STREAM_BANK := 2.0
## From the middle of a stream to either end of the bridge over it, and how high the bridge is above the water.
const BRIDGE_HALF := 2.3
const BRIDGE_HEIGHT := 0.85
## Distance between the points of trails and streams that are drawn by hand.
const TRAIL_STEP := 1.4
## Trails no longer change the ground at this distance.
const TRAIL_REACH := 3.4
## Over this distance the level ground of a building turns into the land around it.
const FLOOR_EDGE := 1.7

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
## Without a jetty nobody can go ashore, and there are no trails or sights.
@export var can_land := true
## Direction of the landing cove, in degrees from +X towards +Z.
@export var dock_angle := 90.0
## Directions of further jetties, each in a cove of its own.
@export var more_docks := PackedFloat32Array()
@export var landmark := Sight.LIGHTHOUSE
## Angle from the dock in degrees, and distance from the centre (1 is the shore).
@export var landmark_spot := Vector2(150.0, 0.3)
@export var second_sight := Sight.CAMP
@export var second_spot := Vector2(-60.0, 0.55)
## Further sights: angle from the first dock, distance from the centre, and which Sight.
@export var more_sights := PackedVector3Array()
## Islands with the same archipelago share this name on the map.
@export var archipelago := ""

@export_group("Trails")
## A long walk through the wilds, point by point in metres from the middle of the island. It begins
## at the end of a street, and further sights are reached from it.
@export var loop_trail := PackedVector2Array()
## The way up to a Sight.LOOKOUT, from the loop.
@export var climb_trail := PackedVector2Array()
## A stream, from its spring down to the sea. The loop crosses it on a bridge.
@export var stream := PackedVector2Array()

@export_group("Village")
## Houses around a square, just inland from the jetty.
@export var village := false
## Weathered, mended houses, and no more than one market stall.
@export var is_poor := false
## People walk about on their errands, and there are animals and washing lines. See VillageLife.
@export var is_lively := false
## The level ground for the houses.
@export var village_radius := 11.5
## Directions of the side streets, in degrees from the hall.
@export var village_lanes := PackedFloat32Array([-68.0, 88.0])
## Houses set by hand, where the streets leave a gap: x and z from the middle of the square, and the
## direction of the front door in degrees. Each needs a free way from its door to a road.
@export var more_houses := PackedVector3Array()
## One of the houses on the square sells fish, and can be entered.
@export var fish_shop := false
## Where on the beach boats are built, in degrees from the jetty. 0 for no shipyard.
@export var shipyard_angle := 0.0

@export_group("Lake")
## A lake lies where a Sight.LAKE is. This is how far its shore is from its middle, on average.
@export var lake_radius := 10.0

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
## Which trail starts at each dock.
var _dock_paths := PackedInt32Array()
var _square := Vector3.ZERO
var _houses := PackedVector3Array()
## The middle of the lake, at the height of its water, and where its trail meets the pier.
var _lake := Vector3.INF
var _lake_landing := Vector3.ZERO
## The points of the stream, each at the height of its water.
var _stream := PackedVector3Array()
var _stream_bounds := Rect2()
## The long walk, and the middle of its bridge.
var _loop := PackedVector3Array()
var _bridge := Transform3D()
## The ground that each trail can change, so that all others can be skipped quickly.
var _path_bounds: Array[Rect2] = []
## Where the shed of each jetty stands.
var _sheds := PackedVector2Array()
## Level ground under single buildings: where its middle is, and the front (x, z) and half size (y, w).
var _floors := PackedVector3Array()
var _floor_shapes := PackedVector4Array()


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
		var level := (1.0 - smoothstep(village_radius, village_radius * 1.45, from_square)) * dry
		ground = lerpf(ground, _square.y, level)
		trodden = maxf(level * CLEARING, (1.0 - smoothstep(SQUARE_RADIUS, SQUARE_RADIUS + 0.8, from_square)) * dry)
	for i in _paths.size():
		if i < _path_bounds.size() and not _path_bounds[i].has_point(point):
			continue
		var nearest := _nearest_on_path(_paths[i], point)
		if nearest.x < TRAIL_REACH:
			ground = lerpf(ground, nearest.y, (1.0 - smoothstep(1.0, TRAIL_REACH, nearest.x)) * dry)
			trodden = maxf(trodden, (1.0 - smoothstep(0.45, 0.85, nearest.x)) * dry)
	if has_lake():
		var bank := lake_shore_distance(point)
		if bank < LAKE_BANK_WIDTH * 2.5:
			# The bank is level all around, so the water never ends in the air. The bed slopes down from it.
			var weight := (1.0 - smoothstep(LAKE_BANK_WIDTH, LAKE_BANK_WIDTH * 2.5, bank)) * dry
			ground = lerpf(ground, _lake.y + LAKE_BANK * smoothstep(0.0, 0.8, bank), weight)
			if bank < 0.0:
				ground = _lake.y - LAKE_DEPTH * smoothstep(0.0, lake_radius * 0.62, -bank)
				trodden = 0.0
	if _stream_bounds.has_point(point):
		var water := _nearest_on_path(_stream, point)
		if water.x < STREAM_HALF + STREAM_BANK:
			# A bed with banks just above the water, which then turn into the land around.
			var bed := water.y - STREAM_DEPTH * smoothstep(-0.1, 1.2, water.y) * (1.0 - pow(minf(water.x / STREAM_HALF, 1.0), 2.0)) + 0.2 * smoothstep(STREAM_HALF, STREAM_HALF + 0.4, water.x)
			ground = lerpf(bed, ground, smoothstep(STREAM_HALF + 0.2, STREAM_HALF + STREAM_BANK, water.x))
			trodden *= smoothstep(STREAM_HALF, STREAM_HALF + 0.3, water.x)
	# After the trails, or they would cut ramps through the ground that buildings stand on.
	for i in _pads.size():
		var pad := _pads[i]
		var pad_radius := _pad_radius(i)
		if _kind_of(i) == Sight.LAKE:
			continue
		var away := point.distance_to(Vector2(pad.x, pad.z))
		if away < pad_radius + 3.3:
			var weight := (1.0 - smoothstep(pad_radius, pad_radius + 3.3, away)) * dry
			ground = lerpf(ground, pad.y, weight)
			trodden = maxf(trodden, weight * CLEARING)
	for i in _floors.size():
		var off := point - Vector2(_floors[i].x, _floors[i].z)
		var shape := _floor_shapes[i]
		if off.length() > shape.y + shape.w + FLOOR_EDGE:
			continue
		var front := Vector2(shape.x, shape.z)
		var beyond := Vector2(maxf(absf(off.dot(front.orthogonal())) - shape.y, 0.0), maxf(absf(off.dot(front)) - shape.w, 0.0)).length()
		var weight := (1.0 - smoothstep(0.0, FLOOR_EDGE, beyond)) * dry
		ground = lerpf(ground, _floors[i].y, weight)
		trodden = maxf(trodden, weight * CLEARING)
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
	for other in more_docks:
		from_dock = minf(from_dock, absf(angle_difference(deg_to_rad(other), angle)))
	# Coves have about the same size on every island.
	return smoothstep(0.5, 1.0, from_dock * maxf(radius / 60.0, 1.0))


func dock_count() -> int:
	return 1 + more_docks.size() if can_land else 0


func dock_direction(dock := 0) -> Vector2:
	return Vector2.from_angle(deg_to_rad(dock_angle if dock == 0 else more_docks[dock - 1]))


## Where the waterline meets the jetty.
func dock_shore(dock := 0) -> Vector2:
	var out := dock_direction(dock)
	return out * shore_radius(out.angle())


func beach_width() -> float:
	return minf(BEACH_WIDTH, WIDEST_BEACH / radius)


func has_lake() -> bool:
	return _lake.is_finite()


## The middle of the lake, at the height of its water.
func lake_place() -> Vector3:
	_prepare()
	return _lake


## Distance to the lake's shore: below 0 in the water. Only right close to the lake.
func lake_shore_distance(point: Vector2) -> float:
	var away := point - Vector2(_lake.x, _lake.z)
	return away.length() - lake_shore(away.angle())


## Distance from the middle of the lake to its shore in a direction (radians).
func lake_shore(angle: float) -> float:
	var on_circle := Vector2.from_angle(angle)
	var broad := _noise.get_noise_2dv(on_circle * 75.0 + Vector2(0.0, 1300.0))
	var fine := _noise.get_noise_2dv(on_circle * 210.0 + Vector2(1700.0, 0.0))
	return lake_radius * (1.0 + 0.45 * broad + 0.14 * fine)


## Metres of water at a point of the lake, or below 0 beside it.
func lake_depth(point: Vector2) -> float:
	if not has_lake() or lake_shore_distance(point) > 0.0:
		return -1.0
	return _lake.y - sample(point).x


## Where the lake's pier begins, on its bank.
func lake_landing() -> Vector3:
	_prepare()
	return _lake_landing


func has_stream() -> bool:
	_prepare()
	return not _stream.is_empty()


## The stream from its spring to the sea. Every point is at the height of the water.
func stream_course() -> PackedVector3Array:
	_prepare()
	return _stream


## Distance to the middle of the stream, or INF if that is far away.
func stream_distance(point: Vector2) -> float:
	return _nearest_on_path(_stream, point).x if _stream_bounds.has_point(point) else INF


## The middle of the bridge's deck. It leads along Z.
func bridge_place() -> Transform3D:
	_prepare()
	return _bridge


## The points of the long walk through the wilds.
func loop_course() -> PackedVector3Array:
	_prepare()
	return _loop


## Where the shipyard stands on the beach (x and z), and the direction of its slipway in radians.
func shipyard_place() -> Vector3:
	var out := Vector2.from_angle(deg_to_rad(dock_angle + shipyard_angle))
	# Across the beach, which does not always run at right angles to the way from the middle.
	var a := Vector2.from_angle(out.angle() - 0.07)
	var b := Vector2.from_angle(out.angle() + 0.07)
	var along := (b * shore_radius(b.angle()) - a * shore_radius(a.angle())).normalized()
	var sea := along.orthogonal()
	if sea.dot(out) < 0.0:
		sea = -sea
	var spot := out * shore_radius(out.angle()) - sea * (YARD_HALF.y + 2.4)
	return Vector3(spot.x, spot.y, atan2(sea.x, sea.y))


## Which house is the fish shop, or -1. It is the one nearest to the jetty, but never the hall.
func shop_index() -> int:
	var best := -1
	if village and fish_shop:
		var houses := house_places()
		for i in range(1, houses.size()):
			if best < 0 or _way_from_jetty(houses[i]) < _way_from_jetty(houses[best]):
				best = i
	return best


func _way_from_jetty(house: Vector3) -> float:
	return dock_shore().distance_to(Vector2(house.x, house.y))


## Every sight as its Sight, its place on the ground, and the trail that leads there.
func sights() -> Array[Array]:
	_prepare()
	var found: Array[Array] = []
	if can_land:
		found.append([landmark, _pads[0], _paths[0]])
		found.append([second_sight, _pads[1], _paths[1]])
		for i in more_sights.size():
			found.append([int(more_sights[i].z), _pads[2 + i], _paths[_paths.size() - more_sights.size() + i]])
	return found


## The trail that starts at a jetty.
func dock_path(dock: int) -> PackedVector3Array:
	_prepare()
	return _paths[_dock_paths[dock]]


## The side streets of the village.
func lanes() -> Array[PackedVector3Array]:
	_prepare()
	return _paths.slice(2, 2 + village_lanes.size()) if village else []


## Trails as points on the ground. The first one leads from the jetty to the landmark,
## the second to the other sight. The streets of a village follow, then the way to the shipyard, the trails
## from the other jetties, and those to further sights.
func paths() -> Array[PackedVector3Array]:
	_prepare()
	return _paths


## Middle of the village square.
func square_place() -> Vector3:
	_prepare()
	return _square


## Where the shed beside a jetty stands.
func shed_place(dock: int) -> Vector2:
	_prepare()
	return _sheds[dock]


## Beside the start of the trail, on either side, and as far inland as it takes to stand on dry ground.
func _find_shed(dock: int) -> Vector2:
	var out := dock_direction(dock)
	var start := _paths[_dock_paths[dock]][0]
	var best := Vector2.ZERO
	var driest := -INF
	for side: float in [-1.0, 1.0]:
		for i in 12:
			var spot := Vector2(start.x, start.z) + out.orthogonal() * side * 3.4 - out * (0.8 + 0.4 * i)
			if trail_distance(spot) < SHED_HALF.x + 0.9:
				continue
			var lowest := INF
			for x: float in [-1.0, 1.0]:
				for y: float in [-1.0, 1.0]:
					lowest = minf(lowest, _wild_height(spot + out.orthogonal() * x * SHED_HALF.x + out * y * SHED_HALF.y))
			if lowest > 0.7:
				return spot
			if lowest > driest:
				driest = lowest
				best = spot
	return best


func _pad_radius(index: int) -> float:
	if _kind_of(index) == Sight.LIGHTHOUSE:
		return LIGHTHOUSE_RADIUS
	match _kind_of(index):
		Sight.MINE: return 2.2
		Sight.CHAPEL: return 4.4
		Sight.LOOKOUT: return 2.0
	return LANDMARK_RADIUS if index == 0 else SIGHT_RADIUS


func _kind_of(pad: int) -> Sight:
	return landmark if pad == 0 else second_sight if pad == 1 else int(more_sights[pad - 2].z) as Sight


## Levels the ground under every shed and house, once it is known where they stand.
func _add_floors() -> void:
	var places := PackedVector3Array()
	var shapes := PackedVector4Array()
	for dock in dock_count():
		_sheds.append(_find_shed(dock))
		var spot := _sheds[dock]
		var out := dock_direction(dock)
		places.append(Vector3(spot.x, sample(spot).x, spot.y))
		shapes.append(Vector4(out.x, SHED_HALF.x, out.y, SHED_HALF.y))
	if shipyard_angle != 0.0:
		var yard := shipyard_place()
		places.append(Vector3(yard.x, BEACH_HEIGHT, yard.y))
		shapes.append(Vector4(sin(yard.z), YARD_HALF.x, cos(yard.z), YARD_HALF.y))
	for house in house_places():
		var spot := Vector2(house.x, house.y)
		var front := Vector2(sin(house.z), cos(house.z))
		# As high as the road that the house faces.
		places.append(Vector3(spot.x, sample(spot + front * ROAD_SETBACK).x, spot.y))
		shapes.append(Vector4(front.x, HOUSE_HALF.x, front.y, HOUSE_HALF.y))
	_floors = places
	_floor_shapes = shapes


func trail_distance(point: Vector2) -> float:
	var best := INF
	_prepare()
	for i in _paths.size():
		# The bounds are wider than the trail, so nothing outside them by "best" can be nearer.
		if best < 1000.0 and i < _path_bounds.size() and not _path_bounds[i].grow(best).has_point(point):
			continue
		best = minf(best, _nearest_on_path(_paths[i], point).x)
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
				if spot.distance_to(center) > SQUARE_RADIUS + 1.5 and spot.distance_to(center) < village_radius:
					var side := step.normalized().orthogonal()
					for way: Vector2 in [side, -side]:
						_try_house(spot + way * ROAD_SETBACK, -way)
				next += 0.5
			walked += step.length()
	for house in more_houses:
		_houses.append(Vector3(center.x + house.x, center.y + house.y, deg_to_rad(house.z)))
	return _houses


## Woods grow in patches. This tells where, but not whether the ground there is grass.
func is_wooded(point: Vector2) -> bool:
	return sin(point.x * 0.21 + shape_seed) + cos(point.y * 0.19 - shape_seed * 2.0) > 0.9 - forest * 2.4


## Whether something at a point would stand between a house and the road.
func blocks_door(point: Vector2, margin: float) -> bool:
	for house in house_places():
		var local := (point - Vector2(house.x, house.y)).rotated(house.z)
		if absf(local.x) < 0.6 + margin and local.y > 0.0 and local.y < HOUSE_HALF.y + 1.6 + margin:
			return true
	return false


func _try_house(spot: Vector2, front: Vector2) -> void:
	var out := dock_direction()
	# The waterfront stays open: a roof there would hide the boat when it leaves.
	if (spot - Vector2(_square.x, _square.z)).dot(out) > 6.0 or spot.distance_to(shed_place(0)) < 4.2:
		return
	if shipyard_angle != 0.0 and spot.distance_to(Vector2(shipyard_place().x, shipyard_place().y)) < YARD_HALF.length() + 2.2:
		return
	var side := front.orthogonal()
	for x: float in [-1.0, 0.0, 1.0]:
		for y: float in [-1.0, 0.0, 1.0]:
			var corner := spot + side * x * HOUSE_HALF.x + front * y * HOUSE_HALF.y
			if trail_distance(corner) < 0.95 or 1.0 - corner.length() / shore_radius(corner.angle()) < beach_width() * 0.7:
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
	if not can_land:
		return
	var dock := deg_to_rad(dock_angle)
	var stops := PackedVector3Array([_trail_start(0)])
	if village:
		var middle := dock_direction() * (shore_radius(dock) - beach_width() * radius - 8.5)
		_square = Vector3(middle.x, BEACH_HEIGHT * 1.35, middle.y)
		stops.append(_square)
	for spot: Vector2 in [landmark_spot, second_spot]:
		var angle := dock + deg_to_rad(spot.x)
		var place := Vector2.from_angle(angle) * shore_radius(angle) * spot.y
		_pads.append(Vector3(place.x, _wild_height(place), place.y))
		_paths.append(_make_path(stops, _pads[-1], _pad_radius(_pads.size() - 1)))
	if village:
		# Side streets, left and right of the square.
		for turn: float in village_lanes:
			var end := -dock_direction().rotated(deg_to_rad(turn)) * village_radius
			_paths.append(_make_path(PackedVector3Array([_square]), _square + Vector3(end.x, 0, end.y)))
	if shipyard_angle != 0.0:
		var yard := shipyard_place()
		# To the side of the yard that is nearer to the jetty.
		var aside := Vector2(cos(yard.z), -sin(yard.z))
		if aside.dot(Vector2(stops[0].x, stops[0].z) - Vector2(yard.x, yard.y)) < 0.0:
			aside = -aside
		var gate := Vector2(yard.x, yard.y) + aside * YARD_HALF.x * 0.8
		_paths.append(_make_path(PackedVector3Array([stops[0]]), Vector3(gate.x, BEACH_HEIGHT, gate.y)))
	_dock_paths.append(0)
	for i in range(1, dock_count()):
		_dock_paths.append(_paths.size())
		_paths.append(_make_path(PackedVector3Array([_trail_start(i)]), _pads[0], _pad_radius(0)))
	if stream.size() > 1:
		_dig_stream()
	if loop_trail.size() > 1:
		_add_loop()
	for sight in more_sights:
		var angle := dock + deg_to_rad(sight.x)
		var place := Vector2.from_angle(angle) * shore_radius(angle) * sight.y
		_pads.append(Vector3(place.x, _wild_height(place), place.y))
		if int(sight.z) == Sight.LAKE:
			_dig_lake(_pads.size() - 1)
			continue
		if int(sight.z) == Sight.LOOKOUT and not _loop.is_empty() and climb_trail.size() > 1:
			var climb := climb_trail.duplicate()
			var fork := _nearest_point(_loop, climb[0])
			climb[0] = Vector2(fork.x, fork.z)
			climb.append(place)
			_paths.append(_wild_trail(climb, fork.y, _pads[-1].y, 26))
			continue
		# From the nearest jetty, but not through the village.
		var nearest := _trail_start(0)
		for i in range(1, dock_count()):
			var other := _trail_start(i)
			if village and nearest == _trail_start(0) or other.distance_to(_pads[-1]) < nearest.distance_to(_pads[-1]):
				nearest = other
		if not _loop.is_empty():
			nearest = _nearest_point(_loop, place)
			if int(sight.z) == Sight.MINE:
				# Carts must get in and out: it is dug into the foot of the mountain, on a level with the walk,
				# and the hillside above is cut away for it.
				_pads[-1].y = minf(_pads[-1].y, nearest.y + 0.2)
		_paths.append(_make_path(PackedVector3Array([nearest]), _pads[-1], _pad_radius(_pads.size() - 1)))
	for path in _paths:
		_path_bounds.append(_bounds_of(path, TRAIL_REACH))
	_add_floors()


static func _bounds_of(course: PackedVector3Array, reach: float) -> Rect2:
	var bounds := Rect2(course[0].x, course[0].z, 0.0, 0.0)
	for spot in course:
		bounds = bounds.expand(Vector2(spot.x, spot.z))
	return bounds.grow(reach)


static func _nearest_point(course: PackedVector3Array, to: Vector2) -> Vector3:
	var best := course[0]
	for spot in course:
		if Vector2(spot.x, spot.z).distance_squared_to(to) < Vector2(best.x, best.z).distance_squared_to(to):
			best = spot
	return best


## Evenly spaced points on a smooth line through all stops.
static func _smooth_line(stops: PackedVector2Array) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = TRAIL_STEP * 0.25
	for i in stops.size():
		var along := (stops[mini(i + 1, stops.size() - 1)] - stops[maxi(i - 1, 0)]) / 6.0
		curve.add_point(stops[i], -along, along)
	var steps := maxi(roundi(curve.get_baked_length() / TRAIL_STEP), 2)
	var line := PackedVector2Array()
	for i in steps + 1:
		line.append(curve.sample_baked(curve.get_baked_length() * i / steps))
	return line


## A trail through the hills, as even as "evenness" turns of smoothing make it.
func _wild_trail(stops: PackedVector2Array, from_height: float, to_height: float, evenness: int) -> PackedVector3Array:
	var trail := PackedVector3Array()
	for spot in _smooth_line(stops):
		trail.append(Vector3(spot.x, maxf(_wild_height(spot), BEACH_HEIGHT * 0.8), spot.y))
	trail[0].y = from_height
	trail[-1].y = to_height
	for turn in evenness:
		for i in range(1, trail.size() - 1):
			trail[i].y = (trail[i - 1].y + trail[i].y * 2.0 + trail[i + 1].y) * 0.25
	return trail


## Water only ever flows down. Where the land drops quickly there is a waterfall.
func _dig_stream() -> void:
	var line := _smooth_line(stream)
	var height := INF
	for i in line.size() - 1:
		for half: float in [0.0, 0.5]:
			var spot := line[i].lerp(line[i + 1], half)
			# It stays above the sea until it gets there.
			var land := _wild_height(spot)
			height = maxf(minf(height, land - 0.3), 0.1) if land > 0.1 else -0.3
			_stream.append(Vector3(spot.x, height, spot.y))
	_stream_bounds = _bounds_of(_stream, STREAM_HALF + STREAM_BANK)


## The long walk is cut into pieces, because most of the island is far away from most of them.
func _add_loop() -> void:
	var nearest := func(to: Vector2) -> Vector3:
		var best := _paths[0][0]
		for path in _paths:
			var spot := _nearest_point(path, to)
			if Vector2(spot.x, spot.z).distance_to(to) < Vector2(best.x, best.z).distance_to(to):
				best = spot
		return best
	var stops := loop_trail.duplicate()
	var from: Vector3 = nearest.call(stops[0])
	var to: Vector3 = nearest.call(stops[-1])
	stops[0] = Vector2(from.x, from.z)
	stops[-1] = Vector2(to.x, to.z)
	_loop = _wild_trail(stops, from.y, to.y, 14)
	_add_bridge()
	var piece := 12
	for i in range(0, _loop.size() - 1, piece):
		# No piece may be too short to be a trail.
		var end := i + piece + 1 if i + piece * 1.5 < _loop.size() else _loop.size()
		_paths.append(_loop.slice(i, end))
		if end == _loop.size():
			break


## Where the long walk crosses the stream, it becomes level and stays above the water.
func _add_bridge() -> void:
	for i in _loop.size() - 1:
		var a := Vector2(_loop[i].x, _loop[i].z)
		var b := Vector2(_loop[i + 1].x, _loop[i + 1].z)
		for j in _stream.size() - 1:
			var crossing: Variant = Geometry2D.segment_intersects_segment(a, b, Vector2(_stream[j].x, _stream[j].z), Vector2(_stream[j + 1].x, _stream[j + 1].z))
			if crossing == null:
				continue
			var middle: Vector2 = crossing
			var height := _stream[j].y + BRIDGE_HEIGHT
			for k in _loop.size():
				var away := middle.distance_to(Vector2(_loop[k].x, _loop[k].z))
				_loop[k].y = lerpf(height, _loop[k].y, smoothstep(BRIDGE_HALF + 1.0, BRIDGE_HALF + 7.0, away))
			_bridge = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3(middle.x, height, middle.y))
			return


## Fills the lake up to a height that suits the land around it, and leads a trail to it from the
## nearest street or jetty.
func _dig_lake(pad: int) -> void:
	_lake = _pads[pad]
	var rim := 0.0
	for i in 24:
		var angle := TAU * i / 24.0
		rim += _wild_height(Vector2(_lake.x, _lake.z) + Vector2.from_angle(angle) * lake_shore(angle)) / 24.0
	# The bed stays above the sea, or the sea would show in it.
	_lake.y = maxf(rim - LAKE_BANK, LAKE_DEPTH + 0.6)
	_pads[pad] = _lake
	var from := _trail_start(0)
	for street in lanes():
		if street[-1].distance_to(_lake) < from.distance_to(_lake):
			from = street[-1]
	var way := Vector2(from.x - _lake.x, from.z - _lake.z).angle()
	var landing := Vector2(_lake.x, _lake.z) + Vector2.from_angle(way) * (lake_shore(way) + 0.9)
	_lake_landing = Vector3(landing.x, _lake.y + LAKE_BANK, landing.y)
	_paths.append(_make_path(PackedVector3Array([from]), _lake_landing, 1.5))


## Where a trail leaves the beach at a jetty.
func _trail_start(dock: int) -> Vector3:
	var start := dock_shore(dock) * (1.0 - beach_width() * 0.8)
	return Vector3(start.x, _wild_height(start), start.y)


## A curved trail that climbs evenly from the beach.
## All stops but the last are crossed in a straight line. It is level within a distance from the goal.
func _make_path(stops: PackedVector3Array, goal: Vector3, level := 0.0) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in stops.size() - 1:
		for step in 5:
			path.append(stops[i].lerp(stops[i + 1], step / 5.0))
	var start := Vector2(stops[-1].x, stops[-1].z)
	var end := Vector2(goal.x, goal.z)
	var bend := start.lerp(end, 0.5) + (end - start).orthogonal() * 0.22
	var from_height := stops[-1].y
	var arrival := maxf(1.0 - level / maxf(start.distance_to(end), 0.1), 0.6)
	for i in PATH_STEPS + 1:
		var t := float(i) / PATH_STEPS
		var spot := start.lerp(bend, t).lerp(bend.lerp(end, t), t)
		# Roads stay level until they have left the village.
		var leave := 0.35 if village else 0.0
		var climb := clampf((t - leave) / (arrival - leave), 0.0, 1.0)
		path.append(Vector3(spot.x, lerpf(from_height, goal.y, climb), spot.y))
	if start.distance_to(end) > LONG_TRAIL:
		_follow_ground(path, stops.size() * 5 - 5, level)
	return path


## A long trail that climbed evenly would run through trenches and over dams. This one goes with
## the hills instead, as gently as possible.
func _follow_ground(path: PackedVector3Array, from: int, level: float) -> void:
	var to := path.size() - 1
	while to > from + 1 and Vector2(path[to - 1].x - path[-1].x, path[to - 1].z - path[-1].z).length() < level:
		to -= 1
		path[to].y = path[-1].y
	for i in range(from + 1, to):
		path[i].y = maxf(_wild_height(Vector2(path[i].x, path[i].z)), BEACH_HEIGHT * 0.8)
	for turn in 5:
		for i in range(from + 1, to):
			path[i].y = (path[i - 1].y + path[i].y * 2.0 + path[i + 1].y) * 0.25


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

	# Beaches and cliffs are as wide in metres on a large island as on a small one.
	var narrow := beach_width() / BEACH_WIDTH
	var beach := minf(inland / beach_width(), 1.0) * BEACH_HEIGHT
	# A narrow ledge at the waterline, then a wall of rock.
	var wall := peak * (0.24 + 0.2 * _noise.get_noise_2dv(point * 7.0))
	var cliff := minf(inland / (0.025 * narrow), 1.0) * 0.25 + wall * smoothstep(0.025 * narrow, 0.085 * narrow, inland)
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
