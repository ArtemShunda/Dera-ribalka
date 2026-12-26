class_name CargoLoad
extends RefCounted
## What the player carries at once: a crate with what is in it, or a single thing. It stays on the island
## where it was put down, see Voyage.loads.

var things: Array[Cargo] = []
## Null for a single thing.
var crate: CargoCrate
## Where it stands on the island.
var place := Transform3D.IDENTITY
## The hold it was taken from.
var source: CargoHold


func title() -> String:
	if crate == null:
		return "the " + things[0].kind.to_lower()
	return "the empty crate" if things.is_empty() else "the crate of " + CargoCrate.describe(things)
