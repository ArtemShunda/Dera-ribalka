class_name CargoHold
extends RefCounted
## What one boat carries. There is one list for everything: the page in the journal (HoldPage) moves
## things about in it, and the crates on deck (DeckCargo) show it.
## The hold is seen from behind and cut open. Lengths are pixels of the page, x goes to starboard and y
## down, from the middle of the rim.

signal changed

## The inside from the left rim to the keel, as shares of half the width and of the depth.
const PROFILE: Array[Vector2] = [Vector2(-1, 0), Vector2(-0.97, 0.42), Vector2(-0.82, 0.74), Vector2(-0.44, 0.94), Vector2(0, 1)]
const WALL := 18.0
## So many things lie in a crate on deck, as long as there are enough crates.
const PER_CRATE := 5

var model: BoatModel
var things: Array[Cargo] = []
## The hatch is closed (on the skiff, the canvas is tied down).
var is_covered := false
## Goes up whenever the player has moved things about.
var version := 0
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


func loose() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return not thing.is_stowed)


func big_ones() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.is_big())


## What lies loose on deck and fits in a crate.
func small_loose() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return not thing.is_stowed and not thing.is_big())


func in_crate(index: int) -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == index)


## What can go overboard: everything loose, and what sticks out of an open hold.
func at_risk() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return not thing.is_stowed or not is_covered and thing.top() < 0.0)


## Something new comes aboard. It lies on deck until it is stowed.
func add(thing: Cargo) -> void:
	thing.is_stowed = false
	things.append(thing)
	update()


func remove(gone: Array[Cargo]) -> void:
	for thing in gone:
		things.erase(thing)
	update()


## Takes some of the things out, to be carried ashore.
func take(taken: Array[Cargo]) -> CargoLoad:
	var bundle := CargoLoad.new()
	bundle.things = taken.duplicate()
	bundle.source = self
	bundle.version = version
	remove(taken)
	return bundle


## Things go back to where they were, unless the hold has been packed anew or it is another boat.
func put_back(bundle: CargoLoad) -> void:
	var is_same := bundle.source == self and bundle.version == version
	for thing in bundle.things:
		thing.is_stowed = thing.is_stowed and is_same
		things.append(thing)
	update()


## Deals the things in the hold out to the crates on deck: what lies on the left goes into a crate on
## the left. The lower crates are filled first, as they come first in the list.
func update() -> void:
	var counts := PackedInt32Array()
	counts.resize(model.crates.size())
	for thing in things:
		thing.crate = -1
		if not thing.is_stowed or thing.is_big() or counts.is_empty():
			continue
		var best := -1
		for i in counts.size():
			if counts[i] < PER_CRATE and model.crates[i].x * thing.place.x >= 0.0:
				best = i
				break
		if best < 0:
			for i in counts.size():
				if counts[i] < PER_CRATE and _stands(i, counts):
					best = i
					break
		if best < 0:
			best = 0
			for i in counts.size():
				if counts[i] < counts[best]:
					best = i
		thing.crate = best
		counts[best] += 1
	changed.emit()


## Whether a crate would stand on the deck or on another one that is in use.
func _stands(index: int, counts: PackedInt32Array) -> bool:
	var spot := model.crates[index]
	for i in index:
		var below := model.crates[i]
		if below.y < spot.y - 0.1 and Vector2(below.x - spot.x, below.z - spot.z).length() < 0.2 and counts[i] == 0:
			return false
	return true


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
