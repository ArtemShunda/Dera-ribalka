class_name CargoLoad
extends RefCounted
## What the player carries at once, or left on an island: a crate with what is in it, or a single thing.
## See CargoAshore and Voyage.loads.

var things: Array[Cargo] = []
var is_crate := false
## Where each thing lies in the crate, in metres ashore.
var spots := {}
## Where it lies or stands on the island.
var place := Transform3D.IDENTITY


static func single(thing: Cargo, at := Transform3D.IDENTITY) -> CargoLoad:
	var bundle := CargoLoad.new()
	bundle.things.append(thing)
	bundle.place = at
	return bundle


func is_heavy() -> bool:
	return is_crate or not things.is_empty() and things[0].is_big()


func title() -> String:
	if not is_crate:
		return "the " + things[0].kind.to_lower() if things else "nothing"
	return "the empty crate" if things.is_empty() else "the crate of " + describe(things)


## "5 herring", "2 cod and 1 ice", or "" for nothing.
static func describe(some: Array[Cargo]) -> String:
	var counts := {}
	for thing in some:
		counts[thing.kind] = counts.get(thing.kind, 0) + 1
	if counts.size() > 2:
		return "%d things" % some.size()
	var words := PackedStringArray()
	for kind: String in counts:
		words.append("%d %s" % [counts[kind], kind.to_lower()])
	return " and ".join(words)
