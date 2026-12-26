class_name VillageLife
extends Node3D
## Who lives in a village besides its shopkeepers, and the animals there. Only ashore.
## The washing lines and the hens' yard are part of the scenery, see yards().

const Act := Resident.Act
const Stop := Resident.Stop
## Half the size of a yard for a washing line and for hens, in real metres.
const YARDS: Array[Vector2] = [Vector2(2.3, 1.1), Vector2(2.6, 2.6), Vector2(2.3, 1.1)]

## Everybody and everything that villagers and the dog walk around. They all share this list.
var _about: Array[Node3D] = []
var residents: Array[Resident] = []
var roads: VillageRoads
var _island: Island
var _scenery: IslandScenery
var _terrain: IslandTerrain
var _creatures: Array[Node3D] = []
var _homes: Array[Transform3D] = []
## The number of each home among the houses of the village.
var _numbers := PackedInt32Array()
var _depths := PackedFloat32Array()
## Benches in front of houses: which home, and where one sits.
var _seats := {}


func _init(scenery: IslandScenery, terrain: IslandTerrain) -> void:
	_scenery = scenery
	_terrain = terrain
	_island = terrain.island
	_lay_roads()
	_people()
	_animals()


## Tells everybody where the player is.
func notice(player: Vector3) -> void:
	for creature in _creatures:
		creature.call("notice", player)


## After the residents have caught up with the time that the player was in a house.
func catch_up(seconds: float) -> void:
	for creature in _creatures:
		if creature is Pets.Dog and seconds > Resident.LONG_ABSENCE:
			(creature as Pets.Dog).settle()


## Free places near the square, at sea size: x, z and direction. They are the same at sea and
## ashore. The first and the last are for washing lines, the second is for hens.
static func yards(island: Island) -> PackedVector3Array:
	var found := PackedVector3Array()
	var square := Vector2(island.square_place().x, island.square_place().z)
	for half in YARDS:
		var best := Vector3.INF
		var nearest := INF
		for ring in 22:
			var out := Island.SQUARE_RADIUS + 0.8 + ring * 0.5
			for step in 40:
				var spot := square + Vector2.from_angle(TAU * step / 40.0) * out
				for yaw: float in [0.0, PI * 0.25, PI * 0.5, PI * 0.75]:
					if out < nearest and _is_free(island, spot, yaw, half / Island.ACROSS, found):
						nearest = out
						best = Vector3(spot.x, spot.y, yaw)
			if best != Vector3.INF:
				break
		found.append(best)
	return found


static func _is_free(island: Island, spot: Vector2, yaw: float, half: Vector2, others: PackedVector3Array) -> bool:
	for other in others:
		if other != Vector3.INF and spot.distance_to(Vector2(other.x, other.y)) < 5.0:
			return false
	var level := island.sample(spot).x
	if level < 1.45:
		return false
	for x: float in [-1.0, 0.0, 1.0]:
		for y: float in [-1.0, 0.0, 1.0]:
			var corner := spot + Vector2(x * half.x, y * half.y).rotated(-yaw)
			if island.trail_distance(corner) < 0.75 or island.blocks_door(corner, 0.3) or absf(island.sample(corner).x - level) > 0.16:
				return false
			if island.has_lake() and island.lake_shore_distance(corner) < 1.0:
				return false
			for house in island.house_places():
				var local := (corner - Vector2(house.x, house.y)).rotated(house.z)
				if absf(local.x) < Island.HOUSE_HALF.x + 0.15 and absf(local.y) < Island.HOUSE_HALF.y + 0.3:
					return false
	return true


func _lay_roads() -> void:
	roads = VillageRoads.new(_terrain.surface_height)
	for path in _island.paths().slice(0, 3 + _island.village_lanes.size()):
		roads.add_street(_past_lamps(path))
	for sight in _island.sights():
		if sight[0] == Island.Sight.LAKE:
			roads.add_street(_past_lamps(sight[2]))
	var houses := _island.house_places()
	for i in houses.size():
		if i == 0 or i == _island.shop_index():
			continue
		var at := _on_ground(Vector3(houses[i].x, 0, houses[i].y) * Island.ACROSS, houses[i].z)
		var plan := Houses.village_plan(i, _island.is_poor)
		var depth := plan.size.z * 0.5
		roads.add_branch(at * Vector3(0, 0, depth + 3.2))
		roads.add_street(PackedVector3Array([at * Vector3(0, 0, depth + 3.2), at * Vector3(0, 0, depth + 2.0)]))
		roads.add_street(PackedVector3Array([at * Vector3(0, 0, depth + 2.0), at * Vector3(0, 0.15, depth + 1.0), _inside(at, depth)]), true)
		if i % 4 == 2:
			_seats[_homes.size()] = _on_bench(at * Transform3D(Basis.IDENTITY, Vector3(-plan.size.x * 0.31, 0, depth + 0.45)))
		_homes.append(at)
		_numbers.append(i)
		_depths.append(depth)


## The way along a path in real metres. A lamp post stands at the very end of every lane, so
## whatever begins or ends there goes past it.
func _past_lamps(path: PackedVector3Array) -> PackedVector3Array:
	var street := _real(path)
	for lane in _island.lanes():
		for i: int in [0, street.size() - 1]:
			if Vector2(path[i].x - lane[-1].x, path[i].z - lane[-1].z).length() < 0.05:
				var on := (lane[-1] - lane[-2]) * Vector3(1, 0, 1)
				roads.keep_off(street[i], 0.8)
				street[i] = _grounded(street[i] + on.normalized().cross(Vector3.UP) * 0.9)
	return street


func _people() -> void:
	if _homes.size() < 8:
		return
	var spots := _scenery.spots
	var square := _island.square_place() * Vector3(Island.ACROSS, 0, Island.ACROSS)
	var well: Vector3 = spots.well.origin
	var toward := ((square - well) * Vector3(1, 0, 1)).normalized()
	var water := _beside(well, toward * 1.6, Act.DRAW_WATER)
	# Two people who meet between the well and the houses.
	var aside := toward.cross(Vector3.UP)
	var meeting := square + aside * 3.6 + toward * 2.2
	var talks: Array[Stop] = [_facing(meeting, meeting + aside * 1.25, Act.CHAT), _facing(meeting + aside * 1.25, meeting, Act.CHAT)]
	talks[0].partner = talks[1]
	talks[1].partner = talks[0]
	var street := _real(_island.dock_path(0))
	var sea := _island.dock_direction()
	var beach := street[1] + Vector3(-sea.y, 0, sea.x) * 1.5
	var outlook := _facing(beach, beach + Vector3(sea.x, 0, sea.y), Act.LOOK_OUT)
	var racks: Array[Stop] = []
	for rack: Transform3D in spots.racks:
		racks.append(Stop.new(_grounded(rack * Vector3(0.5, 0, -1.2)), rack.basis.get_euler().y + PI, Act.HANG_FISH))
	var washing: Array[Stop] = []
	for line: Transform3D in spots.washing:
		washing.append(Stop.new(_grounded(line * Vector3(0.3, 0, 0.7)), line.basis.get_euler().y, Act.HANG_WASHING))
	var corners: Array[Stop] = []
	for lane in _island.lanes():
		var points := _real(lane)
		corners.append(_facing(points[-4], points[0], Act.STAND))
	var stall: Array[Stop] = []
	if spots.has("stall"):
		var at: Transform3D = spots.stall
		stall = [Stop.new(_grounded(at * Vector3(0, 0, -0.55)), at.basis.get_euler().y + PI, Act.SELL), Stop.new(_grounded(at * Vector3(0.4, 0, 1.6)), at.basis.get_euler().y, Act.CHAT)]
		stall[1].partner = stall[0]
	for list: Array[Stop] in [[water, outlook] as Array[Stop], talks, washing, corners]:
		for stop in list:
			roads.add_branch(stop.place)
	# Around the stall, and up to the racks from behind.
	if stall:
		var at: Transform3D = spots.stall
		roads.add_branch(stall[1].place)
		roads.add_street(PackedVector3Array([stall[1].place, at * Vector3(-2.6, 0, 1.6), at * Vector3(-2.6, 0, -2.0), at * Vector3(0, 0, -2.0), stall[0].place]))
	for i in racks.size():
		var behind: Vector3 = spots.racks[i] * Vector3(0.5, 0, -2.6)
		roads.add_branch(behind)
		roads.add_street(PackedVector3Array([behind, racks[i].place]))
	for seat: Stop in _seats.values():
		_lead_to_bench(seat)

	var free := range(_homes.size())
	var sunny := _seats.keys()

	var miner := _resident("old miner", [
		"Forty years underground. Now I sit in the light and make up for it.",
		"When the mine closed, half the village left on one boat.",
		"Don't bother with the old shaft. It's boarded up, and that's for the best.",
		"Some nights I still hear the pumps.",
	])
	miner.stay = Vector2(50, 110)
	miner.pace = 0.95
	if not sunny.is_empty():
		miner.stops.append(_seats[sunny[0]])
		free.erase(sunny[0])
	if _island.has_lake():
		var seat := _on_bench(spots.lake_bench)
		# The path comes from behind it.
		var bench: Transform3D = spots.lake_bench
		var side := 1.0 if roads.distance_to(bench * Vector3(2.1, 0, 0)) < roads.distance_to(bench * Vector3(-2.1, 0, 0)) else -1.0
		for end: float in [-0.55, 0.55]:
			roads.keep_off(bench * Vector3(end, 0, 0), 0.85)
		roads.add_branch(_grounded(bench * Vector3(side * 2.1, 0, 0)))
		roads.add_street(PackedVector3Array([_grounded(bench * Vector3(side * 2.1, 0, 0)), _grounded(bench * Vector3(side * 1.5, 0, 1.1)), _grounded(bench * Vector3(0, 0, 0.98))]))
		_lead_to_bench(seat)
		miner.stops.append(seat)
	miner.stops.append(outlook)
	_move_in(miner, sunny[0] if not sunny.is_empty() else free.pop_front())

	var widow := _resident("widow", [
		"Sand, sand, always sand. I sweep it out and the wind brings it back.",
		"My husband's lamp is still in the window. You never know.",
		"You look cold. Go and stand by somebody's stove.",
	])
	widow.pace = 1.0
	widow.give("broom")
	var home: int = free.pop_front()
	var step := _homes[home]
	var doorway := Stop.new(_grounded(step * Vector3(0.9, 0, _depths[home] + 2.1)), step.basis.get_euler().y + PI, Act.SWEEP)
	roads.add_branch(doorway.place)
	widow.stops.append_array([doorway, talks[0], water])
	if stall:
		widow.stops.append(stall[1])
	_move_in(widow, home)

	var washer := _resident("washerwoman", [
		"If it rains on my sheets again, I'm giving up.",
		"Water from the well, water from the sky, water all around. And still it runs short.",
		"The two little ones? They belong to all of us, more or less.",
	])
	washer.give("bucket")
	washer.stops.append_array(washing + [water, talks[1]])
	_move_in(washer, free.pop_front())

	var deckhand := _resident("deckhand", [
		"Dried fish keeps all winter. It tastes like it, too.",
		"The dog? He isn't mine. Nobody told him that.",
		"Red on the left, green on the right, and you're home.",
		"Keep off the shoals when there's a swell on.",
	])
	deckhand.pace = 1.4
	deckhand.stops.append_array(racks + [outlook, talks[0]])
	if stall:
		deckhand.stops.append(stall[1])
	_move_in(deckhand, free.pop_front())

	if stall:
		var pedlar := _resident("pedlar", [
			"Fresh this morning! Well, fresh yesterday morning.",
			"Nobody here has two coins to rub together, so we mostly swap.",
			"The old man in the shop gets the good fish. I get what he leaves.",
		])
		pedlar.hours = Vector2(6.6, 18.5)
		pedlar.stops.append(stall[0])
		_move_in(pedlar, free.pop_front())

	if _island.has_lake():
		var angler := _resident("angler", [
			"Shh. They can hear you.",
			"There's a carp in here older than I am.",
			"Nothing yet. That's the nice part.",
		])
		angler.hours = Vector2(5.4, 20.6)
		angler.stay = Vector2(120, 260)
		angler.give("rod")
		var pier := IslandScenery.lake_pier(_island, true)
		var length := IslandScenery.lake_pier_length(true)
		roads.add_branch(pier * Vector3(0, 0, -0.4))
		roads.add_street(PackedVector3Array([pier * Vector3(0, 0, -0.4), pier * Vector3(0.3, 0, 1.0), pier * Vector3(0.5, 0, length - 0.6)]), true)
		angler.stops.append(Stop.new(pier * Vector3(0.5, 0, length - 0.6), pier.basis.get_euler().y + PI, Act.ANGLE))
		_move_in(angler, free.pop_front())

	var girl := _resident("girl", [
		"You can't catch me!",
		"I saw a light in the chapel. A real one.",
		"When I'm big I'll have a boat with an engine.",
	], 0.68)
	girl.pace = 2.5
	girl.stay = Vector2(2.5, 7.0)
	girl.hours = Vector2(6.8, 19.2)
	girl.stops.append_array(corners + [outlook, water, talks[0]])
	var boy := _resident("boy", [
		"Wait for me!",
		"The hens don't like it when you run. I tried.",
		"Is that your boat? It's very small.",
	], 0.62)
	boy.pace = 2.5
	boy.leader = girl
	home = free.pop_front()
	_move_in(girl, home)
	_move_in(boy, home)

	var watchman := _resident("night watchman", [
		"All's well. Mostly.",
		"Out late? Keep to the lamps.",
		"I count the lights out at sea. Some nights there's one too many.",
	])
	watchman.hours = Vector2(20.3, 5.6)
	watchman.stay = Vector2(6, 16)
	watchman.pace = 1.0
	watchman.minds_rain = false
	watchman.give("lantern")
	watchman.stops.append_array(corners + [outlook, talks[1]])
	_move_in(watchman, free.pop_front())

	_more_people(free, water, talks, outlook, racks, stall)
	# These two are only at home at night.
	for worker in _scenery.villagers:
		if not worker is Resident and not free.is_empty():
			_scenery.homes[_numbers[free.pop_back()]].move_in(worker)

	var dog := Pets.Dog.new(deckhand, _terrain.surface_height)
	add_child(dog)
	_creatures.append(dog)
	_about.assign(residents)
	_about.append(dog)
	for who in residents:
		who.meet(_about)
	dog.others = _about


## Something was put down in the village, or is picked up again. People walk around it.
func set_in_way(thing: Node3D, is_there: bool) -> void:
	_about.erase(thing)
	if is_there:
		_about.append(thing)


## Those who live in the houses that would stand empty otherwise.
func _more_people(free: Array, water: Stop, talks: Array[Stop], outlook: Stop, racks: Array[Stop], stall: Array[Stop]) -> void:
	if free.size() < 6:
		return
	# The two houses with a bench in front, and a garden beside them.
	var sunny := free.filter(func(home: int) -> bool: return _seats.has(home))
	if sunny.size() >= 2:
		var mender := _resident("net mender", [
			"Every hole in a net is a fish that laughed at somebody.",
			"Give me twine and a dry step, and I'll last till supper.",
			"Something tore this one clean through. No rock does that.",
		])
		var seat: Stop = _seats[sunny[0]]
		var work := Stop.new(seat.place, seat.yaw, Act.MEND)
		work.front = seat.front
		mender.stops.append(work)
		mender.stops.append_array(racks + [outlook])
		mender.stay = Vector2(40, 90)
		mender.pace = 1.05
		free.erase(sunny[0])
		_move_in(mender, sunny[0])

		var herbalist := _resident("herb woman", [
			"Thyme for the cough, yarrow for the cut. For the sea, nothing helps.",
			"Go up past the bridge if you want the good mint. Not after dark.",
			"They laugh at my weeds until they catch a cold.",
		])
		var at := _homes[sunny[1]]
		var plan := Houses.village_plan(_numbers[sunny[1]], _island.is_poor)
		var aside := plan.size.x * 0.5 + 0.85
		var garden := at * Vector3(aside, 0, plan.size.z * 0.35 + 0.42)
		var corner := at * Vector3(aside, 0, _depths[sunny[1]] + 1.5)
		roads.add_branch(corner)
		roads.add_street(PackedVector3Array([_grounded(corner), _grounded(garden)]))
		herbalist.stops.append_array([_facing(garden, at * Vector3(aside, 0, 0), Act.GATHER), water, talks[1]])
		if stall:
			herbalist.stops.append(stall[1])
		free.erase(sunny[1])
		_move_in(herbalist, sunny[1])

	var baker := _resident("baker", [
		"Up before the gulls, every day. Somebody has to be.",
		"There's flour for a week. After that we eat fish with fish.",
		"The night watchman gets the first loaf. He's the only one awake.",
	])
	var home: int = free.pop_front()
	var step := _homes[home]
	var doorway := Stop.new(_grounded(step * Vector3(0.9, 0, _depths[home] + 2.1)), step.basis.get_euler().y + PI, Act.STAND)
	roads.add_branch(doorway.place)
	baker.stops.append_array([doorway, water, talks[0]])
	if stall:
		baker.stops.append(stall[1])
	baker.hours = Vector2(7.2, 18.8)
	_move_in(baker, home)

	var ringer := _resident("bell ringer", [
		"One pull for fog, two for a wreck. I haven't rung three in years.",
		"The bell came from the chapel. We carried it down in one night.",
		"I ring it at noon. My arms are the only clock that's paid.",
	])
	var hall := _scenery.homes[0]
	var front := Stop.new(_grounded(hall.at * Vector3(1.75, 0, hall.plan.size.z * 0.5 + 2.1)), hall.at.basis.get_euler().y + PI, Act.STAND)
	roads.add_branch(front.place)
	ringer.pace = 0.95
	ringer.stops.append_array([front, talks[1], outlook])
	_move_in(ringer, free.pop_front())


func _resident(who: String, lines: Array[String], size := 1.0) -> Resident:
	return Resident.new(who, lines, size)


func _move_in(who: Resident, home: int) -> void:
	who.settle(roads, _inside(_homes[home], _depths[home]))
	_scenery.homes[_numbers[home]].move_in(who)
	residents.append(who)
	_scenery.villagers.append(who)
	add_child(who)


func _animals() -> void:
	var spots := _scenery.spots
	if spots.has("coop"):
		var at: Transform3D = spots.coop
		var free := PackedVector2Array()
		for i in 60:
			var out := Vector2.from_angle(i * 2.4) * (0.35 + 2.3 * sqrt(i / 60.0))
			# In front of the coop, so that nobody has to walk through it.
			if out.y < 0.95:
				continue
			var spot := at * Vector3(out.x, 0, out.y - 0.1)
			free.append(Vector2(spot.x, spot.z))
		var hens := Hens.new(at, free, _terrain.surface_height)
		add_child(hens)
		_creatures.append(hens)
	if spots.has("cat"):
		var cat := Pets.Cat.new()
		cat.transform = spots.cat
		add_child(cat)
		_creatures.append(cat)
	var jetty := IslandScenery.jetty_transform(_island, true)
	var length := IslandScenery.jetty_length(_island, true)
	var gulls := Gulls.new(jetty * Vector3(0, 0, length), 1.15, 5, spots.gull_posts)
	add_child(gulls)
	_creatures.append(gulls)


## A seat on a bench that looks along its +Z. One stands before it and sits down backwards.
func _on_bench(bench: Transform3D) -> Stop:
	var seat := Stop.new(_grounded(bench.origin), bench.basis.get_euler().y + PI, Act.SIT)
	seat.front = _grounded(bench * Vector3(0, 0, 0.48))
	return seat


## A way to the front of a bench, and not through it.
func _lead_to_bench(seat: Stop) -> void:
	var ahead := (seat.front - seat.place).normalized()
	roads.add_branch(_grounded(seat.front + ahead * 0.5))
	roads.add_street(PackedVector3Array([_grounded(seat.front + ahead * 0.5), seat.front]))


func _inside(home: Transform3D, depth: float) -> Vector3:
	return home * Vector3(0, Houses.FLOOR, depth - 0.3)


func _real(path: PackedVector3Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for point in path:
		points.append(_grounded(point * Island.ACROSS))
	return points


func _grounded(place: Vector3) -> Vector3:
	return Vector3(place.x, _terrain.surface_height(place.x, place.z), place.z)


func _on_ground(place: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), _grounded(place))


func _facing(place: Vector3, view: Vector3, act: Act) -> Stop:
	return Stop.new(_grounded(place), atan2(place.x - view.x, place.z - view.z), act)


func _beside(thing: Vector3, offset: Vector3, act: Act) -> Stop:
	return _facing(thing + offset, thing, act)
