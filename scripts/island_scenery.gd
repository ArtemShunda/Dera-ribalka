class_name IslandScenery
extends Node3D
## Dresses an island: landmarks, jetty, trees and rocks. Used at sea size and at walking size.

## At sea, props are shrunk less than the land, so they stay readable from the boat.
const SEA_PROP_SCALE := 0.42
## The lighthouse is shrunk even less: it has to be recognised from far away.
const SEA_LANDMARK_SCALE := 0.62
const JETTY_REACH_AT_SEA := 7.5
const DECK_WIDTH := 2.4
## Width of the pier on a lake, in real metres.
const PIER_WIDTH := 2.2
## The boat that is for sale on the slipway.
const FOR_SALE: BoatModel = preload("res://boats/cutter.tres")
## Even the largest island gets no more plants than this many usual ones.
const MOST_PLENTY := 4.5

var _island: Island
var _terrain: IslandTerrain
var _ashore: bool
var _across := 1.0
var _up := 1.0
var _prop_scale := SEA_PROP_SCALE
var _dock := 1.0
var _rng := RandomNumberGenerator.new()
var _body: StaticBody3D
## The people who live here. Only ashore.
var villagers: Array[Villager] = []
## Everybody else in a lively village, and the animals there. Only ashore.
var life: VillageLife
## The houses that can be entered, by their number in the village. The hall is 0 and the player's home -1.
var homes: Dictionary[int, Home] = {}
## Where the things stand that the villagers use.
var spots := {}
## In front of the player's home, looking away from the door. Null if the player does not live here.
var home: Variant = null
## Wooden floors to walk on: the transform that leads into each room, and the floor there.
var _wooden_floors: Array[Array] = []
## Outlines of the structures, each with the transform that leads into it.
var _taken: Array[Array] = []
## Yards that nothing may grow in: x, z and radius.
var _yards := PackedVector3Array()
## How much larger the land is than on the first islands, for the number of plants.
var _plenty := 1.0
## Plants and rocks that several islands share, by what they are and their colour.
static var _models := {}


func _init(terrain: IslandTerrain, ashore: bool) -> void:
	_terrain = terrain
	_island = terrain.island
	_ashore = ashore
	if ashore:
		_across = Island.ACROSS
		_up = Island.UP
		_prop_scale = 1.0
		_dock = Island.DOCK
	_rng.seed = _island.shape_seed * 13
	_plenty = clampf(pow(_island.radius / 42.0, 2.0), 0.12, MOST_PLENTY)
	_body = StaticBody3D.new()
	if not ashore:
		# Sea stacks should not hide the boat from the camera.
		_body.collision_layer |= SeaIsland.CAMERA_LAYER
	add_child(_body)
	for sight in _island.sights():
		_add_sight(sight[0], sight[1], sight[2])
	for dock in _island.dock_count():
		_add_shed(dock)
		_add_jetty(dock)
	_add_village()
	_add_shipyard()
	_add_wilds()
	_add_stacks()
	_add_nature()
	if ashore and _island.village and _island.is_lively:
		life = VillageLife.new(self, _terrain)
		add_child(life)


## The jetty's inner end, on the beach, looking out to sea along +Z.
static func jetty_transform(island: Island, ashore: bool, dock := 0) -> Transform3D:
	var across := Island.ACROSS if ashore else 1.0
	var out := island.dock_direction(dock)
	var inland := Island.DECK_HEIGHT / Island.BEACH_HEIGHT * island.beach_width()
	var foot := island.dock_shore(dock) * (1.0 - inland) * across
	var height := Island.DECK_HEIGHT * (Island.UP if ashore else 1.0)
	var forward := Vector3(out.x, 0, out.y)
	return Transform3D(Basis(Vector3.UP.cross(forward), Vector3.UP, forward), Vector3(foot.x, height, foot.y))


static func jetty_length(island: Island, ashore: bool, dock := 0) -> float:
	var foot := jetty_transform(island, ashore, dock).origin
	var shore := island.dock_shore(dock) * (Island.ACROSS if ashore else 1.0)
	return Vector2(foot.x, foot.z).distance_to(shore) + JETTY_REACH_AT_SEA * (Island.DOCK if ashore else 1.0)


## Where the boat lies: beside the jetty's end with its bow towards the open sea.
static func berth(island: Island, ashore: bool, dock := 0) -> Transform3D:
	var jetty := jetty_transform(island, ashore, dock)
	var size := Island.DOCK if ashore else 1.0
	var spot := jetty * Vector3((DECK_WIDTH * 0.5 + 1.6) * size, 0, jetty_length(island, ashore, dock) - 2.2 * size)
	spot.y = 0.0
	return Transform3D(jetty.basis.rotated(Vector3.UP, PI), spot)


## The boat shed stands beside the start of the trail.
func _add_shed(dock: int) -> void:
	var out := _island.dock_direction(dock)
	var spot := _island.shed_place(dock)
	var place := Vector3(spot.x * _across, 0.0, spot.y * _across)
	place.y = _terrain.surface_height(place.x, place.z)
	_add_structure(IslandProps.shed.bind(_island.is_poor), Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), place), _prop_scale)


func _add_sight(kind: Island.Sight, place: Vector3, path: PackedVector3Array) -> void:
	if kind == Island.Sight.NONE:
		return
	if kind == Island.Sight.LAKE:
		_add_lake()
		return
	# The wreck is best seen from its side.
	var turn := 1.1 if kind == Island.Sight.WRECK else 0.0
	var at := Transform3D(Basis(Vector3.UP, facing(place, path) + turn), place * Vector3(_across, _up, _across))
	if kind == Island.Sight.LOOKOUT and _island.village:
		# The bench looks down on the village.
		var view := _island.square_place() - place
		at.basis = Basis(Vector3.UP, atan2(view.x, view.z))
	var size := 1.0 if _ashore else (SEA_LANDMARK_SCALE if kind == Island.Sight.LIGHTHOUSE else SEA_PROP_SCALE)
	_add_structure(IslandProps.sight.bind(kind), at, size)
	var glow := IslandProps.light_of(kind)
	if glow.w > 0.0:
		var color := IslandProps.RUNE if kind == Island.Sight.STONE_CIRCLE else IslandProps.LAMP
		_add_light(at * (Vector3(glow.x, glow.y, glow.z) * size), glow.w * (1.0 if _ashore else 0.6), color)
	if kind == Island.Sight.LIGHTHOUSE:
		_add_home(at, size)
		var lamp := at * (IslandProps.LIGHTHOUSE_LAMP * size)
		var beam := LighthouseBeam.new(240.0 if _ashore else 150.0, 0.8 * size, lamp, _terrain)
		beam.position = lamp
		add_child(beam)


## Where the player's home stands, near the lighthouse, on flat ground.
static func home_place(lighthouse: Transform3D, size: float) -> Transform3D:
	return lighthouse * Transform3D(IslandProps.HOME_PLACE.basis.orthonormalized(), IslandProps.HOME_PLACE.origin * size)


## Which way a sight is turned: its front faces the trail.
static func facing(place: Vector3, path: PackedVector3Array) -> float:
	var arrival := path[-3] - place
	return atan2(arrival.x, arrival.z)


func _add_home(lighthouse: Transform3D, size: float) -> void:
	var at := home_place(lighthouse, size)
	at.origin.y = _terrain.surface_height(at.origin.x, at.origin.z)
	_add_structure(Houses.home.bind(_island.is_poor), at, size)
	_add_smoke(at * (Houses.chimney_top(Houses.home_plan(_island.is_poor)) * size))
	_add_light(at * (Vector3(0.86, 1.9, 3.4) * size), 7.0 * size, IslandProps.LAMP)
	home = at * Transform3D(Basis(Vector3.UP, PI), Houses.HOME_DOORSTEP * size)
	if _ashore and _island.is_lively:
		homes[-1] = Home.new("player", Houses.home_plan(_island.is_poor), at)


## Boats are built and sold here. The one on the slipway is the first that the player can afford.
func _add_shipyard() -> void:
	if _island.shipyard_angle == 0.0:
		return
	var place := _island.shipyard_place()
	var at := _on_ground(Vector2(place.x, place.y), place.z)
	_add_structure(Houses.shipyard.bind(_island.is_poor), at, _prop_scale)
	_add_light(at * (Houses.YARD_LAMP * _prop_scale), 9.0 * (1.0 if _ashore else 0.6), IslandProps.LAMP)
	var boat := FOR_SALE.mesh
	var berth := at * Transform3D(Basis.IDENTITY, Houses.SLIP_BOAT * _prop_scale)
	berth = berth.scaled_local(Vector3.ONE * Island.DOCK * _prop_scale)
	_show(boat, berth)
	if _ashore:
		_collide(boat.create_trimesh_shape(), berth)
		var spot := at * Houses.BUILDER
		_add_villager(Villager.builder(), Transform3D(at.basis * Basis(Vector3.UP, PI), spot))


func _add_villager(who: Villager, at: Transform3D) -> void:
	who.transform = at
	villagers.append(who)
	add_child(who)
	_collide_post(at.origin, 0.3, 1.8)
	who.post = _body.get_child(-1)


## Whether the ground at a point is a wooden floor.
func is_on_floorboards(point: Vector3) -> bool:
	for room in _wooden_floors:
		if (room[1] as AABB).has_point(room[0] * point):
			return true
	return false


## The stream with its bridge, and signposts along the long walk.
func _add_wilds() -> void:
	if _island.has_stream():
		var stream := Stream.new(_terrain, _across, _up, _prop_scale)
		add_child(stream)
		_add_stream_rocks(stream)
	var loop := _island.loop_course()
	if loop.is_empty():
		return
	var deck := _island.bridge_place()
	if deck.origin != Vector3.ZERO:
		var length := Island.BRIDGE_HALF * 2.0 * _across / _prop_scale
		var at := Transform3D(deck.basis, deck.origin * Vector3(_across, _up, _across) + Vector3(0, 0.06 * _prop_scale, 0))
		_add_structure(Ruins.bridge.bind(length), at, _prop_scale)
		_wooden_floors.append([at.affine_inverse(), AABB(Vector3(-1.2, -0.5, -length * 0.5), Vector3(2.4, 1.5, length))])
	# Where the walk begins, and where a trail to a sight leaves it.
	_add_signpost(loop, 1, PackedFloat32Array([_direction(loop[1], loop[4])]))
	for sight in _island.sights():
		if sight[0] in [Island.Sight.MINE, Island.Sight.CHAPEL, Island.Sight.LOOKOUT]:
			var fork: Vector3 = sight[2][0]
			var i := loop.find(fork)
			if i > 1 and i < loop.size() - 2:
				_add_signpost(loop, i, PackedFloat32Array([_direction(loop[i], loop[i + 2]), _direction(fork, sight[2][3]), _direction(loop[i], loop[i - 2])]))


static func _direction(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


## Beside a trail, on the side that is further from all others.
func _add_signpost(trail: PackedVector3Array, i: int, ways: PackedFloat32Array) -> void:
	var here := Vector2(trail[i].x, trail[i].z)
	var aside := Vector2(trail[i + 1].x - trail[i - 1].x, trail[i + 1].z - trail[i - 1].z).normalized().orthogonal() * 1.15
	var spot := here + aside if _island.trail_distance(here + aside) > _island.trail_distance(here - aside) else here - aside
	_add_structure(Ruins.signpost.bind(ways), _on_ground(spot, 0.0), _prop_scale)


## Boulders on both sides of every waterfall and around the spring.
func _add_stream_rocks(stream: Stream) -> void:
	var spots := PackedVector3Array()
	var course := _island.stream_course()
	var spring := course[0] * Vector3(_across, _up, _across)
	var uphill := (course[0] - course[2]) * Vector3(1, 0, 1)
	for turn: float in [-1.3, -0.45, 0.45, 1.3]:
		spots.append(spring + uphill.normalized().rotated(Vector3.UP, turn) * (Island.STREAM_HALF + 0.35) * _across)
	for fall in stream.falls:
		var nearest := 0
		for i in course.size() - 1:
			var here := course[i] * Vector3(_across, 0, _across)
			if here.distance_squared_to(fall * Vector3(1, 0, 1)) < (course[nearest] * Vector3(_across, 0, _across)).distance_squared_to(fall * Vector3(1, 0, 1)):
				nearest = i
		var side := ((course[nearest + 1] - course[nearest]) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
		for way: float in [-1.0, 1.0]:
			spots.append(fall + side * way * (Island.STREAM_HALF + 0.45) * _across)
	# The one with a single boulder: a second lump beside it would stick out of a steep slope.
	var mesh := _model(IslandProps.rock, _island.rock_color, 1)
	for i in spots.size():
		var size := [2.1, 1.6, 2.5, 1.8][i % 4] * _prop_scale as float
		var at := LowPoly.settle(_terrain.surface_height, spots[i].x, spots[i].z, i * 2.1, Vector2.ONE * size, true)
		at.origin.y = _terrain.surface_height(spots[i].x, spots[i].z)
		# Buried up to where it is widest, all around, so that nobody sees under it.
		var air := -INF
		for turn in 12:
			var out := Vector2.from_angle(TAU * turn / 12.0) * 1.15 * size
			var side := at * Vector3(out.x, 0.32 * size, out.y)
			air = maxf(air, side.y - _terrain.surface_height(side.x, side.z))
		at.origin.y -= air + 0.06 * size
		_show(mesh, at.scaled_local(Vector3.ONE * size))
		if _ashore:
			var shape := ConvexPolygonShape3D.new()
			shape.points = at.scaled_local(Vector3.ONE * size) * mesh.create_convex_shape().points
			_collide(shape, Transform3D.IDENTITY)


## The lake with its pier, reeds and water lilies.
func _add_lake() -> void:
	add_child(Lake.new(_island, _across, _up, _dock))
	var middle := _island.lake_place()
	var landing := _island.lake_landing()
	var ahead := (middle - landing) * Vector3(1, 0, 1)
	var pier := lake_pier(_island, _ashore)
	var length := lake_pier_length(_ashore)
	var width := PIER_WIDTH * _prop_scale
	_show(IslandProps.jetty(length, width, 3.2 * _up), pier)
	var deck := BoxShape3D.new()
	deck.size = Vector3(width, 0.3, length)
	_collide(deck, pier * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, length * 0.5)))
	# Nothing grows on the pier, or where one steps onto it.
	_taken.append([pier.affine_inverse(), AABB(Vector3(-width * 0.5, -1.0, -3.0 * _prop_scale), Vector3(width, 2.0, length))])
	_add_lantern(pier * Transform3D(Basis.IDENTITY, Vector3(-width * 0.42, 0, length - 0.4 * _prop_scale)))
	# A bench on the bank, looking over the water.
	var aside := ahead.normalized().cross(Vector3.UP)
	var seat := landing + aside * 2.3 - ahead.normalized() * 0.3
	spots.lake_bench = _on_ground(Vector2(seat.x, seat.z), atan2(ahead.x, ahead.z))
	_add_structure(Houses.bench, spots.lake_bench, _prop_scale)
	var boat := landing - aside * 2.6 - ahead.normalized() * 0.2
	_add_structure(IslandProps.rowboat.bind(1), _on_ground(Vector2(boat.x, boat.z), atan2(ahead.x, ahead.z) + 0.5), _prop_scale)

	var reeds: Array[Mesh] = [_model(IslandProps.reeds, _island.grass_color, 0), _model(IslandProps.reeds, _island.grass_color, 1)]
	var lilies: Array[Mesh] = [IslandProps.water_lilies(0), IslandProps.water_lilies(1)]
	var reed_places: Array[Array] = [[], []]
	var lily_places: Array[Array] = [[], []]
	var way_in := Vector2(-ahead.x, -ahead.z).angle()
	for i in 150:
		var angle := _rng.randf() * TAU
		var is_open := absf(angle_difference(angle, way_in)) < 0.62
		# They grow in stretches, with open water in between.
		var out := Vector2.from_angle(angle)
		if is_open or sin(angle * 5.0 + _island.shape_seed) + 0.5 * sin(angle * 11.0) < -0.1:
			continue
		var is_lily := i % 4 == 0
		var off := _rng.randf_range(-2.6, -1.3) if is_lily else _rng.randf_range(-0.85, 0.25)
		var spot := out * (_island.lake_shore(angle) + off)
		var place := Vector3((middle.x + spot.x) * _across, middle.y * _up, (middle.z + spot.y) * _across)
		if not is_lily:
			place.y = _terrain.surface_height(place.x, place.z)
		var size := _rng.randf_range(0.8, 1.25) * _prop_scale
		(lily_places if is_lily else reed_places)[i / 4 % 2].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), place).scaled_local(Vector3.ONE * size))
	for i in 2:
		_show_many(reeds[i], reed_places[i])
		_show_many(lilies[i], lily_places[i])


## The inner end of the pier on the lake, looking over the water along +Z.
static func lake_pier(island: Island, ashore: bool) -> Transform3D:
	var across := Island.ACROSS if ashore else 1.0
	var up := Island.UP if ashore else 1.0
	var landing := island.lake_landing()
	var ahead := ((island.lake_place() - landing) * Vector3(1, 0, 1)).normalized()
	var spot := landing - ahead * 0.35
	return Transform3D(Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead), Vector3(spot.x * across, (landing.y + 0.06) * up, spot.z * across))


static func lake_pier_length(ashore: bool) -> float:
	return (Island.LAKE_PIER + 1.2) * (Island.ACROSS if ashore else 1.0)


func _add_jetty(dock: int) -> void:
	var at := jetty_transform(_island, _ashore, dock)
	var length := jetty_length(_island, _ashore, dock)
	var width := DECK_WIDTH * _dock
	var mesh := IslandProps.jetty(length, width, 4.0 * _dock)
	_show(mesh, at)
	if dock == 0:
		_find_gull_posts(mesh, at, IslandProps.jetty_posts(length, width))
	var deck := BoxShape3D.new()
	deck.size = Vector3(width, 0.4 if _ashore else 2.0, length)
	_collide(deck, at * Transform3D(Basis.IDENTITY, Vector3(0, -deck.size.y * 0.5, length * 0.5)))
	if _ashore:
		for post in IslandProps.jetty_posts(length, width):
			_collide_post(at * post, 0.07 * width, 1.5)
	_add_lantern(at * Transform3D(Basis.IDENTITY, Vector3(-width * 0.4, 0, length - 0.5 * _dock)))
	if _ashore:
		# Lanterns mark the way inland.
		var path := _island.dock_path(dock)
		for i: int in [1, 6, 11, 15]:
			var ahead := (path[i + 1] - path[i]) * Vector3(1, 0, 1)
			var spot := path[i] * _across + ahead.normalized().cross(Vector3.UP) * 3.2
			var flat := Vector2(spot.x, spot.z) / _across
			var center := Vector2(_island.square_place().x, _island.square_place().z)
			if _island.blocks_door(flat, 0.2) or (_island.village and flat.distance_to(center) < Island.SQUARE_RADIUS + 1.0):
				continue
			spot.y = _terrain.surface_height(spot.x, spot.z)
			_add_lantern(Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)), spot))


## The tops of the last posts of the jetty, but not of those beside the boat.
func _find_gull_posts(jetty: ArrayMesh, at: Transform3D, posts: PackedVector3Array) -> void:
	var corners: PackedVector3Array = jetty.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var found := PackedVector3Array()
	for i: int in [posts.size() - 2, posts.size() - 6]:
		var top := posts[i]
		for corner in corners:
			if absf(corner.x - top.x) < 0.1 * _dock and absf(corner.z - top.z) < 0.1 * _dock:
				top.y = maxf(top.y, corner.y)
		found.append(at * top)
	spots.gull_posts = found


func _add_village() -> void:
	var houses := _island.house_places()
	if houses.is_empty():
		return
	for i in houses.size():
		var at := _on_ground(Vector2(houses[i].x, houses[i].y), houses[i].z)
		if i == _island.shop_index():
			_add_fish_shop(at)
			continue
		_add_structure(Houses.hall.bind(_island.is_poor) if i == 0 else Houses.village_house.bind(i, _island.is_poor), at, _prop_scale)
		if _ashore and _island.is_lively:
			homes[i] = Home.new("hall" if i == 0 else "", Houses.meeting_plan() if i == 0 else Houses.village_plan(i, _island.is_poor), at)
		if i % 3 == 1:
			_add_smoke(at * (Houses.chimney_top(Houses.village_plan(i, _island.is_poor)) * _prop_scale))

	# Smaller things go around the square and on the beach, wherever the trails leave room.
	var out := _island.dock_direction()
	var across := out.orthogonal()
	var square := Vector2(_island.square_place().x, _island.square_place().z)
	var toward_sea := atan2(out.x, out.y)
	var well := square
	for step in 8:
		var spot := square + out.rotated(step * TAU / 8.0) * 1.7
		if _island.trail_distance(spot) > _island.trail_distance(well) and not _island.blocks_door(spot, 0.4):
			well = spot
	spots.well = _on_ground(well, 0.0)
	_add_structure(IslandProps.well.bind(_island.is_poor), spots.well, _prop_scale)
	var stalls := 0
	var lamps: Array[Vector2] = []
	for step in 24:
		var side := out.rotated((step * 7 % 24) * TAU / 24.0)
		var spot := square + side * 3.4
		var facing := atan2(-side.x, -side.y)
		if stalls < (1 if _island.is_poor else 3) and _island.trail_distance(spot) > 1.0 and spot.distance_to(well) > 1.9 \
				and not _is_taken(spot.x * _across, spot.y * _across) and not _island.blocks_door(spot, 0.6):
			_add_structure(IslandProps.market_stall.bind(stalls, _island.is_poor), _on_ground(spot, facing), _prop_scale)
			stalls += 1
			if stalls == 1:
				spots.stall = _on_ground(spot, facing)
			continue
		spot = square + side * 4.0
		var is_apart := lamps.all(func(lamp: Vector2) -> bool: return lamp.distance_to(spot) > 3.5)
		if is_apart and _island.trail_distance(spot) > 1.0 and not _island.blocks_door(spot, 0.2) \
				and not _is_taken(spot.x * _across, spot.y * _across):
			_add_lantern(_on_ground(spot, facing - PI * 0.5))
			lamps.append(spot)
	for street in _island.lanes():
		var spot := Vector2(street[-1].x, street[-1].z)
		_add_lantern(_on_ground(spot, toward_sea))
	var beach := _island.dock_shore() - out * 3.0
	spots.racks = [_on_ground(beach + across * 4.2, toward_sea), _on_ground(beach + across * 6.6 - out * 0.7, toward_sea + 0.3)]
	for rack: Transform3D in spots.racks:
		_add_structure(IslandProps.drying_rack, rack, _prop_scale)
	_add_structure(IslandProps.rowboat, _on_ground(beach + across * 5.4 + out * 1.7, toward_sea + 0.35), _prop_scale)
	_add_structure(IslandProps.rowboat.bind(2), _on_ground(_above_water(beach - across * 6.4 + out * 1.0), toward_sea - 0.4), _prop_scale)
	if _island.is_lively:
		_add_yards()


## Washing lines, a coop for hens, and gulls over the jetty. VillageLife brings the rest.
func _add_yards() -> void:
	var places := VillageLife.yards(_island)
	spots.washing = []
	for i in places.size():
		if places[i] == Vector3.INF:
			continue
		var at := _on_ground(Vector2(places[i].x, places[i].y), places[i].z)
		_yards.append(Vector3(at.origin.x, at.origin.z, VillageLife.YARDS[i].x * _across / Island.ACROSS))
		if i == 1:
			at = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.2) * _prop_scale)
			at.origin.y = _terrain.surface_height(at.origin.x, at.origin.z)
			spots.coop = at
			_add_structure(Animals.coop, at, _prop_scale)
			# The yard keeps plants away, without changing where all others stand.
			_taken.pop_back()
			continue
		spots.washing.append(at)
		_show(WashingLine.posts(), at.scaled_local(Vector3.ONE * _prop_scale))
		for side: float in [-1.0, 1.0]:
			_collide_post(at * Vector3(side * WashingLine.HALF * _prop_scale, 0, 0), 0.09 * _prop_scale, 2.0 * _prop_scale)
		var washing := WashingLine.new()
		washing.transform = at.scaled_local(Vector3.ONE * _prop_scale)
		add_child(washing)
	var jetty := jetty_transform(_island, _ashore)
	var length := jetty_length(_island, _ashore)
	if not _ashore:
		add_child(Gulls.new(jetty * Vector3(0, 0, length), 0.6, 5, PackedVector3Array()))


func _add_fish_shop(at: Transform3D) -> void:
	_add_structure(Houses.fish_shop.bind(_island.is_poor), at, _prop_scale)
	_add_light(at * (Houses.SHOP_LAMP * _prop_scale), 7.5 * (1.0 if _ashore else 0.6), IslandProps.LAMP)
	if not _ashore:
		return
	_add_villager(Villager.fishmonger(), at * Transform3D(Basis(Vector3.UP, PI), Houses.SHOPKEEPER))
	var room := Houses.SHOP
	spots.cat = at * Transform3D(Basis(Vector3.UP, PI + 0.3), Vector3(-1.5, 0, room.z * 0.5 + 1.3))
	spots.cat.origin.y = _terrain.surface_height(spots.cat.origin.x, spots.cat.origin.z)
	_wooden_floors.append([at.affine_inverse(), AABB(Vector3(-room.x * 0.5, 0.0, -room.z * 0.5), room)])
	# It must not rain into the room.
	var roof := GPUParticlesCollisionBox3D.new()
	roof.size = room + Vector3(0.6, 0.4, 0.6)
	roof.transform = at * Transform3D(Basis.IDENTITY, Vector3(0, Houses.FLOOR + room.y * 0.5, 0))
	add_child(roof)


## A place on the beach that the waves do not reach, further inland if need be.
func _above_water(spot: Vector2) -> Vector2:
	var inland := -_island.dock_direction()
	for step in 40:
		var bow := (spot - inland * 0.9) * _across
		if _terrain.surface_height(bow.x, bow.y) > 0.4 * _up:
			break
		spot += inland * 0.25
	return spot


## A transform on the ground at a sea-size position, with its front turned to a direction.
func _on_ground(spot: Vector2, facing: float) -> Transform3D:
	var place := Vector3(spot.x * _across, 0.0, spot.y * _across)
	place.y = _terrain.surface_height(place.x, place.z)
	return Transform3D(Basis(Vector3.UP, facing), place)


func _add_smoke(at: Vector3) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 7
	puff.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.86, 0.77, 0.7)
	Climate.follow_daylight(paint)
	puff.material = paint
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.35))
	size.add_point(Vector2(0.4, 1.0))
	size.add_point(Vector2(1.0, 0.0))
	var smoke := CPUParticles3D.new()
	smoke.position = at
	smoke.mesh = puff
	smoke.amount = 7
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.direction = Vector3(0.35, 1.0, 0.1)
	smoke.spread = 8.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 1.0 * _prop_scale
	smoke.initial_velocity_max = 1.4 * _prop_scale
	smoke.scale_amount_min = 0.8 * _prop_scale
	smoke.scale_amount_max = 1.3 * _prop_scale
	smoke.scale_amount_curve = size
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)


func _add_lantern(at: Transform3D) -> void:
	if _ashore:
		_collide_post(at.origin, 0.13, 2.6)
	_show(IslandProps.lantern_post(), at.scaled_local(Vector3.ONE * (1.0 if _ashore else 0.6)))
	_add_light(at * (Vector3(0.5, 2.0, 0) * (1.0 if _ashore else 0.6)), 8.0 if _ashore else 5.0, IslandProps.LAMP)


func _add_stacks() -> void:
	var places := _island.stack_places()
	for i in places.size():
		# Tall and slim: the height grows with the size only partly.
		var size := places[i].z
		var scale_by := Vector3(size * 0.8, size * 1.35, size * 0.8)
		if _ashore:
			scale_by *= Vector3(2.2, 1.8, 2.2)
		var at := Transform3D(Basis(Vector3.UP, i * 1.7), Vector3(places[i].x * _across, 0, places[i].y * _across))
		_show(IslandProps.sea_stack(_island.rock_color, i), at.scaled_local(scale_by))
		if not _ashore:
			var shape := CylinderShape3D.new()
			shape.radius = size * 0.95
			shape.height = 14.0
			_collide(shape, at)


func _add_nature() -> void:
	var pines: Array[Mesh] = []
	var dead: Array[Mesh] = []
	var rocks: Array[Mesh] = []
	for i in 3:
		pines.append(_model(IslandProps.pine, _island.tree_color, i))
		dead.append(_model(func(_color: Color, variant: int) -> Mesh: return IslandProps.dead_tree(variant), Color.BLACK, i, "dead"))
		rocks.append(_model(IslandProps.rock, _island.rock_color, i))
	var trees := int((300 if _ashore else 200) * _island.forest * _plenty)
	var trunk := 0.3 if _ashore else 0.0
	_scatter(pines, int(trees * (1.0 - _island.dead_trees)), Vector2(0.75, 1.5), _is_wooded, trunk)
	_scatter(dead, int(trees * _island.dead_trees), Vector2(0.8, 1.3), _is_open, trunk)
	# Rocks lie along the shore, which grows more slowly than the land.
	_scatter(rocks, int((90 if _ashore else 60) * sqrt(_plenty)), Vector2(0.5, 2.6), _is_rocky, 0.75 if _ashore else 0.0, 1.45)
	var bushes: Array[Mesh] = [_model(IslandProps.bush, _island.tree_color, 0), _model(IslandProps.bush, _island.grass_color, 1)]
	_scatter(bushes, int((120 if _ashore else 45) * _plenty), Vector2(0.6, 1.5), _is_open, 0.5 if _ashore else 0.0, 1.3)
	if _ashore:
		# Small things that can't be seen from the boat.
		var green := _island.grass_color
		var grass: Array[Mesh] = [IslandProps.grass_tuft(green), IslandProps.grass_tuft(green * 1.15), IslandProps.grass_tuft(green * 0.85)]
		_scatter(grass, int(2000 * _plenty), Vector2(0.7, 1.6), _is_open, 0.0, 0.0, 4, Island.CLEARING + 0.05)
		var flowers: Array[Mesh] = [IslandProps.flower(Color(0.85, 0.78, 0.62)), IslandProps.flower(Color(0.68, 0.45, 0.55))]
		_scatter(flowers, int(130 * _plenty), Vector2(0.8, 1.3), _is_open, 0.0, 0.0, 5, Island.CLEARING + 0.05)
		var fallen: Array[Mesh] = [IslandProps.fallen_log(0), IslandProps.stump()]
		_scatter(fallen, int(35 * _island.forest * _plenty), Vector2(0.8, 1.3), _is_wooded, 0.4, 2.0)
		var washed_up: Array[Mesh] = [IslandProps.driftwood(0), IslandProps.driftwood(1), IslandProps.grass_tuft(_island.sand_color * 0.95)]
		_scatter(washed_up, int(45 * sqrt(_plenty)), Vector2(0.7, 1.5), _is_beach, 0.0, 1.4)
		var pebbles: Array[Mesh] = [IslandProps.pebbles(_island.rock_color, 0), IslandProps.pebbles(_island.rock_color * 1.2, 1)]
		_scatter(pebbles, int(220 * sqrt(_plenty)), Vector2(0.6, 1.7), _is_beach, 0.0, 1.25)


## Islands of the same colours share their models.
static func _model(make: Callable, color: Color, variant: int, kind := "") -> Mesh:
	var key := [kind if kind else String(make.get_method()), color, variant]
	if not _models.has(key):
		_models[key] = make.call(color, variant)
	return _models[key]


## Spreads copies over all the ground a rule allows. A solid radius above 0 makes them block the
## player: things that lie on the ground with their real shape, trees with a trunk of that radius.
## Things with a reach lie on the slope and cover that many metres around them.
## With a cluster above 1, every spot gets that many copies close together.
func _scatter(meshes: Array[Mesh], amount: int, sizes: Vector2, allowed: Callable, solid: float,
		reach := 0.0, cluster := 1, most_trodden := 0.02) -> void:
	var places: Array[Array] = []
	for i in meshes.size():
		places.append([])
	var outlines: Array[PackedVector3Array] = []
	if solid > 0.0 and reach > 0.0:
		for mesh in meshes:
			outlines.append(mesh.create_convex_shape().points)
	var half := _island.radius * 1.4 * _across
	var made := 0
	for attempt in amount * 12:
		if made >= amount:
			break
		var x := _rng.randf_range(-half, half)
		var z := _rng.randf_range(-half, half)
		var ground := _terrain.sample(x, z)
		if ground.x < 0.1 * _up or ground.y > most_trodden or not allowed.call(x, z, ground.x / _up) \
				or _is_taken(x, z, 0.8 if cluster == 1 else -0.15):
			continue
		made += 1
		for extra in cluster - 1:
			var near := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.4, 1.8)
			var spot := Vector3(x + near.x, 0.0, z + near.y)
			# Every plant of a cluster needs soil of its own.
			if not _is_soil(spot.x, spot.z, 0.22) or _is_taken(spot.x, spot.z, -0.15):
				continue
			spot.y = _terrain.surface_height(spot.x, spot.z) - 0.04
			places[(made + extra) % meshes.size()].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), spot)
					.scaled_local(Vector3.ONE * _rng.randf_range(sizes.x, sizes.y)))
		var size := _rng.randf_range(sizes.x, sizes.y) * _prop_scale
		var yaw := _rng.randf() * TAU
		var is_in_yard := cluster == 1 and _is_in_yard(x, z)
		var at := LowPoly.settle(_terrain.surface_height, x, z, yaw, Vector2.ONE * maxf(reach, 0.15) * size, reach > 0.0)
		if reach <= 0.0:
			at.basis *= Basis.from_euler(Vector3(_rng.randf_range(-0.06, 0.06), 0, _rng.randf_range(-0.06, 0.06)))
		# Only left out here, so that everything else stays where it was.
		if is_in_yard:
			continue
		at.origin.y -= 0.05 * size
		places[made % meshes.size()].append(at.scaled_local(Vector3.ONE * size))
		if solid > 0.0 and reach > 0.0:
			# A convex shape is solid inside. A shell of triangles would let the player slip in.
			var shape := ConvexPolygonShape3D.new()
			shape.points = at.scaled_local(Vector3.ONE * size) * outlines[made % meshes.size()]
			_collide(shape, Transform3D.IDENTITY)
		elif solid > 0.0:
			_collide_post(at.origin, solid * size, 4.0)
	for i in meshes.size():
		_show_many(meshes[i], places[i])


func _show_many(mesh: Mesh, places: Array) -> void:
	if places.is_empty():
		return
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for i in places.size():
		crowd.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = crowd
	add_child(node)


func _is_in_yard(x: float, z: float) -> bool:
	for yard in _yards:
		if Vector2(x, z).distance_to(Vector2(yard.x, yard.y)) < yard.z + 0.9 * _prop_scale:
			return true
	return false


func _is_taken(x: float, z: float, margin := 0.8) -> bool:
	for structure in _taken:
		var spot: Vector3 = structure[0] * Vector3(x, 0, z)
		var outline: AABB = structure[1].grow(margin)
		if spot.x > outline.position.x and spot.x < outline.end.x and spot.z > outline.position.z and spot.z < outline.end.z:
			return true
	return false


## Woods grow in patches that are in the same places at both sizes.
func _is_wooded(x: float, z: float, height: float) -> bool:
	return height > 1.5 and _island.is_wooded(Vector2(x, z) / _across) and _is_soil(x, z, 0.35 * _prop_scale)


## Whether plants can grow here: the ground is painted as grass all around the point.
func _is_soil(x: float, z: float, reach: float) -> bool:
	for step: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if _terrain.surface_at(x + step.x * reach, z + step.y * reach) != IslandTerrain.Surface.GRASS:
			return false
	return true


func _is_open(x: float, z: float, height: float) -> bool:
	return height > 1.35 and _is_soil(x, z, 0.25 * _prop_scale)


func _is_beach(x: float, z: float, height: float) -> bool:
	return height > 0.15 and height < 1.25 and _terrain.surface_at(x, z) == IslandTerrain.Surface.SAND


## Boulders gather along the shore, a few lie further up.
func _is_rocky(x: float, z: float, height: float) -> bool:
	if _island.has_lake() and _island.lake_shore_distance(Vector2(x, z) / _across) < 0.8:
		return false
	var in_cove := _island.wildness(Vector2(x, z).angle()) < 0.4
	return not (in_cove and height < 1.2) and (height < 1.0 or _rng.randf() < 0.25) \
			and _terrain.flatness(x, z) > (0.77 if _ashore else 0.56)


## "make" is a model function from IslandProps that takes the ground around the model.
func _add_structure(make: Callable, at: Transform3D, size: float) -> void:
	var ground := func(x: float, z: float) -> float:
		var spot := at * (Vector3(x, 0, z) * size)
		return (_terrain.surface_height(spot.x, spot.z) - at.origin.y) / size
	var mesh: ArrayMesh = make.call(ground)
	_taken.append([at.scaled_local(Vector3.ONE * size).affine_inverse(), mesh.get_aabb()])
	_show(mesh, at.scaled_local(Vector3.ONE * size))
	if _ashore:
		var solid := mesh.create_trimesh_shape()
		if mesh.has_meta("slopes"):
			solid.set_faces(solid.get_faces() + (mesh.get_meta("slopes") as PackedVector3Array))
		_collide(solid, at)


func _show(mesh: Mesh, at: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = at
	add_child(node)


func _collide(shape: Shape3D, at: Transform3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = at
	_body.add_child(node)


## An upright post that blocks the player, standing at a point.
func _collide_post(foot: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_collide(shape, Transform3D(Basis.IDENTITY, foot + Vector3.UP * height * 0.5))


func _add_light(at: Vector3, reach: float, color: Color) -> void:
	var light := Lamp.new()
	light.position = at
	light.omni_range = reach
	light.light_color = color
	light.light_energy = 1.6
	light.light_specular = 0.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 140.0
	add_child(light)
