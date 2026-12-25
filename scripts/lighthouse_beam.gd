class_name LighthouseBeam
extends Node3D
## The slowly turning beam of a lighthouse. Lit at night, and faintly in dark weather.

const SHADER := preload("res://shaders/light_beam.gdshader")
const COLOR := Color(1.0, 0.86, 0.62)
## Seconds for one turn. Slow, so that it is calm to look at.
const TURN_TIME := 24.0
## How far the beam dips towards the sea, in radians.
const DIP := 0.05
const BRIGHTNESS := 0.1
## What is left of it when it points straight at the player, who would be dazzled otherwise.
const FACING_SHARE := 0.35
## From this far away it can't be seen any more, at sea size.
const SIGHT := 450.0
const SIDES := 24

## Shared, so that it goes on turning from the same direction when the level changes.
static var _angle := 0.0
static var _last_frame := -1

var _length: float
var _amount := 0.0
var _paint := ShaderMaterial.new()
var _spot := SpotLight3D.new()


func _init(length: float, lamp_radius: float) -> void:
	_length = length
	_paint.shader = SHADER
	# After the water, which would paint over it.
	_paint.render_priority = 2
	_paint.set_shader_parameter("color", COLOR)
	var cone := MeshInstance3D.new()
	cone.mesh = _make_cone(lamp_radius, length * 0.05)
	cone.material_override = _paint
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)
	# What the beam passes over lights up a little.
	_spot.spot_range = length
	_spot.spot_angle = 4.0
	_spot.spot_attenuation = 0.5
	_spot.light_color = COLOR
	_spot.light_specular = 0.0
	add_child(_spot)
	add_to_group("lamps")
	hide()


## SkyWeather tells every lamp how dark it is, from 0 to 1.
func adjust(_strength: float, dark: float) -> void:
	_amount = maxf(dark, 0.6 * maxf(smoothstep(0.5, 0.9, Climate.gloom), Climate.haze))
	visible = _amount > 0.01


func _process(delta: float) -> void:
	if _last_frame != Engine.get_process_frames():
		_last_frame = Engine.get_process_frames()
		_angle = fposmod(_angle - TAU * delta / TURN_TIME, TAU)
	rotation = Vector3(-DIP, _angle, 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null or not visible:
		return
	var size := global_basis.get_scale().x
	var away := camera.global_position.distance_to(global_position) / size
	var seen := _amount * (1.0 - smoothstep(SIGHT * 0.5, SIGHT, away))
	var facing := (-global_basis.z).normalized().dot(global_position.direction_to(camera.global_position))
	var calm := lerpf(1.0, FACING_SHARE, smoothstep(0.75, 1.0, facing))
	_paint.set_shader_parameter("strength", BRIGHTNESS * seen * calm)
	_spot.light_energy = 1.2 * seen


func _make_cone(from: float, to: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := Vector2.from_angle(TAU * i / SIDES)
		var b := Vector2.from_angle(TAU * (i + 1) / SIDES)
		for corner: Array in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
			var side: Vector2 = corner[0]
			var along: float = corner[1]
			var radius := lerpf(from, to, along)
			tool.set_normal(Vector3(side.x, side.y, 0.0))
			tool.set_uv(Vector2(0.0, along))
			tool.add_vertex(Vector3(side.x * radius, side.y * radius, -along * _length))
	return tool.commit()
