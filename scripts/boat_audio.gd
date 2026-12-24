extends Node
## Engine and hull sounds that follow the boat's speed. Silent when the boat is at rest.

@export_range(0.0, 1.0) var engine_volume := 0.2
@export_range(0.0, 1.0) var water_volume := 0.22
## Engine pitch at a standstill and at full speed.
@export var idle_pitch := 0.75
@export var full_pitch := 1.25
## How quickly the sounds react to speed.
@export var response := 3.0

@onready var _boat: Boat = get_parent()
@onready var _engine: AudioStreamPlayer = $Engine
@onready var _water: AudioStreamPlayer = $HullWater


func _ready() -> void:
	SoundGroups.assign(_engine, SoundGroups.BOAT)
	SoundGroups.assign(_water, SoundGroups.BOAT)
	_engine.volume_linear = 0.0
	_water.volume_linear = 0.0


func _process(delta: float) -> void:
	var throttle := absf(Input.get_axis("move_back", "move_forward"))
	var pace := clampf(absf(_boat.speed) / _boat.max_speed, 0.0, 1.0)
	# Running under throttle, and winding down while the boat glides to a stop.
	var effort := maxf(throttle * 0.6, smoothstep(0.0, 0.3, pace) * 0.5) + pace * 0.4
	var weight := 1.0 - exp(-response * delta)
	_set_level(_engine, effort * engine_volume, weight)
	_set_level(_water, pace * pace * water_volume, weight)
	var pitch := lerpf(idle_pitch, full_pitch, pace) + throttle * 0.06
	_engine.pitch_scale = lerpf(_engine.pitch_scale, pitch, weight)
	_water.pitch_scale = lerpf(0.85, 1.1, pace)


## Glides to a volume, and stops the player completely once it can't be heard.
func _set_level(player: AudioStreamPlayer, target: float, weight: float) -> void:
	player.volume_linear = lerpf(player.volume_linear, target, weight)
	if player.volume_linear > 0.002:
		if not player.playing:
			player.play()
	elif player.playing and target < 0.001:
		player.stop()
