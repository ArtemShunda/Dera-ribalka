class_name LighthouseBeam
extends Node3D
## The slowly turning beam of a lighthouse. Lit at night, and faintly in dark weather.
## Mountains stop it: the light by its shadows, and the lit air by a picture of how far it gets.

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
## The picture of how far the beam gets: directions all around, and slopes from the lowest to the highest.
const DIRECTIONS := 720
const SLOPES := 24
const SLOPE_RANGE := Vector2(-0.125, 0.025)
## Metres between two looks at the ground.
const STRIDE := 1.5
## The light begins outside of the railing around the lamp, or that would shade it. In lamp radii.
const PAST_RAILING := 3.9

## Shared, so that it goes on turning from the same direction when the level changes.
static var _angle := 0.0
static var _last_frame := -1

var _length: float
var _amount := 0.0
var _paint := ShaderMaterial.new()
var _spot := SpotLight3D.new()


## "lamp" is where it stands on the ground of "terrain".
func _init(length: float, lamp_radius: float, lamp: Vector3, terrain: IslandTerrain) -> void:
	_length = length
	_paint.shader = SHADER
	# After the water, which would paint over it.
	_paint.render_priority = 2
	_paint.set_shader_parameter("color", COLOR)
	_paint.set_shader_parameter("free_way", ImageTexture.create_from_image(_look_around(lamp, terrain)))
	_paint.set_shader_parameter("slope_range", SLOPE_RANGE)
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
	_spot.shadow_enabled = true
	_spot.position.z = -lamp_radius * PAST_RAILING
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
	_paint.set_shader_parameter("turn", basis)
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


## How far one sees from the lamp until the ground is in the way, for every direction and slope.
func _look_around(lamp: Vector3, terrain: IslandTerrain) -> Image:
	var free := PackedFloat32Array()
	free.resize(DIRECTIONS * SLOPES)
	free.fill(_length * 2.0)
	for i in DIRECTIONS:
		var way := Vector2.from_angle(TAU * (i + 0.5) / DIRECTIONS)
		# Whatever hides one slope also hides all below it.
		var hidden := 0
		var distance := STRIDE * 2.0
		while distance < _length and hidden < SLOPES:
			var ground := terrain.rough_height(lamp.x + way.x * distance, lamp.z + way.y * distance)
			if ground == -INF:
				break
			var slope := (ground - lamp.y) / distance
			while hidden < SLOPES and lerpf(SLOPE_RANGE.x, SLOPE_RANGE.y, (hidden + 0.5) / SLOPES) < slope:
				free[hidden * DIRECTIONS + i] = distance
				hidden += 1
			distance += STRIDE
	return Image.create_from_data(DIRECTIONS, SLOPES, false, Image.FORMAT_RF, free.to_byte_array())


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
