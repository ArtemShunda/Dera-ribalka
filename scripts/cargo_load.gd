class_name CargoLoad
extends RefCounted
## What the player carries at once: a crate of things, or one big fish. It stays on the island
## where it was put down, see Voyage.loads.

var things: Array[Cargo] = []
## Where it stands on the island.
var place := Transform3D.IDENTITY
## The hold it was taken from, and the state that was in, so that it can go back to its old place.
var source: CargoHold
var version := -1


func is_big() -> bool:
	return things.size() == 1 and things[0].is_big()


func title() -> String:
	return "the " + things[0].kind.to_lower() if is_big() else "the crate"
