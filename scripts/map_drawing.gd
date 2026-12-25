class_name MapDrawing
extends Node2D
## Draws a SeaChart as an old hand-drawn map. Islands are drawn larger than they are, as on such maps
## there would be nothing to see otherwise, and the sea around them is squeezed to make room.

const FONT := preload("res://assets/fonts/game_font.tres")
## How many times too large the islands are, and an island or archipelago that is large already.
const ENLARGED := 1.7
const LARGE_ENLARGED := 1.2
## The sea is squeezed up to this far from the middle of an island, in metres.
const SQUEEZED := 170.0
## Metres of sea around the outermost things.
const MARGIN := 42.0
const SEA := Color(0.16, 0.42, 0.45)
const RED := Color(0.66, 0.2, 0.13)
const GREEN := Color(0.2, 0.4, 0.27)
const YELLOW := Color(0.76, 0.5, 0.14)

## Marks are kept relative to this point of the chart.
var anchor := Vector2.ZERO

var _chart: SeaChart
var _size: Vector2
var _scale := 1.0
var _middle := Vector2.ZERO
var _pen: MapPen
var _spots: Array[_Spot] = []
## Where something is already drawn: x, y and radius. Decorations keep away from these.
var _taken := PackedVector3Array()


func _init(chart: SeaChart, size: Vector2) -> void:
	_chart = chart
	_size = size
	_find_spots()
	var bounds := Rect2()
	for spot in _landmarks():
		bounds = Rect2(spot, Vector2.ZERO) if bounds == Rect2() else bounds.expand(spot)
	bounds = bounds.grow(MARGIN)
	_middle = bounds.get_center()
	_scale = minf(size.x / bounds.size.x, size.y / bounds.size.y)


## Where a point of the chart is on the paper.
func on_paper(spot: Vector2) -> Vector2:
	return (_stretch(spot) - _middle) * _scale + _size * 0.5


## The opposite: which point of the chart is drawn there.
func off_paper(point: Vector2) -> Vector2:
	var spot := (point - _size * 0.5) / _scale + _middle
	for place in _spots:
		var off := spot - place.center
		var far := off.length()
		if far < place.shore * place.enlarged:
			return place.center + off / place.enlarged
		if far < place.room:
			return place.center + off / far * remap(far, place.shore * place.enlarged, place.room, place.shore, place.room)
	return spot


## An island, or a whole archipelago, that is drawn too large.
class _Spot:
	var center: Vector2
	var lands: Array[SeaChart.Land] = []
	## Everything closer to the middle than this is enlarged.
	var shore: float
	var enlarged: float
	## How far around it the sea is squeezed. It never reaches that of another one.
	var room: float


## The islands that are on this map.
func _lands() -> Array[SeaChart.Land]:
	return _chart.lands()


func _find_spots() -> void:
	var known := {}
	for land in _chart.lands():
		var group := land.island.archipelago
		if group and known.has(group):
			known[group].lands.append(land)
			continue
		var place := _Spot.new()
		place.lands.append(land)
		_spots.append(place)
		if group:
			known[group] = place
	for place in _spots:
		for land in place.lands:
			place.center += land.center / place.lands.size()
		for land in place.lands:
			place.shore = maxf(place.shore, place.center.distance_to(land.center) + land.island.radius * 1.35)
	for place in _spots:
		place.room = maxf(SQUEEZED, place.shore * 1.6)
		for other in _spots:
			if other != place:
				# Larger ones get more of the water between two.
				place.room = minf(place.room, other.center.distance_to(place.center) * place.shore / (place.shore + other.shore))
		var wanted := lerpf(ENLARGED, LARGE_ENLARGED, smoothstep(75.0, 150.0, place.shore))
		if not place.lands[0].island.can_land and place.lands.size() == 1:
			# Islets should look small beside real islands.
			wanted = LARGE_ENLARGED
		place.enlarged = clampf(place.room / place.shore * 0.8, 1.0, wanted)


func _spot_of(land: SeaChart.Land) -> _Spot:
	for place in _spots:
		if land in place.lands:
			return place
	return null


## Near an island everything moves outwards, and less and less so further away.
func _stretch(spot: Vector2) -> Vector2:
	for place in _spots:
		var off := spot - place.center
		var far := off.length()
		if far < place.shore:
			return place.center + off * place.enlarged
		if far < place.room:
			return place.center + off / far * remap(far, place.shore, place.room, place.shore * place.enlarged, place.room)
	return spot


## Everything that must be on the map.
func _landmarks() -> PackedVector2Array:
	var spots := PackedVector2Array()
	for land in _chart.lands():
		for i in 36:
			var angle := TAU * i / 36.0
			spots.append(_stretch(land.center + Vector2.from_angle(angle) * land.island.shore_radius(angle)))
	for group in _chart.rocks:
		spots.append(_stretch(group.spot))
	for wreck in _chart.wrecks:
		spots.append(_stretch(wreck.spot))
	return spots


func _draw() -> void:
	_pen = MapPen.new(self, _chart.layout_seed)
	_taken.clear()
	_draw_water()
	_draw_routes()
	for bank in _chart.banks:
		_draw_shoal(bank)
	for group in _chart.rocks:
		_draw_rocks(group)
	for wreck in _chart.wrecks:
		_draw_wreck(on_paper(wreck.spot))
	for i in _chart.net_floats.size():
		_pen.dot(on_paper(_chart.net_floats[i]), 1.3)
	for spot in _chart.danger_buoys:
		_draw_buoy(on_paper(spot), YELLOW)
	for spot in _chart.red_buoys:
		_draw_buoy(on_paper(spot), RED)
	for spot in _chart.green_buoys:
		_draw_buoy(on_paper(spot), GREEN)
	for land in _chart.lands():
		_draw_island(land)
	# Names come last, so that nothing is drawn over them.
	for place in _spots:
		_name(place)
	_draw_ornaments()
	_draw_waves()
	_pen.finish()


## Watercolour along the coasts, and lines that follow them, fainter and fainter.
func _draw_water() -> void:
	for ring: Array in [[34.0, 0.1], [21.0, 0.12], [10.0, 0.16]]:
		for land in _lands():
			for part in Geometry2D.offset_polygon(_coast(land), ring[0] * _bulk(land), Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(part):
					_pen.wash(part, Color(SEA, ring[1]), 3.0)
	for land in _lands():
		for i in 3 if _bulk(land) > 0.7 else 2:
			for part in Geometry2D.offset_polygon(_coast(land), 4.0 + i * 5.0 * _bulk(land), Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(part):
					_pen.line(part, 0.8, Color(MapPen.INK, 0.55 - i * 0.15), 1.0, true)


## How much water is painted around an island: 1 is usual, and small ones get less.
func _bulk(land: SeaChart.Land) -> float:
	return clampf(land.island.radius * _spot_of(land).enlarged * _scale / 40.0, 0.4, 1.0)


## The ways between the harbours. Only straight pieces between two harbours are worth a line.
func _draw_routes() -> void:
	var harbours := _chart.harbours().size()
	for i in _chart.routes.size():
		# After the ways out of the harbours come two that only the start of the game uses.
		if i >= harbours and i < harbours + 2:
			continue
		var way := PackedVector2Array()
		var route := _chart.routes[i]
		for leg in route.size() - 1:
			for step in 24:
				way.append(on_paper(route[leg].lerp(route[leg + 1], step / 24.0)))
		way.append(on_paper(route[-1]))
		_pen.dashes(way, 6.0, 6.0, 1.2, Color(RED, 0.6))
		for spot in way:
			_taken.append(Vector3(spot.x, spot.y, 4.0))


## A dotted line around shallow water.
func _draw_shoal(bank: Vector3) -> void:
	var middle := on_paper(Vector2(bank.x, bank.y))
	var edge := _pen.blob(middle, bank.z * 0.42 * _scale, 0.1)
	_pen.wash(edge, Color(SEA, 0.13), 2.0)
	edge.append(edge[0])
	_pen.dashes(edge, 1.5, 5.0, 1.5, Color(MapPen.INK, 0.7))
	_taken.append(Vector3(middle.x, middle.y, bank.z * 0.42 * _scale + 3.0))


func _draw_rocks(group: SeaChart.Rocks) -> void:
	var middle := on_paper(group.spot)
	_taken.append(Vector3(middle.x, middle.y, 11.0))
	for i in mini(group.count, 4):
		var spot := middle if i == 0 else middle + Vector2.from_angle(TAU * i / 3.0 + _pen.chance()) * 7.5
		_draw_crag(spot, _pen.between(3.0, 4.6) * (2.0 if group.has_stack and i == 0 else 1.0))


func _draw_crag(foot: Vector2, tall: float) -> void:
	var wide := minf(tall * 0.75, 4.0)
	var shape := PackedVector2Array([foot + Vector2(-wide, 0), foot + Vector2(-wide * 0.35, -tall),
			foot + Vector2(wide * 0.3, -tall * 0.8), foot + Vector2(wide, 0)])
	_pen.area(shape, MapPen.PAPER.darkened(0.12))
	_pen.line(shape, 1.3, MapPen.INK, 0.4)
	_pen.line([foot + Vector2(wide * 0.1, -tall * 0.6), foot + Vector2(wide * 0.4, -0.5)], 1.0, MapPen.INK, 0.2)


## A hull going down, with a broken mast.
func _draw_wreck(spot: Vector2) -> void:
	_taken.append(Vector3(spot.x, spot.y, 14.0))
	var tilt := Transform2D(-0.35, spot)
	var hull := tilt * PackedVector2Array([Vector2(-10, -5), Vector2(9, -4), Vector2(6, 3), Vector2(-7, 3)])
	_pen.area(hull, MapPen.PAPER.darkened(0.16))
	_pen.line(hull, 1.5, MapPen.INK, 0.4, true)
	_pen.line(tilt * PackedVector2Array([Vector2(-1, -4), Vector2(1, -16)]), 1.4)
	_pen.line(tilt * PackedVector2Array([Vector2(-5, -12), Vector2(6, -11)]), 1.1)
	_pen.line([spot + Vector2(-13, 5), spot + Vector2(-6, 3), spot + Vector2(0, 5), spot + Vector2(7, 3), spot + Vector2(13, 5)], 1.2)


func _draw_buoy(spot: Vector2, color: Color) -> void:
	_taken.append(Vector3(spot.x, spot.y, 7.0))
	_pen.line([spot, spot + Vector2(0.5, -7)], 1.1, MapPen.INK, 0.2)
	_pen.area([spot + Vector2(0.5, -8), spot + Vector2(6, -6), spot + Vector2(0.5, -3.5)], color)
	_pen.dot(spot, 2.4)
	_pen.dot(spot, 1.4, color)


func _coast(land: SeaChart.Land) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 90:
		var angle := TAU * i / 90.0
		points.append(on_paper(land.center + Vector2.from_angle(angle) * land.island.shore_radius(angle)))
	return points


func _draw_island(land: SeaChart.Land) -> void:
	var island := land.island
	var coast := _coast(land)
	var grow := _spot_of(land).enlarged * _scale
	var middle := on_paper(land.center)
	_taken.append(Vector3(middle.x, middle.y, island.radius * 1.2 * grow + 8.0))
	_pen.area(coast, MapPen.PAPER)
	_pen.wash(coast, Color(island.sand_color, 0.5), 1.5)
	for part in Geometry2D.offset_polygon(coast, -maxf(island.beach_width() * island.radius * grow, 2.0)):
		if not Geometry2D.is_polygon_clockwise(part):
			_pen.wash(part, Color(island.grass_color.lightened(0.12), 0.45), 2.0)
	_pen.line(coast, 2.1, MapPen.INK, 0.8, true)
	for stack in island.stack_places():
		_draw_crag(on_paper(land.center + Vector2(stack.x, stack.y)), 3.0 + stack.z)

	for dock in island.dock_count():
		var shore := on_paper(land.center + island.dock_shore(dock))
		var out := island.dock_direction(dock)
		_pen.line([shore - out * 2.0, shore + out * 9.0], 3.0)
	_draw_stream(land, 1.6)
	for path in island.paths():
		var way := PackedVector2Array()
		for spot in path:
			way.append(on_paper(land.center + Vector2(spot.x, spot.z)))
		_pen.dashes(way, 3.0, 3.0, 1.2, Color(MapPen.INK, 0.8))

	_draw_lake(land)

	# What stands on the island, from the back to the front: where, how much room it needs, and how to draw it.
	var things: Array[Array] = []
	var add := func(spot: Vector2, room: float, draw: Callable) -> bool:
		for thing in things:
			if spot.distance_to(thing[0]) < room + thing[1]:
				return false
		things.append([spot, room, draw])
		return true
	var place := func(spot: Vector3) -> Vector2: return on_paper(land.center + Vector2(spot.x, spot.z))
	for sight in island.sights():
		if sight[0] == Island.Sight.LAKE:
			# Nothing may be drawn on the water.
			things.append([place.call(sight[1]), island.lake_radius * grow, func(_spot: Vector2) -> void: pass])
		elif sight[0] != Island.Sight.NONE:
			add.call(place.call(sight[1]), 9.0, _draw_sight.bind(sight[0]))
	if island.village:
		var houses := 0
		for house in island.house_places():
			if add.call(on_paper(land.center + Vector2(house.x, house.y)), 4.6, _draw_house.bind(houses == 0)):
				houses += 1
	for hill in _hills(island, 13.0 / grow):
		var spot := on_paper(land.center + Vector2(hill.x, hill.y))
		var tall := clampf(hill.z * grow * 1.1, 6.0, 34.0)
		add.call(spot + Vector2(0, tall * 0.35), minf(tall * 0.4, 9.0), _draw_hill.bind(tall, island.rock_color))
	# Not every tree: just enough of them to tell a wood from a bare hill.
	for i in int(clampf(island.radius * grow * island.radius * grow * 0.12, 40.0, 1100.0)):
		var spot := Vector2.from_angle(_pen.chance() * TAU) * sqrt(_pen.chance()) * island.radius * 1.2
		var inland := 1.0 - spot.length() / island.shore_radius(spot.angle())
		if inland > 0.2 and _pen.chance() < 0.08 + island.forest * 0.5 and island.trail_distance(spot) > 2.5:
			add.call(on_paper(land.center + spot), 3.4, _draw_tree.bind(_pen.chance() < island.dead_trees, island.tree_color))
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for thing in things:
		thing[2].call(thing[0])


func _draw_lake(land: SeaChart.Land) -> void:
	var island := land.island
	if not island.has_lake():
		return
	var middle := Vector2(island.lake_place().x, island.lake_place().z)
	var shore := PackedVector2Array()
	for i in 40:
		var angle := TAU * i / 40.0
		shore.append(on_paper(land.center + middle + Vector2.from_angle(angle) * island.lake_shore(angle)))
	_pen.area(shore, MapPen.PAPER)
	_pen.wash(shore, Color(SEA, 0.75), 1.0)
	_pen.line(shore, 1.4, MapPen.INK, 0.5, true)


func _draw_stream(land: SeaChart.Land, width: float) -> void:
	var way := PackedVector2Array()
	for spot in land.island.stream_course():
		way.append(on_paper(land.center + Vector2(spot.x, spot.z)))
	if way.size() > 1:
		_pen.line(way, maxf(width, 1.6) + 1.6, Color(MapPen.INK, 0.75), 0.4)
		_pen.line(way, maxf(width, 1.6), MapPen.PAPER.lerp(SEA, 0.75), 0.4)


## A boat on a slipway.
func _draw_shipyard(foot: Vector2) -> void:
	_draw_house(foot + Vector2(-5, -3), false)
	var hull := PackedVector2Array([foot + Vector2(0, -5), foot + Vector2(12, -5.5), foot + Vector2(9.5, 0), foot + Vector2(2, 0)])
	_pen.area(hull, MapPen.PAPER.lightened(0.25))
	_pen.line(hull, 1.3, MapPen.INK, 0.3, true)
	_pen.line([foot + Vector2(6, -5), foot + Vector2(6, -13)], 1.1, MapPen.INK, 0.2)
	_pen.line([foot + Vector2(-1, 2), foot + Vector2(14, 2)], 1.1, MapPen.INK, 0.3)


## The highest places, at least "apart" metres from each other: x, z and height.
func _hills(island: Island, apart: float) -> PackedVector3Array:
	var spots: Array[Vector3] = []
	var reach := int(island.radius)
	var step := maxi(reach / 10, 2)
	for x in range(-reach, reach + 1, step):
		for z in range(-reach, reach + 1, step):
			var height := island.sample(Vector2(x, z)).x
			if height > island.peak * 0.3 and height > 3.5:
				spots.append(Vector3(x, z, height))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var hills := PackedVector3Array()
	for spot in spots:
		if hills.size() < clampi(int(island.radius / 7.0), 1, 14) and Array(hills).all(func(other: Vector3) -> bool:
				return Vector2(other.x - spot.x, other.y - spot.y).length() > apart):
			hills.append(spot)
	return hills


func _draw_hill(foot: Vector2, tall: float, color: Color) -> void:
	var wide := tall * 0.72
	var top := foot + Vector2(_pen.between(-0.12, 0.12) * wide, -tall)
	var shape := PackedVector2Array([foot + Vector2(-wide, 0), foot + Vector2(-wide * 0.62, -tall * 0.42),
			foot + Vector2(-wide * 0.35, -tall * 0.55), top, foot + Vector2(wide * 0.3, -tall * 0.66),
			foot + Vector2(wide * 0.55, -tall * 0.36), foot + Vector2(wide, 0)])
	_pen.area(shape, MapPen.PAPER)
	_pen.area(shape, Color(color, 0.3))
	# The side away from the light.
	_pen.area([top, shape[4], shape[5], shape[6], foot + Vector2(wide * 0.15, 0), top + Vector2(wide * 0.05, tall * 0.4)], Color(color, 0.35))
	_pen.line(shape, 1.7, MapPen.INK, 0.7)
	for i in 5:
		var part := 0.2 + i * 0.15
		var start := top.lerp(shape[6], part)
		_pen.line([start + Vector2(-1.5, 0), start + Vector2(-tall * 0.16 - 1.0, tall * 0.2)], 0.9, MapPen.INK, 0.3)


func _draw_tree(foot: Vector2, is_dead: bool, color: Color) -> void:
	var tall := _pen.between(8.0, 11.5)
	if is_dead:
		_pen.line([foot, foot + Vector2(0.5, -tall * 0.85)], 1.2, MapPen.INK, 0.3)
		_pen.line([foot + Vector2(0, -tall * 0.4), foot + Vector2(-2.6, -tall * 0.7)], 0.9, MapPen.INK, 0.2)
		_pen.line([foot + Vector2(0, -tall * 0.3), foot + Vector2(2.8, -tall * 0.6)], 0.9, MapPen.INK, 0.2)
		return
	var wide := tall * 0.32
	var shape := PackedVector2Array([foot + Vector2(-wide, -2), foot + Vector2(0, -tall), foot + Vector2(wide, -2)])
	_pen.line([foot, foot + Vector2(0, -2.5)], 1.3, MapPen.INK, 0.1)
	_pen.area(shape, MapPen.PAPER)
	_pen.area(shape, Color(color.lightened(0.1), 0.65))
	_pen.line(shape, 1.0, MapPen.INK, 0.35, true)


func _draw_house(foot: Vector2, is_hall: bool) -> void:
	var half := 5.0 if is_hall else 3.7
	var wall := half * 0.95
	var walls := PackedVector2Array([foot + Vector2(-half, 0), foot + Vector2(-half, -wall), foot + Vector2(half, -wall), foot + Vector2(half, 0)])
	var roof := PackedVector2Array([foot + Vector2(-half - 1, -wall), foot + Vector2(0, -wall - half * 1.05), foot + Vector2(half + 1, -wall)])
	_pen.area(walls, MapPen.PAPER.lightened(0.25))
	_pen.area(roof, MapPen.PAPER)
	_pen.area(roof, Color(RED, 0.75))
	_pen.line(walls, 1.1, MapPen.INK, 0.3, true)
	_pen.line(roof, 1.2, MapPen.INK, 0.3, true)
	_pen.line([foot, foot + Vector2(0, -wall * 0.55)], 1.5, MapPen.INK, 0.1)


func _draw_sight(foot: Vector2, sight: Island.Sight) -> void:
	match sight:
		Island.Sight.LIGHTHOUSE:
			var tower := PackedVector2Array([foot + Vector2(-4, 0), foot + Vector2(-2.6, -19), foot + Vector2(2.6, -19), foot + Vector2(4, 0)])
			for ray: float in [-0.35, 0.0, 0.35]:
				for side: float in [-1.0, 1.0]:
					var way := Vector2(side, 0).rotated(ray)
					_pen.line([foot + Vector2(0, -22) + way * 7.0, foot + Vector2(0, -22) + way * 13.0], 1.2, YELLOW, 0.3)
			_pen.area(tower, MapPen.PAPER.lightened(0.25))
			_pen.area([foot + Vector2(-3.4, -8), foot + Vector2(-3.0, -13), foot + Vector2(3.0, -13), foot + Vector2(3.4, -8)], RED)
			_pen.line(tower, 1.4, MapPen.INK, 0.3, true)
			var lamp := PackedVector2Array([foot + Vector2(-2.4, -19), foot + Vector2(-2.4, -24), foot + Vector2(0, -27), foot + Vector2(2.4, -24), foot + Vector2(2.4, -19)])
			_pen.area(lamp, YELLOW)
			_pen.line(lamp, 1.3, MapPen.INK, 0.2, true)
		Island.Sight.CABIN:
			_draw_house(foot, true)
		Island.Sight.STONE_CIRCLE:
			for i in 7:
				var angle := TAU * (i + 0.5) / 7.0 - PI
				var spot := foot + Vector2(cos(angle) * 9.0, sin(angle) * 4.5 - 3.0)
				var stone := PackedVector2Array([spot + Vector2(-1.6, 0), spot + Vector2(-1.2, -7), spot + Vector2(1.3, -6.4), spot + Vector2(1.6, 0)])
				_pen.area(stone, MapPen.PAPER.darkened(0.2))
				_pen.line(stone, 1.1, MapPen.INK, 0.3, true)
		Island.Sight.WRECK:
			_draw_wreck(foot)
		Island.Sight.CAMP:
			var tent := PackedVector2Array([foot + Vector2(-6, 0), foot + Vector2(0, -9), foot + Vector2(6, 0)])
			_pen.area(tent, MapPen.PAPER.lightened(0.2))
			_pen.line(tent, 1.3, MapPen.INK, 0.3, true)
			_pen.line([foot + Vector2(0, -9), foot + Vector2(-1.5, 0)], 1.0, MapPen.INK, 0.2)
		Island.Sight.MINE:
			# A dark hole between timbers, under a hill.
			var hill := PackedVector2Array([foot + Vector2(-9, 0), foot + Vector2(-6, -8), foot + Vector2(-1, -12), foot + Vector2(5, -9), foot + Vector2(9, 0)])
			_pen.area(hill, MapPen.PAPER.darkened(0.18))
			_pen.line(hill, 1.3, MapPen.INK, 0.4)
			_pen.area([foot + Vector2(-3, 0), foot + Vector2(-2.6, -6), foot + Vector2(2.6, -6), foot + Vector2(3, 0)], Color(MapPen.INK, 0.9))
			_pen.line([foot + Vector2(-4.2, -6.4), foot + Vector2(4.2, -6.4)], 1.7, MapPen.INK, 0.2)
		Island.Sight.CHAPEL:
			# A gable with a broken wall, and a grave.
			var ruin := PackedVector2Array([foot + Vector2(-8, 0), foot + Vector2(-8, -7), foot + Vector2(-5, -12), foot + Vector2(-2, -7.5), foot + Vector2(0, -6), foot + Vector2(1.5, -3), foot + Vector2(3, 0)])
			_pen.area(ruin, MapPen.PAPER.lightened(0.2))
			_pen.line(ruin, 1.3, MapPen.INK, 0.4, true)
			_pen.line([foot + Vector2(-5, 0), foot + Vector2(-5, -4)], 2.2, MapPen.INK, 0.1)
			for cross: Vector3 in [Vector3(-5, -12, 5.0), Vector3(7, 0, 7.0)]:
				var base := foot + Vector2(cross.x, cross.y)
				_pen.line([base, base + Vector2(0, -cross.z)], 1.3, MapPen.INK, 0.1)
				_pen.line([base + Vector2(-1.8, -cross.z * 0.65), base + Vector2(1.8, -cross.z * 0.65)], 1.3, MapPen.INK, 0.1)
		Island.Sight.LOOKOUT:
			# A flag on a heap of stones.
			var heap := PackedVector2Array([foot + Vector2(-5, 0), foot + Vector2(-2.5, -4), foot + Vector2(2, -4.4), foot + Vector2(5, 0)])
			_pen.area(heap, MapPen.PAPER.darkened(0.12))
			_pen.line(heap, 1.2, MapPen.INK, 0.3, true)
			_pen.line([foot + Vector2(0, -4), foot + Vector2(0, -17)], 1.3, MapPen.INK, 0.2)
			var flag := PackedVector2Array([foot + Vector2(0, -17), foot + Vector2(8, -14.5), foot + Vector2(0, -12)])
			_pen.area(flag, RED)
			_pen.line(flag, 1.1, MapPen.INK, 0.2, true)


## Under the island, or above it if there are rocks in the way.
## Islets where nobody can land have no name.
func _name(place: _Spot) -> void:
	var first := place.lands[0].island
	if not place.lands.any(func(land: SeaChart.Land) -> bool: return land.island.can_land):
		return
	var title := first.archipelago if first.archipelago else first.title
	var size := 25
	var half := _pen.width_of(title, FONT, size) * 0.5
	var center := on_paper(place.center).x
	var top := INF
	var bottom := -INF
	for land in place.lands:
		for point in _coast(land):
			top = minf(top, point.y)
			bottom = maxf(bottom, point.y)
	var own := place.lands.map(func(land: SeaChart.Land) -> Vector2: return on_paper(land.center))
	var best := Vector2.ZERO
	var least := INF
	for spot: Vector2 in [Vector2(0, bottom + 19), Vector2(0, bottom + 28), Vector2(0, bottom + 38), Vector2(0, top - 18), Vector2(0, top - 28), Vector2(0, top - 40)]:
		for shift: float in [0.0, -24.0, 24.0, -48.0, 48.0, -72.0, 72.0, -96.0, 96.0]:
			var middle := Vector2(center + shift, spot.y)
			var crowded := absf(shift) * 0.02
			if middle.y < 30.0 or middle.y > _size.y - 26.0:
				crowded += 100.0
			for taken in _taken:
				# The island itself does not count: its circle reaches beyond the real coast.
				if taken.z < 60.0 and not own.has(Vector2(taken.x, taken.y)):
					var near := Vector2(clampf(taken.x, middle.x - half, middle.x + half), clampf(taken.y, middle.y - 9.0, middle.y + 9.0))
					# An islet is worse to write over than a buoy.
					var weight := 8.0 if taken.z > 17.0 else 1.0
					crowded += weight if near.distance_to(Vector2(taken.x, taken.y)) < minf(taken.z * 0.75, 26.0) else 0.0
			if crowded < least:
				least = crowded
				best = middle
	_pen.write(title, best, FONT, size, MapPen.INK, _pen.between(-0.03, 0.03))
	for i in 7:
		_taken.append(Vector3(best.x + lerpf(-half, half, i / 6.0), best.y, 16.0))


## A compass rose in the emptiest place near the edge.
func _draw_ornaments() -> void:
	draw_compass(_pen, _emptiest(Vector2(66.0, 84.0)), 46.0)


## A word on a ribbon. Other pages of the journal use it too.
static func draw_ribbon(pen: MapPen, spot: Vector2, title: String) -> void:
	var size := 27
	while pen.width_of(title, FONT, size) > 178.0 and size > 20:
		size -= 1
	var half := maxf(92.0, pen.width_of(title, FONT, size) * 0.5 + 14.0)
	# A ribbon with folded ends.
	for side: float in [-1.0, 1.0]:
		var end := PackedVector2Array([spot + Vector2(side * (half - 14), -8), spot + Vector2(side * (half + 22), -8),
				spot + Vector2(side * (half + 11), 9), spot + Vector2(side * (half + 22), 26), spot + Vector2(side * (half - 14), 26)])
		pen.area(end, MapPen.PAPER.darkened(0.16))
		pen.line(end, 1.5, MapPen.INK, 0.5, true)
	var ribbon := PackedVector2Array([spot + Vector2(-half, -20), spot + Vector2(half, -20), spot + Vector2(half, 18), spot + Vector2(-half, 18)])
	pen.area(ribbon, MapPen.PAPER.lightened(0.2))
	pen.line(ribbon, 1.8, MapPen.INK, 0.7, true)
	pen.finish()
	pen.write(title, spot + Vector2(0, -1), FONT, size)


## The middle of the emptiest place for something that takes "room" to each side.
func _emptiest(room: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var most := -INF
	var free := _size - room * 2.0
	for x in 13:
		for y in 7:
			var spot := room + free * Vector2(x / 12.0, y / 6.0)
			var space := INF
			for taken in _taken:
				var at := Vector2(taken.x, taken.y)
				space = minf(space, at.distance_to(at.clamp(spot - room, spot + room)) - taken.z)
			# Beyond some room, being in a corner counts more.
			var score := minf(space, 25.0) + spot.distance_to(_size * 0.5) * 0.08
			if score > most:
				most = score
				best = spot
	for i in 5:
		_taken.append(Vector3(best.x + lerpf(-1.0, 1.0, i / 4.0) * (room.x - minf(room.x, room.y)), best.y, minf(room.x, room.y)))
	return best


static func draw_compass(pen: MapPen, middle: Vector2, radius: float) -> void:
	for ring: float in [0.66, 0.72]:
		var circle := PackedVector2Array()
		for i in 40:
			circle.append(middle + Vector2.from_angle(TAU * i / 40.0) * radius * ring)
		pen.line(circle, 1.1, MapPen.INK, 0.5, true)
	for i: int in [1, 3, 5, 7, 0, 2, 4, 6]:
		var way := Vector2.UP.rotated(TAU * i / 8.0)
		var tip := middle + way * radius * (1.0 if i % 2 == 0 else 0.6)
		var waist := radius * 0.17
		for side: float in [-1.0, 1.0]:
			var half := PackedVector2Array([middle, middle + way.rotated(side * PI / 4.0) * waist, tip])
			pen.area(half, MapPen.PAPER.lightened(0.2) if side < 0.0 else RED if i == 0 else MapPen.INK)
			pen.line(half, 1.1, MapPen.INK, 0.3, true)
	pen.write("N", middle + Vector2(0, -radius - 11.0), FONT, 21)


## Little waves wherever the sea is empty.
func _draw_waves() -> void:
	var made := 0
	for i in 900:
		if made == 46:
			return
		var spot := Vector2(_pen.between(28.0, _size.x - 28.0), _pen.between(24.0, _size.y - 24.0))
		var is_free := true
		for taken in _taken:
			if spot.distance_to(Vector2(taken.x, taken.y)) < taken.z + 20.0:
				is_free = false
				break
		if not is_free:
			continue
		made += 1
		_taken.append(Vector3(spot.x, spot.y, 20.0))
		for row in 1 + made % 2:
			var wave := PackedVector2Array()
			var from := spot + Vector2(-11.0 + row * 7.0, row * 5.0)
			for step in 13:
				wave.append(from + Vector2(step * 1.7, absf(sin(step / 12.0 * TAU)) * 3.4))
			_pen.line(wave, 1.1, Color(SEA.darkened(0.25), 0.75), 0.3)


## The frame stays where it is when the map is zoomed, so it is not part of the drawing.
static func draw_frame(pen: MapPen, size: Vector2) -> void:
	for inset: Array in [[0.0, 2.2], [6.0, 1.0]]:
		var box := Rect2(Vector2.ZERO, size).grow(-inset[0])
		var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		for i in 4:
			# Four strokes that overshoot a little, not one perfect box.
			var way := (corners[(i + 1) % 4] - corners[i]).normalized() * pen.between(0.5, 3.0)
			pen.line([corners[i] - way, corners[(i + 1) % 4] + way], inset[1], MapPen.INK, 0.9)
