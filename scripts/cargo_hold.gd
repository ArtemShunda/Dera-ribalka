class_name CargoHold
extends RefCounted
## What one boat carries. There is one list for everything: the page in the journal (HoldPage) moves
## things about in it, and the deck (DeckCargo) shows it.
## The hold is seen from behind and cut open. Lengths are pixels of the page, x goes to starboard and y
## down, from the middle of the rim.

signal changed

## The inside from the left rim to the keel, as shares of half the width and of the depth.
const PROFILE: Array[Vector2] = [Vector2(-1, 0), Vector2(-0.97, 0.42), Vector2(-0.82, 0.74), Vector2(-0.44, 0.94), Vector2(0, 1)]
const WALL := 18.0

var model: BoatModel
## Everything on board, also what is in the crate.
var things: Array[Cargo] = []
## The one on deck. There is always an empty one at hand when it has been carried away.
var crate := CargoCrate.new()
## The hatch is closed (on the skiff, the canvas is tied down).
var is_covered := false
## How hard the boat was hit since the player last looked. The load shows it when the page opens.
var shaken := 0.0


func _init(of_boat: BoatModel) -> void:
	model = of_boat


func inside() -> PackedVector2Array:
	var points := PackedVector2Array()
	for spot in PROFILE:
		points.append(spot * model.hold_size)
	for i in range(PROFILE.size() - 2, -1, -1):
		points.append(PROFILE[i] * model.hold_size * Vector2(-1, 1))
	return points


func outside() -> PackedVector2Array:
	var points := inside()
	var out := PackedVector2Array()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		out.append(points[i] + Vector2(-along.y, along.x) * WALL)
	return out


## How hard it is to make the boat lean.
func steadiness() -> float:
	return 5200.0 * pow(model.hold_size.x * model.hold_size.y / 22440.0, 1.45)


func weight() -> float:
	var sum := 0.0
	for thing in things:
		sum += thing.weight()
	return sum


## How far the load makes the boat lean to starboard, in radians.
func lean() -> float:
	var moment := 0.0
	for thing in things:
		if thing.is_stowed:
			moment += thing.weight() * thing.place.x
	return clampf(moment / steadiness(), -0.26, 0.26)


## How deep the load presses the boat into the water, from 0 to 1.
func depth() -> float:
	return clampf(weight() / steadiness() * 105.0, 0.0, 1.0)


func in_crate() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == crate)


## What lies on deck by itself.
func loose() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == null and not thing.is_stowed)


func big_ones() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.is_big())


func small_loose() -> Array[Cargo]:
	return loose().filter(func(thing: Cargo) -> bool: return not thing.is_big())


## What can go overboard: everything loose, and what sticks out of an open hold.
func at_risk() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return not thing.is_stowed or not is_covered and thing.top() < 0.0)


## Something new comes aboard. It lies on deck until it is stowed.
func add(thing: Cargo) -> void:
	thing.is_stowed = false
	thing.crate = null
	things.append(thing)
	update()


func remove(gone: Array[Cargo]) -> void:
	for thing in gone:
		things.erase(thing)
	update()


func pack(thing: Cargo) -> void:
	thing.crate = crate
	thing.is_stowed = false
	# The last one in lies on top.
	things.erase(thing)
	things.append(thing)


## At sea nothing stays in the crate: it lies on deck until it is stowed.
func unpack() -> void:
	for thing in in_crate():
		thing.crate = null
	update()


## Takes the crate with all that is in it, or a single thing, to be carried ashore.
func take(taken: Array[Cargo], with_crate: CargoCrate = null) -> CargoLoad:
	var bundle := CargoLoad.new()
	bundle.things = taken.duplicate()
	bundle.crate = with_crate
	bundle.source = self
	if with_crate:
		crate = CargoCrate.new()
	remove(bundle.things)
	return bundle


## A load comes on board. A single thing goes back to where it was in the hold if that is still free.
func put_back(bundle: CargoLoad) -> void:
	var is_free := in_crate().is_empty()
	things.append_array(bundle.things)
	if bundle.crate == null:
		for thing in bundle.things:
			thing.is_stowed = thing.is_stowed and bundle.source == self and _is_free(Transform2D(thing.turn, thing.place) * Cargo.outline_of(thing.kind), thing)
	elif is_free:
		crate = bundle.crate
	else:
		# Another crate is being packed already.
		for thing in bundle.things:
			thing.crate = null
	update()


## Whether nothing else lies in this part of the hold. Things that only touch it do not count.
func _is_free(area: PackedVector2Array, whose: Object) -> bool:
	var middle := Vector2.ZERO
	for point in area:
		middle += point / area.size()
	var core := PackedVector2Array()
	for point in area:
		core.append(middle + (point - middle) * 0.92)
		if not Geometry2D.is_point_in_polygon(core[-1], inside()) and core[-1].y > 0.0:
			return false
	if model.hold_wall > 0.0:
		var top := model.hold_size.y - model.hold_wall
		var wall := PackedVector2Array([Vector2(-6, top), Vector2(6, top), Vector2(6, top + 300), Vector2(-6, top + 300)])
		if not Geometry2D.intersect_polygons(core, wall).is_empty():
			return false
	for thing in things:
		if thing != whose and thing.crate == null and thing.is_stowed and not Geometry2D.intersect_polygons(core, Transform2D(thing.turn, thing.place) * Cargo.outline_of(thing.kind)).is_empty():
			return false
	return true


## Tells everybody who shows it that something was moved.
func update() -> void:
	changed.emit()


## What a crash throws overboard. "strength" goes from 0 to 1.
func lose_in_crash(strength: float) -> Array[Cargo]:
	shaken = maxf(shaken, strength)
	var risky := at_risk()
	var gone: Array[Cargo] = []
	for thing in things:
		var chance := strength * 1.3 if thing in risky else 0.0
		# A hard blow also throws out what lies high up in an open hold.
		if chance == 0.0 and not is_covered and thing.top() < model.hold_size.y * 0.3:
			chance = (strength - 0.45) * 0.9
		if randf() < chance:
			gone.append(thing)
	if not gone.is_empty():
		remove(gone)
	return gone
