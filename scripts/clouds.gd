extends Node3D
## Fills the sky with drifting low-poly 3D clouds that surround the camera and never run out.

@export var material: Material
@export var cloud_count := 26
## Clouds live in a square this many metres from the camera on each side.
@export var area := 620.0
@export var min_height := 65.0
@export var max_height := 150.0
@export var min_size := 22.0
@export var max_size := 46.0
## Drift direction and speed in metres per second.
@export var wind := Vector2(2.0, 0.7)
@export var random_seed := 5

const SHAPES := 6

var _clouds: Array[MeshInstance3D] = []
var _sizes: Array[float] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var sphere := _icosphere(2)
	var shapes: Array[ArrayMesh] = []
	for i in SHAPES:
		shapes.append(_build_cloud(sphere, rng))

	# One cloud per grid cell, so they are spread out but not in rows.
	var side := ceili(sqrt(cloud_count))
	var cell := area * 2.0 / side
	for i in cloud_count:
		var cloud := MeshInstance3D.new()
		cloud.mesh = shapes[i % SHAPES]
		cloud.material_override = material
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.position = Vector3(
				(i % side + rng.randf_range(0.15, 0.85)) * cell - area,
				rng.randf_range(min_height, max_height),
				(floori(float(i) / side) + rng.randf_range(0.15, 0.85)) * cell - area)
		cloud.rotation.y = rng.randf() * TAU
		_sizes.append(rng.randf_range(min_size, max_size))
		_clouds.append(cloud)
		add_child(cloud)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var center := camera.global_position
	for i in _clouds.size():
		var spot := _clouds[i].global_position
		spot.x = center.x + wrapf(spot.x + wind.x * delta - center.x, -area, area)
		spot.z = center.z + wrapf(spot.z + wind.y * delta - center.z, -area, area)
		_clouds[i].global_position = spot
		# Shrink to nothing at the border, so clouds never pop in or out.
		var border := maxf(absf(spot.x - center.x), absf(spot.z - center.z)) / area
		var grown := 1.0 - smoothstep(0.8, 1.0, border)
		_clouds[i].visible = grown > 0.01
		_clouds[i].scale = Vector3.ONE * _sizes[i] * maxf(grown, 0.01)


## A row of overlapping, slightly lumpy balls with a flattened underside. About 2 units wide.
func _build_cloud(sphere: PackedVector3Array, rng: RandomNumberGenerator) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var puffs := rng.randi_range(6, 9)
	for p in puffs:
		var along := lerpf(-1.0, 1.0, float(p) / (puffs - 1))
		var radius := lerpf(0.62, 0.28, absf(along)) * rng.randf_range(0.8, 1.15)
		var center := Vector3(along * 1.15, radius * 0.35, rng.randf_range(-0.35, 0.35) * (1.2 - absf(along)))
		var lump := rng.randf() * TAU
		for i in range(0, sphere.size(), 3):
			var corners: Array[Vector3] = []
			for c in 3:
				var direction := sphere[i + c]
				var bump := 1.0 + 0.06 * sin(direction.x * 5.0 + lump) * sin(direction.y * 4.0 + direction.z * 6.0 + lump)
				var point := center + direction * radius * bump
				point.y = maxf(point.y, 0.0)
				corners.append(point)
			var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0])
			if normal.length_squared() < 1e-10:
				continue
			surface.set_normal(normal.normalized())
			# Godot treats clockwise triangles as front-facing.
			surface.add_vertex(corners[0])
			surface.add_vertex(corners[2])
			surface.add_vertex(corners[1])
	return surface.commit()


## Triangles of a unit ball, counter-clockwise from outside.
func _icosphere(subdivisions: int) -> PackedVector3Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0),
		Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
		Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var faces := [
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var triangles := PackedVector3Array()
	for index: int in faces:
		triangles.append(v[index].normalized())
	for step in subdivisions:
		var finer := PackedVector3Array()
		for i in range(0, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i + 1]
			var c := triangles[i + 2]
			var ab := (a + b).normalized()
			var bc := (b + c).normalized()
			var ca := (c + a).normalized()
			finer.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
		triangles = finer
	return triangles
