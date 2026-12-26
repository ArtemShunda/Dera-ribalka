class_name Voyage
## Moves the player between the sea and the islands, and remembers what the other side needs.

const SEA_SCENE := "res://scenes/main.tscn"
const ISLAND_SCENE := "res://scenes/island_level.tscn"

const HOME_SCENE := "res://scenes/home_level.tscn"
## Where the player lives, and is brought when something went wrong.
const HOME_ISLAND := "res://islands/lantern_rock.tres"
## The hour at which they come to their senses there.
const COMING_ROUND := 8.0

## What happened before the player wakes up in a house, for HomeLevel to tell.
enum Waking { NONE, FOUND, SUNK }

## The house the player is in, or was in last.
static var home: Home
## The island while the player is in a house.
static var outside: IslandLevel
## The island being visited, or null at sea.
static var island: Island
## Which of its jetties the boat is at.
static var dock := 0
## The boat the player chose, or null for the usual one.
static var boat: BoatModel
## Where the rocks, wrecks and buoys lie, for the islands to show them too.
static var chart: SeaChart
## How far the lamp of each boat has been upgraded, by the boat's title. 0 is as bought.
static var light_levels := {}
## What each boat carries, by the boat's title. See hold_of().
static var holds := {}
## What the player put down or carries on each island, by the island's title: arrays of CargoLoad.
static var loads := {}
## Important things that went overboard: each Cargo and where it floats at sea. They wait there while
## the player is ashore.
static var adrift := {}
## The small things the player has with them ashore.
static var satchel := Satchel.new()
## Small things that lie on each island, by its title: pairs of a SmallThing and its place. See Finds.
static var finds := {}
## How the player is.
static var condition := Condition.new()
## What crashes did to each boat, by its title. See damage_of().
static var damages := {}
## Boats that got a stove later, by title.
static var stoves := {}
static var waking := Waking.NONE
## What the player had with them and has lost, in words.
static var lost := ""
static var _aged_at := 0.0
static var _berth := Transform3D.IDENTITY
static var _is_returning := false
## Where that jetty is at sea. SeaIsland writes it down.
static var home_berth := Transform3D.IDENTITY


static func hold_of(of_boat: BoatModel) -> CargoHold:
	if not holds.has(of_boat.title):
		holds[of_boat.title] = CargoHold.new(of_boat)
	return holds[of_boat.title]


static func damage_of(of_boat: BoatModel) -> HullDamage:
	if not damages.has(of_boat.title):
		damages[of_boat.title] = HullDamage.new(of_boat)
	return damages[of_boat.title]


static func has_stove(of_boat: BoatModel) -> bool:
	return of_boat.has_stove or stoves.get(of_boat.title, false)


static func loads_on(on_island: Island) -> Array:
	return loads.get_or_add(on_island.title, [])


## Lets everything spoil by the time that has passed since the last call, wherever it is.
static func age_cargo() -> void:
	var hours := Climate.hours_passed - _aged_at
	if hours <= 0.0:
		return
	_aged_at = Climate.hours_passed
	for hold: CargoHold in holds.values():
		var count := hold.things.size()
		Cargo.age(hold.things, hours)
		if hold.things.size() != count:
			hold.update()
	for left: Array in loads.values():
		for bundle: CargoLoad in left:
			Cargo.age(bundle.things, hours, true)


static func go_ashore(from: Node, to: Island, berth: Transform3D, at_dock := 0) -> void:
	if SceneChange.busy:
		return
	island = to
	dock = at_dock
	_berth = berth
	SceneChange.start(from.get_tree(), ISLAND_SCENE, to.title, "Going ashore")


static func set_sail(from: Node) -> void:
	if SceneChange.busy:
		return
	_is_returning = island != null
	var left := "Leaving %s" % island.title if island else "Off to new waters"
	island = null
	SceneChange.start(from.get_tree(), SEA_SCENE, "Setting sail", left)


## Goes through the door of a house. The island is kept as it is, and only leaves the tree.
static func go_inside(from: Node, to: Home) -> void:
	if SceneChange.busy:
		return
	home = to
	SceneChange.through_door(from.get_tree(), HOME_SCENE)


## Back out to the island that was left.
static func go_outside(from: Node) -> void:
	if SceneChange.busy or outside == null:
		return
	SceneChange.through_door(from.get_tree(), "")


## The player has collapsed. Somebody finds them and brings them, and their boat, to the herb woman. What was in
## their arms is gone, and about half of the small things. Nothing important is ever lost.
static func be_found(from: Node) -> void:
	if SceneChange.busy:
		return
	var gone := {}
	var level := from.get_tree().current_scene as IslandLevel
	var explorer := from.get_tree().get_first_node_in_group("explorer") as Explorer
	if level == null and is_instance_valid(outside) and explorer:
		# In a house, where the same thing is in the hands of the one outside.
		explorer = outside.explorer()
		level = outside
	if level and explorer and explorer.burden:
		var bundle := explorer.let_go().bundle
		for thing in bundle.things:
			if thing.is_important:
				hold_of(level.boat_model()).add(thing)
			else:
				gone[thing.kind.to_lower()] = gone.get(thing.kind.to_lower(), 0) + 1
		loads_on(level.island).erase(bundle)
	var small: Array[SmallThing] = satchel.things.duplicate()
	if satchel.in_hand:
		small.append(satchel.in_hand)
	small = small.filter(func(thing: SmallThing) -> bool: return not thing.is_important())
	small.shuffle()
	for thing: SmallThing in small.slice(0, ceili(small.size() * 0.5)):
		satchel.remove(thing)
		gone[thing.title()] = gone.get(thing.title(), 0) + 1
	var words := PackedStringArray()
	for title: String in gone:
		words.append("%d %s" % [gone[title], title])
	lost = ", ".join(words)
	waking = Waking.FOUND
	SceneChange.wake_up(from.get_tree(), "herb woman", "Somebody is there", "You are being carried")


## The boat went down. The player wakes up at home, and the boat lies at the jetty, raised but hardly afloat.
## The catch is lost, except for what is important.
static func lose_boat(from: Node) -> void:
	if SceneChange.busy:
		return
	var body := from.get_tree().get_first_node_in_group("boat") as Boat
	var hold := hold_of(body.model)
	var gone := hold.things.filter(func(thing: Cargo) -> bool: return not thing.is_important)
	lost = CargoLoad.describe(gone)
	hold.remove(gone)
	damage_of(body.model).salvage()
	waking = Waking.SUNK
	SceneChange.wake_up(from.get_tree(), "player", "Lantern Rock", "The sea gives you back")


## The boat lies at the first jetty of the home island from now on.
static func bring_boat_home() -> void:
	island = load(HOME_ISLAND)
	dock = 0
	_berth = home_berth if home_berth != Transform3D.IDENTITY else IslandScenery.berth(island, false, 0)


## Starts at sea in another boat.
static func sail_in(from: Node, chosen: BoatModel) -> void:
	if SceneChange.busy:
		return
	boat = chosen
	set_sail(from)


## Puts the boat back at the jetty it was left at. Does nothing in a new game.
static func place_boat(body: Node3D) -> void:
	if _is_returning:
		body.global_transform = _berth
		_is_returning = false
