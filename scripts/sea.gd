class_name Sea
extends MeshInstance3D
## Drives the water shader and answers "how high is the sea here?" for anything that floats.

const WAVE_COUNT := 4
const GRAVITY := 9.8
## Distance between mesh vertices; the mesh moves in whole steps so waves don't swim.
const GRID_STEP := 2.5

## Each wave is (direction x, direction z, wavelength in m, amplitude in m).
@export var waves: Array[Vector4] = [
	Vector4(1.0, 0.3, 34.0, 0.32),
	Vector4(0.5, 1.0, 21.0, 0.18),
	Vector4(-0.6, 0.8, 14.0, 0.09),
	Vector4(0.9, -0.7, 10.0, 0.05),
]

var _time := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	add_to_group("sea")
	assert(waves.size() == WAVE_COUNT, "The water shader expects exactly %d waves." % WAVE_COUNT)
	for i in waves.size():
		var direction := Vector2(waves[i].x, waves[i].y).normalized()
		waves[i] = Vector4(direction.x, direction.y, waves[i].z, waves[i].w)
	_material = mesh.surface_get_material(0)
	_material.set_shader_parameter("waves", PackedVector4Array(waves))


func _physics_process(delta: float) -> void:
	_time += delta


func _process(_delta: float) -> void:
	# Draw the moment that physics interpolation is showing, so floating things match the water.
	var behind := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	_material.set_shader_parameter("wave_time", _time - behind)

	# Keep the sea centred on the camera so it never ends.
	var camera := get_viewport().get_camera_3d()
	if camera:
		var center := camera.global_position.snappedf(GRID_STEP)
		global_position = Vector3(center.x, global_position.y, center.z)


## World-space height of the surface at a point (only x and z are used).
func get_height(point: Vector3) -> float:
	var height := global_position.y
	for wave in waves:
		var k := TAU / wave.z
		height += wave.w * sin((wave.x * point.x + wave.y * point.z) * k - sqrt(GRAVITY * k) * _time)
	return height
