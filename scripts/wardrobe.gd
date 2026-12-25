class_name Wardrobe
extends RefCounted
## Draws the body parts of a PlayerBody in the clothes, hair and colours of a PlayerLook.
## Torso and skirt start at the hips, the head at the neck, and limbs hang down from their joint.

const WOOL := Color(0.8, 0.74, 0.62)
const DARK := Color(0.13, 0.12, 0.13)
const BRASS := Color(0.78, 0.6, 0.28)
const STRAW := Color(0.83, 0.69, 0.4)
const UPPER_ARM := PlayerBody.UPPER_ARM
const THIGH := PlayerBody.THIGH
const SHIN := PlayerBody.SHIN

var _look: PlayerLook
var _top := ""
var _cloth := Color.WHITE
var _trim := Color.WHITE
var _trousers := Color.WHITE
var _boots := Color.WHITE
var _skin := Color.WHITE
var _hair := Color.WHITE
## The colour of the sleeves, which is not always that of the clothes.
var _sleeve := Color.WHITE


func _init(look: PlayerLook) -> void:
	_look = look
	_top = look.style("top")
	_cloth = look.color("top_color")
	_trim = _shade(_cloth)
	_trousers = look.color("trousers")
	_boots = look.color("boots")
	_skin = look.color("skin")
	_hair = look.color("hair_color")
	_sleeve = WOOL if _top in ["Dungarees", "Waistcoat", "Striped shirt"] else _cloth


func meshes() -> Dictionary:
	return { "torso": _torso(), "skirt": _hips(), "head": _head(), "upper_arm": _upper_arm(), "forearm": _forearm(),
			"thigh": _thigh(), "shin": _shin(), "foot": _foot() }


func _torso() -> ArrayMesh:
	var made := _start(1)
	var chest := [[-0.04, 0.165, 0.125], [0.1, 0.175, 0.13], [0.3, 0.21, 0.14], [0.43, 0.205, 0.125], [0.51, 0.1, 0.085]]
	match _top:
		"Raincoat":
			_loft(made, chest, _cloth)
			_belt(made, _trim)
			_buttons(made, [0.12, 0.22, 0.32], DARK)
			# A flap over the shoulders and a woollen collar.
			_loft(made, [[0.36, 0.222, 0.148], [0.44, 0.215, 0.135], [0.52, 0.11, 0.095]], _cloth * 1.08)
			_loft(made, [[0.49, 0.095, 0.09], [0.56, 0.078, 0.078]], WOOL)
		"Jumper":
			_loft(made, chest, _cloth)
			_loft(made, [[-0.06, 0.182, 0.142], [0.0, 0.18, 0.138]], _trim)
			for y: float in [0.27, 0.33]:
				_loft(made, [[y, 0.213, 0.143], [y + 0.028, 0.214, 0.143]], WOOL if y < 0.3 else _trim)
			_loft(made, [[0.48, 0.098, 0.09], [0.575, 0.082, 0.082]], _trim)
		"Striped shirt":
			_loft(made, chest, WOOL)
			for y: float in [0.05, 0.13, 0.21, 0.29, 0.37]:
				var wide := 0.172 + y * 0.115 if y < 0.33 else 0.21
				_loft(made, [[y, wide + 0.004, 0.137 + y * 0.03], [y + 0.036, wide + 0.007, 0.138 + y * 0.03]], _cloth)
			_belt(made, DARK)
		"Dungarees":
			_loft(made, chest, WOOL)
			_loft(made, [[-0.05, 0.176, 0.137], [0.12, 0.183, 0.139]], _cloth)
			made.box(_at(0, 0.22, -0.132), Vector3(0.23, 0.22, 0.035), _cloth)
			made.box(_at(0, 0.23, -0.153), Vector3(0.12, 0.09, 0.012), _trim)
			for x: float in [-0.095, 0.095]:
				made.beam(Vector3(x, 0.32, -0.148), Vector3(x * 1.15, 0.475, -0.085), 0.018, _trim, -1.0, 4)
				made.beam(Vector3(x * 1.15, 0.475, -0.085), Vector3(x * 1.05, 0.475, 0.085), 0.018, _trim, -1.0, 4)
				made.beam(Vector3(x * 1.05, 0.475, 0.085), Vector3(x * 0.8, 0.3, 0.147), 0.018, _trim, -1.0, 4)
				made.beam(Vector3(x * 0.8, 0.3, 0.147), Vector3(x * 0.5, 0.1, 0.14), 0.018, _trim, -1.0, 4)
				made.box(_at(x, 0.315, -0.156), Vector3(0.032, 0.032, 0.012), BRASS)
			_loft(made, [[0.49, 0.092, 0.085], [0.535, 0.08, 0.078]], WOOL * 0.92)
		"Waistcoat":
			_loft(made, chest, WOOL)
			_loft(made, [[-0.05, 0.176, 0.136], [0.1, 0.182, 0.137], [0.3, 0.216, 0.147], [0.43, 0.213, 0.133], [0.485, 0.152, 0.112]], _cloth)
			_buttons(made, [0.03, 0.11, 0.19], BRASS)
			# The shirt shows in the neck, with a scarf around it.
			made.box(Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, 0.36, -0.13)), Vector3(0.075, 0.2, 0.03), WOOL)
			_loft(made, [[0.47, 0.1, 0.095], [0.545, 0.084, 0.084]], _trim)
			made.box(Transform3D(Basis.from_euler(Vector3(0.1, 0, 0.25)), Vector3(0.035, 0.42, -0.125)), Vector3(0.05, 0.13, 0.03), _trim)
	return made.build()


## What follows the hips: the lower part of a coat, or the top of the trousers.
func _hips() -> ArrayMesh:
	var made := _start(2)
	if _top == "Raincoat":
		_loft(made, [[-0.2, 0.235, 0.205], [-0.08, 0.195, 0.16], [0.02, 0.165, 0.125]], _cloth)
		_loft(made, [[-0.215, 0.238, 0.208], [-0.19, 0.238, 0.208]], _trim)
		for x: float in [-0.13, 0.13]:
			made.box(_at(x, -0.09, -0.155), Vector3(0.09, 0.035, 0.03), _trim)
		return made.build()
	var color := _cloth if _top == "Dungarees" else _trousers
	_loft(made, [[-0.13, 0.15, 0.108], [-0.07, 0.18, 0.13], [0.03, 0.166, 0.126]], color)
	return made.build()


func _head() -> ArrayMesh:
	var made := _start(3)
	made.column(_at(0, -0.03, 0), 0.055, 0.055, 0.12, 7, _skin * 0.94)
	_loft(made, [[0.04, 0.06, 0.07, -0.015], [0.1, 0.09, 0.105], [0.19, 0.1, 0.115], [0.27, 0.088, 0.103], [0.315, 0.05, 0.062]], _skin)
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.158, -0.128)), Vector3(0.034, 0.06, 0.045), _skin * 0.96, 0.6)
	# Deep enough to reach the face, which curves away to the sides.
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.036, 0.19, -0.098), Vector3(0.021, 0.024, 0.038), DARK)
		made.box(_at(side * 0.038, 0.217, -0.096), Vector3(0.042, 0.014, 0.046), _hair * 0.85)
	for x: float in [-0.1, 0.1]:
		made.box(_at(x, 0.165, 0.005), Vector3(0.025, 0.06, 0.04), _skin * 0.92)
	if _look.style("beard") in ["None", "Goatee"]:
		made.box(_at(0, 0.103, -0.105), Vector3(0.05, 0.012, 0.012), _skin * 0.72)
	_beard(made)
	_draw_hair(made)
	_hat(made)
	return made.build()


func _beard(made: LowPoly) -> void:
	var beard := _look.style("beard")
	if beard in ["Moustache", "Full", "Long"]:
		made.box(_at(0, 0.12, -0.118), Vector3(0.09, 0.03, 0.03), _hair * 1.15)
	if beard == "Goatee":
		made.box(_at(0, 0.055, -0.095), Vector3(0.05, 0.065, 0.045), _hair, 1.25)
	if beard in ["Full", "Long"]:
		_loft(made, [[-0.025, 0.035, 0.03, -0.075], [0.04, 0.078, 0.07, -0.048], [0.12, 0.099, 0.096, -0.017], [0.145, 0.1, 0.08, 0.0]], _hair)
	if beard == "Long":
		_loft(made, [[-0.17, 0.012, 0.012, -0.115], [-0.08, 0.045, 0.03, -0.11], [0.03, 0.068, 0.05, -0.075]], _hair * 0.95)


func _draw_hair(made: LowPoly) -> void:
	var hair := _look.style("hair")
	if hair == "Bald":
		return
	# Around the ears and down the neck. This much also shows under a hat.
	var low := 0.1 if hair in ["Short", "Swept", "Bun", "Ponytail"] else 0.02
	_loft(made, [[low, 0.088, 0.06, 0.05], [0.17, 0.106, 0.085, 0.04], [0.24, 0.107, 0.098, 0.025]], _hair)
	match hair:
		"Bob", "Long":
			for x: float in [-1.0, 1.0]:
				made.box(_at(x * 0.1, 0.13, -0.02), Vector3(0.04, 0.2, 0.1), _hair)
			if hair == "Long":
				_loft(made, [[-0.2, 0.05, 0.022, 0.13], [-0.08, 0.095, 0.034, 0.115], [0.08, 0.1, 0.05, 0.08]], _hair * 0.95)
		"Ponytail":
			made.boulder(_at(0, 0.215, 0.135), Vector3(0.035, 0.035, 0.03), _trim, 0.02)
			made.beam(Vector3(0, 0.215, 0.13), Vector3(0, 0.12, 0.205), 0.03, _hair, 0.044, 6)
			made.beam(Vector3(0, 0.12, 0.205), Vector3(0, -0.08, 0.18), 0.044, _hair, 0.012, 6)
		"Bun":
			made.boulder(_at(0, 0.2, 0.155), Vector3(0.058, 0.055, 0.05), _hair * 1.05, 0.06)
	if _look.style("hat") != "None":
		return
	match hair:
		"Curly":
			_loft(made, [[0.232, 0.105, 0.106, 0.013], [0.285, 0.092, 0.1, 0.004], [0.325, 0.05, 0.06, 0.004]], _hair * 0.92)
			for spot: Vector3 in [Vector3(0, 0.31, -0.03), Vector3(-0.07, 0.285, -0.06), Vector3(0.07, 0.285, -0.06), Vector3(-0.095, 0.24, 0.02),
					Vector3(0.095, 0.24, 0.02), Vector3(-0.05, 0.31, 0.05), Vector3(0.05, 0.31, 0.05), Vector3(0, 0.26, 0.105),
					Vector3(-0.08, 0.19, 0.08), Vector3(0.08, 0.19, 0.08)]:
				made.boulder(_at(spot.x, spot.y, spot.z), Vector3.ONE * 0.058, _hair * (1.0 + 0.6 * (spot.y - 0.26)), 0.15)
		"Swept":
			_loft(made, [[0.235, 0.108, 0.108, 0.012], [0.3, 0.098, 0.115, 0.0], [0.345, 0.06, 0.08, 0.015]], _hair)
			made.box(Transform3D(Basis.from_euler(Vector3(-0.35, 0.0, 0.22)), Vector3(0.015, 0.305, -0.095)), Vector3(0.16, 0.06, 0.07), _hair * 1.08, 0.7)
		_:
			_loft(made, [[0.232, 0.107, 0.108, 0.013], [0.285, 0.1, 0.112, 0.004], [0.335, 0.058, 0.066, 0.004]], _hair)
			if hair in ["Bob", "Long"]:
				made.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.255, -0.112)), Vector3(0.17, 0.05, 0.03), _hair * 1.05)


func _hat(made: LowPoly) -> void:
	var color := _look.color("hat_color")
	var band := _shade(color)
	match _look.style("hat"):
		"Rain hat":
			_loft(made, [[0.195, 0.175, 0.215, 0.045], [0.235, 0.122, 0.142, 0.006], [0.262, 0.115, 0.13, 0.0], [0.33, 0.095, 0.108], [0.37, 0.045, 0.052]], color)
			_loft(made, [[0.232, 0.127, 0.147, 0.006], [0.258, 0.121, 0.136, 0.0]], band)
		"Beanie":
			_loft(made, [[0.23, 0.118, 0.132, 0.006], [0.31, 0.106, 0.118, 0.01], [0.37, 0.06, 0.066, 0.015], [0.385, 0.03, 0.03, 0.015]], color)
			_loft(made, [[0.215, 0.124, 0.138, 0.006], [0.268, 0.123, 0.136, 0.006]], band)
			made.boulder(_at(0, 0.4, 0.015), Vector3.ONE * 0.034, WOOL, 0.12)
		"Flat cap":
			_loft(made, [[0.225, 0.113, 0.127, 0.008], [0.27, 0.13, 0.15, -0.004], [0.31, 0.118, 0.13, 0.008], [0.33, 0.06, 0.07, 0.012]], color)
			made.box(Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.24, -0.155)), Vector3(0.16, 0.022, 0.08), band)
			made.boulder(_at(0, 0.333, 0.012), Vector3(0.016, 0.01, 0.016), band, 0.02)
		"Captain":
			_loft(made, [[0.22, 0.114, 0.128, 0.006], [0.27, 0.116, 0.13, 0.006]], DARK)
			_loft(made, [[0.268, 0.116, 0.13, 0.006], [0.315, 0.142, 0.156, 0.006], [0.345, 0.125, 0.138, 0.01]], color)
			made.box(Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 0.215, -0.15)), Vector3(0.15, 0.018, 0.075), DARK)
			made.box(_at(0, 0.255, -0.133), Vector3(0.04, 0.045, 0.02), BRASS)
			made.beam(Vector3(-0.09, 0.228, -0.105), Vector3(0.09, 0.228, -0.105), 0.008, BRASS, -1.0, 4)
		"Straw hat":
			_loft(made, [[0.222, 0.235, 0.245, 0.006], [0.238, 0.225, 0.235, 0.006]], STRAW)
			_loft(made, [[0.232, 0.12, 0.134, 0.006], [0.325, 0.104, 0.116, 0.006], [0.345, 0.08, 0.09, 0.006]], STRAW * 1.06)
			_loft(made, [[0.24, 0.124, 0.138, 0.006], [0.272, 0.119, 0.132, 0.006]], color)


func _upper_arm() -> ArrayMesh:
	var made := _start(4)
	made.boulder(_at(0, -0.005, 0), Vector3(0.078, 0.07, 0.078), _sleeve * 1.04, 0.03)
	made.beam(Vector3.ZERO, Vector3(0, -UPPER_ARM, 0), 0.07, _sleeve, 0.058, 7)
	if _top == "Striped shirt":
		for y: float in [-0.08, -0.16, -0.24]:
			made.beam(Vector3(0, y, 0), Vector3(0, y - 0.034, 0), 0.071 + y * 0.03, _cloth, -1.0, 7)
	made.boulder(_at(0, -UPPER_ARM, 0), Vector3.ONE * 0.058, _sleeve, 0.02)
	return made.build()


func _forearm() -> ArrayMesh:
	var made := _start(5)
	if _top in ["Raincoat", "Jumper"]:
		made.beam(Vector3.ZERO, Vector3(0, -0.25, 0), 0.057, _sleeve, 0.062 if _top == "Raincoat" else 0.052, 7)
		made.beam(Vector3(0, -0.225, 0), Vector3(0, -0.262, 0), 0.068 if _top == "Raincoat" else 0.056, _trim, -1.0, 7)
	else:
		# Sleeves rolled up to the elbow.
		made.beam(Vector3(0, 0.0, 0), Vector3(0, -0.085, 0), 0.06, _sleeve, 0.063, 7)
		made.beam(Vector3(0, -0.06, 0), Vector3(0, -0.25, 0), 0.047, _skin, 0.037, 7)
	made.beam(Vector3(0, -0.24, 0), Vector3(0, -0.31, 0), 0.036, _skin, 0.036, 6)
	# A closed hand around whatever is at the end of the arm.
	made.box(_at(0, -0.355, 0), Vector3(0.075, 0.1, 0.085), _skin, 0.85)
	made.box(_at(0, -0.34, -0.05), Vector3(0.03, 0.07, 0.03), _skin * 0.95)
	return made.build()


func _thigh() -> ArrayMesh:
	var made := _start(6)
	var color := _cloth if _top == "Dungarees" else _trousers
	made.beam(Vector3(0, 0.01, 0), Vector3(0, -0.13, 0), 0.066, color, 0.09, 7)
	made.beam(Vector3(0, -0.13, 0), Vector3(0, -THIGH, 0), 0.09, color, 0.073, 7)
	made.boulder(_at(0, -THIGH, 0), Vector3.ONE * 0.075, color * 1.08, 0.02)
	return made.build()


func _shin() -> ArrayMesh:
	var made := _start(7)
	made.beam(Vector3.ZERO, Vector3(0, -0.14, 0), 0.072, _cloth if _top == "Dungarees" else _trousers, 0.068, 7)
	made.beam(Vector3(0, -0.1, 0), Vector3(0, -SHIN, 0), 0.085, _boots, 0.062, 7)
	made.beam(Vector3(0, -0.095, 0), Vector3(0, -0.125, 0), 0.09, _shade(_boots), 0.09, 7)
	return made.build()


func _foot() -> ArrayMesh:
	var made := _start(8)
	made.boulder(_at(0, 0, 0), Vector3(0.062, 0.06, 0.066), _boots, 0.02)
	made.box(_at(0, -0.03, -0.055), Vector3(0.105, 0.075, 0.25), _boots, 0.82)
	made.box(_at(0, -0.068, -0.055), Vector3(0.115, 0.024, 0.265), DARK)
	return made.build()


func _belt(made: LowPoly, color: Color) -> void:
	_loft(made, [[-0.02, 0.175, 0.135], [0.04, 0.178, 0.137]], color)
	made.box(_at(0, 0.01, -0.135), Vector3(0.06, 0.065, 0.02), BRASS)


func _buttons(made: LowPoly, heights: Array, color: Color) -> void:
	made.box(_at(0, 0.19, -0.132), Vector3(0.022, 0.4, 0.028), _trim)
	for y: float in heights:
		made.box(_at(0.028, y, -0.144), Vector3(0.026, 0.026, 0.02), color)


## A second tone that also shows on very dark cloth.
static func _shade(color: Color) -> Color:
	return color.lightened(0.18) if color.get_luminance() < 0.2 else color * 0.78


## Eight-sided slices from bottom to top: height, half width, half depth, shift backwards.
static func _loft(made: LowPoly, slices: Array, color: Color) -> void:
	var rings := []
	for slice: Array in slices:
		var ring := PackedVector3Array()
		for i in 8:
			var spoke := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
			ring.append(Vector3(spoke.x * slice[1], slice[0], spoke.y * slice[2] + (slice[3] if slice.size() > 3 else 0.0)) * Vector3(1.05, 1, 1.05))
		rings.append(ring)
	for r in rings.size() - 1:
		var middle := Vector3.ZERO
		for i in 8:
			middle += (rings[r][i] + rings[r + 1][i]) / 16.0
		for i in 8:
			var j := (i + 1) % 8
			var out: Vector3 = (rings[r][i] + rings[r][j] + rings[r + 1][i] + rings[r + 1][j]) / 4.0 - middle
			made.quad(rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], color, Vector3(out.x, 0, out.z))
	for end: Array in [[rings[0], Vector3.DOWN], [rings[-1], Vector3.UP]]:
		var ring: PackedVector3Array = end[0]
		for i in range(1, 7):
			made.triangle(ring[0], ring[i], ring[i + 1], color, end[1])


static func _start(random_seed: int) -> LowPoly:
	var made := LowPoly.new(random_seed)
	made.shade_variation = 0.03
	return made


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
