class_name SeaIsland
extends Node3D
## An island as seen from the boat. Bringing the boat to its jetty lets the player go ashore.

## The ground at sea size is on its own collision layer: only the camera collides with it.
const CAMERA_LAYER := 2
## Sides of the wall around the shore, for small and usual islands.
const WALL_SIDES := 72

@export var island: Island
## How close the boat must come to its berth.
@export var landing_distance := 9.0

## Only to be looked at, from another island.
var is_backdrop := false

## Where the boat lies at each jetty.
var _berths: Array[Transform3D] = []
## The jetty that the boat is at, or -1.
var _near := -1
var _terrain: IslandTerrain
var _scenery: IslandScenery


## The slow part, which the loading screen does in a thread before the island joins the tree.
func prepare() -> void:
	_terrain = IslandTerrain.at_sea(island)
	_scenery = IslandScenery.new(_terrain, false)


func _ready() -> void:
	if _scenery == null:
		prepare()
	if is_backdrop or not island.can_land:
		set_physics_process(false)
		set_process_unhandled_input(false)
	if not is_backdrop:
		add_to_group("islands")
	GameInput.ensure()
	var ground := MeshInstance3D.new()
	ground.mesh = _terrain.mesh
	add_child(ground)
	add_child(_scenery)
	var sea := get_tree().get_first_node_in_group("sea") as Sea
	# Only jetties need shelter from the storm waves.
	if sea and island.can_land:
		sea.add_haven(global_position, (island.radius + 15.0) * global_basis.get_scale().x)

	if is_backdrop:
		return
	var hills := ConcavePolygonShape3D.new()
	hills.set_faces(_terrain.faces)
	_add_body(hills, CAMERA_LAYER)
	_add_body(_make_shore_wall(), 1)
	for dock in island.dock_count():
		_berths.append(global_transform * IslandScenery.berth(island, false, dock))
	if island.resource_path == Voyage.HOME_ISLAND:
		Voyage.home_berth = _berths[0]


func _physics_process(_delta: float) -> void:
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	var near := -1
	for dock in _berths.size():
		if boat != null and boat.global_position.distance_to(_berths[dock].origin) < landing_distance:
			near = dock
	if near == _near:
		return
	_near = near
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	if hud == null:
		return
	if _near >= 0:
		hud.show_prompt(GameInput.INTERACT, "Go ashore: " + island.title)
	else:
		hud.hide_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _near >= 0 and event.is_action_pressed(GameInput.INTERACT):
		get_viewport().set_input_as_handled()
		Voyage.go_ashore(self, island, _berths[_near], _near)


## Where the boat lies at a jetty.
func berth(dock := 0) -> Transform3D:
	return _berths[dock]


## Whether a point (only x and z are used) is on this island.
func contains(point: Vector3) -> bool:
	var spot := to_local(point)
	var flat := Vector2(spot.x, spot.z)
	if flat.length() > island.radius * 1.6:
		return false
	return flat.length() < island.shore_radius(flat.angle()) * 1.03


## An upright wall just off the shore. A sloped shore would lift the boat out of the water.
func _make_shore_wall() -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var sides := maxi(WALL_SIDES, int(island.radius * 2.0))
	for i in sides:
		var a := _wall_spot(TAU * i / sides)
		var b := _wall_spot(TAU * (i + 1) / sides)
		var up := Vector3.UP * 5.0
		faces.append_array([a, a + up, b, b, a + up, b + up])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape


func _wall_spot(angle: float) -> Vector3:
	var flat := Vector2.from_angle(angle) * (island.shore_radius(angle) + 0.8)
	return Vector3(flat.x, -2.0, flat.y)


func _add_body(shape: Shape3D, layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)
	add_child(body)
