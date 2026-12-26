class_name Cargo
extends RefCounted
## One thing that can be stowed on a boat: a fish, a block of ice, a coil of rope.
## Where it lies in the hold is measured as on the page of the journal, see CargoHold.

## Outline on the page (length and height), weight in kilograms, and the size of the model in metres
## at sea. Big ones do not fit in a crate: they lie on deck and are carried in both arms.
const KINDS := {
	"Herring": { "size": Vector2(74, 24), "weight": 1.0, "model": Vector2(0.31, 0.085), "back": Color(0.38, 0.52, 0.57), "belly": Color(0.8, 0.82, 0.76) },
	"Mackerel": { "size": Vector2(98, 28), "weight": 2.0, "model": Vector2(0.36, 0.09), "back": Color(0.16, 0.32, 0.36), "belly": Color(0.7, 0.75, 0.7), "stripes": true },
	"Cod": { "size": Vector2(142, 50), "weight": 7.0, "model": Vector2(0.4, 0.13), "back": Color(0.47, 0.4, 0.25), "belly": Color(0.8, 0.72, 0.54) },
	"Redfish": { "size": Vector2(112, 52), "weight": 4.0, "model": Vector2(0.33, 0.13), "back": Color(0.62, 0.25, 0.16), "belly": Color(0.83, 0.56, 0.42) },
	"Halibut": { "size": Vector2(205, 92), "weight": 24.0, "model": Vector2(0.8, 0.25), "back": Color(0.32, 0.3, 0.23), "belly": Color(0.52, 0.48, 0.36), "is_big": true },
	"Ice": { "size": Vector2(64, 46), "weight": 5.0, "back": Color(0.62, 0.77, 0.8), "belly": Color(0.62, 0.77, 0.8) },
	"Rope": { "size": Vector2(58, 58), "weight": 4.0, "back": Color(0.72, 0.58, 0.36), "belly": Color(0.72, 0.58, 0.36) },
}
## What is lost of the freshness in an hour of the game: a fish on its own, one on ice, and the ice.
const SPOILING := 0.02
const SPOILING_ON_ICE := 0.006
const MELTING := 0.012
## The colour that everything takes on as it spoils.
const STALE := Color(0.62, 0.68, 0.42)
## The models come in this many shades between fresh and spoiled.
const SHADES := 4

var kind := ""
## 1 is just caught, 0 spoiled. For ice, how much of it is left.
var freshness := 1.0
## Belongs to a quest or the story. If it goes overboard it floats until the player gets it back, while
## everything else sinks and is gone for good.
var is_important := false
## False while it still lies loose on deck.
var is_stowed := false
var place := Vector2.ZERO
var turn := 0.0
## The crate it lies in, or null. Then "place" and "turn" say nothing.
var crate: CargoCrate


func _init(new_kind: String) -> void:
	kind = new_kind


func look() -> Dictionary:
	return KINDS[kind]


func weight() -> float:
	return look().weight


func is_big() -> bool:
	return look().has("is_big")


func is_fish() -> bool:
	return kind != "Ice" and kind != "Rope"


## 0 is fresh, SHADES spoiled.
func shade() -> int:
	return roundi((1.0 - freshness) * SHADES) if is_fish() else 0


func condition() -> String:
	if kind == "Ice":
		return "keeps what lies near it fresh" if freshness > 0.5 else "half melted"
	if kind == "Rope":
		return ""
	return "fresh" if freshness > 0.8 else "still good" if freshness > 0.5 else "turning" if freshness > 0.2 else "spoiled"


## Its shape on the page, around the middle.
static func outline_of(of_kind: String) -> PackedVector2Array:
	var half: Vector2 = KINDS[of_kind].size * 0.5
	var points := PackedVector2Array()
	if of_kind == "Ice":
		for corner: Vector2 in [Vector2(-1, -0.7), Vector2(-0.7, -1), Vector2(0.8, -0.95), Vector2(1, -0.5), Vector2(0.92, 0.9), Vector2(-0.9, 1)]:
			points.append(corner * half)
	elif of_kind == "Rope":
		for i in 12:
			points.append(Vector2.from_angle(TAU * i / 12) * half)
	else:
		for corner: Vector2 in [Vector2(-1, 0.05), Vector2(-0.78, -0.55), Vector2(-0.4, -0.95), Vector2(0.05, -0.88), Vector2(0.6, -0.22), Vector2(0.6, 0.22), Vector2(0.05, 0.86), Vector2(-0.4, 0.95), Vector2(-0.78, 0.6)]:
			points.append(corner * half)
	return points


## Where in the hold it weighs.
func spot() -> Vector2:
	return crate.place if crate else place


## Its highest point in the hold. Below 0 it sticks out over the rim.
func top() -> float:
	var highest := INF
	for point in Transform2D(turn, place) * outline_of(kind):
		highest = minf(highest, point.y)
	return highest


## Whether one of these keeps it cold. In the same crate, everything lies close enough.
func is_iced(among: Array[Cargo]) -> bool:
	for other in among:
		if other.kind != "Ice" or other == self or other.crate != crate:
			continue
		if crate or (is_stowed and other.is_stowed and other.place.distance_to(place) < 60.0 + float(look().size.x) * 0.4):
			return true
	return false


## Lets hours pass for things that lie together. Ice that has melted is taken out.
static func age(things: Array[Cargo], hours: float) -> void:
	for thing in things:
		var speed := 0.0
		if thing.kind == "Ice":
			speed = MELTING
		elif thing.is_fish():
			speed = SPOILING_ON_ICE if thing.is_iced(things) else SPOILING
		thing.freshness = maxf(thing.freshness - speed * hours, 0.0)
	for i in range(things.size() - 1, -1, -1):
		if things[i].kind == "Ice" and things[i].freshness <= 0.0:
			things.remove_at(i)
