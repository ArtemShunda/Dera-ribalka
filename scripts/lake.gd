class_name Lake
extends Node3D
## The still water of an Island's lake, and the fish in it. It is drawn like the sea, but has a
## material of its own: greener, without waves and foam, and less clear.

const SIDES := 72
const COLOR := Color(0.1, 0.33, 0.33)
## How many metres deep one can see, at sea size.
const CLARITY := 6.5
## The bed drops into the shade below this. It only sets the colour.
const CHARTED_DEPTH := 20.0

var _material: ShaderMaterial
var _sea: Sea
var _fish: FishSchools
var _island: Island
var _across := 1.0
var _size := 1.0
var _water := MeshInstance3D.new()


## "across" and "up" stretch the island, and "size" is how much larger than at sea the fish are.
func _init(island: Island, across: float, up: float, size: float) -> void:
	_island = island
	_across = across
	_size = size
	position = island.lake_place() * Vector3(across, up, across)
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in SIDES:
		var angle := TAU * i / SIDES
		var out := Vector2.from_angle(angle) * (island.lake_shore(angle) + 0.7) * across
		rim.append(Vector3(out.x, 0, out.y))
	for i in SIDES:
		corners.append_array([Vector3.ZERO, rim[i], rim[(i + 1) % SIDES]])
		normals.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_water.mesh = mesh
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.layers = Lamp.NO_SHADOW_LAYER
	add_child(_water)


func _ready() -> void:
	_sea = get_tree().get_first_node_in_group("sea") as Sea
	if _sea == null:
		return
	add_to_group("lakes")
	_material = _sea.mesh.surface_get_material(0).duplicate()
	var depth := Image.create_empty(1, 1, false, Image.FORMAT_RF)
	depth.fill(Color(CHARTED_DEPTH, 0, 0))
	var still := PackedVector4Array()
	still.resize(Sea.WAVE_COUNT)
	for values: Array in [["depth_map", ImageTexture.create_from_image(depth)], ["waves", still], ["storm_waves", still], ["chop", 0.0],
			["haven_count", 0], ["floating_count", 0], ["swell", 0.0], ["coast_color", COLOR], ["foam_patches", 0.0], ["distance_tones", 0.0], ["shallows", 0.0], ["foam_width", 0.0],
			["dash_amount", 0.045], ["glint_amount", 0.2], ["clarity", CLARITY * _size]]:
		_material.set_shader_parameter(values[0], values[1])
	Climate.follow_daylight(_material)
	_water.material_override = _material
	_add_fish()


func _process(_delta: float) -> void:
	if _sea:
		_material.set_shader_parameter("wave_time", _sea.get_drawn_time())


func show_weather(rain: float, light: Color, shadows: float) -> void:
	_material.set_shader_parameter("rain", rain)
	_material.set_shader_parameter("glint_color", light)
	_material.set_shader_parameter("shadows", shadows)


func _add_fish() -> void:
	_fish = FishSchools.new(_sea, _size)
	add_child(_fish)
	var nearest := INF
	for i in SIDES:
		nearest = minf(nearest, _island.lake_shore(TAU * i / SIDES))
	# Lakes are wider ashore, but fish and their depth grow less.
	var room := nearest * _across / _size
	# Some gather around the end of the pier, where they can be watched.
	var middle := _island.lake_place()
	var landing := _island.lake_landing()
	var ahead := (middle - landing) * Vector3(1, 0, 1)
	var pier_end := (landing - middle) * Vector3(1, 0, 1) + ahead.normalized() * (Island.LAKE_PIER + 1.2)
	# Kind, how many, the radius of their round as a share of the lake, half the size of the school, and whether they are at the pier.
	for swarm: Array in [[3, 46, 0.46, Vector3(1.9, 0.8, 0.22), false], [3, 26, 0.3, Vector3(1.2, 0.6, 0.2), false], [4, 9, 0.4, Vector3(1.7, 0.9, 0.2), false],
			[4, 6, 0.14, Vector3(1.0, 0.4, 0.12), true], [3, 22, 0.17, Vector3(0.9, 0.5, 0.16), true], [5, 4, 0.24, Vector3(2.2, 1.0, 0.15), false]]:
		var school := SeaChart.School.new()
		school.kind = swarm[0]
		school.count = swarm[1]
		school.radius = room * swarm[2]
		school.luck = _island.shape_seed * 10 + swarm[1]
		school.bends = Vector2(swarm[1], swarm[1] * 0.7)
		_fish.add_to_lake(school, swarm[3], pier_end * _across if swarm[4] else Vector3.ZERO)
