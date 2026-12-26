class_name Cord
extends Node3D
## A rope of a few straight pieces that hangs from a point, with its other end free, tied to a second
## point, or with something heavy on it that swings along. See BoatRigging, which moves it.

const ROUNDS := 10
## A load never swings up higher than this: the drop for every metre it is away from where it hangs.
const LOWEST_RISE := 0.35

static var _piece: ArrayMesh

var points: PackedVector3Array
## The hull beside it, which it cannot go through: nothing may be nearer to that plane than "gap".
var wall := Plane()
var gap := 0.0
## Whether both ends are tied.
var is_tied := false
## Damping, a second.
var calm := 0.9
## What hangs on the last point but one, and reaches down to the last.
var load_model: Node3D
## The way the load faces while it hangs still.
var facing := Basis.IDENTITY
## How thick the load is, for things that hang side by side. 0 lets them pass.
var girth := 0.0

var _speeds: PackedVector3Array
var _lengths := PackedFloat32Array()
var _pieces: Array[MeshInstance3D] = []
var _thickness: float
var _twist := 0.0
var _twist_speed := 0.0


## With a load, the last stretch from point to point is the load itself, from where it hangs to its middle.
func _init(shape: PackedVector3Array, thickness: float, load_mesh: Mesh = null) -> void:
	points = shape.duplicate()
	_thickness = thickness
	_speeds.resize(points.size())
	if _piece == null:
		var made := LowPoly.new(3)
		made.shade_variation = 0.04
		made.column(Transform3D.IDENTITY, 1.0, 1.0, 1.0, 5, BoatBuilder.ROPE * 0.8)
		_piece = made.build()
	for i in points.size() - 1:
		_lengths.append(points[i].distance_to(points[i + 1]))
		if load_mesh and i == points.size() - 2:
			break
		var piece := MeshInstance3D.new()
		piece.mesh = _piece
		add_child(piece)
		_pieces.append(piece)
	if load_mesh:
		var shown := MeshInstance3D.new()
		shown.mesh = load_mesh
		load_model = shown
		add_child(shown)


## Spreads a new length over all pieces.
func set_length(length: float) -> void:
	_lengths.fill(length / _lengths.size())


## See Cloth.step(). The ends that are tied must have been moved already.
func step(delta: float, carry: Basis, pull: Vector3, air: Vector3) -> void:
	var last := points.size() - 1
	var before := points.duplicate()
	for i in range(1, last if is_tied else last + 1):
		var start := carry * points[i]
		var speed := carry * _speeds[i] + pull * delta
		speed = speed.lerp((points[i] - start) / delta, 1.0 - exp(-calm * delta))
		speed += (air - speed) * (0.06 * delta)
		points[i] = start + speed * delta
	for turn in ROUNDS:
		for i in last:
			var way := points[i + 1] - points[i]
			var length := way.length()
			# Ropes go slack, a load keeps its length.
			if length < 0.0001 or length < _lengths[i] and not (load_model and i == last - 1):
				continue
			var fix := way * ((length - _lengths[i]) / length)
			if i == 0:
				points[1] -= fix if not (is_tied and last == 1) else Vector3.ZERO
			elif i + 1 == last and is_tied:
				points[i] += fix
			elif load_model and i == last - 1:
				# The rope weighs next to nothing.
				points[i] += fix * 0.85
				points[i + 1] -= fix * 0.15
			else:
				points[i] += fix * 0.5
				points[i + 1] -= fix * 0.5
		if load_model:
			for i in range(1, last + 1):
				points[i].y = minf(points[i].y, points[0].y - points[i].distance_to(points[0]) * LOWEST_RISE)
		if gap > 0.0:
			for i in range(1, last + 1):
				var depth := gap - wall.distance_to(points[i])
				if depth > 0.0:
					points[i] += wall.normal * depth
	for i in range(1, last + 1):
		var speed := ((points[i] - carry * before[i]) / delta).limit_length(25.0)
		if gap > 0.0 and wall.distance_to(points[i]) < gap + 0.003:
			# It rubs along the hull.
			speed = speed.lerp((before[i] - carry * before[i]) / delta, 0.06)
		_speeds[i] = speed
	if load_model and gap <= 0.0:
		_twist_speed += (-_twist * 9.0 - _twist_speed * 0.7 + (_speeds[last].x - _speeds[last].z) * 1.6) * delta
		_twist = clampf(_twist + _twist_speed * delta, -1.2, 1.2)
	show_pose()


## Pushes the lowest point aside, for a load that bumps into another one.
func nudge(by: Vector3, delta: float) -> void:
	points[-1] += by
	_speeds[-1] += by / delta * 0.6


func show_pose() -> void:
	for i in _pieces.size():
		var way := points[i + 1] - points[i]
		var length := maxf(way.length(), 0.001)
		var up := way / length
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		_pieces[i].transform = Transform3D(Basis(side * _thickness, up * length, side.cross(up) * _thickness), points[i])
	if load_model:
		var up := (points[-2] - points[-1]).normalized()
		var turned := facing * Basis(Vector3.UP, _twist)
		var side := (turned.x - up * up.dot(turned.x)).normalized()
		load_model.transform = Transform3D(Basis(side, up, side.cross(up)), points[-2])
