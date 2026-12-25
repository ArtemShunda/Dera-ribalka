class_name Animals
## Models of the animals in a village, in real metres. They face -Z and stand on y = 0.
## Parts that move are models of their own, which hang from their joint.

const HENS: Array[Color] = [Color(0.52, 0.29, 0.17), Color(0.83, 0.77, 0.66), Color(0.27, 0.22, 0.21), Color(0.62, 0.4, 0.22)]
const COMB := Color(0.68, 0.19, 0.15)
const BEAK := Color(0.82, 0.62, 0.27)
const GULL := Color(0.9, 0.89, 0.85)
const GULL_BACK := Color(0.55, 0.59, 0.62)
const DARK := Color(0.13, 0.12, 0.13)
const DOG := Color(0.4, 0.29, 0.2)
const DOG_PALE := Color(0.74, 0.65, 0.52)
const CAT := Color(0.6, 0.37, 0.19)
const CAT_PALE := Color(0.82, 0.74, 0.62)


static func hen_body(variant: int) -> ArrayMesh:
	var made := _start(200 + variant)
	var color := HENS[variant % HENS.size()]
	made.boulder(_at(0, 0.2, 0.0), Vector3(0.095, 0.1, 0.14), color, 0.06)
	made.beam(Vector3(0, 0.23, 0.08), Vector3(0, 0.36, 0.19), 0.06, color * 0.85, 0.035, 5)
	for side: float in [-1.0, 1.0]:
		made.boulder(_at(side * 0.085, 0.21, 0.02), Vector3(0.025, 0.06, 0.1), color * 0.88, 0.05)
		made.beam(Vector3(side * 0.04, 0.0, 0.0), Vector3(side * 0.04, 0.14, 0.01), 0.011, BEAK, -1.0, 4)
		made.box(_at(side * 0.04, 0.008, -0.025), Vector3(0.045, 0.014, 0.075), BEAK)
	return made.build()


## The neck and head, which peck.
static func hen_head(variant: int) -> ArrayMesh:
	var made := _start(210 + variant)
	var color := HENS[variant % HENS.size()]
	made.beam(Vector3(0, -0.03, 0.02), Vector3(0, 0.13, -0.05), 0.06, color * 1.06, 0.038, 6)
	made.boulder(_at(0, 0.145, -0.055), Vector3(0.04, 0.042, 0.045), color * 1.06, 0.04)
	made.beam(Vector3(0, 0.14, -0.09), Vector3(0, 0.13, -0.135), 0.016, BEAK, 0.003, 4)
	made.box(_at(0, 0.195, -0.055), Vector3(0.014, 0.045, 0.07), COMB)
	made.box(_at(0, 0.105, -0.092), Vector3(0.018, 0.035, 0.016), COMB)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.036, 0.155, -0.07), Vector3(0.008, 0.013, 0.013), DARK)
	return made.build()


## A hut for hens, with a ladder up to its hatch in +Z.
static func coop(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(220, ground)
	made.stand_at(0, 0, 0.0, Vector2(0.7, 0.6))
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.42, 0.42]:
			made.box(_at(x, 0.05, z), Vector3(0.09, 0.9, 0.09), Houses.TIMBER)
	var wall := Houses.POOR_WALLS[0]
	made.box(_at(0, 0.8, 0), Vector3(1.24, 0.66, 1.0), wall)
	for x: float in [-0.35, 0.0, 0.35]:
		made.box(_at(x, 0.8, 0.0), Vector3(0.03, 0.62, 1.03), wall * 0.78)
	made.roof(_at(0, 1.12, 0), Vector3(1.55, 0.42, 1.3), Houses.POOR_ROOFS[1], wall * 0.9)
	made.box(_at(-0.17, 0.72, 0.51), Vector3(0.3, 0.42, 0.04), DARK)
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
	made.beam(Vector3(0, 0.13, -0.17), Vector3(0, 0.12, 0.12), 0.055, GULL, 0.065, 6)
	made.beam(Vector3(0, 0.12, 0.12), Vector3(0, 0.12, 0.33), 0.065, GULL, 0.02, 6)
	made.boulder(_at(0, 0.17, -0.2), Vector3(0.05, 0.05, 0.06), GULL * 1.03, 0.04)
	made.beam(Vector3(0, 0.165, -0.24), Vector3(0, 0.15, -0.325), 0.018, BEAK * 1.1, 0.006, 4)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.043, 0.185, -0.225), Vector3(0.01, 0.014, 0.014), DARK)
	return made.build()


static func gull_legs() -> ArrayMesh:
	var made := _start(231)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.03, 0.0, 0.0), Vector3(side * 0.03, 0.09, 0.0), 0.009, BEAK, -1.0, 4)
		made.box(_at(side * 0.03, 0.006, -0.02), Vector3(0.035, 0.012, 0.06), BEAK)
	return made.build()


## A wing, spread out to +X from the shoulder, or folded along the back.
static func gull_wing(side: float, is_folded: bool) -> ArrayMesh:
	var made := _start(232)
	if is_folded:
		made.box(Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(side * 0.055, 0.15, 0.09)), Vector3(0.035, 0.09, 0.36), GULL_BACK, 0.7)
		made.box(_at(side * 0.03, 0.14, 0.33), Vector3(0.025, 0.035, 0.16), DARK)
		return made.build()
	var spots := [Vector3(0, 0, -0.08), Vector3(0, 0, 0.1), Vector3(side * 0.36, 0.05, -0.12), Vector3(side * 0.36, 0.05, 0.07),
			Vector3(side * 0.62, 0.015, -0.02), Vector3(side * 0.62, 0.015, 0.085), Vector3(side * 0.78, 0.0, 0.1)]
	for up: Vector3 in [Vector3.UP, Vector3.DOWN]:
		var color := GULL_BACK if up.y > 0.0 else GULL
		made.quad(spots[0], spots[1], spots[3], spots[2], color, up)
		made.quad(spots[2], spots[3], spots[5], spots[4], color, up)
		made.triangle(spots[4], spots[5], spots[6], DARK, up)
	return made.build()


static func dog_body() -> ArrayMesh:
	var made := _start(240)
	made.beam(Vector3(0, 0.44, -0.24), Vector3(0, 0.45, 0.05), 0.135, DOG, 0.115, 7)
	made.beam(Vector3(0, 0.45, 0.05), Vector3(0, 0.45, 0.3), 0.115, DOG, 0.1, 7)
	made.boulder(_at(0, 0.41, -0.26), Vector3(0.1, 0.12, 0.08), DOG_PALE, 0.05)
	return made.build()


## Hangs from the neck, at (0, 0.52, -0.25).
static func dog_head() -> ArrayMesh:
	var made := _start(241)
	made.beam(Vector3(0, -0.04, 0.03), Vector3(0, 0.12, -0.08), 0.09, DOG, 0.07, 6)
	made.boulder(_at(0, 0.17, -0.12), Vector3(0.082, 0.08, 0.1), DOG, 0.04)
	made.box(_at(0, 0.14, -0.235), Vector3(0.07, 0.065, 0.13), DOG_PALE, 0.8)
	made.box(_at(0, 0.165, -0.3), Vector3(0.034, 0.026, 0.02), DARK)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.04, 0.195, -0.205), Vector3(0.016, 0.02, 0.02), DARK)
		made.box(Transform3D(Basis(Vector3.BACK, side * 0.25), Vector3(side * 0.088, 0.165, -0.09)), Vector3(0.025, 0.12, 0.075), DOG * 0.7)
	return made.build()


static func dog_leg() -> ArrayMesh:
	var made := _start(242)
	made.beam(Vector3(0, 0.03, 0), Vector3(0, -0.2, 0.01), 0.05, DOG, 0.032, 5)
	made.beam(Vector3(0, -0.2, 0.01), Vector3(0, -0.38, 0), 0.032, DOG_PALE, 0.028, 5)
	made.box(_at(0, -0.385, -0.02), Vector3(0.06, 0.035, 0.09), DOG_PALE)
	return made.build()


static func dog_tail() -> ArrayMesh:
	var made := _start(243)
	made.beam(Vector3.ZERO, Vector3(0, 0.13, 0.13), 0.03, DOG, 0.028, 5)
	made.beam(Vector3(0, 0.13, 0.13), Vector3(0, 0.27, 0.13), 0.028, DOG_PALE, 0.008, 5)
	return made.build()


## Sitting upright, with its front paws together.
static func cat_body() -> ArrayMesh:
	var made := _start(250)
	made.boulder(_at(0, 0.09, 0.07), Vector3(0.105, 0.1, 0.13), CAT, 0.05)
	made.beam(Vector3(0, 0.08, 0.05), Vector3(0, 0.27, -0.035), 0.095, CAT, 0.06, 7)
	made.boulder(_at(0, 0.17, -0.055), Vector3(0.045, 0.075, 0.035), CAT_PALE, 0.05)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.035, 0.17, -0.045), Vector3(side * 0.03, 0.01, -0.075), 0.028, CAT, 0.022, 5)
		made.box(_at(side * 0.03, 0.013, -0.09), Vector3(0.04, 0.026, 0.055), CAT_PALE)
	return made.build()


## Turns on the neck, at (0, 0.28, -0.04).
static func cat_head() -> ArrayMesh:
	var made := _start(251)
	made.boulder(_at(0, 0.055, -0.02), Vector3(0.068, 0.058, 0.06), CAT, 0.03)
	made.box(_at(0, 0.035, -0.075), Vector3(0.05, 0.034, 0.03), CAT_PALE, 0.8)
	made.box(_at(0, 0.047, -0.091), Vector3(0.016, 0.012, 0.01), COMB)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.031, 0.07, -0.074), Vector3(0.014, 0.02, 0.014), DARK)
		made.column(_at(side * 0.04, 0.095, -0.005), 0.026, 0.0, 0.06, 4, CAT * 0.85)
	return made.build()


static func cat_tail() -> ArrayMesh:
	var made := _start(252)
	made.beam(Vector3.ZERO, Vector3(0.11, -0.01, 0.05), 0.022, CAT, 0.022, 5)
	made.beam(Vector3(0.11, -0.01, 0.05), Vector3(0.18, 0.0, -0.06), 0.022, CAT * 0.8, 0.014, 5)
	return made.build()


static func _start(random_seed: int) -> LowPoly:
	var made := LowPoly.new(random_seed)
	made.shade_variation = 0.035
	return made


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
