extends Node
## Engine sound that follows the boat's speed. Silent when the boat is at rest.

@export_range(0.0, 1.0) var engine_volume := 0.2
## Engine pitch at a standstill and at full speed.
@export var idle_pitch := 0.75
@export var full_pitch := 1.25
## How quickly the sound reacts to speed.
@export var response := 3.0

## A damaged engine misses a beat now and then: seconds until it does, and how long for.
var _until_cough := 4.0
var _cough := 0.0

@onready var _boat: Boat = get_parent()
@onready var _engine: AudioStreamPlayer = $Engine


func _ready() -> void:
	SoundGroups.assign(_engine, SoundGroups.BOAT)
	_engine.volume_linear = 0.0


func _process(delta: float) -> void:
	if _boat.model.oar:
		return
	var throttle := absf(Input.get_axis("move_back", "move_forward"))
	var pace := clampf(absf(_boat.speed) / _boat.model.max_speed, 0.0, 1.0)
	# Running under throttle, and winding down while the boat glides to a stop.
	var effort := maxf(throttle * 0.6, smoothstep(0.0, 0.3, pace) * 0.5) + pace * 0.4
	var weight := 1.0 - exp(-response * delta)
	effort *= 1.0 - _stutter(delta)
	if _boat.is_sinking():
		effort = 0.0
	_set_level(_engine, effort * engine_volume, weight)
	var pitch := lerpf(idle_pitch, full_pitch, pace) + throttle * 0.06
	_engine.pitch_scale = lerpf(_engine.pitch_scale, pitch * (0.8 if _cough > 0.0 else 1.0), weight if _cough <= 0.0 else 1.0 - exp(-14.0 * delta))


## How much of the engine's sound is gone for a moment.
func _stutter(delta: float) -> float:
	var share := _boat.damage.share()
	if share < HullTrouble.SMOKING:
		return 0.0
	_until_cough -= delta
	_cough -= delta
	if _until_cough <= 0.0:
		_cough = randf_range(0.18, 0.5)
		_until_cough = _cough + randf_range(1.0, 6.0) * lerpf(1.3, 0.5, share)
	return 0.75 if _cough > 0.0 else 0.0


## Glides to a volume, and stops the player completely once it can't be heard.
func _set_level(player: AudioStreamPlayer, target: float, weight: float) -> void:
	player.volume_linear = lerpf(player.volume_linear, target, weight)
	if player.volume_linear > 0.002:
		if not player.playing:
			player.play()
	elif player.playing and target < 0.001:
		player.stop()
