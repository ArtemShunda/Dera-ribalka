class_name VillageRoads
extends RefCounted
## The streets of a village as a net of points, in real metres, to find the way from one place
## to another. People keep to the right.

const SPACING := 1.3
const ASIDE := 0.55

## How far to the right people keep. Nobody does in a room.
var aside := ASIDE
var _net := AStar3D.new()
## Points on wooden decks, which are not on the ground.
var _decks := {}
var _height: Callable
## Things beside a street that nobody brushes against when they keep to the right: x, z and radius.
var _kept_off := PackedVector3Array()


## "height" tells the ground at (x, z).
func _init(height: Callable) -> void:
	_height = height


func keep_off(place: Vector3, radius: float) -> void:
	_kept_off.append(Vector3(place.x, place.z, radius))


## A street, joined to whatever is already there at its ends.
func add_street(points: PackedVector3Array, is_deck := false) -> void:
	var last := -1
	for i in points.size():
		var steps := 1 if i == 0 else maxi(ceili(points[i - 1].distance_to(points[i]) / SPACING), 1)
		for step in range(1, steps + 1):
			var place := points[i] if i == 0 else points[i - 1].lerp(points[i], float(step) / steps)
			var id := -1
			if not is_deck:
				place.y = _height.call(place.x, place.z)
			if _net.get_point_count() > 0:
				var near := _net.get_closest_point(place)
				if near != last and _net.get_point_position(near).distance_to(place) < SPACING * 0.45:
					id = near
			if id < 0:
				id = _net.get_available_point_id()
				_net.add_point(id, place)
				if is_deck:
					_decks[id] = true
			if last >= 0 and last != id:
				_net.connect_points(last, id)
			last = id


## How high the ground is at a place.
func ground(place: Vector3) -> float:
	return _height.call(place.x, place.z)


## How far a place is from the nearest point of any street.
func distance_to(place: Vector3) -> float:
	return _net.get_point_position(_net.get_closest_point(place)).distance_to(place)


## A way from the nearest street to a place beside it.
func add_branch(place: Vector3, is_deck := false) -> void:
	var near := _net.get_closest_point(place)
	add_street(PackedVector3Array([_net.get_point_position(near), place]), is_deck)


## "around" is a place to keep away from, if there is another way.
func route(from: Vector3, to: Vector3, around := Vector3.INF) -> PackedVector3Array:
	var start := _net.get_closest_point(from)
	var end := _net.get_closest_point(to)
	var ids := PackedInt64Array()
	if around.is_finite():
		var closed: Array[int] = []
		for id in _net.get_point_ids():
			if id != start and id != end and _net.get_point_position(id).distance_to(around) < 1.0:
				_net.set_point_disabled(id)
				closed.append(id)
		ids = _net.get_id_path(start, end)
		for id in closed:
			_net.set_point_disabled(id, false)
	if ids.is_empty():
		ids = _net.get_id_path(start, end)
	var course := PackedVector3Array([from])
	for i in ids.size():
		var place := _net.get_point_position(ids[i])
		# Nobody walks back to the point behind them to begin.
		if i == 0 and ids.size() > 1 and from.distance_to(_net.get_point_position(ids[1])) < place.distance_to(_net.get_point_position(ids[1])):
			continue
		if i > 1 and i < ids.size() - 2:
			var ahead := _net.get_point_position(ids[i + 1]) - _net.get_point_position(ids[i - 1])
			place += ahead.normalized().cross(Vector3.UP) * aside
			for thing in _kept_off:
				var away := Vector2(place.x - thing.x, place.z - thing.y)
				if away.length() < thing.z:
					away = away.normalized() * thing.z
					place.x = thing.x + away.x
					place.z = thing.y + away.y
			if not _decks.has(ids[i]):
				place.y = _height.call(place.x, place.z)
		if place.distance_to(course[-1]) > 0.05:
			course.append(place)
	if to.distance_to(course[-1]) > 0.05:
		course.append(to)
	return course


## All connections, to check that nothing stands in the way.
func stretches() -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	for id in _net.get_point_ids():
		for other in _net.get_point_connections(id):
			if other > id:
				found.append(PackedVector3Array([_net.get_point_position(id), _net.get_point_position(other)]))
	return found
