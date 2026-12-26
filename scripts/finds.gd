class_name Finds
extends Node3D
## The small things that lie on an island for the player to find, and those they dropped there. Voyage.finds keeps
## them while the player is away. What was taken does not come back.

## Small things need not be aimed at exactly.
const AIM_ROOM := 0.2
## Seconds between two looks at where the dropped things are.
const SORTING := 0.2
const SHELLS := 11
const GLASS := 6
const BUTTONS := 4
const COINS := 3

var _level: IslandLevel
var _terrain: IslandTerrain
var _scenery: IslandScenery
var _explorer: Explorer
var _hud: Hud
var _bodies: Array[SmallThingBody] = []
var _is_ready := false
var _until_sorted := 0.0


func _init(level: IslandLevel, terrain: IslandTerrain, scenery: IslandScenery, explorer: Explorer, hud: Hud) -> void:
	_level = level
	_terrain = terrain
	_scenery = scenery
	_explorer = explorer
	_hud = hud


func _physics_process(delta: float) -> void:
	if not _is_ready:
		# Only now can the ground be felt for rocks and roofs.
		_is_ready = true
		if not Voyage.finds.has(_level.island.title):
			Voyage.finds[_level.island.title] = _plan()
		for find: Array in Voyage.finds[_level.island.title]:
			_add(find[0], find[1])
	for body in _bodies:
		if not body.freeze and not body.sleeping:
			_level.keep_above_ground(body)
	_until_sorted -= delta
	if _until_sorted <= 0.0:
		_until_sorted = SORTING
		_sort_out()


## What the player looks at and can reach, or null.
func in_view() -> SmallThingBody:
	if _explorer.burden:
		return null
	var ray := _explorer.aim()
	var from: Vector3 = ray[0]
	var way: Vector3 = ray[1]
	var end := CargoAshore.REACH + from.distance_to(_explorer.eyes())
	var query := PhysicsRayQueryParameters3D.create(from, from + way * end, 1)
	query.exclude = [_explorer.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		end = from.distance_to(hit.position)
	var nearest := AIM_ROOM
	var chosen: SmallThingBody = null
	for body in _bodies:
		var along := (body.global_position - from).dot(way)
		var off := (from + way * along).distance_to(body.global_position)
		if along > 0.3 and along < end + 0.25 and off < nearest:
			nearest = off
			chosen = body
	return chosen


func pick_up(body: SmallThingBody) -> void:
	var satchel := _explorer.satchel
	if not satchel.has_room_for(body.thing):
		_hud.tell("The satchel is full")
		return
	satchel.add(body.thing)
	_hud.tell("%s  –  %s in the satchel" % [GameInput.key_name(GameInput.SATCHEL), body.thing.title().capitalize()])
	_remove(body)
	_write()


## Lets something fall in front of the player.
func drop(thing: SmallThing) -> void:
	var eyes := _explorer.eyes()
	var spot := eyes + _explorer.view() * 0.8 + Vector3.DOWN * 0.5
	var query := PhysicsRayQueryParameters3D.create(eyes, spot, 1)
	query.exclude = [_explorer.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		spot = eyes.lerp(hit.position, 0.7)
	var body := _add(thing, Transform3D(Basis(Vector3.UP, randf() * TAU), spot))
	body.freeze = false
	_write()


## What was dropped on the boat does not sail along on deck: the player picks it up first.
func clear_deck() -> void:
	for body: SmallThingBody in _bodies.duplicate():
		if _level.cargo.deck.is_aboard(body.global_position):
			_explorer.satchel.add(body.thing)
			_remove(body)
	_write()


func _add(thing: SmallThing, at: Transform3D) -> SmallThingBody:
	var body := SmallThingBody.new(thing)
	body.freeze = true
	body.transform = at
	add_child(body)
	body.reset_physics_interpolation()
	_bodies.append(body)
	return body


func _remove(body: SmallThingBody) -> void:
	_bodies.erase(body)
	body.queue_free()


func _sort_out() -> void:
	var is_changed := false
	for body: SmallThingBody in _bodies.duplicate():
		if body.freeze:
			continue
		is_changed = true
		var spot := body.global_position
		if _level.cargo.deck.is_aboard(spot):
			continue
		if spot.y < _level.water_height(spot) - 0.12:
			_hud.tell("The %s sank" % body.thing.title())
			_remove(body)
		elif body.sleeping:
			body.freeze = true
	if is_changed:
		_write()


func _write() -> void:
	var left := []
	for body in _bodies:
		left.append([body.thing, body.global_transform.orthonormalized()])
	Voyage.finds[_level.island.title] = left


# ---------------------------------------------------------------- where things lie at first

## The sea washes shells and glass onto the beaches, and people lose things beside their paths.
func _plan() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = _level.island.shape_seed * 41
	var island := _level.island
	var found := []
	var half := island.radius * 1.4 * Island.ACROSS
	for kind: String in ["Shell", "Glass"]:
		var left := SHELLS if kind == "Shell" else GLASS
		for attempt in 3000:
			if left == 0:
				break
			var x := rng.randf_range(-half, half)
			var z := rng.randf_range(-half, half)
			var height := _terrain.sample(x, z).x / Island.UP
			if height > 0.35 and _scenery._is_beach(x, z, height) and _lay(found, kind, x, z, rng):
				left -= 1
	if island.village:
		var paths := island.paths()
		for kind: String in ["Button", "Coin"]:
			var left := BUTTONS if kind == "Button" else COINS
			for attempt in 400:
				if left == 0:
					break
				var path := paths[rng.randi() % paths.size()]
				var i := rng.randi_range(1, path.size() - 2)
				if _lay_beside(found, kind, path, i, rng):
					left -= 1
	for sight in island.sights():
		if sight[0] != Island.Sight.MINE:
			continue
		# Not in the way, but nobody who visits the mine walks past it.
		var trail: PackedVector3Array = sight[2]
		for attempt in 6 * (trail.size() - 2):
			var i := trail.size() - 2 - (attempt / 6) % (trail.size() - 2)
			if trail[i].distance_to(trail[-1]) * Island.ACROSS > 7.0 and _lay_beside(found, "Letter", trail, i, rng):
				break
	return found


func _lay_beside(found: Array, kind: String, path: PackedVector3Array, i: int, rng: RandomNumberGenerator) -> bool:
	var along := Vector2(path[i + 1].x - path[i - 1].x, path[i + 1].z - path[i - 1].z).normalized()
	var spot := Vector2(path[i].x, path[i].z) * Island.ACROSS + along.orthogonal() * rng.randf_range(0.9, 1.7) * (1.0 if rng.randf() < 0.5 else -1.0)
	return _lay(found, kind, spot.x, spot.y, rng)


## Puts something there if it can lie on open ground.
func _lay(found: Array, kind: String, x: float, z: float, rng: RandomNumberGenerator) -> bool:
	var ground := _terrain.surface_height(x, z)
	if _scenery._is_taken(x, z, 0.3):
		return false
	for other in found:
		if (other[1] as Transform3D).origin.distance_to(Vector3(x, ground, z)) < 5.0:
			return false
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 3.0, z), Vector3(x, ground - 0.5, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or absf(hit.position.y - ground) > 0.05 or hit.normal.y < 0.85:
		return false
	var up: Vector3 = hit.normal
	var side := up.cross(Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)).normalized()
	found.append([SmallThing.new(kind), Transform3D(Basis(side, up, side.cross(up)), hit.position + up * 0.012)])
	return true
