class_name Voyage
## Moves the player between the sea and the islands, and remembers what the other side needs.

const SEA_SCENE := "res://scenes/main.tscn"
const ISLAND_SCENE := "res://scenes/island_level.tscn"

## The island being visited, or null at sea.
static var island: Island
static var _berth := Transform3D.IDENTITY
static var _is_returning := false


static func go_ashore(from: Node, to: Island, berth: Transform3D) -> void:
	if SceneChange.busy:
		return
	island = to
	_berth = berth
	SceneChange.start(from.get_tree(), ISLAND_SCENE)


static func set_sail(from: Node) -> void:
	if SceneChange.busy:
		return
	_is_returning = island != null
	island = null
	SceneChange.start(from.get_tree(), SEA_SCENE)


## Puts the boat back at the jetty it was left at. Does nothing in a new game.
static func place_boat(boat: Node3D) -> void:
	if _is_returning:
		boat.global_transform = _berth
		_is_returning = false
