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
		_jetties.append([IslandScenery.jetty_transform(island, true, i).affine_inverse(), IslandScenery.jetty_length(island, true, i)])
	_jetty = IslandScenery.jetty_transform(island, true, dock)
	_jetty_length = IslandScenery.jetty_length(island, true, dock)
	_boat.global_transform = IslandScenery.berth(island, true, dock)
	_boat.reset_physics_interpolation()

	($Ocean/Water as Sea).add_haven(Vector3.ZERO, _calm_radius())

	_explorer.level = self
	# Beside the boat, facing the island.
	_explorer.place(_jetty * Vector3(0, 0.1, _jetty_length - 3.0), _jetty.basis.get_euler().y)
	_hud.announce(island.title)


func _physics_process(_delta: float) -> void:
	var away := _explorer.global_position - _boat.global_position
	var is_close := Vector2(away.x, away.z).length() < boarding_distance
	if is_close == _can_board:
		return
	_can_board = is_close
	if _can_board:
		_hud.show_prompt(GameInput.INTERACT, "Set sail")
	else:
		_hud.hide_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _can_board and event.is_action_pressed(GameInput.INTERACT):
		get_viewport().set_input_as_handled()
		Voyage.set_sail(self)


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
	return is_on_jetty(point) or _terrain.sample(point.x, point.z).x > -wading_depth


func is_on_jetty(point: Vector3) -> bool:
	for jetty in _jetties:
		var spot: Vector3 = jetty[0] * point
		if absf(spot.x) < IslandScenery.DECK_WIDTH * Island.DOCK * 0.5 and spot.z > 0.0 and spot.z < jetty[1] and spot.y > -0.3:
			return true
	return false
