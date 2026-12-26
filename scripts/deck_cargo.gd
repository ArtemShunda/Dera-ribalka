class_name DeckCargo
extends Node3D
## Shows what a boat carries, in the container on its deck (DeckStorage), and the crate at a jetty.
## Throws things overboard when the
## boat is hit or a storm shakes it. A child of the hull, so it is as large as the boat.

## How far the hull must tilt, in radians, before loose things begin to slide.
const SLIDING := 0.17
## Seconds of such tilting until the next thing goes overboard.
const PATIENCE := 5.0
## Only waves this steep (Climate.chop) shake things loose. A sharp turn in fair weather does not.
const ROUGH := 0.3

var hold: CargoHold
var _boat: Boat
var _shown := ""
var _parts: Array[Node3D] = []
var _sliding := 0.0
var _since_aging := 0.0


func _init(boat: Boat) -> void:
	_boat = boat
	hold = Voyage.hold_of(boat.model)


func _ready() -> void:
	if not _boat.moored:
		hold.unpack()
	hold.changed.connect(_refresh)
	_refresh()
	if not _boat.moored:
		_boat.crashed.connect(func(strength: float, _point: Vector3, blow: Vector3, _is_solid: bool) -> void:
			throw(hold.lose_in_crash(strength), blow))
		# What floated here when the player went ashore. The level is still being put together.
		for thing: Cargo in Voyage.adrift:
			_boat.get_parent().add_child.call_deferred(FloatingCargo.new(thing, Voyage.adrift[thing], Vector3.ZERO))


func _physics_process(delta: float) -> void:
	_since_aging += delta
	if _since_aging > 1.0:
		_since_aging = 0.0
		Voyage.age_cargo()
		_refresh()
	if _boat.moored:
		return
	var hull := get_parent() as Node3D
	var tilt := absf(hull.rotation.x) + absf(hull.rotation.z + hold.lean() * Boat.LOAD_LEAN)
	_sliding = maxf(_sliding + (delta if tilt > SLIDING and Climate.chop > ROUGH else -delta * 0.2), 0.0)
	if _sliding > PATIENCE:
		_sliding = 0.0
		var risky := hold.at_risk()
		if not risky.is_empty():
			var gone: Array[Cargo] = [risky.pick_random()]
			hold.remove(gone)
			throw(gone, Vector3(-signf(hull.rotation.z), 0, 0))


## Lets things that are no longer in the hold fly over the side. "blow" is the push the boat got.
func throw(gone: Array[Cargo], blow := Vector3.ZERO) -> void:
	if gone.is_empty():
		return
	var counts := {}
	var is_important := false
	for thing in gone:
		is_important = is_important or thing.is_important
		counts[thing.kind] = counts.get(thing.kind, 0) + 1
		var side := signf(thing.place.x) if thing.is_stowed and absf(thing.place.x) > 20.0 else 1.0 if randf() < 0.5 else -1.0
		if absf(blow.x) > 0.5:
			# What is loose goes on while the boat is thrown aside.
			side = -signf(blow.x)
		thing.is_stowed = false
		thing.crate = null
		# Not onto the jetty.
		var level := get_tree().current_scene as IslandLevel
		if level and level.is_on_jetty(global_transform * Vector3(side * 2.2, 1.0, _boat.model.storage_place.z)):
			side = -side
		var from := global_transform * Vector3(side * 0.4, _boat.model.storage_place.y + 0.4, _boat.model.storage_place.z + randf_range(-0.4, 0.4))
		var speed := _boat.global_basis * Vector3(side * randf_range(3.0, 4.6), randf_range(2.8, 3.8), randf_range(-0.6, 0.8)) + _boat.velocity * 0.6
		_boat.get_parent().add_child(FloatingCargo.new(thing, from, speed, _boat.size))
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	if hud:
		var names := PackedStringArray()
		for kind: String in counts:
			names.append("%d %s" % [counts[kind], kind.to_lower()])
		hud.tell("Overboard: " + ", ".join(names) + (". Something important still floats!" if is_important else ""))


## What the player can take from here: the things, where they are seen, and the crate they are in.
func portions() -> Array:
	var found := []
	var packed := hold.in_crate()
	if not packed.is_empty():
		var spot := _boat.model.crate_place
		found.append([packed, global_transform * Vector3(spot.x, spot.y + 0.1, spot.z), hold.crate])
	# What is in the container by the hold: the big ones lie on top.
	var place := _boat.model.storage_place
	var top := global_transform * Vector3(place.x, place.y + _boat.model.storage_size.y, place.z)
	for kind: Array[Cargo] in [hold.big_ones(), hold.small_loose()]:
		if not kind.is_empty():
			found.append([[kind[-1]] as Array[Cargo], top, null])
			break
	return found


func _refresh() -> void:
	var key := str(hold.is_covered)
	for thing in hold.things:
		key += "|%s %d %d %s" % [thing.kind, thing.shade(), 1 if thing.crate else 0, thing.is_stowed]
	if key == _shown:
		return
	_shown = key
	for part in _parts:
		part.queue_free()
	_parts.clear()
	if _boat.moored:
		var spot := _boat.model.crate_place
		_add(CargoModels.filled_crate(hold.in_crate()), Transform3D(Basis(Vector3.UP, spot.w), Vector3(spot.x, spot.y, spot.z)))
	var place := _boat.model.storage_place
	var small: Array[Cargo] = hold.things.filter(func(thing: Cargo) -> bool: return thing.crate == null and not thing.is_big())
	_add(DeckStorage.filled(_boat.model, small, hold.big_ones(), hold.is_covered and hold.small_loose().is_empty()),
			Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y, place.z)))


func _add(part: Node3D, place: Transform3D) -> Node3D:
	part.transform = place
	add_child(part)
	_parts.append(part)
	return part
