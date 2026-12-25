class_name SeaChart
extends RefCounted
## Decides where things lie at sea, by the logic of a real one: boats keep to routes between the
## jetties, reefs trail off headlands, shoals rise further out, and ships were lost where a shoal
## comes near a route. Buoys face the boats that pass.

## Half the width of the routes, which stay free of rocks.
const FAIRWAY := 15.0
## Where the straight way out of a harbour ends, measured from the berth.
const WAY_OUT := 60.0

## A group of rocks: where, how big the largest one is, how far apart they lie, and how many.
class Rocks:
	var spot: Vector2
	var size: float
	var room: float
	var count: int
	var has_stack: bool

## An island and where its middle is.
class Land:
	var island: Island
	var center: Vector2

## One of the jetties of an island.
class Harbour:
	var land: Land
	var dock: int

## A ship on the rocks, with its stern towards "stern".
class Wreck:
	var spot: Vector2
	var stern: Vector2

## Fish that swim their rounds together. FishSchools tells what the kinds look like.
class School:
	## The middle of the round, its radius, and two angles that give it its shape.
	var spot: Vector2
	var radius: float
	var bends: Vector2
	var kind: int
	var count: int
	var luck: int

## The seed that all of this came from.
var layout_seed := 0
var routes: Array[PackedVector2Array] = []
var rocks: Array[Rocks] = []
## Where the seabed rises: x, z and radius.
var banks := PackedVector3Array()
var wrecks: Array[Wreck] = []
## Buoys that warn of rocks, and pairs that mark the way into a harbour. Coming from the sea,
## the red one is on the left and the green one on the right.
var danger_buoys := PackedVector2Array()
var red_buoys := PackedVector2Array()
var green_buoys := PackedVector2Array()
var logs := PackedVector2Array()
var net_floats := PackedVector2Array()
var schools: Array[School] = []

var _islands: Array[Land] = []
var _harbours: Array[Harbour] = []
var _start: Vector2
var _clearance: float
var _rng := RandomNumberGenerator.new()


func _init(islands: Array[Land], start: Vector2, start_clearance: float, from_seed: int) -> void:
	_islands = islands
	_start = start
	_clearance = start_clearance
	layout_seed = from_seed
	_rng.seed = from_seed
	for land in islands:
		for dock in land.island.dock_count():
			var harbour := Harbour.new()
			harbour.land = land
			harbour.dock = dock
			_harbours.append(harbour)
	_plan_routes()


## Rocks in a line off each headland, smaller and lonelier the further out they are.
func plan_reefs(headlands: int) -> void:
	for island in _islands:
		# None off islets, which are obstacles enough, and more off the largest island.
		for angle in _headlands(island.island, roundi(headlands * clampf(island.island.radius / 45.0 - 0.3, 0.0, 2.0))):
			var length := _rng.randi_range(2, 4)
			var bend := _rng.randf_range(-0.12, 0.12)
			var end := Vector2.INF
			for i in length:
				var out := Vector2.from_angle(angle + bend * i)
				var spot := island.center + out * (island.island.shore_radius(angle) + 13.0 + i * _rng.randf_range(12.0, 15.0))
				var part := float(i) / length
				if _add_rocks(spot, lerpf(2.9, 1.5, part), lerpf(6.0, 4.0, part), _rng.randi_range(2, 4), i == 1 and _rng.randf() < 0.5):
					end = spot
			# Only worth a warning where boats come by.
			if end != Vector2.INF and _distance_to_route(end) < 90.0:
				_warn(end, 8.0)


## Banks out at sea, close enough to a route to matter. The first one can be seen from the start.
func plan_shoals(count: int, wreck_count: int) -> void:
	var middles := PackedVector2Array()
	for i in count:
		for attempt in 400:
			var spot := _start + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 130.0
			if i > 0:
				spot = _somewhere_on_a_route() + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(48.0, 130.0)
			var off := _distance_to_route(spot)
			if off < 48.0 or off > 130.0 or spot.distance_to(_start) < _clearance + 34.0 or _distance_to_shore(spot) < 75.0:
				continue
			if Array(middles).any(func(other: Vector2) -> bool: return other.distance_to(spot) < 190.0):
				continue
			middles.append(spot)
			break
	for i in middles.size():
		var middle := middles[i]
		banks.append(Vector3(middle.x, middle.y, 90.0))
		# A bank is long and narrow, not round.
		var along := Vector2.from_angle(_rng.randf() * PI)
		var towards := (_nearest_on_route(middle) - middle).normalized()
		var wreck_spot := middle + towards * 25.0
		var has_wreck := i > 0 and i <= wreck_count
		if has_wreck:
			var wreck := Wreck.new()
			wreck.spot = wreck_spot
			wreck.stern = towards
			wrecks.append(wreck)
		_add_rocks(middle, 3.1, 7.5, 5, i % 2 == 0)
		for j in _rng.randi_range(3, 5):
			var spot := middle + along * _rng.randf_range(-32.0, 32.0) + along.orthogonal() * _rng.randf_range(-12.0, 12.0)
			if not has_wreck or spot.distance_to(wreck_spot) > 15.0:
				_add_rocks(spot, _rng.randf_range(1.6, 2.6), 6.0, _rng.randi_range(2, 4), false)
		_warn(middle, 16.0)


## Groups set by hand: x, z and the size of the largest rock.
func add_rocks(places: PackedVector3Array) -> void:
	for i in places.size():
		var size := places[i].z
		if not _add_rocks(Vector2(places[i].x, places[i].y), size, size * 1.9, 3 + i % 3, i % 2 == 0):
			push_warning("No room for the rocks at %s." % places[i])


## A pair of buoys on both sides of the way into every harbour.
func plan_harbours() -> void:
	for harbour in _harbours:
		var berth := _berth(harbour)
		var out := _way_out(harbour)
		var gate := berth + out * 38.0
		# "out" points to sea, so this is the right hand of somebody coming in.
		var right := Vector2(out.y, -out.x)
		if _distance_to_shore(gate + right * 9.0) < 5.0 or _distance_to_shore(gate - right * 9.0) < 5.0:
			continue
		green_buoys.append(gate + right * 9.0)
		red_buoys.append(gate - right * 9.0)


## Logs come from forests: they drift near wooded shores, and gather where there are more trees.
func plan_logs(count: int) -> void:
	var trees := 0.0
	for island in _islands:
		trees += island.island.forest * island.island.radius
	for island in _islands:
		for i in roundi(count * island.island.forest * island.island.radius / maxf(trees, 0.01)):
			for attempt in 30:
				var angle := _rng.randf() * TAU
				# Squared, so that most of them stay close to the shore.
				var off := 6.0 + pow(_rng.randf(), 2.0) * 45.0
				var spot := island.center + Vector2.from_angle(angle) * (island.island.shore_radius(angle) + off)
				if _is_free(spot, 5.0) and _distance_to_route(spot) > 6.0:
					logs.append(spot)
					break


## Floats hang in rows over the nets of the village's fishermen, off their harbour.
func plan_nets(count: int) -> void:
	for harbour in _harbours:
		var island := harbour.land
		if not island.island.village or harbour.dock > 0:
			continue
		for i in count:
			for attempt in 60:
				var out := _way_out(harbour).rotated(_rng.randf_range(0.45, 1.3) * (1.0 if i % 2 else -1.0))
				var row := PackedVector2Array()
				var spot := island.center + out * (island.island.shore_radius(out.angle()) + _rng.randf_range(20.0, 60.0))
				var step := Vector2.from_angle(_rng.randf() * TAU) * 5.5
				for j in 5:
					row.append(spot)
					spot += step
					step = step.rotated(0.14)
				if Array(row).all(func(place: Vector2) -> bool:
						return _is_free(place, 6.0) and _distance_to_route(place) > 9.0 and _distance_to_shore(place) > 5.0):
					net_floats.append_array(row)
					break


## Fish gather along shores and around reefs, and cross the routes, where boats meet them. One
## school lives near every harbour, to be seen from the jetty.
func plan_fish(count: int) -> void:
	for i in _harbours.size() + count:
		var is_home := i < _harbours.size()
		var school := School.new()
		school.luck = _rng.randi()
		# Mostly large schools; now and then a few larger fish.
		if not is_home and i % 5 == 0:
			school.kind = 2
			school.count = _rng.randi_range(5, 9)
		else:
			school.kind = 0 if is_home else i % 2
			school.count = _rng.randi_range(300, 520) if school.kind == 0 else _rng.randi_range(200, 340)
		for attempt in 80:
			school.radius = _rng.randf_range(9.0, 14.0) if is_home else _rng.randf_range(11.0, 22.0)
			school.bends = Vector2(_rng.randf(), _rng.randf()) * TAU
			if is_home or (i % 4 == 0 and not _islands.is_empty()):
				var land := _harbours[i].land if is_home else _islands[_rng.randi() % _islands.size()]
				var angle := _way_out(_harbours[i]).angle() + _rng.randf_range(0.15, 0.4) * (1.0 if _rng.randf() < 0.5 else -1.0) \
						if is_home else _rng.randf() * TAU
				school.spot = land.center + Vector2.from_angle(angle) \
						* (land.island.shore_radius(angle) + school.radius * 1.15 + _rng.randf_range(14.0, 18.0 if is_home else 30.0))
			elif i % 4 == 1 and not rocks.is_empty():
				var reef := rocks[_rng.randi() % rocks.size()]
				school.spot = reef.spot + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, reef.room + 30.0)
			elif not routes.is_empty():
				school.spot = _somewhere_on_a_route() + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 40.0)
			if _has_room(school):
				schools.append(school)
				break


func _has_room(school: School) -> bool:
	for other in schools:
		if other.spot.distance_to(school.spot) < other.radius + school.radius + 12.0:
			return false
	for i in 24:
		var spot := school.spot + FishSchools.way_at(school, TAU * i / 24.0)
		if _distance_to_shore(spot) < 11.0 or not _is_free(spot, 5.0):
			return false
	return true


func _plan_routes() -> void:
	var ends := PackedVector2Array()
	var nearest := 0
	for harbour in _harbours:
		var berth := _berth(harbour)
		var end := berth + _way_out(harbour) * WAY_OUT
		# Shorter where another island is in the way, as in an archipelago.
		while _distance_to_shore(end) < FAIRWAY and end.distance_to(berth) > 12.0:
			end = end.move_toward(berth, 6.0)
		routes.append(PackedVector2Array([berth, end]))
		ends.append(end)
		if berth.distance_to(_start) < _berth(_harbours[nearest]).distance_to(_start):
			nearest = ends.size() - 1
	if ends.is_empty():
		return
	routes.append(_route(_start, ends[nearest]))
	routes.append(PackedVector2Array([_start, _berth(_harbours[nearest])]))
	# From each harbour to the one nearest to the start, and to the two next ones on other islands.
	var known := {}
	for i in ends.size():
		var others := range(ends.size()).filter(func(j: int) -> bool: return _harbours[j].land != _harbours[i].land)
		others.sort_custom(func(a: int, b: int) -> bool: return ends[a].distance_to(ends[i]) < ends[b].distance_to(ends[i]))
		others.resize(mini(others.size(), 2))
		if _harbours[i].dock == 0 and _harbours[i].land != _harbours[nearest].land and nearest not in others:
			others.append(nearest)
		for j: int in others:
			var pair := Vector2i(mini(i, j), maxi(i, j))
			if not known.has(pair):
				known[pair] = true
				routes.append(_route(ends[pair.x], ends[pair.y]))


## The straight line, with a detour around every island in the way.
func _route(from: Vector2, to: Vector2, depth := 0) -> PackedVector2Array:
	for island in _islands:
		var middle := island.center
		var closest := Geometry2D.get_closest_point_to_segment(middle, from, to)
		var room := island.island.radius * 1.35 + 14.0
		if depth < 7 and closest.distance_to(middle) < room and closest != from and closest != to:
			var aside := (closest - middle).normalized()
			if aside == Vector2.ZERO:
				aside = (to - from).orthogonal().normalized()
			var corner := middle + aside * room * 1.25
			var way := _route(from, corner, depth + 1)
			way.append_array(_route(corner, to, depth + 1).slice(1))
			return way
	return PackedVector2Array([from, to])


## The angles at which the coast reaches out furthest, away from the harbour.
func _headlands(island: Island, count: int) -> PackedFloat32Array:
	var angles := []
	for i in 72:
		var angle := TAU * i / 72.0
		var here := island.shore_radius(angle)
		if island.wildness(angle) > 0.7 and here >= island.shore_radius(angle - TAU / 72.0) and here > island.shore_radius(angle + TAU / 72.0):
			angles.append(angle)
	angles.sort_custom(func(a: float, b: float) -> bool: return island.shore_radius(a) > island.shore_radius(b))
	var found := PackedFloat32Array()
	for angle: float in angles:
		if found.size() < count and Array(found).all(func(other: float) -> bool: return absf(angle_difference(angle, other)) > 0.7):
			found.append(angle)
	return found


func _add_rocks(spot: Vector2, size: float, room: float, count: int, has_stack: bool) -> bool:
	var reach := room + size
	if spot.distance_to(_start) < _clearance + reach or _distance_to_route(spot) < FAIRWAY + reach:
		return false
	if _distance_to_shore(spot) < reach + 2.0 or not _is_free(spot, reach * 0.8):
		return false
	var group := Rocks.new()
	group.spot = spot
	group.size = size
	group.room = room
	group.count = count
	group.has_stack = has_stack
	rocks.append(group)
	return true


## A buoy between the rocks and the boats that pass them, clear of every rock.
func _warn(danger: Vector2, off: float) -> void:
	var goal := _nearest_on_route(danger)
	var towards := (goal - danger).normalized()
	while off < danger.distance_to(goal) - 8.0:
		var spot := danger + towards * off
		if _is_free(spot, 4.0) and _distance_to_shore(spot) > 6.0:
			danger_buoys.append(spot)
			return
		off += 2.0


func _is_free(spot: Vector2, margin: float) -> bool:
	for group in rocks:
		if group.spot.distance_to(spot) < group.room + group.size + margin:
			return false
	for wreck in wrecks:
		if wreck.spot.distance_to(spot) < 7.0 + margin:
			return false
	for island in _islands:
		for stack in island.island.stack_places():
			if (island.center + Vector2(stack.x, stack.y)).distance_to(spot) < stack.z + margin * 0.5:
				return false
	return true


func _distance_to_shore(spot: Vector2) -> float:
	var nearest := INF
	for island in _islands:
		var from := spot - island.center
		nearest = minf(nearest, from.length() - island.island.shore_radius(from.angle()))
	return nearest


func _distance_to_route(spot: Vector2) -> float:
	return _nearest_on_route(spot).distance_to(spot)


func _nearest_on_route(spot: Vector2) -> Vector2:
	var nearest := Vector2.INF
	for route in routes:
		for i in route.size() - 1:
			var point := Geometry2D.get_closest_point_to_segment(spot, route[i], route[i + 1])
			if nearest == Vector2.INF or point.distance_to(spot) < nearest.distance_to(spot):
				nearest = point
	return nearest


func _way_out(harbour: Harbour) -> Vector2:
	return harbour.land.island.dock_direction(harbour.dock)


## Where the boat lies at the jetty.
func _berth(harbour: Harbour) -> Vector2:
	var spot := IslandScenery.berth(harbour.land.island, false, harbour.dock).origin
	return harbour.land.center + Vector2(spot.x, spot.z)


func _somewhere_on_a_route() -> Vector2:
	var route := routes[_rng.randi() % routes.size()]
	var leg := _rng.randi() % (route.size() - 1)
	return route[leg].lerp(route[leg + 1], _rng.randf())


func harbours() -> Array[Harbour]:
	return _harbours


func lands() -> Array[Land]:
	return _islands


func center_of(island: Island) -> Vector2:
	for land in _islands:
		if land.island == island:
			return land.center
	return Vector2.INF
