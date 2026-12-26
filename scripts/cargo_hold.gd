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
var things: Array[Cargo] = []
## The hatch is closed. The hold of an open boat (the skiff) cannot be shut.
var is_covered := false:
	set(value):
		is_covered = value and not model.is_open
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


## What lies on deck by itself.
func loose() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return not thing.is_stowed)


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
