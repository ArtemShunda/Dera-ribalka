class_name WashingLine
extends Node3D
## Washing on a line between two posts, along X, moving a little in the wind.

const HALF := 1.9
const HEIGHT := 1.85
const SAG := 0.14
const CLOTH: Array[Color] = [Color(0.74, 0.69, 0.58), Color(0.42, 0.48, 0.5), Color(0.55, 0.32, 0.26), Color(0.62, 0.58, 0.5), Color(0.36, 0.4, 0.34)]

var _pieces: Array[MeshInstance3D] = []
var _time := randf() * 30.0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 5:
		var piece := MeshInstance3D.new()
		piece.mesh = _cloth(i)
		piece.position = Vector3(-1.35 + i * 0.67, line_height(-1.35 + i * 0.67), 0)
		add_child(piece)
		_pieces.append(piece)


static func line_height(x: float) -> float:
	return HEIGHT - SAG * (1.0 - pow(x / HALF, 2.0))


## The posts and the line. See _add_structure in IslandScenery.
static func posts(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(260, ground)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * (HALF + 0.04), -0.9, 0), Vector3(side * HALF, HEIGHT + 0.1, 0), 0.06, Houses.TIMBER, 0.05, 5)
		made.box(Transform3D(Basis.IDENTITY, Vector3(side * HALF, HEIGHT + 0.02, 0)), Vector3(0.07, 0.07, 0.4), Houses.TIMBER)
	for i in 6:
		var a := lerpf(-HALF, HALF, i / 6.0)
		var b := lerpf(-HALF, HALF, (i + 1) / 6.0)
		made.beam(Vector3(a, line_height(a), 0), Vector3(b, line_height(b), 0), 0.012, Houses.ROPE, -1.0, 4)
	return made.build()


func _process(delta: float) -> void:
	_time += delta * (1.0 + Climate.gloom)
	var wind := 0.1 + 0.16 * Climate.gloom
	for i in _pieces.size():
		var gust := sin(_time * 0.7 + i * 0.35) * 0.6 + sin(_time * 2.3 + i * 0.9) * 0.4
		_pieces[i].rotation = Vector3(wind * (0.6 + gust), sin(_time * 1.3 + i) * wind * 0.25, 0)


## Hangs down from the line: sheets, shirts and trousers.
static func _cloth(kind: int) -> ArrayMesh:
	var made := LowPoly.new(261 + kind)
	made.shade_variation = 0.04
	var color := CLOTH[kind % CLOTH.size()]
	match kind % 3:
		0:
			for i in 3:
				made.box(Transform3D(Basis(Vector3.UP, 0.16 * (i % 2 * 2 - 1)), Vector3(-0.17 + i * 0.17, -0.42, 0)), Vector3(0.185, 0.86, 0.02), color)
		1:
			made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.32, 0)), Vector3(0.36, 0.62, 0.035), color, 0.92)
			for side: float in [-1.0, 1.0]:
				made.box(Transform3D(Basis(Vector3.BACK, side * 0.35), Vector3(side * 0.23, -0.25, 0)), Vector3(0.12, 0.46, 0.032), color * 0.92)
		2:
			made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.08, 0)), Vector3(0.34, 0.16, 0.035), color)
			for side: float in [-1.0, 1.0]:
				made.box(Transform3D(Basis(Vector3.BACK, side * 0.04), Vector3(side * 0.095, -0.45, 0)), Vector3(0.145, 0.62, 0.032), color * 0.95)
	for x: float in [-0.13, 0.13]:
		made.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0)), Vector3(0.02, 0.07, 0.035), Houses.PALE_WOOD)
	return made.build()
