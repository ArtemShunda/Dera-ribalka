class_name SkyWeather
extends Node3D
## Shows the time of day and the weather from Climate: sun and moon, sky colours, haze, lamps,
## waves, rain and lightning.

const RAIN_SOUND := preload("res://assets/audio/rain.ogg")
## Out at sea the rain is a heavy downpour, with nothing cosy about it.
const SEA_RAIN_SOUND := preload("res://assets/audio/rain_sea.ogg")
## Each recording, the second at which it cracks, and how much louder it has to be to match the others.
const THUNDER: Array = [
	[preload("res://assets/audio/thunder_1.ogg"), 0.28, 1.0],
	[preload("res://assets/audio/thunder_2.ogg"), 2.28, 2.0],
]
const DROPS := 1100

## Minutes of play in a day and a night.
@export var day_minutes := 16.0
@export var is_frozen := false
@export_group("Try out")
## For looking at a certain time or weather. They only count when the game starts.
@export_range(0.0, 24.0) var start_hour := Climate.START_HOUR
@export_enum("Changing:-1", "Clear:0", "Cloudy:1", "Mist:2", "Rain:3", "Storm:4") var fixed_weather := -1
@export_group("Mood")
## How strong the colours of the whole picture are, how bright it is, and how far light and dark are
## apart. 1 leaves everything as painted. The night is dark enough and stays as it is.
@export_range(0.0, 1.5) var color_strength := 0.62
## The same around sunrise and sunset in fair weather, which keep their warm glow.
@export_range(0.0, 1.5) var warm_color_strength := 0.88
@export_range(0.5, 1.2) var brightness := 0.76
@export_range(0.5, 1.2) var warm_brightness := 0.85
@export_range(0.8, 1.3) var contrast := 1.12
@export_group("Sound")
@export_range(0.0, 1.0) var rain_volume := 0.12
@export_range(0.0, 1.0) var sea_rain_volume := 0.16
@export_range(0.0, 1.0) var thunder_volume := 0.75
## Seconds between a bolt and its thunder.
@export_range(0.0, 5.0) var thunder_delay := 1.0

## The colours of the day. "light" is the sun or moon, "tint" is how bright the water is, and
## "lamps" is how strongly lamps shine. "murk" is how thick the dark fog of the night is,
## and "warmth" is how much of its colour the picture keeps (see "Mood").
const NIGHT := {
	top = Color(0.012, 0.024, 0.05), middle = Color(0.01, 0.02, 0.036), horizon = Color(0.007, 0.013, 0.021), below = Color(0.004, 0.008, 0.013),
	light = Color(0.62, 0.74, 1.0), energy = 0.16, tint = Color(0.05, 0.072, 0.105), glow_color = Color(0.4, 0.52, 0.7), glow = 0.16,
	cloud_light = Color(0.07, 0.1, 0.15), cloud_body = Color(0.036, 0.055, 0.09), cloud_shade = Color(0.024, 0.04, 0.066), stars = 1.0, lamps = 1.5,
	murk = 1.0,
	warmth = 0.0,
}
## The same on an island, where one has to find the way: a brighter moon, and a dark haze that begins
## further away. The water is nearly as dark as at sea, and what lies out there is lost in the haze.
## Everything that is not here stays as it is at sea.
const NIGHT_ASHORE := {
	top = Color(0.02, 0.04, 0.085), middle = Color(0.026, 0.05, 0.092), horizon = Color(0.02, 0.037, 0.063), below = Color(0.012, 0.022, 0.036),
	energy = 0.46, tint = Color(0.062, 0.088, 0.125), glow = 0.2,
	cloud_light = Color(0.115, 0.16, 0.23), cloud_body = Color(0.066, 0.097, 0.15), cloud_shade = Color(0.045, 0.07, 0.113),
}
## Where that haze begins and where it hides everything, in metres.
const NIGHT_VIEW_ASHORE := Vector2(12.0, 150.0)
## Light from all around on an island at night, so that shadows are never black. It has to be stronger in a
## storm, which hides the moon: x is for a clear sky, y for a storm.
const NIGHT_AMBIENT_ASHORE := Color(0.42, 0.54, 0.78)
const NIGHT_AMBIENT_STRENGTH := Vector2(0.17, 0.29)
const TWILIGHT := {
	top = Color(0.13, 0.19, 0.33), middle = Color(0.38, 0.35, 0.45), horizon = Color(0.82, 0.5, 0.43), below = Color(0.07, 0.1, 0.15),
	light = Color(1.0, 0.66, 0.5), energy = 0.9, tint = Color(0.66, 0.64, 0.74), glow_color = Color(1.0, 0.45, 0.3), glow = 0.6,
	cloud_light = Color(0.9, 0.58, 0.5), cloud_body = Color(0.55, 0.42, 0.48), cloud_shade = Color(0.38, 0.32, 0.42), stars = 0.25, lamps = 1.2,
	murk = 0.25,
	warmth = 1.0,
}
const GOLDEN := {
	top = Color(0.16, 0.29, 0.4), middle = Color(0.5, 0.52, 0.53), horizon = Color(0.9, 0.68, 0.49), below = Color(0.1, 0.17, 0.2),
	light = Color(1.0, 0.83, 0.65), energy = 1.3, tint = Color(1.0, 1.0, 1.0), glow_color = Color(1.0, 0.58, 0.28), glow = 0.7,
	cloud_light = Color(1.0, 0.86, 0.68), cloud_body = Color(0.86, 0.68, 0.58), cloud_shade = Color(0.68, 0.55, 0.55), stars = 0.0, lamps = 1.0,
	murk = 0.0,
	warmth = 1.0,
}
const DAY := {
	top = Color(0.14, 0.34, 0.48), middle = Color(0.33, 0.51, 0.6), horizon = Color(0.65, 0.73, 0.74), below = Color(0.12, 0.21, 0.25),
	light = Color(1.0, 0.95, 0.85), energy = 1.35, tint = Color(1.08, 1.07, 1.04), glow_color = Color(1.0, 0.86, 0.6), glow = 0.4,
	cloud_light = Color(0.86, 0.83, 0.77), cloud_body = Color(0.72, 0.71, 0.68), cloud_shade = Color(0.6, 0.61, 0.61), stars = 0.0, lamps = 0.5,
	murk = 0.0,
	warmth = 0.0,
}
const HOURS: Array = [[0.0, NIGHT], [4.5, NIGHT], [5.8, TWILIGHT], [7.0, GOLDEN], [8.3, DAY], [17.7, DAY],
		[18.9, GOLDEN], [20.2, TWILIGHT], [21.5, NIGHT], [24.0, NIGHT]]

## How much of the day's view lamps shine through at night. For all else see Boat.night_view().
const NIGHT_LAMP_VIEW := 0.75
const NIGHT_HAZE_CURVE := 0.8
## The camera's usual distance to the boat.
const CAMERA_DISTANCE := 12.0

static var _has_started := false

var _sky: ShaderMaterial
## The haze as the level set it up, before weather.
var _known_environment: Environment
var _haze_begin := 0.0
var _haze_end := 0.0
var _haze_curve := 1.0
## Everything that glows: windows, lanterns and lamps.
var _glow: ShaderMaterial = LowPoly.GLOW
var _flash := 0.0
var _next_flash := 6.0
var _rain := GPUParticles3D.new()
var _rain_sound := AudioStreamPlayer.new()
var _thunder := AudioStreamPlayer.new()
var _bolt := MeshInstance3D.new()

@onready var _world: WorldEnvironment = $"../WorldEnvironment"
@onready var _sun: DirectionalLight3D = $"../Sun"
@onready var _water: Sea = $"../Water"


func _ready() -> void:
	add_to_group("sky_weather")
	Climate.day_minutes = day_minutes
	if not _has_started:
		_has_started = true
		Climate.hour = start_hour
		Climate.fix_weather(fixed_weather)
	# The scene's own copy stays as it is, for the next time the level loads.
	_world.environment = _world.environment.duplicate()
	_sky = _world.environment.sky.sky_material
	Climate.follow_daylight(_water.mesh.surface_get_material(0))
	_make_rain()
	SoundGroups.assign(_rain_sound, SoundGroups.WEATHER)
	SoundGroups.assign(_thunder, SoundGroups.WEATHER)
	_rain_sound.stream = RAIN_SOUND if _water.is_ashore else SEA_RAIN_SOUND
	(_rain_sound.stream as AudioStreamOggVorbis).loop = true
	_rain_sound.volume_linear = 0.0
	add_child(_rain_sound)
	add_child(_thunder)
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.top_level = true
	_bolt.hide()
	add_child(_bolt)
	refresh()


func _process(delta: float) -> void:
	if not is_frozen:
		Climate.advance(delta, delta * 24.0 / (day_minutes * 60.0))
	_strike(delta)
	refresh()
	_show_rain(delta)


## The colours at an hour: a blend of the two nearest in HOURS.
static func colors_at(hour: float) -> Dictionary:
	for i in HOURS.size() - 1:
		if hour > HOURS[i + 1][0]:
			continue
		var weight := smoothstep(float(HOURS[i][0]), float(HOURS[i + 1][0]), hour)
		var mixed := {}
		for key: String in NIGHT:
			mixed[key] = lerp(HOURS[i][1][key], HOURS[i + 1][1][key], weight)
		return mixed
	return NIGHT


## Shows the time and the weather as they are now.
func refresh() -> void:
	var colors := colors_at(Climate.hour)
	# How much it is night, whatever it looks like.
	var night_share: float = colors.murk
	if _water.is_ashore:
		for key: String in NIGHT_ASHORE:
			colors[key] = lerp(colors[key], NIGHT_ASHORE[key], night_share)
	var gloom := Climate.gloom
	var tint: Color = colors.tint * lerpf(1.0, 0.52, gloom) + Color.WHITE * _flash * 0.25
	var to_light := Climate.light_direction()

	# Sun and moon swap places while neither gives any light or shadow.
	var strength := smoothstep(0.0, 0.12, to_light.y)
	_sun.global_basis = Basis.looking_at(-to_light)
	_sun.light_color = colors.light
	_sun.light_energy = colors.energy * strength * lerpf(1.0, 0.12, gloom) + _flash * 0.6
	_sun.shadow_opacity = lerpf(1.0, 0.35, gloom)

	# Storm clouds have no colour of their own, so they darken with the hour.
	var storm: Color = Color(0.21, 0.255, 0.29) * colors.tint + Color(0.5, 0.55, 0.62) * _flash * 0.5
	for key: String in ["top", "middle", "horizon", "below"]:
		_sky.set_shader_parameter(key + "_color", colors[key])
	for key: String in ["cloud_light", "cloud_body", "cloud_shade", "glow_color"]:
		_sky.set_shader_parameter(key, colors[key])
	_sky.set_shader_parameter("glow_strength", colors.glow * smoothstep(-0.02, 0.1, to_light.y))
	_sky.set_shader_parameter("star_amount", colors.stars)
	_sky.set_shader_parameter("moon", 0.0 if Climate.is_day() else 1.0)
	_sky.set_shader_parameter("cloud_cover", Climate.cover)
	_sky.set_shader_parameter("gloom", gloom)
	_sky.set_shader_parameter("murk", colors.murk)
	_sky.set_shader_parameter("storm_sky", storm)
	_sky.set_shader_parameter("storm_cloud", Color(0.165, 0.195, 0.23) * colors.tint + Color(0.5, 0.55, 0.62) * _flash * 0.4)

	var world := _world.environment
	if world != _known_environment:
		_known_environment = world
		_haze_begin = world.fog_depth_begin
		_haze_end = world.fog_depth_end
		_haze_curve = world.fog_depth_curve
	world.fog_light_color = (colors.horizon * 0.977).lerp(storm * 1.05, gloom)
	# The sea must end in exactly the colour that the sky begins with, or one sees the edge of the water.
	_sky.set_shader_parameter("haze_color", world.fog_light_color)
	world.ambient_light_energy = lerpf(1.0, 0.75, gloom)
	if _water.is_ashore:
		# The strength only counts for the part that does not come from the sky.
		world.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		world.ambient_light_sky_contribution = 1.0 - night_share
		world.ambient_light_color = NIGHT_AMBIENT_ASHORE
		world.ambient_light_energy = lerpf(world.ambient_light_energy, lerpf(NIGHT_AMBIENT_STRENGTH.x, NIGHT_AMBIENT_STRENGTH.y, gloom), night_share)
	var warmth: float = colors.warmth * (1.0 - smoothstep(0.0, 0.5, gloom))
	world.adjustment_enabled = true
	world.adjustment_saturation = lerpf(lerpf(color_strength, warm_color_strength, warmth), 1.0, night_share)
	world.adjustment_brightness = lerpf(lerpf(brightness, warm_brightness, warmth), 1.0, night_share)
	world.adjustment_contrast = lerpf(contrast, 1.0, night_share)
	var night := _night_view()
	world.fog_depth_begin = lerpf(_haze_begin * lerpf(1.0, 0.2, Climate.haze), night.x, colors.murk)
	# By day things stay clear for longer and then fade quickly. The dark of the night closes in at once.
	world.fog_depth_curve = lerpf(_haze_curve, NIGHT_HAZE_CURVE, colors.murk)
	var view := _haze_end * lerpf(1.0, 0.33, Climate.haze)
	world.fog_depth_end = lerpf(view, night.y, colors.murk)
	_glow.set_shader_parameter("fog_color", world.fog_light_color)
	_glow.set_shader_parameter("fog_begin", world.fog_depth_begin)
	_glow.set_shader_parameter("fog_end", maxf(view * lerpf(1.0, NIGHT_LAMP_VIEW, colors.murk), world.fog_depth_end))
	_glow.set_shader_parameter("fog_curve", world.fog_depth_curve)

	_water.swell = Climate.swell
	_water.chop = Climate.chop
	# The sun and moon only glitter on the water while they show through the clouds.
	var glitter: Color = colors.light * (1.0 - smoothstep(0.25, 0.6, gloom))
	_water.show_weather(Climate.rain, glitter, strength * lerpf(1.0, 0.0, gloom))
	get_tree().call_group("lakes", "show_weather", Climate.rain, glitter, strength * lerpf(1.0, 0.0, gloom))
	Climate.apply_daylight(tint)
	_show_lamps(colors.lamps + gloom * 0.3)


## Where the night's darkness begins and where it is complete, in metres from the camera.
func _night_view() -> Vector2:
	if _water.is_ashore:
		return Vector2(NIGHT_VIEW_ASHORE.x, NIGHT_VIEW_ASHORE.y * lerpf(1.0, 0.75, Climate.haze))
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	var view := boat.night_view() if boat else Boat.NIGHT_VIEW.y
	# Bad weather takes some of it, but never leaves less than the weakest lamp shows.
	view = maxf(view * lerpf(1.0, 0.75, Climate.haze), Boat.NIGHT_VIEW.x)
	# At sea the camera hangs behind the boat, and the view counts from the boat.
	return Vector2(CAMERA_DISTANCE, CAMERA_DISTANCE + view)


func _show_lamps(strength: float) -> void:
	# As bright as an unlit colour of that much grey.
	_glow.set_shader_parameter("brightness", (Color.WHITE * lerpf(0.85, 1.05, clampf(strength - 0.5, 0.0, 1.0))).srgb_to_linear().r)
	var dark := smoothstep(1.0, 1.45, strength)
	get_tree().call_group("lamps", "adjust", strength, dark)


func _make_rain() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.014, 0.5, 0.014)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.72, 0.82, 0.86, 0.4)
	# Drops right in front of the eye would be as big as planks.
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 2.5
	paint.distance_fade_max_distance = 6.0
	Climate.follow_daylight(paint)
	streak.material = paint
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(17, 1.5, 17)
	fall.direction = Vector3(0.12, -1, 0.05)
	fall.spread = 1.5
	fall.gravity = Vector3.ZERO
	fall.initial_velocity_min = 15.0
	fall.initial_velocity_max = 19.0
	fall.particle_flag_align_y = true
	# Rain stops at the roofs of buildings that can be entered (see IslandScenery).
	fall.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_rain.process_material = fall
	_rain.draw_pass_1 = streak
	_rain.amount = DROPS
	_rain.lifetime = 1.1
	_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.top_level = true
	_rain.emitting = false
	add_child(_rain)


func _show_rain(delta: float) -> void:
	var rain := Climate.rain
	_rain.emitting = rain > 0.02
	_rain.amount_ratio = clampf(rain, 0.05, 1.0)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var ahead := -camera.global_basis.z * Vector3(1, 0, 1)
		_rain.global_position = camera.global_position + ahead.normalized() * 9.0 + Vector3.UP * 9.0
	var loudest := rain_volume if _water.is_ashore else sea_rain_volume
	_rain_sound.volume_linear = move_toward(_rain_sound.volume_linear, sqrt(rain) * loudest, delta * 0.1)
	if rain > 0.0 and not _rain_sound.playing:
		_rain_sound.play()
	elif rain <= 0.0 and _rain_sound.volume_linear <= 0.0:
		_rain_sound.stop()


## Now and then a storm throws a bolt out at sea, with thunder shortly after it. One soft flash, never a flicker.
func _strike(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 1.8)
	if _bolt.visible:
		_bolt.transparency = 1.0 - smoothstep(0.35, 0.8, _flash)
		_bolt.visible = _flash > 0.35
	if Climate.weather != Climate.Weather.STORM or Climate.gloom < 0.85:
		return
	_next_flash -= delta
	if _next_flash > 0.0:
		return
	_next_flash = randf_range(10.0, 24.0)
	strike()


func strike() -> void:
	_flash = 1.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distance := randf_range(230.0, 420.0)
	var way := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-1.6, 1.6))
	_bolt.mesh = _make_bolt(distance)
	_bolt.global_transform = Transform3D(Basis.looking_at(way), camera.global_position * Vector3(1, 0, 1) + way * distance)
	_bolt.transparency = 0.0
	_bolt.show()
	await get_tree().create_timer(thunder_delay, false).timeout
	if not is_inside_tree():
		# The player has gone into a house since.
		return
	var recording: Array = THUNDER.pick_random()
	_thunder.stream = recording[0]
	_thunder.pitch_scale = randf_range(0.88, 1.08)
	_thunder.volume_linear = thunder_volume * recording[2] * remap(distance, 230.0, 420.0, 1.0, 0.7)
	_thunder.play(recording[1])


## A flat jagged ribbon from the clouds to the sea, with one fork.
func _make_bolt(distance: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := distance * 0.42
	var spots := PackedVector2Array([Vector2(randf_range(-20, 20), height)])
	for i in 8:
		spots.append(Vector2(spots[i].x + randf_range(-1, 1) * height * 0.09, height * (1.0 - (i + 1) / 8.0)))
	_add_ribbon(tool, spots, distance * 0.0055)
	var fork := PackedVector2Array([spots[3]])
	var side := signf(randf() - 0.5)
	for i in 3:
		fork.append(fork[i] + Vector2(side * randf_range(0.04, 0.1), -randf_range(0.07, 0.12)) * height)
	_add_ribbon(tool, fork, distance * 0.003)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.disable_fog = true
	paint.albedo_color = Color(0.93, 0.95, 0.88)
	tool.set_material(paint)
	return tool.commit()


func _add_ribbon(tool: SurfaceTool, spots: PackedVector2Array, width: float) -> void:
	for i in spots.size() - 1:
		var from := width * (1.0 - 0.75 * i / spots.size())
		var to := width * (1.0 - 0.75 * (i + 1) / spots.size())
		var corners := [Vector3(spots[i].x - from, spots[i].y, 0), Vector3(spots[i].x + from, spots[i].y, 0),
				Vector3(spots[i + 1].x + to, spots[i + 1].y, 0), Vector3(spots[i + 1].x - to, spots[i + 1].y, 0)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(corners[corner])
