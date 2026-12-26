class_name SmallThing
extends RefCounted
## Something small enough for the satchel: a lantern, a letter, a shell from the beach. Fish and crates are
## carried in the arms instead, see Cargo. Where it lies in the bag is measured as on the page, see SatchelPage.

## Name as in "Pick up the ...", outline on the page, and weight in kilograms. "text" can be read.
const KINDS := {
	"Lantern": { "title": "lantern", "size": Vector2(74, 128), "weight": 1.5, "note": "lights the way at night", "is_important": true },
	"Letter": { "title": "old letter", "size": Vector2(112, 72), "weight": 0.2, "note": "click to read it", "is_important": true,
		"text": "They nailed the mine shut today, and nobody asked what we heard down there.\n\nI will go and look for myself. If I am not back by winter, keep a light in the chapel, so that I find the way." },
	"Shell": { "title": "shell", "size": Vector2(56, 48), "weight": 0.3, "note": "the sea is still in it" },
	"Glass": { "title": "sea glass", "size": Vector2(46, 32), "weight": 0.2, "note": "worn smooth by the waves" },
	"Button": { "title": "brass button", "size": Vector2(32, 32), "weight": 0.2, "note": "off a good coat" },
	"Coin": { "title": "old coin", "size": Vector2(36, 36), "weight": 0.3, "note": "nobody takes these any more" },
}

var kind := ""
## Whether it lies in the bag at "place" and "turn" already. New things fall in when the player looks.
var is_settled := false
var place := Vector2.ZERO
var turn := 0.0


func _init(new_kind: String) -> void:
	kind = new_kind


func look() -> Dictionary:
	return KINDS[kind]


func title() -> String:
	return look().title


func text() -> String:
	return look().get("text", "")


## The player cannot get rid of it.
func is_important() -> bool:
	return look().has("is_important")


## Its shape on the page, around the middle.
static func outline_of(of_kind: String) -> PackedVector2Array:
	var half: Vector2 = KINDS[of_kind].size * 0.5
	var corners: Array[Vector2] = []
	match of_kind:
		"Lantern":
			corners = [Vector2(-0.3, -1), Vector2(0.3, -1), Vector2(0.95, -0.42), Vector2(1, 1), Vector2(-1, 1), Vector2(-0.95, -0.42)]
		"Letter":
			corners = [Vector2(-1, -1), Vector2(1, -0.96), Vector2(0.98, 1), Vector2(-0.98, 0.96)]
		"Shell":
			corners = [Vector2(-0.25, 1), Vector2(-0.95, 0.1), Vector2(-0.75, -0.65), Vector2(0, -1), Vector2(0.75, -0.65), Vector2(0.95, 0.1), Vector2(0.25, 1)]
		"Glass":
			corners = [Vector2(-1, 0.2), Vector2(-0.5, -0.9), Vector2(0.5, -1), Vector2(1, -0.1), Vector2(0.55, 0.9), Vector2(-0.6, 1)]
		_:
			for i in 10:
				corners.append(Vector2.from_angle(TAU * i / 10))
	var points := PackedVector2Array()
	for corner in corners:
		points.append(corner * half)
	return points


## Draws one in ink and watercolour, around the middle.
static func draw(on: CanvasItem, of_kind: String) -> void:
	var pen := MapPen.new(on, hash(of_kind))
	var shape := outline_of(of_kind)
	var half: Vector2 = KINDS[of_kind].size * 0.5
	match of_kind:
		"Lantern":
			var iron := Color(0.27, 0.27, 0.27)
			pen.line([Vector2(-20, -30), Vector2(-15, -58), Vector2(0, -64), Vector2(15, -58), Vector2(20, -30)], 3.0)
			var roof := PackedVector2Array([Vector2(-12, -46), Vector2(12, -46), Vector2(35, -20), Vector2(-35, -20)])
			var glass := PackedVector2Array([Vector2(-26, -20), Vector2(26, -20), Vector2(30, 46), Vector2(-30, 46)])
			var foot := PackedVector2Array([Vector2(-36, 46), Vector2(36, 46), Vector2(36, 63), Vector2(-36, 63)])
			pen.area(glass, Color(0.78, 0.62, 0.34))
			pen.area([Vector2(-26, -20), Vector2(-6, -20), Vector2(-18, 46), Vector2(-30, 46)], Color(0.86, 0.74, 0.48))
			pen.area([Vector2(0, 4), Vector2(9, 28), Vector2(0, 40), Vector2(-9, 28)], Color(0.93, 0.86, 0.62))
			for part: PackedVector2Array in [roof, foot]:
				pen.area(part, iron)
			for part: PackedVector2Array in [glass, roof, foot]:
				pen.line(part, 2.0, INK, 0.5, true)
			pen.line([Vector2(0, -20), Vector2(0, 0)], 1.4)
		"Letter":
			pen.area(shape, Color(0.8, 0.71, 0.53))
			pen.area([shape[0], shape[1], Vector2(2, 8)], Color(0.86, 0.78, 0.61))
			pen.line(shape, 2.0, INK, 0.6, true)
			pen.line([shape[0], Vector2(2, 8), shape[1]], 1.6)
			pen.dot(Vector2(2, 7), 10.0, Color(0.52, 0.17, 0.13))
			pen.dot(Vector2(0, 5), 4.0, Color(0.62, 0.25, 0.18))
		"Shell":
			pen.area(shape, Color(0.76, 0.62, 0.52))
			pen.area([shape[1], shape[2], shape[3], Vector2(0, half.y * 0.9)], Color(0.83, 0.71, 0.6))
			for i in range(1, 6):
				pen.line([Vector2(0, half.y * 0.95), shape[i]], 1.4, Color(INK, 0.75))
			pen.line(shape, 2.0, INK, 0.5, true)
		"Glass":
			pen.area(shape, Color(0.36, 0.53, 0.46))
			pen.area([shape[0], shape[1], shape[2], Vector2(-half.x * 0.1, 0)], Color(0.5, 0.66, 0.57))
			pen.line(shape, 1.8, INK, 0.4, true)
		"Button", "Coin":
			var color := Color(0.67, 0.49, 0.22) if of_kind == "Button" else Color(0.5, 0.49, 0.43)
			pen.area(shape, color)
			pen.area([shape[4], shape[5], shape[6], shape[7], shape[8], Vector2.ZERO], color.lightened(0.16))
			pen.line(shape, 2.0, INK, 0.3, true)
			pen.line(Transform2D(0.0, Vector2.ONE * 0.72, 0.0, Vector2.ZERO) * shape, 1.1, Color(INK, 0.7), 0.3, true)
			if of_kind == "Button":
				for s: float in [-1.0, 1.0]:
					pen.dot(Vector2(s * 4.0, 0), 2.2)
			else:
				pen.line([Vector2(-5, 5), Vector2(-3, -5), Vector2(3, -6), Vector2(4, 0), Vector2(7, 5)], 1.6)
	pen.finish()


const INK := MapPen.INK

static var _meshes := {}


## As it lies on the ground or in the hand, in metres ashore. The lantern hangs from its middle.
static func mesh_of(of_kind: String) -> Mesh:
	if _meshes.has(of_kind):
		return _meshes[of_kind]
	var made := LowPoly.new(41)
	made.shade_variation = 0.03
	match of_kind:
		"Letter":
			made.box(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.22, 0.012, 0.145), Color(0.66, 0.58, 0.43))
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, 0.006, 0.01)), 0.02, 0.016, 0.006, 7, Color(0.42, 0.12, 0.1))
		"Shell":
			# A fan with ribs, arched over the ground.
			var hinge := Vector3(0, -0.015, 0.075)
			var top := Vector3(0, 0.04, 0.0)
			for i in 8:
				var ends: Array[Vector3] = []
				for k: int in [i, i + 1]:
					var angle := lerpf(-1.25, 1.25, k / 8.0)
					ends.append(hinge + Vector3(sin(angle) * 0.1, 0.0, -cos(angle) * 0.15))
				var color := Color(0.68, 0.55, 0.45) if i % 2 else Color(0.55, 0.4, 0.33)
				var over := top + (ends[0] + ends[1] - hinge * 2.0) * 0.12
				made.triangle(hinge, ends[0], over, color, Vector3.UP + ends[0] * 4.0)
				made.triangle(hinge, ends[1], over, color, Vector3.UP + ends[1] * 4.0)
				made.triangle(ends[0], ends[1], over, color * 1.1, Vector3.UP)
				made.triangle(hinge, ends[0], ends[1], color * 0.8, Vector3.DOWN)
		"Glass":
			made.boulder(Transform3D.IDENTITY, Vector3(0.065, 0.024, 0.045), Color(0.27, 0.46, 0.38), 0.15)
		"Button":
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.01, 0)), 0.045, 0.036, 0.02, 9, Color(0.62, 0.43, 0.16))
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, 0.008, 0)), 0.018, 0.012, 0.008, 6, Color(0.42, 0.28, 0.1))
		"Coin":
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.007, 0)), 0.05, 0.048, 0.014, 10, Color(0.47, 0.47, 0.42))
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, 0.005, 0)), 0.032, 0.028, 0.005, 6, Color(0.6, 0.59, 0.52))
		"Lantern":
			_meshes[of_kind] = Resident._prop_mesh("lantern")
			return _meshes[of_kind]
	_meshes[of_kind] = made.build()
	return _meshes[of_kind]
