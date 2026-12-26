class_name CargoCrate
extends RefCounted
## A crate for carrying things ashore. At sea it stands empty on deck: the player packs it at a jetty, on
## the page with the hold. What lies in it says so itself, see Cargo.crate.

## On the page, in pixels.
const SIZE := Vector2(150, 82)
## How much fits in: two cod, or eight herring. See bulk().
const ROOM := 15000.0
## Things are drawn smaller in it than in the hold.
const SCALE := 0.62


static func bulk(thing: Cargo) -> float:
	var size: Vector2 = thing.look().size
	return size.x * size.y


static func has_room(things: Array[Cargo], another: Cargo) -> bool:
	var sum := bulk(another)
	for thing in things:
		sum += bulk(thing)
	return not another.is_big() and sum <= ROOM


## Where the things lie in it on the page: in rows, from the bottom up.
static func heap(things: Array[Cargo]) -> Array[Transform2D]:
	var places: Array[Transform2D] = []
	var width := SIZE.x - 20.0
	var x := 0.0
	var bottom := SIZE.y * 0.5 - 14.0
	var tallest := 0.0
	for i in things.size():
		var size: Vector2 = things[i].look().size * SCALE
		if x > 0.0 and x + size.x > width + 6.0:
			x = 0.0
			bottom -= tallest * 0.86
			tallest = 0.0
		# A single long one does not always lie at the same end.
		var shift := (width - size.x) * (0.7 if i % 2 else 0.25) if size.x > width * 0.55 else 0.0
		places.append(Transform2D([0.05, -0.07, 0.02, -0.04][i % 4], Vector2(-SCALE if i % 2 else SCALE, SCALE), 0.0,
				Vector2(-width * 0.5 + x + shift + size.x * 0.5, bottom - size.y * 0.5)))
		x += size.x + shift
		tallest = maxf(tallest, size.y)
	return places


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
