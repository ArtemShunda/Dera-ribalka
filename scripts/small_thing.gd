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
	"Bread": { "title": "bread", "size": Vector2(88, 50), "weight": 0.6, "note": "click to eat it", "food": 0.35 },
	"Fish": { "title": "fried fish", "size": Vector2(104, 46), "weight": 0.5, "note": "click to eat it", "food": 0.4 },
	"Herbs": { "title": "bundle of herbs", "size": Vector2(50, 84), "weight": 0.2, "note": "click to chew some, they heal", "cure": 0.35 },
	"Coin": { "title": "old coin", "size": Vector2(36, 36), "weight": 0.3, "note": "nobody takes these any more" },
}

var kind := ""
## Whether it lies in the bag at "place" and "turn" already. New things fall in when the player looks.
var is_settled := false
var place := Vector2.ZERO
var turn := 0.0
## 1 for good food. A fish that was not fresh any more makes a poor meal, or a bad one.
var quality := 1.0


func _init(new_kind: String) -> void:
	kind = new_kind


static func fried(fish: Cargo) -> SmallThing:
	var meal := SmallThing.new("Fish")
	meal.quality = fish.freshness
	return meal


func is_edible() -> bool:
	return look().has("food") or look().has("cure")


## Whether it makes one ill.
func is_bad() -> bool:
	return quality < 0.2


## How much of the stomach it fills.
func food() -> float:
	return look().get("food", 0.0) * (0.3 if is_bad() else lerpf(0.5, 1.0, quality))


## How much it heals. Below 0 it harms.
func cure() -> float:
	return -0.12 if is_bad() else look().get("cure", 0.0)


func note() -> String:
	return "it smells off" if is_bad() else look().note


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
		"Bread":
			corners = [Vector2(-1, 0.35), Vector2(-0.9, -0.4), Vector2(-0.45, -0.95), Vector2(0.35, -1), Vector2(0.88, -0.5), Vector2(1, 0.3), Vector2(0.75, 0.95), Vector2(-0.75, 1)]
		"Fish":
			corners = [Vector2(-1, 0.05), Vector2(-0.7, -0.75), Vector2(-0.1, -1), Vector2(0.55, -0.35), Vector2(1, -0.8), Vector2(0.95, 0.85), Vector2(0.55, 0.35), Vector2(-0.1, 1), Vector2(-0.7, 0.8)]
		"Herbs":
			corners = [Vector2(-0.25, 1), Vector2(-0.35, 0.3), Vector2(-1, -0.35), Vector2(-0.6, -0.95), Vector2(0.55, -1), Vector2(1, -0.4), Vector2(0.35, 0.3), Vector2(0.25, 1)]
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
		"Bread":
			pen.area(shape, Color(0.62, 0.41, 0.2))
			pen.area([shape[1], shape[2], shape[3], shape[4], Vector2(half.x * 0.2, 0), Vector2(-half.x * 0.6, half.y * 0.1)], Color(0.74, 0.53, 0.28))
			for i in 3:
				var x := (i - 1) * half.x * 0.5
				pen.line([Vector2(x - 9, -half.y * 0.55), Vector2(x + 3, -half.y * 0.05)], 2.2, Color(0.86, 0.72, 0.48))
			pen.line(shape, 2.0, INK, 0.6, true)
		"Fish":
			pen.area(shape, Color(0.68, 0.43, 0.18))
			pen.area([shape[1], shape[2], shape[3], Vector2(0, 0), Vector2(-half.x * 0.7, 0)], Color(0.8, 0.57, 0.28))
			for i in 4:
				var x := lerpf(-0.45, 0.3, i / 3.0) * half.x
				pen.line([Vector2(x - 5, -half.y * 0.55), Vector2(x + 5, half.y * 0.5)], 2.2, Color(0.36, 0.2, 0.1))
			pen.line(shape, 2.0, INK, 0.5, true)
			pen.dot(Vector2(-half.x * 0.78, -half.y * 0.1), 2.2)
		"Herbs":
			pen.area(shape, Color(0.36, 0.42, 0.24))
			pen.area([shape[2], shape[3], shape[4], Vector2(0, half.y * 0.1)], Color(0.46, 0.52, 0.3))
			for i in 5:
				pen.line([Vector2((i - 2) * 2.0, half.y * 0.9), Vector2((i - 2) * half.x * 0.38, -half.y * 0.8)], 1.3, Color(INK, 0.6))
			pen.line(shape, 1.8, INK, 0.9, true)
			pen.line([Vector2(-half.x * 0.4, half.y * 0.32), Vector2(half.x * 0.4, half.y * 0.36)], 5.0, Color(0.72, 0.58, 0.36))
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
		"Bread":
			made.boulder(Transform3D.IDENTITY, Vector3(0.13, 0.075, 0.085), Color(0.6, 0.4, 0.2), 0.08)
			for i in 3:
				made.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3((i - 1) * 0.06, 0.066, 0)), Vector3(0.016, 0.014, 0.08), Color(0.8, 0.66, 0.42))
		"Fish":
			made.boulder(Transform3D.IDENTITY, Vector3(0.14, 0.028, 0.052), Color(0.62, 0.39, 0.17), 0.08)
			made.box(Transform3D(Basis.IDENTITY, Vector3(0.155, 0.0, 0)), Vector3(0.05, 0.014, 0.085), Color(0.45, 0.27, 0.12))
			for i in 3:
				made.box(Transform3D(Basis(Vector3.UP, 0.4), Vector3((i - 1) * 0.055, 0.026, 0)), Vector3(0.01, 0.008, 0.07), Color(0.3, 0.17, 0.08))
		"Herbs":
			for i in 7:
				var spread := Vector3((i - 3) * 0.022, 0.012 * (i % 3), -0.13 + 0.01 * (i % 2))
				made.beam(Vector3((i - 3) * 0.004, 0.0, 0.09), spread, 0.006, Color(0.33, 0.36, 0.2), 0.016, 4)
				made.boulder(Transform3D(Basis.IDENTITY, spread), Vector3(0.022, 0.014, 0.036), Color(0.34, 0.42, 0.23) * (0.85 + 0.08 * (i % 4)), 0.3)
			made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.002, 0.03)), Vector3(0.04, 0.026, 0.018), Color(0.66, 0.53, 0.34))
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
