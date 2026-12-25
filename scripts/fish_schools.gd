class_name FishSchools
extends Node3D
## Schools of small fish that bring the sea to life. They are only scenery: nobody can catch them.
## SeaChart decides where each school swims its rounds, and fish.gdshader moves the fish.

const SHADER := preload("res://shaders/fish.gdshader")
## Water hides everything further away than this (at sea size), so it is not drawn.
const SIGHT := 200.0
## No fish swims closer than this to still water, or it would stick out between waves.
const TOP := 1.3
## Half the length, width and height of a school with 100 fish.
const SPREAD := Vector3(6.5, 2.6, 0.7)

## What each kind of fish looks like: length and height in metres, colours of back and belly,
## metres per second, and how deep it likes to swim.
const LOOKS: Array[Dictionary] = [
	# Herring
	{ "length": 0.6, "height": 0.19, "back": Color(0.5, 0.64, 0.68), "belly": Color(0.86, 0.9, 0.86), "speed": 1.7, "depth": 2.3 },
	# Mackerel
	{ "length": 0.8, "height": 0.22, "back": Color(0.1, 0.17, 0.22), "belly": Color(0.7, 0.76, 0.72), "speed": 2.1, "depth": 2.6 },
	# Larger loners
	{ "length": 1.25, "height": 0.4, "back": Color(0.46, 0.34, 0.25), "belly": Color(0.75, 0.6, 0.44), "speed": 1.0, "depth": 3.8 },
]

var _size := 1.0
var _sea: Sea
var _material := ShaderMaterial.new()
var _meshes: Array[ArrayMesh] = []


func _init(sea: Sea, size: float) -> void:
	_sea = sea
	_size = size
	_material.shader = SHADER
	_material.set_shader_parameter("size", size)
	for look in LOOKS:
		_meshes.append(_fish(look))


## Where a school is after some part of its round, measured from the middle of the round.
static func way_at(school: SeaChart.School, turn: float) -> Vector2:
	return school.radius * Vector2(cos(turn) + 0.18 * cos(2.0 * turn + school.bends.x),
			0.75 * sin(turn) + 0.1 * sin(3.0 * turn + school.bends.y))


## Adds a school around a point. "is_land" tells whether a point (x, z) is ashore.
## False if there is not enough water.
func add_school(school: SeaChart.School, middle: Vector3, is_land: Callable) -> bool:
	var look := LOOKS[school.kind]
	var bulk := pow(school.count / 100.0, 1.0 / 3.0)
	var half := SPREAD * bulk
	var ground := INF
	for i in 24:
		var out := way_at(school, TAU * i / 24.0)
		for side: Vector2 in [Vector2.ZERO, out.normalized() * half.y, -out.normalized() * half.y]:
			var spot := middle + Vector3(out.x + side.x, 0, out.y + side.y) * _size
			if is_land.call(Vector2(spot.x, spot.z)):
				return false
			ground = minf(ground, _sea.get_depth(spot) / _size)
	# Half a metre of water stays free under them. In shallow water they swim in a flatter school.
	var free := ground - 0.5 - TOP
	if free < 0.5:
		return false
	half.z = minf(half.z, free * 0.5)
	var lowest := ground - 0.5 - half.z
	var highest := TOP + half.z
	var depth := clampf(look.depth, highest, lowest)

	var rng := RandomNumberGenerator.new()
	rng.seed = school.luck
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _meshes[school.kind]
	many.instance_count = school.count
	for i in school.count:
		# Evenly inside an ellipsoid.
		var place := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * pow(rng.randf(), 1.0 / 3.0) * half
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(place.x, place.y, place.z, rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = middle + Vector3(0, -depth * _size, 0)
	# The shader moves them, so Godot cannot know where they are.
	var reach := school.radius * 1.2 + half.x + 6.0
	node.custom_aabb = AABB(Vector3(-reach, -8.0, -reach) * _size, Vector3(reach * 2.0, 10.0, reach * 2.0) * _size)
	node.visibility_range_end = (SIGHT + reach) * _size
	add_child(node)
	var pace: float = look.speed / school.radius * (1.0 if school.luck % 2 == 0 else -1.0)
	node.set_instance_shader_parameter("way", Vector4(school.radius, school.bends.x, school.bends.y, pace))
	node.set_instance_shader_parameter("start_and_room", Vector2(rng.randf() * TAU, lowest - depth))
	return true


func _process(_delta: float) -> void:
	_material.set_shader_parameter("swim_time", _sea.get_drawn_time())
	_material.set_shader_parameter("dive", maxf(_sea.swell - 1.0, 0.0) * 0.7 + _sea.chop * 1.8)
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	if boat:
		_material.set_shader_parameter("boat_position", boat.get_global_transform_interpolated().origin)
		_material.set_shader_parameter("boat_room", boat.reach() / _size + 5.0)


## A few flat faces: a body with four sides and a tail fin. The nose is at -z.
func _fish(look: Dictionary) -> ArrayMesh:
	var long: float = look.length
	var tall: float = look.height * 0.5
	var nose := Vector3(0, 0, -long * 0.5)
	var root := Vector3(0, 0, long * 0.3)
	var top := Vector3(0, tall, -long * 0.12)
	var bottom := Vector3(0, -tall, -long * 0.12)
	var faces: Array = []
	for side: float in [-1.0, 1.0]:
		var flank := Vector3(side * tall * 0.75, 0, -long * 0.12)
		for end: Vector3 in [nose, root]:
			faces.append([end, top, flank, look.back, Vector3(side, 1, 0)])
			faces.append([end, bottom, flank, look.belly, Vector3(side, -1, 0)])
		# The tail is flat, so it has a face on both sides.
		var notch := Vector3(0, 0, long * 0.4)
		for up: float in [-1.0, 1.0]:
			faces.append([root, notch, Vector3(0, up * tall * 0.95, long * 0.5), look.back, Vector3(side, 0, 0)])
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for face: Array in faces:
		var a: Vector3 = face[0]
		var b: Vector3 = face[1]
		var c: Vector3 = face[2]
		var normal := (c - a).cross(b - a).normalized()
		if normal.dot(face[4]) < 0.0:
			normal = -normal
			var swap := b
			b = c
			c = swap
		corners.append_array([a, b, c])
		normals.append_array([normal, normal, normal])
		colors.append_array([face[3], face[3], face[3]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
