class_name IslandLevel
extends Node3D
## An island at walking size. Builds the ground from the same recipe as the island seen at sea.

## Used when this scene is started on its own from the editor.
@export var default_island: Island
## The player can wade in until the ground is this far below still water.
@export var wading_depth := 0.9
@export var boarding_distance := 7.5

var island: Island
var _terrain: IslandTerrain
## The jetty that the boat is at.
var _jetty := Transform3D.IDENTITY
var _jetty_length := 0.0
## All jetties, each with the transform that leads onto it and its length.
var _jetties: Array[Array] = []
var _can_board := false
## What the prompt says the player can do here: pairs of an action and words.
var _choices := []
## The crates and fish that were put down on this island.
var _burdens: Array[Burden] = []
## Somebody close enough to talk to.
var _neighbour: Villager
## The house whose door the player stands at.
var _door: Home
var _scenery: IslandScenery
var _obstacles: SeaObstacles

@onready var _explorer: Explorer = $Explorer
@onready var _boat: Boat = $Boat
@onready var _hud: Hud = $Hud


## The slow part, which the loading screen does in a thread before the level joins the tree.
func steps() -> Array[Callable]:
	island = Voyage.island if Voyage.island else default_island
	return [
		func() -> void: _terrain = IslandTerrain.new(island, true),
		func() -> void: _scenery = IslandScenery.new(_terrain, true),
		func() -> void:
			_obstacles = SeaObstacles.around(island)
			_obstacles.prepare(),
	]


func _ready() -> void:
	if _obstacles == null:
		for step in steps():
			step.call()
	_clear_the_air()
	var ground := MeshInstance3D.new()
	ground.mesh = _terrain.mesh
	add_child(ground)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_terrain.faces)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	add_child(_scenery)
	add_child(_obstacles)

	var dock := Voyage.dock if Voyage.island and Voyage.dock < island.dock_count() else 0
	for i in island.dock_count():
		_jetties.append([IslandScenery.jetty_transform(island, true, i).affine_inverse(), IslandScenery.jetty_length(island, true, i),
				IslandScenery.DECK_WIDTH * Island.DOCK])
	if island.has_lake():
		_jetties.append([IslandScenery.lake_pier(island, true).affine_inverse(), IslandScenery.lake_pier_length(true), IslandScenery.PIER_WIDTH])
	_jetty = IslandScenery.jetty_transform(island, true, dock)
	_jetty_length = IslandScenery.jetty_length(island, true, dock)
	_boat.global_transform = IslandScenery.berth(island, true, dock)
	_boat.reset_physics_interpolation()

	($Ocean/Water as Sea).add_haven(Vector3.ZERO, _calm_radius())

	_explorer.level = self
	# Beside the boat, facing the island.
	_explorer.place(_jetty * Vector3(0, 0.1, _jetty_length - 3.0), _jetty.basis.get_euler().y)
	_hud.announce(island.title)
	for bundle: CargoLoad in Voyage.loads_on(island):
		var burden := Burden.new(bundle)
		_set_down(burden, bundle.place)


func _physics_process(_delta: float) -> void:
	_explorer.listening_to = _neighbour if _hud.is_talking() else null
	var away := _explorer.global_position - _boat.global_position
	var is_close := Vector2(away.x, away.z).length() < boarding_distance
	var neighbour: Villager = null
	var nearest := Villager.TALKING_DISTANCE
	for villager in _scenery.villagers:
		villager.notice(_explorer.global_position)
		var distance := villager.global_position.distance_to(_explorer.global_position)
		if distance < nearest and villager.can_talk():
			nearest = distance
			neighbour = villager
	if _scenery.life:
		_scenery.life.notice(_explorer.global_position)
	var door: Home = null
	for home: Home in _scenery.homes.values():
		if home.is_at_door(_explorer.global_position, _explorer.view()):
			door = home
	for burden in _burdens:
		burden.show_things()
	if _hud.is_talking():
		return
	_can_board = is_close
	_neighbour = neighbour
	_door = door
	var choices := []
	if _door:
		choices.append([GameInput.INTERACT, _door.invitation()])
	elif _neighbour:
		choices.append([GameInput.INTERACT, "Talk to the " + _neighbour.title])
	elif _can_board:
		choices.append([GameInput.INTERACT, "Set sail"])
	var carrying := _carrying_choice()
	if carrying:
		choices.append([GameInput.TAKE, carrying])
	if _can_board and _door == null and _neighbour == null and not _hud.is_hold_open():
		choices.append([GameInput.HOLD, "Look into the hold"])
	if choices == _choices:
		return
	_choices = choices
	if choices.is_empty():
		_hud.hide_prompt()
	else:
		_hud.show_prompts(choices)


## Whether the boat, and so its hold, is within reach.
func is_at_boat() -> bool:
	return _can_board


## What the player can do with their hands, or "".
func _carrying_choice() -> String:
	if _explorer.burden:
		var what := _explorer.burden.bundle.title()
		return "Put %s on the boat" % what if _can_board else "Put down " + what
	var burden := _burden_ahead()
	if burden:
		return "Pick up " + burden.bundle.title()
	var portion := _portion_ahead() if _can_board else []
	if portion.is_empty():
		return ""
	var things: Array[Cargo] = portion[0]
	return "Carry the %s ashore" % things[0].kind.to_lower() if things[0].is_big() else "Carry a crate ashore"


## The crate or fish on the ground that the player looks at.
func _burden_ahead() -> Burden:
	var best: Burden = null
	var nearest := Burden.REACH
	for burden in _burdens:
		if burden == _explorer.burden:
			continue
		var way := burden.global_position - _explorer.global_position
		var flat := Vector3(way.x, 0, way.z)
		if way.length() < nearest and (flat.length() < 0.7 or flat.normalized().dot(_explorer.view()) > 0.5):
			nearest = way.length()
			best = burden
	return best


## What the player would take off the boat: whatever is closest to where they look.
func _portion_ahead() -> Array:
	var eyes := _explorer.global_position + Vector3.UP * _explorer.eye_height
	var best := []
	var closest := INF
	for portion: Array in _boat.cargo.portions():
		var way: Vector3 = portion[1] - eyes
		var score := way.length() * (1.6 - (way * Vector3(1, 0, 1)).normalized().dot(_explorer.view()))
		if score < closest:
			closest = score
			best = portion
	return best


func _use_hands() -> void:
	if _explorer.burden:
		if _can_board:
			_stow_burden()
		else:
			_put_down()
		return
	var burden := _burden_ahead()
	if burden:
		remove_child(burden)
		if _scenery.life:
			_scenery.life.set_in_way(burden, false)
	elif _can_board:
		var portion := _portion_ahead()
		if portion.is_empty():
			return
		burden = Burden.new(_boat.cargo.hold.take(portion[0]))
		_burdens.append(burden)
		Voyage.loads_on(island).append(burden.bundle)
	else:
		return
	_explorer.take(burden)


## Back on the boat with what the player carries.
func _stow_burden() -> void:
	var burden := _explorer.let_go()
	_burdens.erase(burden)
	Voyage.loads_on(island).erase(burden.bundle)
	_boat.cargo.hold.put_back(burden.bundle)
	burden.queue_free()


func _put_down() -> void:
	var spot := _free_spot(_explorer.burden)
	if spot == Transform3D.IDENTITY:
		_hud.tell("There is no room for it here")
		return
	_set_down(_explorer.let_go(), spot)


func _set_down(burden: Burden, place: Transform3D) -> void:
	add_child(burden)
	burden.global_transform = place
	burden.bundle.place = place
	burden.set_solid(true)
	if _scenery.life:
		_scenery.life.set_in_way(burden, true)
	if not _burdens.has(burden):
		_burdens.append(burden)


## Level, dry and empty ground before the player's feet, or the identity if there is none.
func _free_spot(burden: Burden) -> Transform3D:
	var space := get_world_3d().direct_space_state
	var half := burden.half_size()
	for distance: float in [1.05, 0.85, 1.3]:
		var middle := _explorer.global_position + _explorer.view() * distance
		var ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 1.1, middle + Vector3.DOWN * 1.2)
		ray.exclude = [_explorer.get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.85 or not is_walkable(hit.position) or hit.position.y < water_height(hit.position):
			continue
		var up: Vector3 = hit.normal
		var back := (-_explorer.view() - up * -_explorer.view().dot(up)).normalized()
		var turn := Basis(up.cross(back), up, back)
		if burden.bundle.is_big():
			turn = turn * Basis(Vector3.UP, PI / 2)
		var room := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = half * 2.0
		room.shape = box
		# Uneven ground may reach a little into it.
		room.transform = Transform3D(turn, hit.position + up * (half.y + 0.12))
		room.exclude = [_explorer.get_rid()]
		if space.intersect_shape(room, 1).is_empty():
			return Transform3D(turn, hit.position)
	return Transform3D.IDENTITY


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.TAKE) and not _hud.is_talking():
		get_viewport().set_input_as_handled()
		_use_hands()
	elif _door and event.is_action_pressed(GameInput.INTERACT):
		get_viewport().set_input_as_handled()
		if _explorer.burden:
			_hud.tell("Put down %s first" % _explorer.burden.bundle.title())
			return
		Voyage.go_inside(self, _door)
	elif _neighbour and event.is_action_pressed(GameInput.INTERACT):
		get_viewport().set_input_as_handled()
		_hud.talk_to(_neighbour)
	elif _can_board and event.is_action_pressed(GameInput.INTERACT):
		get_viewport().set_input_as_handled()
		if SceneChange.busy:
			return
		if _explorer.burden:
			_stow_burden()
		Voyage.set_sail(self)


## The player steps out of a house again. "Voyage.home" knows who is still in there.
func come_back(home: Home) -> void:
	_explorer.dress()
	var step := home.doorstep()
	_explorer.place(step.origin, step.basis.get_euler().y)
	_door = null
	_neighbour = null
	_can_board = false
	_choices = []
	_hud.hide_prompt()
	for villager in _scenery.villagers:
		if not home.tenants.has(villager):
			villager.catch_up(home.visit_time)
	if _scenery.life:
		_scenery.life.catch_up(home.visit_time)
	for i in home.tenants.size():
		home.tenants[i].come_from_home(home.is_present[i], home.since_left[i])


## Everything is larger here, so the haze of the open sea would swallow this island's own hills
## and the neighbours that can be seen from the boat.
func _clear_the_air() -> void:
	var world: WorldEnvironment = $Ocean/WorldEnvironment
	world.environment = world.environment.duplicate()
	world.environment.fog_depth_begin = 70.0
	world.environment.fog_depth_end = SeaObstacles.SIGHT


## Storm waves stay outside the moored boat, and only just begin at the furthest cape.
func _calm_radius() -> float:
	var furthest := _boat.position.length() + 6.0
	for i in 72:
		furthest = maxf(furthest, island.shore_radius(TAU * i / 72.0) * Island.ACROSS - 8.0)
	return furthest


## Whether the player may be at a point: on land, in shallow water or on the jetty.
func is_walkable(point: Vector3) -> bool:
	if is_on_jetty(point):
		return true
	var ground := _terrain.sample(point.x, point.z).x
	if island.has_lake() and island.lake_depth(Vector2(point.x, point.z) / Island.ACROSS) > 0.0:
		return ground > island.lake_place().y * Island.UP - wading_depth
	return ground > -wading_depth


## How high the sea or the lake stands at a point, as it is drawn.
func water_height(point: Vector3) -> float:
	if island.has_lake() and island.lake_depth(Vector2(point.x, point.z) / Island.ACROSS) > 0.0:
		return island.lake_place().y * Island.UP
	return ($Ocean/Water as Sea).get_drawn_height(point)


## Whether steps sound like wood here.
func is_on_wood(point: Vector3) -> bool:
	return is_on_jetty(point) or _scenery.is_on_floorboards(point)


## Places worth a visit: a name, and where one stands to look at it. For trying things out.
func landmarks() -> Dictionary:
	var places := { "The jetty": _jetty * Transform3D(Basis.IDENTITY, Vector3(0, 0.1, _jetty_length - 3.0)) }
	if _scenery.home != null:
		places["Home"] = _scenery.home
	if island.village:
		places["The village square"] = _standing_at(island.dock_path(0)[4] * Vector3(Island.ACROSS, 0, Island.ACROSS), island.square_place())
	for villager in _scenery.villagers:
		if villager is Resident:
			continue
		places["The " + villager.title] = villager.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.1, -2.9))
	if island.has_lake():
		places["The lake"] = IslandScenery.lake_pier(island, true) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.1, 1.0))
	for sight in island.sights():
		var title: String = { Island.Sight.MINE: "The old mine", Island.Sight.CHAPEL: "The chapel ruin", Island.Sight.LOOKOUT: "The lookout" }.get(sight[0], "")
		if title:
			var trail: PackedVector3Array = sight[2]
			var spot := trail[-1].lerp(trail[-2], 0.0 if sight[0] == Island.Sight.LOOKOUT else 1.0) * Vector3(Island.ACROSS, 0, Island.ACROSS)
			if sight[0] != Island.Sight.LOOKOUT:
				spot = _short_of(trail, 9.0)
			places[title] = _standing_at(spot, trail[-1])
	if island.has_stream() and not island.loop_course().is_empty():
		var bridge := island.bridge_place()
		places["The bridge"] = _standing_at(bridge * Vector3(0, 0, -3.6) * Vector3(Island.ACROSS, 0, Island.ACROSS), bridge.origin)
	return places


## The point of a trail that is still so many metres from its end.
func _short_of(trail: PackedVector3Array, metres: float) -> Vector3:
	for i in range(trail.size() - 1, -1, -1):
		var away := (trail[i] - trail[-1]) * Vector3(Island.ACROSS, 0, Island.ACROSS)
		if away.length() >= metres:
			return trail[i] * Vector3(Island.ACROSS, 0, Island.ACROSS)
	return trail[0] * Vector3(Island.ACROSS, 0, Island.ACROSS)


## On the ground at a spot, looking to a point of the island (at sea size).
func _standing_at(spot: Vector3, view: Vector3) -> Transform3D:
	spot.y = _terrain.surface_height(spot.x, spot.z) + 0.2
	var way := view * Vector3(Island.ACROSS, 0, Island.ACROSS) - spot
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), spot)


## Takes the player to one of the landmarks.
func visit(place: Transform3D) -> void:
	_explorer.place(place.origin, place.basis.get_euler().y)


func is_on_jetty(point: Vector3) -> bool:
	for jetty in _jetties:
		var spot: Vector3 = jetty[0] * point
		if absf(spot.x) < jetty[2] * 0.5 and spot.z > 0.0 and spot.z < jetty[1] and spot.y > -0.3:
			return true
	return false
