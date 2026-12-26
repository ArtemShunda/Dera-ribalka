class_name DeckCargo
extends Node3D
## Shows what a boat carries, in the containers on its deck (DeckStorage). Throws things overboard when the
## boat is hit or a storm shakes it. A child of the hull, so it is as large as the boat.

## How far the hull must tilt, in radians, before loose things begin to slide.
const SLIDING := 0.17
## Seconds of such tilting until the next thing goes overboard.
const PATIENCE := 5.0
## Only waves this steep (Climate.chop) shake things loose. A sharp turn in fair weather does not.
const ROUGH := 0.3
## Seconds to open a hatch.
const HATCH_TIME := 0.55

var hold: CargoHold
var _boat: Boat
var _shown := ""
## At an island the catch is made of bodies, see CargoAshore.
var _is_empty := false
## Ashore the player opens and shuts the hatch in the deck, if there is one. At sea it goes with the hold.
var is_hatch_open := false
## The two leaves of the hatch and how far they are open.
var _leaves: Array[Node3D] = []
var _hatch: DeckStorage
var _open := -1.0
var _is_shut := false
var _parts: Array[Node3D] = []
var _sliding := 0.0
var _since_aging := 0.0


func _init(boat: Boat) -> void:
	_boat = boat
	hold = Voyage.hold_of(boat.model)


func _ready() -> void:
	hold.changed.connect(_refresh)
	_refresh()
	if not _boat.moored:
		_boat.crashed.connect(func(strength: float, _point: Vector3, blow: Vector3, _is_solid: bool) -> void:
			throw(hold.lose_in_crash(strength), blow))
		# What floated here when the player went ashore. The level is still being put together.
		for thing: Cargo in Voyage.adrift:
			_boat.get_parent().add_child.call_deferred(FloatingCargo.new(thing, Voyage.adrift[thing], Vector3.ZERO))


func _process(delta: float) -> void:
	var wanted := _wanted_open()
	if _hatch and _open != wanted:
		_open = move_toward(_open, wanted, delta / HATCH_TIME)
		_turn_leaves()


## The container that is sunk into the deck, or null.
func hatch() -> DeckStorage:
	return _hatch


func _wanted_open() -> float:
	return float(is_hatch_open if _is_empty else not _is_shut)


func _turn_leaves() -> void:
	for i in _leaves.size():
		_leaves[i].transform = _hatch.stand() * _hatch.leaf_place(i * 2 - 1, smoothstep(0.0, 1.0, _open))


## Opens or shuts the hatch without anybody seeing it move.
func set_hatch_at_once(is_open: bool) -> void:
	is_hatch_open = is_open
	_open = float(is_open)
	_turn_leaves()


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


## The catch is shown by somebody else from now on, and so are crates that can be taken ashore.
func show_only_container() -> void:
	_is_empty = true
	_shown = ""
	_refresh()


func _refresh() -> void:
	var key := str(hold.is_covered)
	for thing in hold.things:
		key += "|%s %d %s" % [thing.kind, thing.shade(), thing.is_stowed]
	if key == _shown:
		return
	_shown = key
	for part in _parts:
		part.queue_free()
	_parts.clear()
	_leaves.clear()
	if _is_empty and _boat.model.storage == DeckStorage.Kind.CRATES:
		return
	var containers := DeckStorage.of(_boat.model)
	var shares: Array[Array] = []
	var filled: Array[float] = []
	for container in containers:
		shares.append([] as Array[Cargo])
		filled.append(0.0)
	if not _is_empty:
		# Big ones first, as they have to lie in theirs.
		for thing in hold.things.filter(func(one: Cargo) -> bool: return one.is_big()) + hold.things.filter(func(one: Cargo) -> bool: return not one.is_big()):
			var chosen := DeckStorage.choose(containers, filled, thing)
			filled[chosen] += DeckStorage.room_for(thing)
			shares[chosen].append(thing)
	var is_closed := not _is_empty and hold.is_covered and hold.loose().is_empty()
	_is_shut = is_closed
	for i in containers.size():
		_add(containers[i].filled_with(shares[i], is_closed), containers[i].stand())
		if containers[i].kind == DeckStorage.Kind.HATCH:
			_hatch = containers[i]
			for side in 2:
				var leaf := MeshInstance3D.new()
				leaf.mesh = _hatch.leaf()
				_leaves.append(_add(leaf, Transform3D.IDENTITY))
			if _open < 0.0:
				_open = _wanted_open()
			_turn_leaves()


func _add(part: Node3D, place: Transform3D) -> Node3D:
	part.transform = place
	add_child(part)
	_parts.append(part)
	return part
