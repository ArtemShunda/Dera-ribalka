class_name Animals
## Models of the animals in a village, in real metres. They face -Z and stand on y = 0.
## Parts that move are models of their own, which hang from their joint.
## Like the people, they are made of few, large planes and have real eyes.

## Body, neck and tail of each hen.
const HENS: Array[Array] = [
	[Color(0.53, 0.29, 0.17), Color(0.66, 0.39, 0.2), Color(0.25, 0.2, 0.2)], [Color(0.84, 0.79, 0.69), Color(0.88, 0.83, 0.74), Color(0.74, 0.69, 0.6)],
	[Color(0.29, 0.25, 0.25), Color(0.36, 0.3, 0.27), Color(0.21, 0.2, 0.23)], [Color(0.65, 0.44, 0.25), Color(0.76, 0.56, 0.32), Color(0.42, 0.28, 0.19)]]
const COMB := Color(0.72, 0.21, 0.17)
const BEAK := Color(0.84, 0.64, 0.29)
const GULL := Color(0.91, 0.9, 0.86)
const GULL_BACK := Color(0.56, 0.61, 0.65)
const DARK := Color(0.13, 0.12, 0.13)
const DOG := Color(0.47, 0.31, 0.19)
const DOG_SADDLE := Color(0.29, 0.22, 0.18)
const DOG_PALE := Color(0.83, 0.75, 0.61)
const COLLAR := Color(0.62, 0.2, 0.16)
const CAT := Color(0.71, 0.43, 0.21)
const CAT_STRIPE := Color(0.53, 0.29, 0.14)
const CAT_PALE := Color(0.88, 0.8, 0.68)
const PINK := Color(0.76, 0.46, 0.4)

## Lengths of the upper and lower half of a leg. The feet are flat pieces under them.
const DOG_FRONT_LEG := Vector2(0.19, 0.2)
const DOG_BACK_LEG := Vector2(0.18, 0.25)
const HEN_LEG := Vector2(0.075, 0.08)
## Where the outer half of a wing or tail joins the inner one.
const GULL_ELBOW := 0.33
const DOG_NAPE := Vector3(0, 0.14, -0.045)
const DOG_TAIL := Vector3(0, 0.105, 0.125)
const CAT_TAIL := Vector3(0.14, 0.024, 0.045)


## A leg with a joint in the middle, which puts its foot where it is told to.
class Leg extends Node3D:
	var upper := MeshInstance3D.new()
	var lower := MeshInstance3D.new()
	var foot := MeshInstance3D.new()
	var _lengths: Vector2
	## 1 if the joint points forward, -1 if it points back, as a bird's does.
	var _bend: float

	func _init(meshes: Array[ArrayMesh], lengths: Vector2, bend: float, sight := 0.0) -> void:
		_lengths = lengths
		_bend = bend
		var parts: Array[MeshInstance3D] = [upper, lower, foot]
		for i in 3:
			parts[i].mesh = meshes[i]
			parts[i].visibility_range_end = sight
		lower.position.y = -lengths.x
		foot.position.y = -lengths.y
		add_child(upper)
		upper.add_child(lower)
		lower.add_child(foot)

	## Both in the space of the parent. "toes" tips the foot, down if it is positive.
	func reach(hip: Vector3, ankle: Vector3, toes := 0.0) -> void:
		position = hip
		var way := ankle - hip
		var far := clampf(Vector2(way.y, way.z).length(), absf(_lengths.x - _lengths.y) + 0.005, _lengths.x + _lengths.y - 0.0005)
		var aim := atan2(-way.z, -way.y)
		var a := acos(clampf((_lengths.x * _lengths.x + far * far - _lengths.y * _lengths.y) / (2.0 * _lengths.x * far), -1.0, 1.0))
		var b := acos(clampf((_lengths.y * _lengths.y + far * far - _lengths.x * _lengths.x) / (2.0 * _lengths.y * far), -1.0, 1.0))
		upper.rotation.x = aim + _bend * a
		lower.rotation.x = -_bend * (a + b)
		foot.rotation.x = -upper.rotation.x - lower.rotation.x - toes


## Where a foot is during a step: x is how far ahead (-1 to 1), y how high (0 to 1).
## "phase" counts whole strides. On the ground the foot moves back as fast as the body moves on.
static func step(phase: float) -> Vector2:
	var p := fposmod(phase, 1.0)
	if p < 0.5:
		return Vector2(1.0 - 4.0 * p, 0.0)
	var swing := (p - 0.5) * 2.0
	return Vector2(lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, swing)), sin(swing * PI))


static func hen_body(variant: int) -> ArrayMesh:
	var made := _start(200 + variant)
	var colors := HENS[variant % HENS.size()]
	var color: Color = colors[0]
	var tones := [color * 0.96, color, color, color * 1.05, color * 1.08]
	_loft(made, [[Vector3(0, 0.275, 0.16), 0.022, 0.028, tones], [Vector3(0, 0.25, 0.115), 0.052, 0.06, tones], [Vector3(0, 0.215, 0.045), 0.085, 0.085, tones],
			[Vector3(0, 0.202, -0.03), 0.09, 0.09, tones], [Vector3(0, 0.215, -0.09), 0.068, 0.074, tones], [Vector3(0, 0.23, -0.125), 0.032, 0.04, tones]])
	for s: float in [-1.0, 1.0]:
		# The tail stands up like a fan, one half on each side.
		_lens(made, [Vector3(s * 0.012, 0.235, 0.1), Vector3(s * 0.01, 0.315, 0.085), Vector3(s * 0.012, 0.395, 0.135), Vector3(s * 0.02, 0.4, 0.18), Vector3(s * 0.028, 0.37, 0.22),
				Vector3(s * 0.034, 0.315, 0.24), Vector3(s * 0.03, 0.25, 0.19)], Vector3(s * 0.034, 0.3, 0.155), colors[2], s)
		# The folded wing, with the long feathers under it.
		_lens(made, [Vector3(s * 0.09, 0.235, 0.03), Vector3(s * 0.078, 0.258, 0.1), Vector3(s * 0.05, 0.272, 0.175), Vector3(s * 0.066, 0.228, 0.145), Vector3(s * 0.09, 0.182, 0.06)],
				Vector3(s * 0.1, 0.225, 0.08), color.lerp(colors[2], 0.55), s)
		_lens(made, [Vector3(s * 0.079, 0.24, -0.08), Vector3(s * 0.08, 0.268, -0.02), Vector3(s * 0.082, 0.268, 0.06), Vector3(s * 0.092, 0.23, 0.118), Vector3(s * 0.096, 0.186, 0.07),
				Vector3(s * 0.096, 0.166, -0.01), Vector3(s * 0.086, 0.186, -0.07)], Vector3(s * 0.116, 0.222, -0.005), color * 0.88, s)
	return made.build()


## The neck and head, which peck.
static func hen_head(variant: int, is_blinking := false) -> ArrayMesh:
	var made := _start(210 + variant)
	var color: Color = HENS[variant % HENS.size()][1]
	_loft(made, [[Vector3(0, -0.065, 0.035), 0.066, 0.066, color * 0.92], [Vector3(0, -0.01, 0.018), 0.06, 0.06, color * 0.97], [Vector3(0, 0.05, -0.008), 0.041, 0.043, color],
			[Vector3(0, 0.1, -0.026), 0.03, 0.033, color], [Vector3(0, 0.135, -0.034), 0.026, 0.028, color]], Vector3.UP)
	_loft(made, [[Vector3(0, 0.135, 0.004), 0.017, 0.02, color], [Vector3(0, 0.138, -0.022), 0.032, 0.034, color], [Vector3(0, 0.138, -0.056), 0.03, 0.031, color], [Vector3(0, 0.132, -0.08), 0.014, 0.017, color * 0.96]])
	_loft(made, [[Vector3(0, 0.134, -0.072), 0.013, 0.013, BEAK], [Vector3(0, 0.13, -0.094), 0.009, 0.01, BEAK], [Vector3(0, 0.12, -0.116), 0.002, 0.003, BEAK * 0.9]], Vector3.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		_lens(made, [Vector3(0, 0.152, -0.082), Vector3(0, 0.176, -0.086), Vector3(0, 0.174, -0.071), Vector3(0, 0.196, -0.066), Vector3(0, 0.186, -0.05), Vector3(0, 0.203, -0.036),
				Vector3(0, 0.188, -0.024), Vector3(0, 0.194, -0.004), Vector3(0, 0.17, 0.006), Vector3(0, 0.155, -0.01)], Vector3(s * 0.009, 0.165, -0.042), COMB, s)
		_lens(made, [Vector3(s * 0.007, 0.118, -0.082), Vector3(s * 0.007, 0.095, -0.09), Vector3(s * 0.007, 0.078, -0.081), Vector3(s * 0.007, 0.09, -0.068), Vector3(s * 0.007, 0.115, -0.064)],
				Vector3(s * 0.015, 0.093, -0.079), COMB, s)
		var eye := _look_at(made, Vector3(s * 0.2, 0.144, -0.068), Vector3(0, 0.144, -0.046))
		_bird_eye(made, eye, 0.0098, Color(0.86, 0.5, 0.17), COMB * 1.05, color * 0.85, is_blinking)
	return made.build()


## The thigh, the shank and the toes.
static func hen_leg(variant: int) -> Array[ArrayMesh]:
	var color: Color = HENS[variant % HENS.size()][0]
	var thigh := _start(212)
	_loft(thigh, [[Vector3(0, 0.03, 0), 0.034, 0.05, color * 0.95], [Vector3(0, -0.03, 0), 0.028, 0.036, color * 0.92], [Vector3(0, -HEN_LEG.x, 0), 0.011, 0.012, color * 0.88]], Vector3.ZERO, 6)
	var shank := _start(213)
	_loft(shank, [[Vector3(0, 0.008, 0), 0.0095, 0.0105, BEAK], [Vector3(0, -HEN_LEG.y, 0), 0.0075, 0.0085, BEAK]], Vector3.ZERO, 5)
	return [thigh.build(), shank.build(), _toes(214, 0.012, 0.052, false)]


## A hut for hens, with a ladder up to its hatch in +Z.
static func coop(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(220, ground)
	made.stand_at(0, 0, 0.0, Vector2(0.7, 0.6))
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.42, 0.42]:
			made.box(_at(x, 0.05, z), Vector3(0.09, 0.9, 0.09), Houses.TIMBER)
	var wall := Houses.POOR_WALLS[0]
	made.box(_at(0, 0.8, 0), Vector3(1.24, 0.66, 1.0), wall)
	for side in 4:
		var turn := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(0, 0.8, 0))
		var half := 0.62 if side % 2 == 0 else 0.5
		var out := 0.5 if side % 2 == 0 else 0.62
		for i in 4:
			made.box(turn * _at(0, -0.245 + i * 0.163, out), Vector3(half * 2.0, 0.15, 0.035), wall * [0.84, 1.06, 0.93, 1.12][(i + side) % 4])
		made.box(turn * _at(half, 0, out), Vector3(0.08, 0.7, 0.08), Houses.TIMBER * 1.1)
	# Thatch in three layers, held down by poles.
	made.roof(_at(0, 1.1, 0), Vector3(1.3, 0.4, 1.02), Houses.POOR_ROOFS[1], wall * 0.8)
	var straw := Houses.POOR_ROOFS[1]
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.78, 1.04, 0)
		var ridge := Vector3(0, 1.56, 0)
		var up := (ridge - foot).normalized()
		for row in 3:
			for i in 7:
				var spot := foot.lerp(ridge, row / 3.0) + Vector3(0, 0.03, (i - 3) * 0.188)
				made.plank(spot - up * (0.05 + 0.03 * ((i * 5 + row) % 3)), spot + up * 0.36, 0.186, 0.075, Vector3(side * 0.6, 1.1, 0), straw * [0.86, 1.05, 0.95, 1.14, 0.9][(i * 3 + row * 2) % 5])
		made.beam(foot.lerp(ridge, 0.45) + Vector3(side * 0.03, 0.09, -0.7), foot.lerp(ridge, 0.45) + Vector3(side * 0.03, 0.09, 0.7), 0.022, Houses.TIMBER, -1.0, 4)
	for i in 5:
		made.box(_at(0, 1.6 + 0.01 * (i % 2), (i - 2) * 0.27), Vector3(0.3, 0.09, 0.28), straw * (0.8 if i % 2 else 0.9), 0.7)
	made.box(_at(-0.17, 0.72, 0.515), Vector3(0.3, 0.42, 0.04), DARK)
	for side: float in [-1.0, 1.0]:
		made.box(_at(-0.17 + side * 0.17, 0.74, 0.53), Vector3(0.045, 0.5, 0.05), Houses.TIMBER * 1.15)
	# The hatch is pulled up in the morning.
	made.box(_at(-0.17, 1.02, 0.545), Vector3(0.33, 0.16, 0.03), wall * 1.15)
	made.box(_at(0.33, 0.86, 0.515), Vector3(0.26, 0.2, 0.04), DARK)
	for i in 3:
		made.box(_at(0.26 + i * 0.07, 0.86, 0.54), Vector3(0.015, 0.22, 0.015), Houses.IRON)
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(-0.17, 0.25, 0.83)), Vector3(0.24, 0.035, 0.86), IslandProps.GREY_WOOD)
	for i in 4:
		made.box(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(-0.17, 0.13 + 0.12 * i, 1.02 - 0.142 * i)), Vector3(0.24, 0.03, 0.03), Houses.TIMBER)
	# A bowl of grain.
	made.stand_at(0.75, 1.0, 0.0, Vector2(0.2, 0.2))
	made.column(_at(0, -0.03, 0), 0.14, 0.2, 0.11, 7, IslandProps.GREY_WOOD * 0.9)
	made.column(_at(0, 0.07, 0), 0.165, 0.165, 0.02, 7, BEAK * 0.95)
	made.base = Transform3D.IDENTITY
	return made.build()


static func gull_body() -> ArrayMesh:
	var made := _start(230)
	var back := [GULL_BACK, GULL_BACK, GULL, GULL * 0.98, GULL * 0.96]
	_loft(made, [[Vector3(0, 0.137, 0.29), 0.044, 0.006, GULL], [Vector3(0, 0.138, 0.2), 0.03, 0.02, GULL], [Vector3(0, 0.13, 0.12), 0.047, 0.043, back], [Vector3(0, 0.124, 0.02), 0.064, 0.06, back],
			[Vector3(0, 0.124, -0.07), 0.064, 0.062, back], [Vector3(0, 0.132, -0.125), 0.044, 0.047, GULL], [Vector3(0, 0.138, -0.15), 0.02, 0.022, GULL]])
	return made.build()


## The neck and head. Turns on the shoulders, at (0, 0.145, -0.1).
static func gull_head(is_blinking := false) -> ArrayMesh:
	var made := _start(233)
	_loft(made, [[Vector3(0, -0.045, 0.014), 0.036, 0.045, GULL], [Vector3(0, 0.01, -0.002), 0.042, 0.048, GULL], [Vector3(0, 0.045, -0.02), 0.038, 0.041, GULL], [Vector3(0, 0.075, -0.027), 0.034, 0.036, GULL]], Vector3.UP)
	_loft(made, [[Vector3(0, 0.072, 0.024), 0.02, 0.022, GULL], [Vector3(0, 0.08, -0.004), 0.038, 0.038, GULL], [Vector3(0, 0.08, -0.045), 0.036, 0.035, GULL], [Vector3(0, 0.073, -0.075), 0.019, 0.021, GULL]])
	_loft(made, [[Vector3(0, 0.074, -0.066), 0.012, 0.0145, BEAK * 1.08], [Vector3(0, 0.07, -0.108), 0.0085, 0.012, BEAK * 1.08], [Vector3(0, 0.066, -0.124), 0.006, 0.01, BEAK * 1.05], [Vector3(0, 0.055, -0.135), 0.002, 0.004, BEAK]], Vector3.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		# The red spot under the tip of the bill.
		made.triangle(Vector3(s * 0.0095, 0.068, -0.098), Vector3(s * 0.0088, 0.066, -0.114), Vector3(s * 0.006, 0.057, -0.107), COMB, Vector3(s, -0.4, 0))
		var eye := _look_at(made, Vector3(s * 0.2, 0.09, -0.075), Vector3(0, 0.087, -0.044))
		_bird_eye(made, eye, 0.0108, Color(0.88, 0.76, 0.42), BEAK * Color(1.0, 0.8, 0.7), GULL * 0.84, is_blinking)
	return made.build()


## Turns at (0, 0.1, 0).
static func gull_legs() -> ArrayMesh:
	var made := _start(231)
	for s: float in [-1.0, 1.0]:
		_loft(made, [[Vector3(s * 0.03, 0.0, 0.0), 0.019, 0.022, GULL], [Vector3(s * 0.03, -0.03, 0.0), 0.009, 0.01, GULL]], Vector3.ZERO, 6)
		_loft(made, [[Vector3(s * 0.03, -0.02, 0.0), 0.007, 0.008, BEAK], [Vector3(s * 0.03, -0.09, 0.0), 0.006, 0.007, BEAK]], Vector3.ZERO, 5)
		made.base = Transform3D(Basis.IDENTITY, Vector3(s * 0.03, -0.1, 0))
		_put_toes(made, 0.01, 0.05, true)
		made.base = Transform3D.IDENTITY
	return made.build()


## The inner half of a wing, spread out to +X from the shoulder. The outer half joins it at GULL_ELBOW.
static func gull_wing(side: float) -> ArrayMesh:
	var made := _start(232)
	_wing(made, [[0.0, -0.075, -0.02, 0.07, 0.1], [0.17, -0.1, -0.045, 0.062, 0.093], [GULL_ELBOW, -0.12, -0.06, 0.04, 0.072]], side, [GULL_BACK, GULL_BACK])
	return made.build()


static func gull_wing_tip(side: float) -> ArrayMesh:
	var made := _start(234)
	_wing(made, [[-0.014, -0.119, -0.06, 0.041, 0.073], [0.24, -0.052, -0.01, 0.045, 0.066], [0.43, 0.075, 0.085, 0.098, 0.105]], side, [GULL_BACK, DARK])
	return made.build()


## A wing folded along the back.
static func gull_folded_wing(s: float) -> ArrayMesh:
	var made := _start(235)
	_lens(made, [Vector3(s * 0.03, 0.155, 0.15), Vector3(s * 0.012, 0.162, 0.25), Vector3(s * -0.004, 0.158, 0.345), Vector3(s * 0.018, 0.143, 0.27), Vector3(s * 0.04, 0.128, 0.17)], Vector3(s * 0.036, 0.149, 0.2), DARK, s)
	_lens(made, [Vector3(s * 0.06, 0.155, -0.1), Vector3(s * 0.058, 0.18, -0.05), Vector3(s * 0.044, 0.187, 0.05), Vector3(s * 0.03, 0.165, 0.18), Vector3(s * 0.042, 0.128, 0.215), Vector3(s * 0.058, 0.108, 0.12),
			Vector3(s * 0.069, 0.106, 0.01), Vector3(s * 0.066, 0.12, -0.08)], Vector3(s * 0.088, 0.147, 0.03), GULL_BACK, s)
	return made.build()


static func dog_body() -> ArrayMesh:
	var made := _start(240)
	var tones := [DOG_SADDLE, DOG_SADDLE * 1.1, DOG, DOG, DOG_PALE * 0.92]
	_loft(made, [[Vector3(0, 0.468, 0.325), 0.05, 0.058, DOG], [Vector3(0, 0.468, 0.27), 0.092, 0.098, tones], [Vector3(0, 0.462, 0.17), 0.1, 0.104, tones], [Vector3(0, 0.456, 0.05), 0.1, 0.11, tones],
			[Vector3(0, 0.44, -0.1), 0.118, 0.142, tones], [Vector3(0, 0.44, -0.21), 0.112, 0.142, [DOG_SADDLE, DOG, DOG, DOG_PALE, DOG_PALE]], [Vector3(0, 0.455, -0.285), 0.07, 0.095, [DOG, DOG, DOG_PALE, DOG_PALE, DOG_PALE]]])
	return made.build()


## With the collar. Stands on the shoulders, at (0, 0.52, -0.23).
static func dog_neck() -> ArrayMesh:
	var made := _start(246)
	var neck := [DOG_SADDLE, DOG_SADDLE * 1.1, DOG, DOG_PALE, DOG_PALE]
	# Upwards, so the first of the five colours is the nape and the last the throat.
	_loft(made, [[Vector3(0, -0.075, 0.03), 0.098, 0.112, neck], [Vector3(0, 0.0, 0.0), 0.085, 0.093, neck], [Vector3(0, 0.075, -0.035), 0.066, 0.072, neck], [Vector3(0, 0.15, -0.065), 0.058, 0.062, neck]])
	_loft(made, [[Vector3(0, 0.028, -0.013), 0.083, 0.09, COLLAR], [Vector3(0, 0.055, -0.026), 0.0775, 0.083, COLLAR]])
	_lens(made, [Vector3(-0.012, 0.022, -0.108), Vector3(0.012, 0.022, -0.108), Vector3(0.014, 0.004, -0.11), Vector3(0, -0.01, -0.111), Vector3(-0.014, 0.004, -0.11)], Vector3(0, 0.007, -0.116), BEAK, 0.0)
	return made.build()


## Turns on the neck, at DOG_NAPE.
static func dog_head(is_blinking := false) -> ArrayMesh:
	var made := _start(241)
	made.base = Transform3D(Basis.IDENTITY, -DOG_NAPE)
	# The skull, then the muzzle with a white blaze running up between the eyes.
	var blaze := [DOG_PALE, DOG, DOG, DOG, DOG_PALE]
	_loft(made, [[Vector3(0, 0.165, 0.012), 0.044, 0.046, DOG], [Vector3(0, 0.178, -0.03), 0.076, 0.072, DOG], [Vector3(0, 0.178, -0.085), 0.079, 0.072, blaze], [Vector3(0, 0.166, -0.13), 0.058, 0.058, blaze],
			[Vector3(0, 0.15, -0.155), 0.043, 0.044, DOG_PALE], [Vector3(0, 0.143, -0.215), 0.035, 0.036, DOG_PALE], [Vector3(0, 0.145, -0.238), 0.022, 0.024, DOG_PALE]])
	_loft(made, [[Vector3(0, 0.166, -0.212), 0.016, 0.012, DARK * 1.2], [Vector3(0, 0.166, -0.236), 0.02, 0.016, DARK * 1.2], [Vector3(0, 0.162, -0.249), 0.01, 0.009, DARK * 1.2]], Vector3.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		# The mouth: a thin line that turns up a little at the corner.
		var mouth := [Vector3(s * 0.0225, 0.1335, -0.2395), Vector3(s * 0.0362, 0.13, -0.214), Vector3(s * 0.0435, 0.134, -0.163)]
		for i in 2:
			made.quad(mouth[i], mouth[i + 1], mouth[i + 1] + Vector3(0, 0.0045, 0), mouth[i] + Vector3(0, 0.0045, 0), DARK * 1.6, Vector3(s, 0, -0.3))
		# Ears that stand up and fold over.
		var ear := [Vector3(s * 0.03, 0.238, -0.07), Vector3(s * 0.071, 0.212, -0.012), Vector3(s * 0.063, 0.278, -0.062), Vector3(s * 0.098, 0.252, -0.026), Vector3(s * 0.112, 0.178, -0.088)]
		for up: float in [-1.0, 1.0]:
			made.quad(ear[0], ear[1], ear[3], ear[2], DOG_SADDLE * 1.1 if up > 0.0 else PINK * 0.6, Vector3(-s * 0.4, 0.4, 1) * up)
			made.triangle(ear[2], ear[3], ear[4], DOG_SADDLE if up > 0.0 else DOG_SADDLE * 0.7, Vector3(s, 0.3, -0.4) * up)
		var eye := made.base.affine_inverse() * _look_at(made, Vector3(s * 0.105, 0.2, -0.4) - DOG_NAPE, Vector3(s * 0.048, 0.193, -0.1) - DOG_NAPE)
		var spot := eye * Transform3D(Basis(Vector3.BACK, s * -0.25), Vector3(s * -0.001, 0.0265, 0.001))
		_patch(made, spot, _oval(Vector2(0.0125, 0.0068), 7), 0.002, DOG_PALE)
		_eye(made, eye, s, Vector2(0.0172, 0.0108), 0.0124, Vector2(0.0066, 0.0066), Color(0.45, 0.26, 0.12), DOG * 0.6, is_blinking)
	return made.build()


## Upper half, lower half and paw.
static func dog_leg(is_front: bool) -> Array[ArrayMesh]:
	var upper := _start(242)
	var lower := _start(243)
	if is_front:
		_loft(upper, [[Vector3(0, 0.08, 0.01), 0.04, 0.075, DOG], [Vector3(0, 0.0, 0.008), 0.045, 0.068, DOG], [Vector3(0, -0.1, 0.006), 0.034, 0.045, DOG], [Vector3(0, -DOG_FRONT_LEG.x, 0), 0.029, 0.033, DOG]])
		_loft(lower, [[Vector3(0, 0.012, 0), 0.029, 0.033, DOG], [Vector3(0, -0.06, 0.004), 0.026, 0.03, DOG], [Vector3(0, -DOG_FRONT_LEG.y, 0), 0.025, 0.028, DOG_PALE]])
	else:
		_loft(upper, [[Vector3(0, 0.07, 0.03), 0.035, 0.07, DOG], [Vector3(0, 0.0, 0.015), 0.047, 0.09, DOG], [Vector3(0, -0.09, 0.012), 0.043, 0.068, DOG], [Vector3(0, -DOG_BACK_LEG.x, 0), 0.027, 0.032, DOG]])
		_loft(lower, [[Vector3(0, 0.008, 0.0), 0.026, 0.031, DOG], [Vector3(0, -0.06, 0.03), 0.028, 0.034, DOG], [Vector3(0, -0.125, 0.046), 0.022, 0.026, DOG], [Vector3(0, -DOG_BACK_LEG.y, 0), 0.024, 0.027, DOG_PALE]])
	var paw := _start(244)
	_loft(paw, [[Vector3(0, 0.0, 0.034), 0.024, 0.022, DOG_PALE], [Vector3(0, 0.004, 0.0), 0.033, 0.03, DOG_PALE], [Vector3(0, -0.002, -0.036), 0.036, 0.024, DOG_PALE], [Vector3(0, -0.01, -0.058), 0.024, 0.013, DOG_PALE]])
	return [upper.build(), lower.build(), paw.build()]


## The half of the tail at the body, or the one at the end, which joins it at DOG_TAIL.
static func dog_tail(is_end: bool) -> ArrayMesh:
	var made := _start(245)
	if is_end:
		_loft(made, [[Vector3(0, -0.01, -0.008), 0.034, 0.036, DOG_SADDLE], [Vector3(0, 0.07, 0.03), 0.034, 0.04, DOG], [Vector3(0, 0.14, 0.012), 0.024, 0.028, DOG_PALE], [Vector3(0, 0.19, -0.03), 0.004, 0.005, DOG_PALE]], Vector3.ZERO, 6)
	else:
		_loft(made, [[Vector3(0, -0.03, -0.04), 0.026, 0.028, DOG_SADDLE], [Vector3(0, 0.05, 0.065), 0.028, 0.03, DOG_SADDLE], [DOG_TAIL, 0.034, 0.036, DOG_SADDLE]], Vector3.ZERO, 6)
	return made.build()


## Sitting upright, with its front paws together.
static func cat_body() -> ArrayMesh:
	var made := _start(250)
	# From the ground up: the first colour is the back, the last the chest.
	var plain := [CAT, CAT, CAT, CAT, CAT_PALE]
	var stripe := [CAT_STRIPE, CAT_STRIPE, CAT_STRIPE, CAT, CAT_PALE]
	_loft(made, [[Vector3(0, 0.0, 0.065), 0.084, 0.104, plain], [Vector3(0, 0.05, 0.062), 0.104, 0.122, plain], [Vector3(0, 0.105, 0.05), 0.1, 0.11, stripe], [Vector3(0, 0.13, 0.04), 0.094, 0.102, plain],
			[Vector3(0, 0.17, 0.02), 0.083, 0.087, stripe], [Vector3(0, 0.192, 0.01), 0.077, 0.08, plain], [Vector3(0, 0.23, -0.008), 0.065, 0.067, stripe], [Vector3(0, 0.25, -0.016), 0.06, 0.062, plain],
			[Vector3(0, 0.305, -0.032), 0.047, 0.05, plain]], Vector3.UP)
	for s: float in [-1.0, 1.0]:
		# Haunches, hind paws, front legs and front paws.
		_loft(made, [[Vector3(s * 0.066, 0.05, 0.13), 0.026, 0.03, CAT], [Vector3(s * 0.078, 0.062, 0.075), 0.044, 0.06, CAT], [Vector3(s * 0.076, 0.056, 0.01), 0.04, 0.054, CAT], [Vector3(s * 0.068, 0.036, -0.035), 0.022, 0.03, CAT]])
		_loft(made, [[Vector3(s * 0.076, 0.014, 0.0), 0.022, 0.018, CAT_PALE], [Vector3(s * 0.074, 0.014, -0.05), 0.024, 0.018, CAT_PALE], [Vector3(s * 0.073, 0.01, -0.066), 0.015, 0.01, CAT_PALE]])
		_loft(made, [[Vector3(s * 0.038, 0.19, -0.035), 0.03, 0.034, CAT], [Vector3(s * 0.034, 0.11, -0.064), 0.026, 0.028, CAT], [Vector3(s * 0.031, 0.05, -0.076), 0.021, 0.022, CAT_PALE], [Vector3(s * 0.031, 0.005, -0.078), 0.021, 0.022, CAT_PALE]])
		_loft(made, [[Vector3(s * 0.031, 0.015, -0.068), 0.024, 0.02, CAT_PALE], [Vector3(s * 0.031, 0.015, -0.106), 0.026, 0.019, CAT_PALE], [Vector3(s * 0.031, 0.01, -0.12), 0.017, 0.01, CAT_PALE]])
	return made.build()


## Turns on the neck, at (0, 0.28, -0.04).
static func cat_head(is_blinking := false) -> ArrayMesh:
	var made := _start(251)
	var crown := [CAT_STRIPE, CAT, CAT, CAT, CAT_PALE]
	_loft(made, [[Vector3(0, 0.05, 0.05), 0.036, 0.034, CAT], [Vector3(0, 0.056, 0.02), 0.066, 0.056, crown], [Vector3(0, 0.055, -0.025), 0.073, 0.058, crown], [Vector3(0, 0.052, -0.056), 0.066, 0.05, crown], [Vector3(0, 0.05, -0.069), 0.055, 0.037, CAT]])
	# The muzzle: two round cheeks and a chin.
	for s: float in [-1.0, 1.0]:
		_loft(made, [[Vector3(s * 0.014, 0.03, -0.062), 0.021, 0.017, CAT_PALE], [Vector3(s * 0.0135, 0.029, -0.08), 0.0175, 0.0145, CAT_PALE], [Vector3(s * 0.012, 0.029, -0.088), 0.01, 0.008, CAT_PALE]])
	_loft(made, [[Vector3(0, 0.014, -0.055), 0.022, 0.012, CAT_PALE], [Vector3(0, 0.014, -0.078), 0.013, 0.009, CAT_PALE]])
	_lens(made, [Vector3(-0.0095, 0.0435, -0.083), Vector3(0.0095, 0.0435, -0.083), Vector3(0.0, 0.032, -0.09)], Vector3(0, 0.0395, -0.0925), PINK, 0.0)
	for s: float in [-1.0, 1.0]:
		# Ears, open to the front.
		var ear := [Vector3(s * 0.014, 0.1, -0.02), Vector3(s * 0.068, 0.074, -0.016), Vector3(s * 0.046, 0.085, 0.022), Vector3(s * 0.058, 0.152, -0.004)]
		made.triangle(ear[0], ear[2], ear[3], CAT, Vector3(-s, 0.2, 0.6))
		made.triangle(ear[1], ear[2], ear[3], CAT * 0.95, Vector3(s, 0, 0.6))
		made.triangle(ear[0], ear[1], ear[3], CAT, Vector3(0, 0, -1))
		var middle: Vector3 = (ear[0] + ear[1] + ear[3]) / 3.0
		made.triangle(middle.lerp(ear[0], 0.6) + Vector3(0, 0, -0.0015), middle.lerp(ear[1], 0.6) + Vector3(0, 0, -0.0015), middle.lerp(ear[3], 0.6) + Vector3(0, 0, -0.0015), PINK, Vector3(0, 0, -1))
		var eye := _look_at(made, Vector3(s * 0.03, 0.064, -0.3), Vector3(s * 0.03, 0.0635, 0.0))
		eye.basis = eye.basis * Basis(Vector3.BACK, s * 0.16)
		_eye(made, eye, s, Vector2(0.0158, 0.0115), 0.0122, Vector2(0.0042, 0.0082), Color(0.6, 0.66, 0.26), CAT_STRIPE * 0.7, is_blinking)
	return made.build()


## The tail lies around the paws. The end joins it at CAT_TAIL, and flicks.
static func cat_tail(is_end: bool) -> ArrayMesh:
	var made := _start(252)
	if is_end:
		_loft(made, [[Vector3(-0.001, 0, 0.012), 0.022, 0.022, CAT], [Vector3(-0.002, 0, -0.045), 0.022, 0.022, CAT_STRIPE], [Vector3(-0.012, 0, -0.065), 0.0215, 0.0215, CAT], [Vector3(-0.034, 0, -0.112), 0.02, 0.02, CAT_PALE],
				[Vector3(-0.075, -0.004, -0.148), 0.006, 0.006, CAT_PALE]], Vector3.ZERO, 6, true)
	else:
		_loft(made, [[Vector3(0.02, 0.028, 0.165), 0.022, 0.022, CAT], [Vector3(0.07, 0.024, 0.172), 0.023, 0.023, CAT], [Vector3(0.118, 0.024, 0.135), 0.023, 0.023, CAT_STRIPE], [Vector3(0.132, 0.024, 0.1), 0.023, 0.023, CAT], [CAT_TAIL, 0.022, 0.022, CAT]],
				Vector3.ZERO, 6, true)
	return made.build()


static func _start(random_seed: int) -> LowPoly:
	var made := LowPoly.new(random_seed)
	made.shade_variation = 0.02
	made.has_even_faces = false
	return made


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## A closed skin over rings along a path. Each slice is [middle, half width, half height, color]. The color of
## the skin from there to the next slice can also be five: top, upper side, side, lower side and underside.
## "facing" makes all rings lie across that way instead of across the path, "is_lying" is for paths that wind sideways.
static func _loft(made: LowPoly, slices: Array, facing := Vector3.ZERO, sides := 8, is_lying := false) -> void:
	var whole: Vector3 = slices[-1][0] - slices[0][0]
	var rings: Array[PackedVector3Array] = []
	for i in slices.size():
		var middle: Vector3 = slices[i][0]
		var way: Vector3 = facing if facing else slices[mini(i + 1, slices.size() - 1)][0] - slices[maxi(i - 1, 0)][0]
		way = way.normalized()
		var across := way.cross(Vector3.UP).normalized() if is_lying else Vector3.RIGHT
		var up := across.cross(way).normalized()
		if not is_lying and whole.z > absf(whole.y):
			up = -up
		var ring := PackedVector3Array()
		# As wide and high as asked for, although the corners lie beside the middle of the sides.
		var grow := 1.0 / cos(PI / sides)
		for k in sides:
			var spoke := Vector2.from_angle(TAU * (k + 0.5) / sides) * grow
			ring.append(middle + across * spoke.x * float(slices[i][1]) + up * spoke.y * float(slices[i][2]))
		rings.append(ring)
	for r in rings.size() - 1:
		var middle: Vector3 = (slices[r][0] + slices[r + 1][0]) * 0.5
		for k in sides:
			var j := (k + 1) % sides
			var out := (rings[r][k] + rings[r][j] + rings[r + 1][k] + rings[r + 1][j]) * 0.25 - middle
			made.quad(rings[r][k], rings[r][j], rings[r + 1][j], rings[r + 1][k], _tone(slices[r][3], k, sides), out)
	for end: Array in [[0, 1], [-1, -2]]:
		var ring := rings[end[0]]
		for k in range(1, sides - 1):
			made.triangle(ring[0], ring[k], ring[k + 1], _tone(slices[end[0]][3], k, sides), slices[end[0]][0] - slices[end[1]][0])


static func _tone(colors: Variant, k: int, sides: int) -> Color:
	if colors is Color:
		return colors
	var height := sin(TAU * (k + 1.0) / sides)
	return colors[0 if height > 0.9 else 1 if height > 0.3 else 2 if height > -0.3 else 3 if height > -0.9 else 4]


## A flat piece that bulges towards one point, such as a folded wing. "s" is the side it faces, 0 for the front.
static func _lens(made: LowPoly, outline: Array, top: Vector3, color: Color, s: float) -> void:
	var out := Vector3(s, 0, 0) if s else Vector3.FORWARD
	var middle := Vector3.ZERO
	for point: Vector3 in outline:
		middle += point / outline.size()
	for i in outline.size():
		var a: Vector3 = outline[i]
		var b: Vector3 = outline[(i + 1) % outline.size()]
		made.triangle(a, b, top, color, out)
		made.triangle(a, b, middle, color * 0.8, -out)


## Half a wing. Each section is [distance from the body, front edge, thickest place, end of the grey, white edge].
static func _wing(made: LowPoly, sections: Array, s: float, colors: Array) -> void:
	for i in sections.size() - 1:
		var points := []
		for section: Array in [sections[i], sections[i + 1]]:
			var x: float = s * section[0]
			points.append([Vector3(x, 0, section[1]), Vector3(x, 0.014 * minf(1.0, (section[4] - section[1]) * 7.0), section[2]), Vector3(x, 0.002, section[3]), Vector3(x, -0.002, section[4])])
		for k in 3:
			var color: Color = GULL if k == 2 and colors[i] != DARK else colors[i]
			made.quad(points[0][k], points[0][k + 1], points[1][k + 1], points[1][k], color, Vector3.UP)
		made.quad(points[0][0], points[0][3], points[1][3], points[1][0], GULL * 0.95 if colors[i] != DARK else DARK * 1.5, Vector3.DOWN)


static func _toes(random_seed: int, height: float, reach: float, is_webbed: bool) -> ArrayMesh:
	var made := _start(random_seed)
	_put_toes(made, height, reach, is_webbed)
	return made.build()


## A bird's foot on the ground, "height" under the joint for hens and above y = 0 for gulls.
static func _put_toes(made: LowPoly, height: float, reach: float, is_webbed: bool) -> void:
	var low := 0.0 if is_webbed else -height
	var tips: Array[Vector3] = []
	for turn: float in [-0.5, 0.0, 0.5]:
		var way := Vector3(sin(turn), 0, -cos(turn))
		tips.append(way * reach * (1.1 if turn == 0.0 else 1.0) + Vector3(0, low + 0.003, 0))
	tips.append(Vector3(0, low + 0.003, reach * 0.45))
	for tip in tips:
		made.beam(Vector3(0, low + height * 0.75, 0), tip, 0.0075, BEAK, 0.0035, 4)
	if is_webbed:
		for i in 2:
			made.triangle(Vector3(0, low + height, 0), tips[i], tips[i + 1], BEAK * 0.92, Vector3.UP)


## The place on what has been built so far that is hit from "from" towards "to", facing outwards (-Z).
static func _look_at(made: LowPoly, from: Vector3, to: Vector3) -> Transform3D:
	var points: PackedVector3Array = made._solid[0]
	var normals: PackedVector3Array = made._solid[1]
	var nearest := INF
	var at := to
	var out := (from - to).normalized()
	for i in range(0, points.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, to - from, points[i], points[i + 1], points[i + 2])
		if hit != null and from.distance_to(hit) < nearest:
			nearest = from.distance_to(hit)
			at = hit
			out = normals[i]
	return Transform3D(Basis.looking_at(out, Vector3.UP), at)


static func _oval(size: Vector2, sides: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in sides:
		points.append(Vector2.from_angle(TAU * i / sides) * size)
	return points


static func _patch(made: LowPoly, at: Transform3D, points: Array[Vector2], ahead: float, color: Color) -> void:
	for i in range(1, points.size() - 1):
		made.triangle(at * Vector3(points[0].x, points[0].y, -ahead), at * Vector3(points[i].x, points[i].y, -ahead), at * Vector3(points[i + 1].x, points[i + 1].y, -ahead), color, -at.basis.z)


## The skin between two outlines with as many points each.
static func _between(made: LowPoly, at: Transform3D, outer: Array[Vector2], inner: Array[Vector2], ahead: Vector2, color: Color) -> void:
	for i in outer.size():
		var j := (i + 1) % outer.size()
		made.quad(at * Vector3(outer[i].x, outer[i].y, -ahead.x), at * Vector3(outer[j].x, outer[j].y, -ahead.x), at * Vector3(inner[j].x, inner[j].y, -ahead.y),
				at * Vector3(inner[i].x, inner[i].y, -ahead.y), color, -at.basis.z)


## The eye of a dog or cat: white, iris, pupil and a dark rim, thicker above, so that it looks calm.
static func _eye(made: LowPoly, at: Transform3D, s: float, size: Vector2, iris: float, pupil: Vector2, color: Color, rim: Color, is_closed: bool) -> void:
	var count := 12
	var edge: Array[Vector2] = []
	var white: Array[Vector2] = []
	var ring: Array[Vector2] = []
	for i in count:
		var spoke := Vector2.from_angle(TAU * i / count)
		# Pointed at both corners, the outer one a little higher.
		var lift := spoke.x * s * 0.0015
		var opening := size * Vector2(spoke.x, signf(spoke.y) * pow(absf(spoke.y), 1.25)) + Vector2(0, lift)
		# The upper lid hangs a little.
		opening.y -= maxf(spoke.y, 0.0) * size.y * 0.2
		if is_closed:
			opening.y = lift - size.y * 0.45 * (1.0 - spoke.x * spoke.x) + spoke.y * 0.001
		white.append(opening)
		if is_closed:
			edge.append(Vector2(spoke.x * size.x * 1.12, spoke.y * size.y * 0.85 + lift))
			ring.append(Vector2.ZERO)
			continue
		edge.append(Vector2(spoke.x * size.x * 1.17, maxf(spoke.y, 0.0) * size.y * 1.3 + minf(spoke.y, 0.0) * size.y * 1.18 + lift))
		# The lids cover what of the iris is higher than the opening.
		ring.append(Vector2(spoke.x * iris, clampf(spoke.y * iris, -size.y * 0.88, size.y * 0.66)))
	if is_closed:
		_between(made, at, edge, white, Vector2(0.001, 0.004), rim)
		_patch(made, at, white, 0.004, rim * 0.6)
		return
	_between(made, at, edge, white, Vector2(0.001, 0.0035), rim)
	_between(made, at, white, ring, Vector2(0.003, 0.0035), Folk.EYE_WHITE)
	_between(made, at, ring, _oval(pupil, count), Vector2(0.0035, 0.0042), color)
	_patch(made, at, _oval(pupil, count), 0.0042, Folk.PUPIL)
	made.triangle(at * Vector3(0.0012, 0.0072, -0.0052), at * Vector3(0.0056, 0.0056, -0.0052), at * Vector3(0.0022, 0.0022, -0.0052), Color(1, 1, 0.97), -at.basis.z)


## A round eye with a bare rim and a lid over the top of it.
static func _bird_eye(made: LowPoly, at: Transform3D, size: float, color: Color, rim: Color, lid: Color, is_closed: bool) -> void:
	var count := 10
	_between(made, at, _oval(Vector2.ONE * size * 1.35, count), _oval(Vector2.ONE * size, count), Vector2(0.0002, 0.0022), rim)
	if is_closed:
		_patch(made, at, _oval(Vector2.ONE * size, count), 0.0022, lid)
		return
	_between(made, at, _oval(Vector2.ONE * size, count), _oval(Vector2.ONE * size * 0.52, count), Vector2(0.0022, 0.003), color)
	_patch(made, at, _oval(Vector2.ONE * size * 0.52, count), 0.003, Folk.PUPIL)
	made.triangle(at * Vector3(0.0, size * 0.42, -0.0038), at * Vector3(size * 0.32, size * 0.3, -0.0038), at * Vector3(size * 0.08, size * 0.05, -0.0038), Color(1, 1, 0.97), -at.basis.z)
	var brow: Array[Vector2] = [Vector2(-1.3, 0.3), Vector2(-0.8, 1.05), Vector2(0, 1.4), Vector2(0.8, 1.05), Vector2(1.3, 0.3), Vector2(0.7, 0.58), Vector2(0, 0.7), Vector2(-0.7, 0.58)]
	for i in 3:
		made.quad(at * _brow(brow[i], size), at * _brow(brow[i + 1], size), at * _brow(brow[[7, 6, 5][i]], size), at * _brow(brow[[0, 7, 6][i]], size), lid, -at.basis.z)
	made.triangle(at * _brow(brow[3], size), at * _brow(brow[4], size), at * _brow(brow[5], size), lid, -at.basis.z)


static func _brow(point: Vector2, size: float) -> Vector3:
	return Vector3(point.x * size, point.y * size, -0.0034)


## Whether something that blinks now and then has its eyes shut.
static func is_blinking(time: float) -> bool:
	return fmod(time, 4.3) < 0.13 or fmod(time + 1.0, 11.7) < 0.13
