class_name Cloth
extends MeshInstance3D
## A piece of cloth: a grid of points tied to each other, blown about by the wind. Flags and sails.
## Everything is measured as the hull sees it. See BoatRigging, which moves it.

## How strongly the threads push back when the cloth is squeezed. Low, so that it folds and bellies.
const STIFFNESS := 0.15

static var _material: StandardMaterial3D

## Points along the cloth (from the mast outwards) and up.
var columns: int
var rows: int
var points: PackedVector3Array
## How much the wind takes hold of it. High for something light.
var lightness := 1.0
## Damping of its folds, a second.
var calm := 1.2
## How often a step goes over all threads. More for cloth under load.
var rounds := 4
## Keeps loose points where they may be: called with this cloth after every round.
var limit := Callable()

## Where the points were a step ago, and where those that are held go next.
var _before: PackedVector3Array
var _next := {}
var _speeds: PackedVector3Array
var _is_held := PackedByteArray()
var _ties: Array[Vector2i] = []
var _lengths := PackedFloat32Array()
var _corners := PackedInt32Array()
var _colors := PackedColorArray()


## "shape" holds the points row by row from the lowest, "colors" one for each square of the grid, and
## "slack" is how much more cloth there is than the straight way needs.
func _init(shape: PackedVector3Array, across: int, colors: PackedColorArray, held: PackedInt32Array, slack := 0.0) -> void:
	points = shape.duplicate()
	_before = shape.duplicate()
	columns = across
	rows = shape.size() / across
	_speeds.resize(shape.size())
	_is_held.resize(shape.size())
	for i in held:
		_is_held[i] = 1
	for r in rows:
		for c in columns:
			var i := r * columns + c
			if c + 1 < columns:
				_tie(i, i + 1, 1.0 + slack)
			if r + 1 < rows:
				_tie(i, i + columns, 1.0 + slack * 0.4)
			if c + 1 < columns and r + 1 < rows:
				_tie(i, i + columns + 1, 1.0 + slack)
				_tie(i + 1, i + columns, 1.0 + slack)
				var color := colors[r * (columns - 1) + c]
				for corner: int in [i, i + 1, i + columns + 1, i, i + columns + 1, i + columns]:
					_corners.append(corner)
					_colors.append(color)
	if _material == null:
		_material = LowPoly.SOLID.duplicate()
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh = ArrayMesh.new()
	_draw()


## Moves a point that is tied to something, in the next step.
func hold(index: int, at: Vector3) -> void:
	_next[index] = at


## "carry" is how the hull has turned, "pull" is gravity and the jerks of the hull, "air" the wind that is felt on board.
func step(delta: float, carry: Basis, pull: Vector3, air: Vector3, time: float) -> void:
	_before = points.duplicate()
	for i: int in _next:
		points[i] = _next[i]
	for i in points.size():
		if _is_held[i]:
			continue
		var start := carry * points[i]
		var speed := carry * _speeds[i] + pull * delta
		# The wind only pushes across the cloth, and it comes in eddies that run along it.
		var c := i % columns
		var r := i / columns
		var along := points[i + 1 if c + 1 < columns else i] - points[i if c + 1 < columns else i - 1]
		var up := points[i + columns if r + 1 < rows else i] - points[i if r + 1 < rows else i - columns]
		var face := along.cross(up).normalized()
		var eddy := sin(time * 11.0 - c * 1.5 + r * 0.6) * 0.65 + sin(time * 6.3 - c * 0.8 - r * 0.9) * 0.35
		var push := face.dot(air - speed) + eddy * air.length() * 0.2
		speed += face * push * (1.0 - exp(-lightness * air.length() * delta))
		speed = speed.lerp((points[i] - start) / delta, 1.0 - exp(-calm * delta))
		points[i] = start + speed * delta
	for turn in rounds:
		for k in _ties.size():
			var a := _ties[k].x
			var b := _ties[k].y
			var held := _is_held[a] + _is_held[b]
			if held == 2:
				continue
			var way := points[b] - points[a]
			var length := way.length()
			if length < 0.0001:
				continue
			var fix := way * ((length - _lengths[k]) / length)
			if length < _lengths[k]:
				fix *= STIFFNESS
			if held == 0:
				points[a] += fix * 0.5
				points[b] -= fix * 0.5
			elif _is_held[a]:
				points[b] -= fix
			else:
				points[a] += fix
		if limit.is_valid():
			limit.call(self)
	for i in points.size():
		if not _is_held[i]:
			_speeds[i] = ((points[i] - carry * _before[i]) / delta).limit_length(30.0)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_draw()


func _draw() -> void:
	var part := Engine.get_physics_interpolation_fraction()
	var now := PackedVector3Array()
	now.resize(points.size())
	for i in points.size():
		now[i] = _before[i].lerp(points[i], part)
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	corners.resize(_corners.size())
	normals.resize(_corners.size())
	for i in range(0, _corners.size(), 3):
		var a := now[_corners[i]]
		var b := now[_corners[i + 1]]
		var c := now[_corners[i + 2]]
		var normal := (c - a).cross(b - a).normalized()
		for k in 3:
			normals[i + k] = normal
		corners[i] = a
		corners[i + 1] = b
		corners[i + 2] = c
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var shown := mesh as ArrayMesh
	shown.clear_surfaces()
	shown.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shown.surface_set_material(0, _material)


func _tie(a: int, b: int, slack: float) -> void:
	_ties.append(Vector2i(a, b))
	_lengths.append(points[a].distance_to(points[b]) * slack)
