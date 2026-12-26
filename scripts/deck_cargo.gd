class_name DeckCargo
extends Node3D
## Shows what a boat carries, as crates and fish on its deck, and throws things overboard when the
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
		# Not onto the jetty.
		var level := get_tree().current_scene as IslandLevel
		if level and level.is_on_jetty(global_transform * Vector3(side * 2.2, 1.0, _boat.model.loose_place.z)):
			side = -side
		var from := global_transform * Vector3(side * 0.4, _boat.model.loose_place.y + 0.4, _boat.model.loose_place.z + randf_range(-0.4, 0.4))
		var speed := _boat.global_basis * Vector3(side * randf_range(3.0, 4.6), randf_range(2.8, 3.8), randf_range(-0.6, 0.8)) + _boat.velocity * 0.6
		_boat.get_parent().add_child(FloatingCargo.new(thing, from, speed, _boat.size))
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	if hud:
		var names := PackedStringArray()
		for kind: String in counts:
			names.append("%d %s" % [counts[kind], kind.to_lower()])
		hud.tell("Overboard: " + ", ".join(names) + (". Something important still floats!" if is_important else ""))


## What the player can take from here: the things, and where they are seen.
func portions() -> Array:
	var found := []
	for i in _boat.model.crates.size():
		var things := hold.in_crate(i)
		# Not from under another crate.
		if not things.is_empty() and not _is_covered_by_another(i):
			var spot := _boat.model.crates[i]
			found.append([things, global_transform * Vector3(spot.x, spot.y + 0.1, spot.z)])
	var big := hold.big_ones()
	if not big.is_empty():
		found.append([[big[-1]] as Array[Cargo], global_transform * _big_place(big.size() - 1).origin])
	var small := hold.small_loose()
	if not small.is_empty():
		found.append([small.slice(0, CargoHold.PER_CRATE), global_transform * _boat.model.loose_place])
	return found


func _is_covered_by_another(index: int) -> bool:
	var spot := _boat.model.crates[index]
	for i in _boat.model.crates.size():
		var above := _boat.model.crates[i]
		if above.y > spot.y + 0.1 and Vector2(above.x - spot.x, above.z - spot.z).length() < 0.2 and not hold.in_crate(i).is_empty():
			return true
	return false


## Further big ones lie across the first.
func _big_place(index: int) -> Transform3D:
	var spot := _boat.model.big_place
	return Transform3D(Basis(Vector3.UP, spot.w + 0.35 * (index % 2)), Vector3(spot.x, spot.y + index * 0.13, spot.z))


func _refresh() -> void:
	var key := str(hold.is_covered)
	for thing in hold.things:
		key += "|%s %d %d %s" % [thing.kind, thing.shade(), thing.crate, thing.is_stowed]
	if key == _shown:
		return
	_shown = key
	for part in _parts:
		part.queue_free()
	_parts.clear()
	var ropes := LowPoly.new(2)
	var has_ropes := false
	for i in _boat.model.crates.size():
		var things := hold.in_crate(i)
		# One crate always stands ready.
		if things.is_empty() and i > 0:
			continue
		var spot := _boat.model.crates[i]
		var crate := _add(CargoModels.filled_crate(things), Transform3D(Basis(Vector3.UP, spot.w), Vector3(spot.x, spot.y, spot.z)))
		if hold.is_covered and not things.is_empty() and not _is_covered_by_another(i):
			_strap(ropes, crate.transform)
			has_ropes = true
	var big := hold.big_ones()
	for i in big.size():
		var place := _big_place(i)
		_add(CargoModels.lying(big[i]), place)
		if hold.is_covered and big[i].is_stowed:
			_strap_fish(ropes, place, big[i].look().model)
			has_ropes = true
	_add(CargoModels.pile(hold.small_loose()), Transform3D(Basis.IDENTITY, _boat.model.loose_place))
	if has_ropes:
		var shown := MeshInstance3D.new()
		shown.mesh = ropes.build()
		_add(shown, Transform3D.IDENTITY)


func _add(part: Node3D, place: Transform3D) -> Node3D:
	part.transform = place
	add_child(part)
	_parts.append(part)
	return part


## While the hatch is closed, two ropes hold every stack of crates.
func _strap(made: LowPoly, crate: Transform3D) -> void:
	var size := CargoModels.CRATE
	var foot := 0.0
	for other in _boat.model.crates:
		if Vector2(other.x - crate.origin.x, other.z - crate.origin.z).length() < 0.2:
			foot = minf(foot, other.y - crate.origin.y)
	for x: float in [-0.13, 0.13]:
		var points := [Vector3(x, foot, -size.z * 0.6), Vector3(x, size.y + 0.015, -size.z * 0.54), Vector3(x, size.y + 0.05, 0), Vector3(x, size.y + 0.015, size.z * 0.54), Vector3(x, foot, size.z * 0.6)]
		for i in 4:
			made.beam(crate * points[i], crate * points[i + 1], 0.011, BoatBuilder.ROPE, -1.0, 4)


func _strap_fish(made: LowPoly, place: Transform3D, size: Vector2) -> void:
	for z: float in [-0.2, 0.12]:
		var half := size.y * (0.54 if z < 0.0 else 0.44)
		for i in 6:
			var ends: Array[Vector3] = []
			for k: int in [i, i + 1]:
				var around := Vector2.from_angle(PI * k / 6.0) * Vector2(half, size.y * 0.33)
				ends.append(place * Vector3(around.x, around.y - (size.y * 0.3 if k in [0, 6] else 0.0), z * size.x))
			made.beam(ends[0], ends[1], 0.012, BoatBuilder.ROPE, -1.0, 4)
