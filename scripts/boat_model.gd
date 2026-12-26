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

## How many hard crashes the boat survives, see HullDamage.
@export var toughness := 4.0
## Where the smoke of a damaged engine comes from. Zero for a boat without one.
@export var exhaust := Vector3.ZERO

@export_group("Cargo")
## Fish can be fried on board. The cutter can get a stove later (Voyage.stoves), the skiff has no room for one.
@export var has_stove := false
## Half the width and the depth of the hold on its page in the journal, in pixels. See CargoHold.
@export var hold_size := Vector2(215, 202)
## How high a wall stands in the middle of the hold. 0 for none.
@export var hold_wall := 0.0
@export var hold_color := Color(0.66, 0.2, 0.13)
## An open boat has no hatch: its hold cannot be shut.
@export var is_open := false
## Where the crates stand at a jetty, for carrying things ashore: x, height, z and turn.
@export var crate_place := Vector4(-0.6, 0.5, 1.6, 0)
## What the catch is seen in on deck, only for show: where it stands (x, height, z and turn), and how large it is.
@export var storage := DeckStorage.Kind.BOX
@export var storage_place := Vector4(0.6, 0.5, 1.7, 1.571)
@export var storage_size := Vector3(0.9, 0.3, 0.42)
## A second, longer one for big fish, and for whatever the first has no room for. No size means that there is none.
@export var big_storage := DeckStorage.Kind.BOX
@export var big_storage_place := Vector4.ZERO
@export var big_storage_size := Vector3.ZERO
## Where the gangplank comes on board at a jetty: how far astern.
@export var boarding := 1.2
## Benches across the boat that the player walks over as if there were steps: z of the middle, height, half the
## width and half the depth of each.
@export var benches: Array[Vector4] = []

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


## Roughly how many cod can lie in the hold, to compare boats.
func room_for_cod() -> int:
	return floori(hold_size.x * hold_size.y * 1.6 / 9200.0)


## From the middle of the boat to the jetty's edge, so that there is room for a gangplank which is not too steep.
func jetty_distance() -> float:
	return maxf(1.6, hull_size.x * 0.5 + 0.7)
