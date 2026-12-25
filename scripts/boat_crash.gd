extends Node
## What is seen and heard when the boat hits something: a thud, spray and splinters.

const CRASH := preload("res://assets/audio/crash.ogg")
const BUMP := preload("res://assets/audio/bump.ogg")

## Loudness of the hardest crash.
@export_range(0.0, 1.0) var crash_volume := 0.3

var _sound := AudioStreamPlayer.new()
var _spray: CPUParticles3D
var _splinters: CPUParticles3D


func _ready() -> void:
	SoundGroups.assign(_sound, SoundGroups.BOAT)
	add_child(_sound)
	_spray = _make_burst(Color(0.78, 0.86, 0.84), 0.07, 18)
	_splinters = _make_burst(Color(0.5, 0.33, 0.2), 0.05, 9)
	(get_parent() as Boat).crashed.connect(_on_crashed)


func _on_crashed(strength: float, point: Vector3, _blow: Vector3, is_solid: bool) -> void:
	_sound.stream = CRASH if is_solid and strength > 0.3 else BUMP
	_sound.volume_linear = crash_volume * lerpf(0.25, 1.0, strength) * (1.0 if is_solid else 0.6)
	_sound.pitch_scale = randf_range(0.92, 1.1)
	_sound.play()
	_burst(_spray, point, strength)
	if is_solid and strength > 0.35:
		_burst(_splinters, point + Vector3.UP * 0.4, strength)


func _burst(particles: CPUParticles3D, point: Vector3, strength: float) -> void:
	particles.global_position = Vector3(point.x, point.y + 0.25, point.z)
	particles.initial_velocity_min = lerpf(1.0, 2.5, strength)
	particles.initial_velocity_max = lerpf(1.8, 5.0, strength)
	particles.restart()


func _make_burst(color: Color, size: float, amount: int) -> CPUParticles3D:
	var bit := BoxMesh.new()
	bit.size = Vector3(size, size, size * 2.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	bit.material = material
	var burst := CPUParticles3D.new()
	burst.mesh = bit
	burst.top_level = true
	burst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = amount
	burst.lifetime = 0.8
	burst.direction = Vector3.UP
	burst.spread = 55.0
	burst.angle_max = 180.0
	add_child(burst)
	return burst
