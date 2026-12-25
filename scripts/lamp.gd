class_name Lamp
extends OmniLight3D
## A lamp that shines stronger in the dark. SkyWeather tells it how dark it is.

const DAY_SHARE := 0.6
## Things on this render layer do not block lamplight: hulls, which have a stand-in for that
## (see Boat), and the sea, which would only shade itself.
const NO_SHADOW_LAYER := 1 << 9

## Some lamps are only lit at night.
@export var only_at_night := false
## How many times further it reaches at night.
@export var night_reach := 1.0
## Whether things throw shadows in its light. Only at night, when it can be seen.
@export var casts_shadows := false

@onready var _full_energy := light_energy
@onready var _full_range := omni_range


func _ready() -> void:
	add_to_group("lamps")
	shadow_caster_mask &= ~NO_SHADOW_LAYER


## Changes how far it reaches at night. By day it only lights what is close.
func set_reach(night_range: float, energy: float) -> void:
	_full_range = night_range * DAY_SHARE
	night_reach = 1.0 / DAY_SHARE
	_full_energy = energy


## "strength" is 1 in the golden hour. "dark" goes from 0 by day to 1 at night.
func adjust(strength: float, dark: float) -> void:
	light_energy = _full_energy * (dark if only_at_night else strength)
	omni_range = _full_range * lerpf(1.0, night_reach, dark)
	shadow_enabled = casts_shadows and dark > 0.0
	visible = light_energy > 0.02
