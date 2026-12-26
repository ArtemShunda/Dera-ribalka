class_name Sea
extends MeshInstance3D
## Drives the water shader and answers "how high is the sea here?" and "how deep is it?".

enum DepthLevel { SHALLOWS, COAST, DEEP, ABYSS }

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
## The same for the waves that only a storm brings. They run across the others, so the sea has no rhythm.
@export var storm_waves: Array[Vector4] = [
	Vector4(0.8, -0.5, 47.0, 0.8),
	Vector4(-0.25, 1.0, 29.0, 0.55),
	Vector4(1.0, 0.75, 18.0, 0.27),
	Vector4(-1.0, 0.2, 12.5, 0.13),
]
## Seen from an island at walking size, where storm waves are larger, like everything else.
@export var is_ashore := false

@export_group("Depth")
## Depth in metres where the coast, the deep and the abyss begin.
@export var level_depths := Vector3(15.0, 40.0, 80.0)
@export var start_depth := 22.0
## Nothing is shallower than this, so the default sea is COAST water. The light SHALLOWS
## water is reserved for special places such as a future tropical area.
@export var min_depth := 18.0
@export var max_depth := 120.0
## Distance from the world's centre at which the abyss begins, on average.
@export var abyss_distance := 1300.0
## How uneven the seabed is: 0 gives perfect rings.
@export_range(0.0, 1.0) var unevenness := 0.55
@export var seabed_seed := 21
## Side of the mapped square in metres. Everything beyond it continues at the edge's depth.
@export var map_size := 2400.0

## Set this to continue the sea, without real waves, up to this distance from the camera.
@export var far_reach := 0.0

const MAP_PIXELS := 384

## As many as the water shader has room for.
const MAX_FLOATING := 16
const MAX_HAVENS := 8
## How many metres deep one can see into the water on a fair day.
const CLARITY := 15.0
## Metres in which storm waves grow to their full height outside a haven.
const HAVEN_FADE := 55.0
## The same on an island, where the storm has to be near enough to see from the jetty.
const HAVEN_FADE_ASHORE := 30.0
## Storm waves die down between these distances, before the detailed water ends.
const STORM_SIGHT := Vector2(280.0, 380.0)

## How high the waves are, compared to a fair day.
var swell := 1.0:
	set(value):
		swell = value
		_material.set_shader_parameter("swell", swell)

## How much of the storm waves there is, from 0 to 1.
var chop := 0.0:
	set(value):
		chop = value
		_material.set_shader_parameter("chop", chop)

## Where there are no storm waves: x, z and radius of the calm water around each island.
var _havens := PackedVector3Array()
var _haven_fade := HAVEN_FADE
## The visible ground, where there is any. SeaObstacles builds it.
var seabed: Seabed

var _floating: Array[Node] = []
var _depths := PackedFloat32Array()
var _depth_texture: ImageTexture
var _time := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	add_to_group("sea")
	layers = Lamp.NO_SHADOW_LAYER
	for set_of_waves: Array[Vector4] in [waves, storm_waves]:
		assert(set_of_waves.size() == WAVE_COUNT, "The water shader expects exactly %d waves." % WAVE_COUNT)
		for i in WAVE_COUNT:
			var wave := set_of_waves[i]
			var direction := Vector2(wave.x, wave.y).normalized()
			set_of_waves[i] = Vector4(direction.x, direction.y, wave.z, wave.w)
	if is_ashore:
		_haven_fade = HAVEN_FADE_ASHORE
		for i in WAVE_COUNT:
			storm_waves[i] *= Vector4(1.0, 1.0, Island.DOCK, Island.DOCK)
	_material = mesh.surface_get_material(0)
	_material.set_shader_parameter("waves", PackedVector4Array(waves))
	_material.set_shader_parameter("storm_waves", PackedVector4Array(storm_waves))
	_material.set_shader_parameter("haven_count", 0)
	_material.set_shader_parameter("shallows", 0.0)
	_material.set_shader_parameter("clarity", CLARITY * (Island.DOCK if is_ashore else 1.0))
	_material.set_shader_parameter("haven_fade", _haven_fade)
	_material.set_shader_parameter("storm_sight", STORM_SIGHT)
	_build_depth_map()
	if far_reach > 0.0:
		_add_far_sea()


func _physics_process(delta: float) -> void:
	_time += delta


func _process(_delta: float) -> void:
	_material.set_shader_parameter("wave_time", get_drawn_time())

	# Keep the sea centred on the camera so it never ends.
	var camera := get_viewport().get_camera_3d()
	if camera:
		var center := camera.global_position.snappedf(GRID_STEP)
		global_position = Vector3(center.x, global_position.y, center.z)
		_material.set_shader_parameter("sea_middle", Vector2(center.x, center.z))

	# Shores get a foam line, but the boat's hull should not.
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	if boat:
		_material.set_shader_parameter("boat_position", boat.get_global_transform_interpolated().origin)
		_material.set_shader_parameter("boat_size", boat.reach())
		var hatch := boat.cargo.hatch() if boat.cargo else null
		_material.set_shader_parameter("hatch_reach", Vector2(hatch.size.x, hatch.size.z) * 0.5 if hatch else Vector2.ZERO)
		if hatch:
			_material.set_shader_parameter("to_hatch", Projection((boat.cargo.get_global_transform_interpolated() * hatch.stand()).affine_inverse()))
	_show_floating_things()


## World-space height of the surface at a point (only x and z are used).
## Use this for gameplay in _physics_process.
func get_height(point: Vector3) -> float:
	return _height_at(point, _time)


## Same as get_height, but for the moment currently on screen. Use this for visuals in _process.
func get_drawn_height(point: Vector3) -> float:
	return _height_at(point, get_drawn_time())


## Whether something solid stands out of the water here: an island, a rock or a wreck.
func is_land(point: Vector3) -> bool:
	for island: SeaIsland in get_tree().get_nodes_in_group("islands"):
		if island.contains(point):
			return true
	for obstacles: SeaObstacles in get_tree().get_nodes_in_group("obstacles"):
		if obstacles.contains(point):
			return true
	return false


## Depth of the water in metres at a point (only x and z are used).
func get_depth(point: Vector3) -> float:
	var open_sea := _charted_depth(point)
	return minf(open_sea, seabed.depth_at(point)) if is_instance_valid(seabed) else open_sea


## The water is brighter where this ground is close to the surface.
func show_seabed(ground: Seabed) -> void:
	seabed = ground
	var picture := ground.depth_picture if is_instance_valid(ground) else null
	_material.set_shader_parameter("shallows", 1.0 if picture else 0.0)
	if picture:
		_material.set_shader_parameter("ground_map", ImageTexture.create_from_image(picture))
		_material.set_shader_parameter("ground_area", Vector4(ground.depth_area.position.x, ground.depth_area.position.y, ground.depth_area.size.x, ground.depth_area.size.y))


## What the depth map says, which only colours the open water.
func _charted_depth(point: Vector3) -> float:
	# Blend the four nearest map pixels, exactly like the water shader does.
	var x := clampf((point.x / map_size + 0.5) * MAP_PIXELS - 0.5, 0.0, MAP_PIXELS - 1.0)
	var y := clampf((point.z / map_size + 0.5) * MAP_PIXELS - 0.5, 0.0, MAP_PIXELS - 1.0)
	var x0 := mini(int(x), MAP_PIXELS - 2)
	var y0 := mini(int(y), MAP_PIXELS - 2)
	var i := y0 * MAP_PIXELS + x0
	var near_row := lerpf(_depths[i], _depths[i + 1], x - x0)
	var far_row := lerpf(_depths[i + MAP_PIXELS], _depths[i + MAP_PIXELS + 1], x - x0)
	return lerpf(near_row, far_row, y - y0)


## Rain draws rings on the water, and the sun or moon glitters in its own colour.
func show_weather(rain: float, light: Color, shadows: float) -> void:
	_material.set_shader_parameter("shadows", shadows)
	_material.set_shader_parameter("rain", rain)
	_material.set_shader_parameter("glint_color", light)


func get_depth_level(point: Vector3) -> DepthLevel:
	var depth := get_depth(point)
	if depth < level_depths.x:
		return DepthLevel.SHALLOWS
	if depth < level_depths.y:
		return DepthLevel.COAST
	if depth < level_depths.z:
		return DepthLevel.DEEP
	return DepthLevel.ABYSS


## The seabed slopes down away from the world's centre, with uneven banks and trenches.
func _build_depth_map() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seabed_seed
	noise.frequency = 0.006
	noise.fractal_octaves = 2
	_depths.resize(MAP_PIXELS * MAP_PIXELS)
	for y in MAP_PIXELS:
		for x in MAP_PIXELS:
			var spot := (Vector2(x + 0.5, y + 0.5) / MAP_PIXELS - Vector2(0.5, 0.5)) * map_size
			var slope := pow(spot.length() / abyss_distance, 2.0) * (level_depths.z - start_depth)
			var depth := (start_depth + slope) * (1.0 + noise.get_noise_2dv(spot) * unevenness)
			_depths[y * MAP_PIXELS + x] = clampf(depth, min_depth, max_depth)
	_depth_texture = ImageTexture.create_from_image(_depth_image())
	_material.set_shader_parameter("depth_map", _depth_texture)
	_material.set_shader_parameter("depth_map_size", map_size)
	_material.set_shader_parameter("level_depths", level_depths)


## Lifts the seabed to the starting depth around some spots: x, z and radius. It slopes back down
## over the outer half of the radius. The water never gets lighter than the default sea.
func raise_seabed(banks: PackedVector3Array) -> void:
	var pixel := map_size / MAP_PIXELS
	for bank in banks:
		var middle := Vector2(bank.x, bank.y) / pixel + Vector2.ONE * (MAP_PIXELS * 0.5 - 0.5)
		var reach := bank.z / pixel
		for y in range(maxi(floori(middle.y - reach), 0), mini(ceili(middle.y + reach) + 1, MAP_PIXELS)):
			for x in range(maxi(floori(middle.x - reach), 0), mini(ceili(middle.x + reach) + 1, MAP_PIXELS)):
				var i := y * MAP_PIXELS + x
				var rise := 1.0 - smoothstep(0.5, 1.0, Vector2(x, y).distance_to(middle) / reach)
				_depths[i] = lerpf(_depths[i], minf(_depths[i], start_depth), rise)
	_depth_texture.update(_depth_image())


## Keeps storm waves away from an island, or they would flood its jetty.
func add_haven(middle: Vector3, radius: float) -> void:
	if _havens.size() == MAX_HAVENS:
		push_warning("The water shader has no room for more than %d havens." % MAX_HAVENS)
		return
	_havens.append(Vector3(middle.x, middle.z, radius))
	var all := _havens.duplicate()
	all.resize(MAX_HAVENS)
	_material.set_shader_parameter("havens", all)
	_material.set_shader_parameter("haven_count", _havens.size())


## The starting depth everywhere.
func level_seabed() -> void:
	_depths.fill(start_depth)
	_depth_texture.update(_depth_image())


## Four strips around the sea, a little lower so that the waves cover the seam.
func _add_far_sea() -> void:
	var half := (mesh as PlaneMesh).size.x * 0.5 - 6.0
	var width := far_reach - half
	for i in 4:
		var plane := PlaneMesh.new()
		plane.size = Vector2(far_reach + half, width)
		plane.subdivide_width = 40
		plane.subdivide_depth = 24
		plane.material = _material
		var strip := MeshInstance3D.new()
		strip.mesh = plane
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Each one starts where the last one ends, like a pinwheel.
		strip.transform = Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO) \
				* Transform3D(Basis.IDENTITY, Vector3(width * 0.5, -0.4, half + width * 0.5))
		add_child(strip)


func _depth_image() -> Image:
	return Image.create_from_data(MAP_PIXELS, MAP_PIXELS, false, Image.FORMAT_RF, _depths.to_byte_array())


## The clock of the waves on screen. Physics interpolation shows the world slightly in the past; the water has to match it.
func get_drawn_time() -> float:
	return _time - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second


func _height_at(point: Vector3, time: float) -> float:
	var height := _sum_of(waves, point, time) * swell
	var roughness := chop * _openness(point) if chop > 0.0 else 0.0
	if roughness > 0.0:
		height += _sum_of(storm_waves, point, time) * roughness
	return global_position.y + height


func _sum_of(set_of_waves: Array[Vector4], point: Vector3, time: float) -> float:
	var height := 0.0
	for wave in set_of_waves:
		var k := TAU / wave.z
		height += wave.w * sin((wave.x * point.x + wave.y * point.z) * k - sqrt(GRAVITY * k) * time)
	return height


## 0 in the shelter of an island or out of sight, 1 out at sea. The water shader does the same.
func _openness(point: Vector3) -> float:
	var openness := 1.0 - smoothstep(STORM_SIGHT.x, STORM_SIGHT.y, Vector2(point.x - global_position.x, point.z - global_position.z).length())
	for haven in _havens:
		var away := Vector2(point.x - haven.x, point.z - haven.y).length() - haven.z
		openness = minf(openness, smoothstep(0.0, _haven_fade, away))
	return openness


## Tells the water where floating things are, because shore foam would outline them.
func _show_floating_things() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if Engine.get_process_frames() % 20 == 0:
		var eye := camera.global_position
		_floating = get_tree().get_nodes_in_group("floating")
		_floating.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
		_floating.resize(mini(_floating.size(), MAX_FLOATING))
	var spots := PackedVector3Array()
	for thing: FloatingThing in _floating:
		var spot := thing.get_global_transform_interpolated().origin
		spots.append(Vector3(spot.x, spot.z, thing.size))
	_material.set_shader_parameter("floating_count", spots.size())
	spots.resize(MAX_FLOATING)
	_material.set_shader_parameter("floating_things", spots)
