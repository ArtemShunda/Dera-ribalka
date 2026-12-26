class_name Voyage
## Moves the player between the sea and the islands, and remembers what the other side needs.

const SEA_SCENE := "res://scenes/main.tscn"
const ISLAND_SCENE := "res://scenes/island_level.tscn"

const HOME_SCENE := "res://scenes/home_level.tscn"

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
static var _aged_at := 0.0
static var _berth := Transform3D.IDENTITY
static var _is_returning := false


static func hold_of(of_boat: BoatModel) -> CargoHold:
	if not holds.has(of_boat.title):
		holds[of_boat.title] = CargoHold.new(of_boat)
	return holds[of_boat.title]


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
