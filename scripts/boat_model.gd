class_name BoatModel
extends Resource
## One boat of the fleet: its looks, and where things sit on it.

@export var title := "Boat"
@export var mesh: Mesh
## Size of the box that bumps into shores and jetties.
@export var hull_size := Vector3(2.2, 1.8, 5.4)
## Where that box's middle lies along the boat; the stern is at +Z.
@export var hull_middle := -0.2
@export var lamp := Vector3(0, 2.3, -1.4)
@export var rod := Vector3(0.95, 0.85, 0.95)
## Distance from the centre back to the stern, where the wake begins.
@export var stern := 2.4
