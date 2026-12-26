class_name HullDamage
extends RefCounted
## The damage of one boat: how much it has taken, and where it was hit. HullTrouble shows it on the boat, HoldPage as
## water in the hold, DamageSketch for a moment after a blow. Voyage.damage_of() keeps one for every boat.

signal changed
signal was_hit

## Weaker crashes than this (0 to 1, see Boat.crashed) leave no damage: a bump at a jetty costs nothing.
const HARMLESS := 0.3
const MOST_WOUNDS := 14
## How much is left to mend after the boat was raised from the ground.
const SALVAGED := 0.72

var model: BoatModel
## In hits. The boat sinks when it reaches BoatModel.toughness.
var amount := 0.0
## Each a place on the hull (as the boat is built), the way in from there, and a size.
var wounds: Array[Dictionary] = []


func _init(of_boat: BoatModel) -> void:
	model = of_boat


## From 0 to 1, where the boat sinks.
func share() -> float:
	return clampf(amount / model.toughness, 0.0, 1.0)


func is_sunk() -> bool:
	return amount >= model.toughness


## What a crash costs, in hits.
static func cost(strength: float) -> float:
	return 0.0 if strength < HARMLESS else clampf(remap(strength, HARMLESS, 0.6, 0.4, 1.0), 0.4, 1.3)


func hit(strength: float, place: Vector3, inwards: Vector3) -> void:
	var hits := cost(strength)
	if hits <= 0.0:
		return
	amount = minf(amount + hits, model.toughness)
	wounds.append({ place = place, way = (inwards * Vector3(1, 0, 1)).normalized(), size = lerpf(0.7, 1.25, clampf(hits, 0.0, 1.0)), luck = randi() })
	if wounds.size() > MOST_WOUNDS:
		wounds.pop_front()
	was_hit.emit()
	changed.emit()


func salvage() -> void:
	amount = model.toughness * SALVAGED
	changed.emit()


func repair() -> void:
	amount = 0.0
	wounds.clear()
	changed.emit()


## How far the water inside makes the boat lean towards its wounds, in radians to starboard.
func lean() -> float:
	var side := 0.0
	for wound in wounds:
		side += signf(wound.place.x) * wound.size if absf(wound.place.x) > 0.3 else 0.0
	return clampf(side / maxf(wounds.size(), 1.0), -1.0, 1.0) * share() * 0.09


## How much of the hold is under water.
func flooded() -> float:
	return share() * 0.6


## How much deeper the hull lies, in metres.
func sinking() -> float:
	return share() * (0.07 if model.is_open else 0.16)


## How much of its speed the boat keeps.
func pace() -> float:
	return lerpf(1.0, 0.55, smoothstep(0.25, 1.0, share()))
