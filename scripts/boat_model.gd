class_name BoatModel
extends Resource
## One boat of the fleet: its looks, how it sails, and where things sit on it.

@export var title := "Boat"

@export_group("Stats")
## Metres per second at full throttle.
@export var max_speed := 9.0
@export var acceleration := 3.0
## Radians per second with the rudder hard over.
@export var turn_speed := 1.1
## How many crates fit on board. Nothing uses it until there is an inventory.
@export var hold := 16

@export_group("Shape")
@export var mesh: Mesh
## Size of the box that bumps into shores and jetties.
@export var hull_size := Vector3(2.2, 1.8, 5.4)
## Where that box's middle lies along the boat; the stern is at +Z.
@export var hull_middle := -0.2
@export var lamp := Vector3(0, 2.3, -1.4)
@export var rod := Vector3(0.95, 0.85, 0.95)
## Distance from the centre back to the stern, where the wake begins.
@export var stern := 2.4

@export_group("Oars")
## A boat with oars is rowed and has no engine sound.
@export var oar: Mesh
## The starboard oarlock.
@export var oarlock := Vector3(0.88, 0.72, 0)
