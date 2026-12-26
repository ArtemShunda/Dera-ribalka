class_name Home
extends RefCounted
## A house with a door that leads to a level of its own: who lives there, and where the door is.
## IslandScenery makes them, VillageLife moves people in, Rooms furnishes them.

## Whose furniture is inside: the title of a villager, "children", "player" or "hall".
var kind := ""
var plan: Houses.Plan
## The middle of the house on the ground, with its front towards +Z.
var at := Transform3D.IDENTITY
## The villagers who live here, as they are on the island. Null for one in a level tried on its own.
var tenants: Array[Villager] = []
## What the player's last visit was like: how long it was, and for every tenant whether they were in
## the house when it ended, and how long ago they had left. HomeLevel keeps this.
var visit_time := 0.0
var is_present: Array[bool] = []
var since_left := PackedFloat32Array()


func _init(what: String, house_plan: Houses.Plan, place: Transform3D) -> void:
	kind = what
	plan = house_plan
	at = place


func move_in(who: Villager) -> void:
	tenants.append(who)
	kind = "children" if who.title in ["girl", "boy"] else who.title


func title() -> String:
	match kind:
		"player": return "Your house"
		"hall": return "The meeting house"
		"children": return "The children's house"
	return "The %s's house" % kind


## What the player reads in front of the door.
func invitation() -> String:
	var name := title()
	return "Enter " + name[0].to_lower() + name.substr(1)


## Whether somebody at a point stands in front of the door and looks at it.
func is_at_door(point: Vector3, view: Vector3) -> bool:
	var spot := at.affine_inverse() * point
	var front := plan.size.z * 0.5
	return absf(spot.x) < 0.95 and spot.z > front - 0.2 and spot.z < front + 1.9 and absf(spot.y) < 1.5 and view.dot(-at.basis.z) > 0.5


## Where one stands after going out, looking away from the house.
func doorstep() -> Transform3D:
	return at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.35, plan.size.z * 0.5 + 0.75))
