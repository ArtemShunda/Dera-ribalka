class_name IslandDrawing
extends MapDrawing
## Draws the map of a single island, true to scale: height lines, trails, woods, houses and sights
## are where the player finds them. The sea around it comes from the SeaChart.

## Metres of sea around the island and its jetties.
const ROOM_AROUND := 9.0
## How many squares the ground is measured in, across the longer side of the island.
const SQUARES := 84
const NAMES := {
	Island.Sight.LIGHTHOUSE: "Lighthouse",
	Island.Sight.CABIN: "Cabin",
	Island.Sight.STONE_CIRCLE: "Standing stones",
	Island.Sight.WRECK: "Old wreck",
	Island.Sight.CAMP: "Camp",
	Island.Sight.LAKE: "Lake",
	Island.Sight.MINE: "Old mine",
	Island.Sight.CHAPEL: "Chapel ruin",
	Island.Sight.LOOKOUT: "Lookout",
}

var _land: SeaChart.Land
var _island: Island


func _init(chart: SeaChart, land: SeaChart.Land, size: Vector2) -> void:
	super(chart, size)
	_land = land
	_island = land.island
	anchor = land.center
	for place in _spots:
		place.enlarged = 1.0
	var bounds := Rect2()
	for i in 90:
		var angle := TAU * i / 90.0
		bounds = bounds.expand(Vector2.from_angle(angle) * _island.shore_radius(angle))
	for dock in _island.dock_count():
		bounds = bounds.expand(_jetty_end(dock))
	for stack in _island.stack_places():
		bounds = bounds.expand(Vector2(stack.x, stack.y))
	bounds = bounds.grow(ROOM_AROUND)
	_middle = land.center + bounds.get_center()
	_scale = minf(size.x / bounds.size.x, size.y / bounds.size.y)


func on_paper(spot: Vector2) -> Vector2:
	return (spot - _middle) * _scale + _size * 0.5


func off_paper(point: Vector2) -> Vector2:
	return (point - _size * 0.5) / _scale + _middle


func _draw() -> void:
	_pen = MapPen.new(self, _island.shape_seed + 200)
	_taken.clear()
	_draw_water()
	for bank in _chart.banks:
		if _is_in_view(Vector2(bank.x, bank.y), bank.z):
			_draw_shoal(bank)
	for group in _chart.rocks:
		if _is_in_view(group.spot, 10.0):
			_draw_rocks(group)
	for wreck in _chart.wrecks:
		if _is_in_view(wreck.spot, 10.0):
			_draw_wreck(on_paper(wreck.spot))
	for spots: Array in [[_chart.danger_buoys, YELLOW], [_chart.red_buoys, RED], [_chart.green_buoys, GREEN]]:
		for spot: Vector2 in spots[0]:
			if _is_in_view(spot, 5.0):
				_draw_buoy(on_paper(spot), spots[1])
	for land in _lands():
		if land != _land:
			_draw_island(land)
			if land.island.can_land:
				_label(land.island.title, on_paper(land.center) + Vector2(0, land.island.radius * _scale * 0.5))
	_draw_ground()
	_draw_stream(_land, 0.9 * _scale)
	_draw_trails()
	_draw_lake(_land)
	_draw_things()
	_draw_ornaments()
	_draw_waves()
	_pen.finish()


## This island and all others that are at least partly on the paper.
func _lands() -> Array[SeaChart.Land]:
	return _chart.lands().filter(func(land: SeaChart.Land) -> bool: return _is_in_view(land.center, land.island.radius * 1.3))


func _is_in_view(spot: Vector2, reach: float) -> bool:
	return Rect2(Vector2.ZERO, _size).grow(reach * _scale).has_point(on_paper(spot))


func _jetty_end(dock: int) -> Vector2:
	return _island.dock_shore(dock) + _island.dock_direction(dock) * IslandScenery.JETTY_REACH_AT_SEA


## From metres around the middle of the island.
func _here(spot: Vector2) -> Vector2:
	return on_paper(_land.center + spot)


## How large houses and trees are drawn.
func _thing_size() -> float:
	return clampf(_scale * 0.45, 0.8, 2.2)


func _draw_ground() -> void:
	var coast := _coast(_land)
	# The circle that keeps waves and the compass away, in slices because the coast is uneven.
	for i in 24:
		var angle := TAU * i / 24.0
		var spot := _here(Vector2.from_angle(angle) * _island.shore_radius(angle) * 0.75)
		_taken.append(Vector3(spot.x, spot.y, _island.radius * 0.33 * _scale))
	_pen.area(coast, MapPen.PAPER)
	_pen.wash(coast, Color(_island.sand_color, 0.5), 1.5)
	for part in Geometry2D.offset_polygon(coast, -_island.beach_width() * _island.radius * _scale):
		if not Geometry2D.is_polygon_clockwise(part):
			_pen.wash(part, Color(_island.grass_color.lightened(0.12), 0.45), 2.0)
	_draw_heights()
	_pen.line(coast, 2.4, MapPen.INK, 0.9, true)
	for stack in _island.stack_places():
		var foot := _here(Vector2(stack.x, stack.y))
		_enlarge(foot, _thing_size())
		_draw_crag(foot, 3.0 + stack.z)
		_pen.base = Transform2D.IDENTITY


## A darker wash and a thin line for every step up. Lines close together are a cliff.
func _draw_heights() -> void:
	var half := _island.radius * 1.4
	var cell := half * 2.0 / SQUARES
	var count := SQUARES + 1
	var rows := []
	rows.resize(count)
	# Asking for heights takes nearly all the time, so every row is a task of its own.
	_island.paths()
	var measure := func(row: int) -> void:
		var heights := PackedFloat32Array()
		for column in count:
			heights.append(_island.sample(Vector2(column, row) * cell - Vector2.ONE * half).x)
		rows[row] = heights
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, count))

	var highest := 0.0
	for heights: PackedFloat32Array in rows:
		highest = maxf(highest, Array(heights).max())
	var step := maxf(highest / 8.0, 1.6)
	var level := Island.BEACH_HEIGHT + step * 0.8
	while level < highest:
		var next := {}
		for row in SQUARES:
			var above: PackedFloat32Array = rows[row]
			var below: PackedFloat32Array = rows[row + 1]
			for column in SQUARES:
				if maxf(maxf(above[column], above[column + 1]), maxf(below[column], below[column + 1])) <= level:
					continue
				var a := Vector3(column, row, above[column])
				var b := Vector3(column + 1, row, above[column + 1])
				var c := Vector3(column + 1, row + 1, below[column + 1])
				var d := Vector3(column, row + 1, below[column])
				_draw_higher([a, b, c], level, cell, half, next)
				_draw_higher([a, c, d], level, cell, half, next)
		_draw_height_lines(next)
		level += step


## Paints the part of a triangle that lies above a level, and notes the edge of that part in "next",
## from one point to the following one, always with the higher ground on the same side.
func _draw_higher(corners: Array[Vector3], level: float, cell: float, half: float, next: Dictionary) -> void:
	var shape := PackedVector2Array()
	var from := Vector2.INF
	var to := Vector2.INF
	for i in 3:
		var a := corners[i]
		var b := corners[(i + 1) % 3]
		if a.z > level:
			shape.append(_here(Vector2(a.x, a.y) * cell - Vector2.ONE * half))
		if (a.z > level) != (b.z > level):
			# Both neighbours must find exactly the same point, so it is always computed the same way round.
			var low := a if a.z < b.z else b
			var high := b if a.z < b.z else a
			var spot := low.lerp(high, (level - low.z) / (high.z - low.z))
			var cut := _here(Vector2(spot.x, spot.y) * cell - Vector2.ONE * half).snappedf(0.01)
			shape.append(cut)
			if a.z > level:
				from = cut
			else:
				to = cut
	_pen.facet(shape, Color(_island.rock_color, 0.13))
	if from.is_finite() and to.is_finite() and from != to:
		next[from] = to


func _draw_height_lines(next: Dictionary) -> void:
	# Lines that end somewhere come first, or they would be cut in two.
	var starts := next.keys()
	var ends := {}
	for point: Vector2 in next.values():
		ends[point] = true
	starts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return not ends.has(a) and ends.has(b))
	for start: Vector2 in starts:
		if not next.has(start):
			continue
		var way := PackedVector2Array([start])
		var point := start
		while next.has(point):
			var following: Vector2 = next[point]
			next.erase(point)
			point = following
			way.append(point)
		# Small bumps are not worth a line.
		if way.size() > 7:
			_pen.line(way, 0.9, Color(MapPen.INK, 0.42), 0.5)


func _draw_trails() -> void:
	if _island.village:
		var square := _island.square_place()
		_pen.wash(_pen.blob(_here(Vector2(square.x, square.z)), Island.SQUARE_RADIUS * _scale, 0.05), Color(_island.path_color, 0.55), 1.0)
	for path in _island.paths():
		var way := PackedVector2Array()
		for spot in path:
			way.append(_here(Vector2(spot.x, spot.z)))
		_pen.line(way, maxf(1.1 * _scale, 2.5), Color(MapPen.PAPER.lerp(_island.path_color, 0.4), 0.85), 0.6)
		_pen.dashes(way, 5.0, 4.0, 1.4, Color(MapPen.INK, 0.8))
	for dock in _island.dock_count():
		_draw_jetty(dock)


func _draw_jetty(dock: int) -> void:
	var out := _island.dock_direction(dock)
	var side := out.orthogonal() * IslandScenery.DECK_WIDTH * 0.5
	var foot := _island.dock_shore(dock) - out * 1.5
	var end := _jetty_end(dock)
	var deck := PackedVector2Array([_here(foot - side), _here(end - side), _here(end + side), _here(foot + side)])
	_pen.area(deck, MapPen.PAPER.lerp(_island.path_color, 0.45))
	for i in range(1, 7):
		_pen.line([deck[0].lerp(deck[1], i / 7.0), deck[3].lerp(deck[2], i / 7.0)], 0.8, Color(MapPen.INK, 0.7), 0.2)
	_pen.line(deck, 1.5, MapPen.INK, 0.4, true)
	var middle := _here(end)
	_taken.append(Vector3(middle.x, middle.y, 5.0 * _scale))


## Houses, sights and trees, from the back to the front, and then the names.
func _draw_things() -> void:
	var size := _thing_size()
	# Each one is where it stands, how much room it needs, how large it is, and how to draw it.
	var things: Array[Array] = []
	var add := func(spot: Vector2, room: float, large: float, draw: Callable) -> void:
		for thing in things:
			if spot.distance_to(thing[0]) < room + thing[1]:
				return
		things.append([spot, room, large, draw])
	var labels: Array[Array] = []
	for sight in _island.sights():
		if sight[0] != Island.Sight.NONE:
			var foot := _here(Vector2(sight[1].x, sight[1].z))
			var large := maxf(size, 1.1)
			if sight[0] == Island.Sight.LAKE:
				labels.append([NAMES[sight[0]], foot])
				continue
			if sight[0] == Island.Sight.LIGHTHOUSE:
				var beside := IslandScenery.home_place(Transform3D(Basis(Vector3.UP, IslandScenery.facing(sight[1], sight[2])), Vector3.ZERO), 1.0).origin
				# Far enough from the tower to see both.
				var home := foot + Vector2(beside.x, beside.z).normalized() * 17.0 * large
				things.append([home, 5.0 * size, size, _draw_house.bind(false)])
				labels.append(["Home", home + Vector2(0, 11.0)])
			things.append([foot, 9.0 * large, large, _draw_sight.bind(sight[0])])
			labels.append([NAMES[sight[0]], foot + Vector2(0, 11.0 + 3.0 * large)])
	var houses := _island.house_places()
	for i in houses.size():
		things.append([_here(Vector2(houses[i].x, houses[i].y)), 5.0 * size, size, _draw_house.bind(i == 0)])
	if _island.shop_index() >= 0:
		var shop := houses[_island.shop_index()]
		labels.append(["Fish shop", _here(Vector2(shop.x, shop.y)) + Vector2(0, 9.0)])
	if _island.shipyard_angle != 0.0:
		var yard := _island.shipyard_place()
		var foot := _here(Vector2(yard.x, yard.y))
		things.append([foot, 9.0 * size, size, _draw_shipyard])
		labels.append(["Shipyard", foot + Vector2(0, 13.0)])
	for dock in _island.dock_count():
		things.append([_here(_island.shed_place(dock)), 5.0 * size, size * 0.85, _draw_house.bind(false)])
	# On a large island there are fewer than in truth, so that the trails can still be seen.
	var tree := maxf(size, 1.05)
	for i in mini(int(_island.radius * _island.radius * 0.8), 2400):
		var spot := Vector2.from_angle(_pen.chance() * TAU) * sqrt(_pen.chance()) * _island.radius * 1.2
		var inland := 1.0 - spot.length() / _island.shore_radius(spot.angle())
		if inland > _island.beach_width() * 1.4 and _island.is_wooded(spot) and _island.trail_distance(spot) > maxf(2.0, 9.0 / _scale) \
				and not (_island.has_lake() and _island.lake_shore_distance(spot) < 2.0) and _island.stream_distance(spot) > 2.0:
			add.call(_here(spot), (2.7 if _scale > 2.5 else 4.6) * tree, tree, _draw_tree.bind(_pen.chance() < _island.dead_trees, _island.tree_color))
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for thing in things:
		_enlarge(thing[0], thing[2])
		thing[3].call(thing[0])
	_pen.base = Transform2D.IDENTITY
	for label in labels:
		_label(label[0], label[1])


func _label(text: String, middle: Vector2) -> void:
	_pen.write(text, middle, FONT, 17, MapPen.INK, _pen.between(-0.03, 0.03), 0.5)


## What is drawn next becomes larger around a point.
func _enlarge(foot: Vector2, times: float) -> void:
	_pen.base = Transform2D(0.0, Vector2.ONE * times, 0.0, foot * (1.0 - times))
