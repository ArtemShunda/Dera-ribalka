class_name SeaObstacles
extends Node3D
## Things to steer around: rocks, sea stacks and wrecks that stop a boat, and floating things
## that it knocks aside. SeaChart decides where they lie. The same seed gives the same sea.

@export var layout_seed := 7
## Reefs trail off this many headlands of every island.
@export var reefs_per_island := 3
## Banks with rocks out at sea. Wrecks lie on them, so there are never more wrecks than shoals.
@export var shoals := 15
@export var wrecks := 6
## Further groups of rocks, set by hand: x, z and the size of the largest rock. Left out where they would block a route.
@export var more_rocks := PackedVector3Array()
@export var logs := 34
## Rows of net floats off the village.
@export var nets := 3
## Schools of fish, besides the one near every harbour.
@export var fish_schools := 110
## Where the boat starts a new game (x and z), and the open water around that place.
@export var start := Vector2(51.0, 138.0)
@export var start_clearance := 38.0

## Ashore, haze hides everything further away from the shore than this: as far as one can see from the boat, but
## enlarged like the water. Small things are too small to see even before that.
const SIGHT := 500.0
const SMALL_SIGHT := 330.0
const DANGER := Color(0.8, 0.58, 0.16)
const GREEN := Color(0.2, 0.42, 0.3)
const ROCK := Color(0.4, 0.38, 0.39)
const WET_ROCK := Color(0.2, 0.22, 0.23)
const WEED := Color(0.27, 0.34, 0.22)
const OLD_WOOD := Color(0.4, 0.34, 0.29)

var _rng := RandomNumberGenerator.new()
## Everything that stops a boat: x, z and radius.
var _solid := PackedVector3Array()
var _chart: SeaChart
var _seabed: Seabed
var _is_prepared := false


## The island they are seen from, at walking size. Null at sea.
var _seen_from: Island
var _middle := Vector2.ZERO
## How many times larger than at sea everything is.
var _size := 1.0


## The same obstacles, as they lie around an island that the player walks on.
static func around(island: Island) -> SeaObstacles:
	var made := SeaObstacles.new()
	if Voyage.chart == null:
		# The island was started on its own from the editor.
		var world: Node = load(Voyage.SEA_SCENE).instantiate()
		var lands: Array[Node] = world.find_children("*", "SeaIsland", true, false)
		for node: SeaObstacles in world.find_children("*", "SeaObstacles", true, false):
			Voyage.chart = node._plan(lands)
		world.free()
	made._chart = Voyage.chart
	made._seen_from = island
	return made


func _ready() -> void:
	add_to_group("obstacles")
	if not _is_prepared:
		prepare(get_tree().get_nodes_in_group("islands"))
	_raise_seabed()


## The slow part: plans the sea and builds what lies in it. The loading screen does this in a
## thread, before anything joins the tree. "islands" is only needed at sea.
func prepare(islands: Array[Node] = []) -> void:
	_is_prepared = true
	if _seen_from:
		_size = Island.DOCK
		_middle = _chart.center_of(_seen_from) if _chart else Vector2.INF
		if _middle == Vector2.INF:
			return
		_add_neighbours()
	else:
		_chart = Voyage.chart
		# The same sea as before need not be planned again.
		if _chart == null or _chart.layout_seed != layout_seed or _chart.lands().size() != islands.size():
			_chart = _plan(islands)
			Voyage.chart = _chart

	for i in _chart.rocks.size():
		if _is_in_sight(_chart.rocks[i].spot, SIGHT):
			_add_rocks(_chart.rocks[i], i)
	for i in _chart.wrecks.size():
		if _is_in_sight(_chart.wrecks[i].spot, SIGHT):
			_add_wreck(_chart.wrecks[i], i)
	for spot in _chart.danger_buoys:
		if _is_in_sight(spot):
			_add_buoy(spot, DANGER)
	for spot in _chart.red_buoys:
		if _is_in_sight(spot):
			_add_buoy(spot, BoatBuilder.RED)
	for spot in _chart.green_buoys:
		if _is_in_sight(spot):
			_add_buoy(spot, GREEN)
	for i in _chart.logs.size():
		if _is_in_sight(_chart.logs[i]):
			_add_log(_chart.logs[i], i)
	for i in _chart.net_floats.size():
		if _is_in_sight(_chart.net_floats[i]):
			_add_net_float(_chart.net_floats[i], i / 5)
	_build_seabed()


func _plan(islands: Array[Node]) -> SeaChart:
	var lands: Array[SeaChart.Land] = []
	for node: SeaIsland in islands:
		var land := SeaChart.Land.new()
		land.island = node.island
		# They may not be in the tree, where only the local position is known.
		land.center = _flat(node.position)
		lands.append(land)
	var chart := SeaChart.new(lands, start, start_clearance, layout_seed)
	chart.plan_shoals(shoals, wrecks)
	chart.plan_reefs(reefs_per_island)
	chart.add_rocks(more_rocks)
	chart.plan_harbours()
	chart.plan_logs(logs)
	chart.plan_nets(nets)
	chart.plan_fish(fish_schools)
	return chart


## Where something on the chart lies in this scene. Ashore, the island is ACROSS times wider, but
## the water around it grows only as much as the jetty and the boat do.
func _place(spot: Vector2) -> Vector3:
	if _seen_from == null:
		return Vector3(spot.x, 0, spot.y)
	# The reefs of another island keep their place beside it.
	var nearest: SeaChart.Land = null
	for land in _chart.lands():
		# From the shore, or a small islet would pull at things that belong to a large island.
		if nearest == null or spot.distance_to(land.center) - land.island.radius < spot.distance_to(nearest.center) - nearest.island.radius:
			nearest = land
	var beside := spot - nearest.center
	if nearest.island != _seen_from and beside.length() < nearest.island.radius * 1.4 + 60.0:
		return _spread(nearest.center) + Vector3(beside.x, 0, beside.y) * _size
	return _spread(spot)


## Moves a point outwards, to make room for the enlarged island.
func _spread(spot: Vector2) -> Vector3:
	var from := spot - _middle
	var shore := _seen_from.shore_radius(from.angle())
	spot = from.normalized() * (shore * Island.ACROSS + (from.length() - shore) * _size)
	return Vector3(spot.x, 0, spot.y)


## The plan of this sea, for the map.
func chart() -> SeaChart:
	return _chart


## The opposite of _place(): where on the chart a point of this scene is.
func on_chart(point: Vector3) -> Vector2:
	var spot := _flat(point)
	if _seen_from == null:
		return spot
	var shore := _seen_from.shore_radius(spot.angle())
	var far := spot.length()
	if far < shore * Island.ACROSS:
		return _middle + spot / Island.ACROSS
	return _middle + spot / far * (shore + (far - shore * Island.ACROSS) / _size)


func _is_in_sight(spot: Vector2, sight := SMALL_SIGHT) -> bool:
	if _seen_from == null:
		return true
	var place := _flat(_place(spot))
	return place.length() - _seen_from.shore_radius(place.angle()) * Island.ACROSS < sight


## The neighbouring islands, as far away and as large as the boat makes them seem.
func _add_neighbours() -> void:
	for land in _chart.lands():
		if land.island == _seen_from or not _is_in_sight(land.center, SIGHT):
			continue
		var neighbour := SeaIsland.new()
		neighbour.island = land.island
		neighbour.is_backdrop = true
		neighbour.position = _place(land.center)
		neighbour.scale = Vector3.ONE * _size
		neighbour.prepare()
		add_child(neighbour)


## Rocks stand in shallow water, so the sea is never dark around islands and shoals.
func _raise_seabed() -> void:
	var sea := get_tree().get_first_node_in_group("sea") as Sea
	if sea == null:
		return
	sea.show_seabed(_seabed)
	_add_fish(sea)
	if _seen_from:
		sea.level_seabed()
		return
	var banks := _chart.banks.duplicate()
	for island: SeaIsland in get_tree().get_nodes_in_group("islands"):
		banks.append(Vector3(island.position.x, island.position.z, island.island.radius + 120.0))
	sea.raise_seabed(banks)


## The ground that shows through the water around islands, reefs and shoals.
func _build_seabed() -> void:
	var seabed := Seabed.new(_size)
	for land in _chart.lands():
		if land.island == _seen_from:
			seabed.add_shore(Vector2.ZERO, land.island, Island.ACROSS)
		elif _is_in_sight(land.center):
			seabed.add_shore(_flat(_place(land.center)), land.island, _size)
	for group in _chart.rocks:
		if _is_in_sight(group.spot):
			seabed.add_mound(_flat(_place(group.spot)), group.room + 16.0, Seabed.REEF_DEPTH)
	for wreck in _chart.wrecks:
		if _is_in_sight(wreck.spot):
			seabed.add_mound(_flat(_place(wreck.spot)), 24.0, Seabed.REEF_DEPTH)
	for bank in _chart.banks:
		if _is_in_sight(Vector2(bank.x, bank.y)):
			seabed.add_mound(_flat(_place(Vector2(bank.x, bank.y))), bank.z * 0.75, Seabed.SHOAL_DEPTH)
	seabed.build()
	add_child(seabed)
	_seabed = seabed


func _add_fish(sea: Sea) -> void:
	var fish := FishSchools.new(sea, _size)
	add_child(fish)
	for school in _chart.schools:
		if _is_in_sight(school.spot):
			fish.add_school(school, _place(school.spot), _is_ashore)


## Whether a point is on the enlarged island, whose coast bends differently than on the chart.
func _is_ashore(point: Vector2) -> bool:
	return _seen_from != null and point.length() < _seen_from.shore_radius(point.angle()) * Island.ACROSS + 3.0


## Whether a point (only x and z are used) is on a rock or wreck.
func contains(point: Vector3) -> bool:
	return touches(point, 0.3)


func touches(point: Vector3, margin: float) -> bool:
	for solid in _solid:
		if Vector2(point.x - solid.x, point.z - solid.y).length() < solid.z + margin:
			return true
	return false


func _add_rocks(group: SeaChart.Rocks, index: int) -> void:
	_rng.seed = _chart.layout_seed * 1000 + index
	var made := LowPoly.new(_chart.layout_seed * 100 + index)
	made.shade_variation = 0.05
	var body := _new_body(group.spot)
	var tint := _rng.randf_range(0.88, 1.12)
	for i in group.count:
		var size := group.size * (_rng.randf_range(0.4, 0.75) if i > 0 else _rng.randf_range(0.9, 1.05))
		var place := Vector2.ZERO
		if i > 0:
			place = Vector2.from_angle(TAU * i / group.count + _rng.randf_range(-0.5, 0.5)) * group.room * _rng.randf_range(0.5, 1.0)
		var tall := size * _rng.randf_range(0.75, 1.15)
		if group.has_stack and i == 0:
			tall = size * _rng.randf_range(2.6, 3.8)
		_add_rock(made, place, size, tall, tint)
		_add_wall(body, place, size, tall > 4.0)
		_add_solid(body, Vector3(place.x, 0, place.y), size)
	_show(body, made)


## A jagged rock with its wet, weedy foot at the waterline.
func _add_rock(made: LowPoly, place: Vector2, size: float, tall: float, tint: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(place.x, 0, place.y))
	# Under water it goes on, wider and wider, down to the seabed.
	made.column(at.translated_local(Vector3(0, -4.0, 0)), size * 1.45, size * 1.0, 3.3, 7, WET_ROCK * tint * 1.25)
	made.column(at.translated_local(Vector3(0, -12.0, 0)), size * 2.3, size * 1.45, 8.0, 7, WET_ROCK * tint * 1.1)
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
func _add_wreck(wreck: SeaChart.Wreck, index: int) -> void:
	_rng.seed = _chart.layout_seed * 1000 + 500 + index
	var body := _new_body(wreck.spot)
	# It ran onto the bank bow first, and the bow is at -z.
	body.rotation.y = atan2(wreck.stern.x, wreck.stern.y)
	var made := BoatBuilder.new(_chart.layout_seed + index)
	made.shade_variation = 0.07
	for rock: Vector3 in [Vector3(-1.9, 1.7, 1.7), Vector3(1.7, -1.6, 1.9), Vector3(0.6, -5.0, 1.3)]:
		_add_rock(made, Vector2(rock.x, rock.y), rock.z, rock.z * 0.6, 1.0)
		_add_wall(body, Vector2(rock.x, rock.y), rock.z, false)
		_add_solid(body, Vector3(rock.x, 0, rock.y), rock.z)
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
		_add_solid(body, Vector3(sin(0.25) * z, 0, z), 1.6)
	_show(body, made)


## A drifting log with the stump of a branch.
func _add_log(spot: Vector2, index: int) -> void:
	var made := BoatBuilder.new(_chart.layout_seed * 10 + index)
	made.base = Transform3D(Basis.IDENTITY, Vector3(0, -0.07, 0))
	made.beam(Vector3(-0.03, 0.02, -1.6), Vector3(0.05, 0.04, 1.5), 0.25, OLD_WOOD * 0.85, 0.19, 7)
	made.beam(Vector3(0, 0.1, 0.5), Vector3(0.35, 0.5, 0.85), 0.08, OLD_WOOD * 0.85, 0.05, 5)
	made.beam(Vector3(-0.032, 0.02, -1.63), Vector3(-0.03, 0.02, -1.59), 0.19, OLD_WOOD * 1.5, -1.0, 7)
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 2.0, 3.2)
	_add_floating(spot, made, box, 0.38, 1.2, 1.5)


## One of a row of floats that hold up a net. A row has one colour.
func _add_net_float(spot: Vector2, row: int) -> void:
	var made := BoatBuilder.new(row + 1)
	made.buoy(Vector3(0, -0.2, 0), [BoatBuilder.RED, BoatBuilder.FLOAT, DANGER][row % 3], 2.1)
	_add_floating(spot, made, _pillar(0.32), 0.06).is_anchored = true


func _add_floating(spot: Vector2, made: LowPoly, shape: Shape3D, weight: float, reach := 0.4, size := 0.6) -> FloatingThing:
	var thing := FloatingThing.new()
	thing.set_up(made.build(), shape, _size)
	thing.weight = weight
	thing.reach = reach * _size
	thing.size = size * _size
	thing.position = _place(spot)
	# The same at sea and ashore.
	thing.rotation.y = fposmod(spot.x * 1.7 + spot.y * 2.3, TAU)
	if _seen_from:
		# The boat stays at its jetty, but the player sees them all.
		thing.awake_distance = SMALL_SIGHT * 2.0
	add_child(thing)
	return thing


## An anchored iron buoy with a lamp that is always lit.
func _add_buoy(spot: Vector2, paint: Color) -> void:
	var made := BoatBuilder.new(1)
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
	var buoy := _add_floating(spot, made, _pillar(0.75), 0.5, 0.8, 1.0)
	buoy.is_anchored = true
	var lamp := Lamp.new()
	lamp.only_at_night = true
	lamp.position.y = 2.3 * _size
	lamp.omni_range = 9.0 * _size
	lamp.light_color = Color(1.0, 0.78, 0.45)
	lamp.light_energy = 1.6
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 160.0
	buoy.add_child(lamp)


func _new_body(spot: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = _place(spot)
	body.scale = Vector3.ONE * _size
	add_child(body)
	return body


func _add_solid(body: Node3D, place: Vector3, radius: float) -> void:
	var spot := body.transform * place
	_solid.append(Vector3(spot.x, spot.z, radius * _size))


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
