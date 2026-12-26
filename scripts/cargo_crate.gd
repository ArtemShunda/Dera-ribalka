class_name CargoCrate
extends RefCounted
## A crate on a boat. The player packs it on the page with the hold, sees it on deck with just these
## things in it, and carries it ashore. What lies in it says so itself, see Cargo.crate.

## On the page, in the same pixels as the hold.
const SIZE := Vector2(128, 76)
const WEIGHT := 3.0
const ROOM := 5
## Where the things lie in it on the page, from the bottom to the top.
const HEAP: Array[Vector3] = [Vector3(-14, 5, 0.05), Vector3(15, 0, -0.08), Vector3(-9, -13, -0.1), Vector3(12, -19, 0.12), Vector3(0, -32, -0.04)]

## Its middle in the hold, and how it is turned.
var place := Vector2.ZERO
var turn := 0.0
## False while it stands loose on deck: then a storm can shake things out of it.
var is_stowed := true
## Which of the places for crates on deck it stands on, see BoatModel.crates.
var spot := 0


static func outline() -> PackedVector2Array:
	var half := SIZE * 0.5
	return PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


func area() -> PackedVector2Array:
	return Transform2D(turn, place) * outline()


## Whether it sticks out over the rim of the hold.
func sticks_out() -> bool:
	for point in area():
		if point.y < 0.0:
			return true
	return false


## Where a thing lies in the crate, as the so-manyth from the bottom. They are drawn smaller, or they would not fit.
static func place_in(index: int, thing: Cargo) -> Transform2D:
	var at := HEAP[mini(index, HEAP.size() - 1)]
	var size := minf(0.85, 84.0 / float(thing.look().size.x))
	return Transform2D(at.z, Vector2(-size if index % 2 else size, size), 0.0, Vector2(at.x, at.y))


## "5 herring", "2 cod and 1 ice", or "" when it is empty.
static func describe(things: Array[Cargo]) -> String:
	var counts := {}
	for thing in things:
		counts[thing.kind] = counts.get(thing.kind, 0) + 1
	if counts.size() > 2:
		return "%d things" % things.size()
	var words := PackedStringArray()
	for kind: String in counts:
		words.append("%d %s" % [counts[kind], kind.to_lower()])
	return " and ".join(words)
