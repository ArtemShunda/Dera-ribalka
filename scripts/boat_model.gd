class_name BoatModel
extends Resource
## One boat of the fleet: its looks, how it sails, and where things sit on it.

## Steering from inside a cabin, or from a seat in the open.
enum Helm { CABIN, SEAT }

@export var title := "Boat"

@export_group("Stats")
## Metres per second at full throttle.
@export var max_speed := 9.0
@export var acceleration := 3.0
## Radians per second with the rudder hard over.
@export var turn_speed := 1.1
## How many crates fit on board. Nothing uses it until there is an inventory.
@export var hold := 16

@export_group("Light")
## How many metres the lamp reaches at night: first as the boat is bought, then after each upgrade.
@export var light_reach := PackedFloat32Array([9.0, 12.0, 15.0])
@export var light_energy := 1.2

@export_group("Shape")
@export var mesh: Mesh
## Size of the box that bumps into shores and jetties.
@export var hull_size := Vector3(2.2, 1.8, 5.4)
## Where that box's middle lies along the boat; the stern is at +Z.
@export var hull_middle := -0.2
## The middle of the lantern's glass.
@export var lamp := Vector3(0, 2.28, -0.85)
## The same for a second lantern at the stern. Zero for a boat without one.
@export var stern_lamp := Vector3.ZERO
@export var rod := Vector3(0.95, 0.85, 0.95)
## Distance from the centre back to the stern, where the wake begins.
@export var stern := 2.4

@export_group("Oars")
## A boat with oars is rowed and has no engine sound.
@export var oar: Mesh
## The starboard oarlock.
@export var oarlock := Vector3(0.86, 0.72, -0.35)

@export_group("Crew")
@export var helm := Helm.CABIN
## The way across the deck, from the place to fish to the helm.
@export var crew_path := PackedVector3Array([Vector3(0.55, 0.5, 0.95), Vector3(0, 0.5, 0.62)])
## The way the player faces at the helm. PI is towards the stern.
@export var helm_yaw := 0.0
## Height of the seat above the deck.
@export var seat_height := 0.215
## Where the tiller is held. Zero for a boat without one.
@export var tiller := Vector3.ZERO
