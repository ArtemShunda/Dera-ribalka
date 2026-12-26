class_name IslandProps
## Models for everything that stands on an island, in real metres.
## The same models are used from the boat (shrunk) and ashore (full size).
##
## "ground" tells the height of the ground around a model. Buildings have deep foundations;
## everything loose next to them must be placed with stand_at(), or it floats on a slope.

const WOOD := Color(0.42, 0.3, 0.2)
const DARK_WOOD := Color(0.27, 0.19, 0.15)
const GREY_WOOD := Color(0.45, 0.4, 0.35)
const PLASTER := Color(0.8, 0.75, 0.63)
const RED := Color(0.58, 0.21, 0.15)
const SLATE := Color(0.27, 0.3, 0.34)
const STONE := Color(0.47, 0.45, 0.43)
const LAMP := Color(1.0, 0.8, 0.45)
const RUNE := Color(0.45, 0.9, 0.78)


static func pine(green: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 10)
	var rng := _random(variant + 10)
	var height := 7.0 + rng.randf_range(-0.8, 1.2)
	made.column(_at(0, -0.6, 0), 0.24, 0.12, height * 0.6, 6, DARK_WOOD)
	var layers := 4
	for i in layers:
		var t := float(i) / layers
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
		made.column(Transform3D(tilt, Vector3(0, height * (0.2 + t * 0.62), 0)),
				lerpf(1.9, 0.75, t), 0.05, height * lerpf(0.36, 0.26, t), 7, green * lerpf(0.8, 1.2, t))
	return made.build()


static func dead_tree(variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 30)
	var rng := _random(variant + 30)
	var top := Vector3(rng.randf_range(-0.7, 0.7), 5.0, rng.randf_range(-0.7, 0.7))
	made.beam(Vector3(0, -0.6, 0), top * 0.55, 0.24, GREY_WOOD, 0.15, 6)
	made.beam(top * 0.55, top + Vector3(0.12, 0.5, -0.08), 0.15, GREY_WOOD * 1.06, 0.012, 6)
	for i in 5:
		var root := Vector2.from_angle(i * 1.257 + 0.4)
		made.beam(Vector3(root.x * 0.08, 0.55, root.y * 0.08), Vector3(root.x * 0.55, -0.15, root.y * 0.55), 0.12, GREY_WOOD * 0.9, 0.06, 4)
	for i in 6:
		var start := top * rng.randf_range(0.35, 0.85)
		var out := Vector2.from_angle(i * 2.4 + rng.randf()) * rng.randf_range(0.8, 1.7)
		var elbow := start + Vector3(out.x, 0.5, out.y) * 0.6
		made.beam(start, elbow, 0.09, GREY_WOOD, 0.06, 4)
		made.beam(elbow, elbow + Vector3(out.x * 0.4, 0.8, out.y * 0.4), 0.06, GREY_WOOD, 0.01, 4)
		made.beam(elbow, elbow + Vector3(out.y * 0.35 + out.x * 0.3, 0.25, out.y * 0.3 - out.x * 0.35), 0.035, GREY_WOOD * 0.95, 0.008, 4)
	return made.build()


static func bush(green: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 50)
	# Dark and wide below, with lighter clumps of leaves on top.
	made.boulder(_at(0.1, 0.18, 0.05), Vector3(0.92, 0.5, 0.8), green * 0.95, 0.18)
	for clump: Array in [[Vector3(-0.35, 0.5, 0.18), 0.5, 1.2], [Vector3(0.22, 0.62, -0.2), 0.54, 1.3], [Vector3(0.3, 0.38, 0.42), 0.42, 1.42],
			[Vector3(-0.3, 0.42, -0.42), 0.42, 1.1], [Vector3(0.92, 0.2, 0.28), 0.46, 1.36], [Vector3(-0.05, 0.86, 0.08), 0.34, 1.5]]:
		made.boulder(_at(clump[0].x, clump[0].y, clump[0].z), Vector3(clump[1], clump[1] * 0.82, clump[1]), green * clump[2], 0.24)
	return made.build()


static func rock(color: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 70)
	# Deep enough that nobody sees under it on a slope.
	made.boulder(_at(0, 0.07, 0), Vector3(1.0, 0.86, 0.85), color, 0.28)
	if variant % 2 == 0:
		made.boulder(_at(0.95, -0.06, 0.35), Vector3(0.5, 0.45, 0.55), color * 0.9, 0.25)
	return made.build()


## A spire of layered rock that rises from the sea.
static func sea_stack(color: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 90)
	var rng := _random(variant + 90)
	var spot := Vector3(0, -1.2, 0)
	var width := 1.0
	for i in 4:
		var height := rng.randf_range(0.7, 1.05)
		var top := width * rng.randf_range(0.72, 0.9)
		made.column(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), spot), width, top, height, 7, color * [0.75, 0.95, 1.12, 0.9][i])
		spot += Vector3(rng.randf_range(-0.12, 0.12), height, rng.randf_range(-0.12, 0.12))
		width = top * rng.randf_range(0.82, 1.02)
	made.boulder(Transform3D(Basis.IDENTITY, spot), Vector3(width, 0.35, width), color, 0.2)
	made.boulder(_at(1.1, -0.35, 0.5), Vector3(0.5, 0.55, 0.45), color * 0.8, 0.25)
	# The part under water.
	made.column(_at(0, -6.0, 0), 1.9, 1.02, 4.9, 7, color * 0.7)
	return made.build()


static func grass_tuft(green: Color) -> ArrayMesh:
	var made := LowPoly.new(5)
	for i in 5:
		var out := Vector2.from_angle(i * 1.257)
		var side := Vector3(-out.y, 0, out.x) * 0.06
		var foot := Vector3(out.x, 0, out.y) * 0.08
		var tip := Vector3(out.x * 0.28, 0.42 + 0.1 * (i % 3), out.y * 0.28)
		var color := green * (1.15 + 0.12 * (i % 3))
		# Two sides, so a blade is never invisible.
		made.triangle(foot - side, foot + side, tip, color, Vector3(out.x, 0.3, out.y))
		made.triangle(foot - side, foot + side, tip, color, Vector3(-out.x, -0.3, -out.y))
	return made.build()


static func flower(petals: Color) -> ArrayMesh:
	var made := LowPoly.new(13)
	made.column(_at(0, -0.08, 0), 0.016, 0.011, 0.44, 3, Color(0.3, 0.4, 0.2))
	var middle := Vector3(0, 0.35, 0)
	for i in 5:
		var out := Vector3(cos(i * TAU / 5.0), 0, sin(i * TAU / 5.0))
		var side := Vector3(-out.z, 0, out.x) * 0.052
		for facing: float in [1.0, -1.0]:
			made.quad(middle, middle + out * 0.075 + side + Vector3(0, 0.03, 0), middle + out * 0.135 + Vector3(0, 0.035, 0), middle + out * 0.075 - side + Vector3(0, 0.03, 0),
					petals * (1.0 if facing > 0.0 else 0.75), Vector3(0, facing, 0))
	made.column(_at(0, 0.35, 0), 0.034, 0.02, 0.035, 5, Color(0.72, 0.54, 0.22))
	# Two leaves by the foot.
	for side: float in [-1.0, 1.0]:
		for facing: float in [1.0, -1.0]:
			made.quad(Vector3(0, 0.02, 0), Vector3(side * 0.07, 0.1, 0.03), Vector3(side * 0.15, 0.13, 0), Vector3(side * 0.07, 0.1, -0.03), Color(0.3, 0.4, 0.2), Vector3(0, facing, 0))
	return made.build()


static func fallen_log(variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 14)
	_log(made, Vector3(-1.9, 0.25, 0), Vector3(1.9, 0.3, 0.2), 0.32, 0.25)
	for branch: Array in [[Vector3(0.6, 0.4, 0), Vector3(0.95, 0.72, 0.6), 0.09], [Vector3(-0.5, 0.35, -0.1), Vector3(-0.75, 0.62, -0.5), 0.07], [Vector3(1.3, 0.42, 0.1), Vector3(1.45, 0.72, -0.02), 0.05]]:
		made.beam(branch[0], branch[1], branch[2], WOOD * 0.95, branch[2] * 0.6, 5, WOOD * 1.4)
	# Moss that hugs the bark, and what grows in the shade below.
	for patch: Array in [[-0.85, 0.42], [-0.35, 0.24], [0.95, 0.3]]:
		made.boulder(_at(patch[0], 0.5, 0.06), Vector3(patch[1], 0.08, 0.2), Color(0.3, 0.37, 0.2), 0.16)
	for i in 3:
		made.column(_at(-1.45 + i * 0.13, 0.3 + 0.07 * (i % 2), 0.31), 0.03, 0.09, 0.035, 6, Color(0.62, 0.5, 0.36))
	return made.build()


## A felled trunk with the pale wood showing at both ends.
static func _log(made: LowPoly, from: Vector3, to: Vector3, thick: float, end_thick := -1.0) -> void:
	var end := thick if end_thick < 0.0 else end_thick
	made.beam(from, to, thick, WOOD * 0.86, end, 8, WOOD * 1.3)
	var along := (to - from).normalized()
	for cut: Array in [[from, -along, thick], [to, along, end]]:
		# The rings of its years.
		made.beam(cut[0], cut[0] + cut[1] * 0.012, cut[2] * 0.66, WOOD * 1.08, -1.0, 8)
		made.beam(cut[0], cut[0] + cut[1] * 0.02, cut[2] * 0.52, WOOD * 1.42, -1.0, 8)
		made.beam(cut[0], cut[0] + cut[1] * 0.028, cut[2] * 0.16, WOOD * 0.9, -1.0, 6)


static func stump() -> ArrayMesh:
	var made := LowPoly.new(16)
	made.column(_at(0, -0.3, 0), 0.42, 0.34, 0.5, 9, DARK_WOOD)
	made.column(_at(0, 0.2, 0), 0.34, 0.31, 0.35, 9, DARK_WOOD * 1.12, false, WOOD * 1.3)
	for i in 6:
		var out := Vector2.from_angle(i * 1.05 + 0.3 * (i % 2))
		made.beam(Vector3(out.x * 0.24, 0.22, out.y * 0.24), Vector3(out.x * 0.62, -0.12, out.y * 0.62), 0.1, DARK_WOOD * (0.95 + 0.08 * (i % 3)), 0.05, 5)
	made.column(_at(0, 0.55, 0), 0.21, 0.21, 0.012, 9, WOOD * 1.08)
	made.column(_at(0, 0.55, 0), 0.16, 0.16, 0.02, 9, WOOD * 1.42)
	made.column(_at(0, 0.55, 0), 0.05, 0.05, 0.028, 6, WOOD * 0.9)
	# The splinter where it broke off at last.
	for i in 3:
		made.beam(Vector3(-0.24 + i * 0.03, 0.5, -0.1 + i * 0.09), Vector3(-0.26 + i * 0.03, 0.7 + 0.08 * (i % 2), -0.1 + i * 0.09), 0.035, WOOD * 1.2, 0.006, 4)
	made.boulder(_at(0.26, 0.36, 0.16), Vector3(0.09, 0.13, 0.09), Color(0.3, 0.37, 0.2), 0.2)
	return made.build()


static func driftwood(variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 18)
	var pale := GREY_WOOD * 1.25
	made.beam(Vector3(-1.2, 0.1, 0), Vector3(0.3, 0.2, 0.15), 0.13, pale, 0.11, 5)
	made.beam(Vector3(0.3, 0.2, 0.15), Vector3(1.4, 0.3 + variant * 0.25, -0.2), 0.11, pale, 0.03, 5)
	made.beam(Vector3(0.2, 0.2, 0.15), Vector3(0.7, 0.45, 0.8), 0.06, pale, 0.02, 4)
	return made.build()


static func pebbles(color: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 20)
	var rng := _random(variant + 20)
	for i in 6:
		var spoke := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 1.1)
		var size := rng.randf_range(0.07, 0.22)
		made.boulder(_at(spoke.x, size * 0.18, spoke.y), Vector3(size, size * 0.6, size * 0.85), color * rng.randf_range(0.8, 1.15), 0.15)
	return made.build()


## Runs from the origin along +Z. The deck's surface is at y = 0.
static func jetty(length: float, width: float, legs: float) -> ArrayMesh:
	var made := LowPoly.new(3)
	made.shade_variation = 0.12
	var rng := _random(3)
	var plank := width * 0.17
	var count := int(length / plank)
	for i in count:
		var z := (i + 0.5) * length / count
		var turn := Basis(Vector3.UP, rng.randf_range(-0.035, 0.035))
		made.box(Transform3D(turn, Vector3(rng.randf_range(-0.03, 0.03) * width, -0.03 * width, z)),
				Vector3(width * rng.randf_range(0.96, 1.05), 0.06 * width, plank * 0.86), WOOD)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * width * 0.36, -0.11 * width, length * 0.5), Vector3(0.08 * width, 0.1 * width, length), DARK_WOOD)
	for post in jetty_posts(length, width):
		var tall := width * rng.randf_range(0.12, 0.4)
		made.column(_at(post.x, -legs, post.z), 0.07 * width, 0.06 * width, legs + tall, 6, DARK_WOOD)
	return made.build()


## Where the posts of a jetty pass the deck.
static func jetty_posts(length: float, width: float) -> PackedVector3Array:
	var posts := PackedVector3Array()
	var pairs := maxi(int(length / (width * 1.7)), 2)
	for i in pairs + 1:
		for side: float in [-1.0, 1.0]:
			posts.append(Vector3(side * width * 0.53, 0, length * i / pairs * 0.985 + 0.02))
	return posts


static func lantern_post(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(4, ground)
	made.box(_at(0, 0.75, 0), Vector3(0.15, 3.5, 0.15), DARK_WOOD, 0.86)
	made.box(_at(0, 0.02, 0), Vector3(0.25, 0.3, 0.25), DARK_WOOD * 1.2, 0.8)
	made.column(_at(0, 2.5, 0), 0.12, 0.02, 0.1, 4, SLATE)
	made.beam(Vector3(-0.14, 2.38, 0), Vector3(0.62, 2.42, 0), 0.045, DARK_WOOD * 1.1, -1.0, 4)
	made.beam(Vector3(0.05, 1.98, 0), Vector3(0.34, 2.38, 0), 0.032, DARK_WOOD * 1.1, -1.0, 4)
	# The lantern: glass between four bars, under a lid, on a ring.
	made.beam(Vector3(0.5, 2.42, 0), Vector3(0.5, 2.32, 0), 0.014, SLATE * 0.8, -1.0, 4)
	made.box(_at(0.5, 2.05, 0), Vector3(0.21, 0.32, 0.21), LAMP, 0.88, true)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			made.beam(Vector3(0.5 + x * 0.115, 1.87, z * 0.115), Vector3(0.5 + x * 0.1, 2.22, z * 0.1), 0.014, SLATE * 0.75, -1.0, 4)
	made.box(_at(0.5, 2.215, 0), Vector3(0.28, 0.035, 0.28), SLATE)
	made.column(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.5, 2.23, 0)), 0.18, 0.05, 0.1, 4, SLATE)
	made.box(_at(0.5, 1.86, 0), Vector3(0.28, 0.045, 0.28), SLATE)
	return made.build()


## The middle of the glass at the top of the lighthouse.
const LIGHTHOUSE_LAMP := Vector3(0, 16.9, 0)


static func lighthouse(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(6, ground)
	made.column(_at(0, -2.0, 0), 4.1, 3.6, 2.68, 10, STONE * 0.75)
	var rng := _random(6)
	for row in 3:
		for i in 20:
			var turn := Basis(Vector3.UP, TAU * (i + 0.5 * (row % 2)) / 20.0)
			made.box(Transform3D(turn, turn * Vector3(0, 0.46 - row * 0.46, 3.55 + row * 0.1)), Vector3(1.1 + row * 0.04, 0.44, 0.4), STONE * rng.randf_range(0.82, 1.1), 0.97)
	made.column(_at(0, 0.55, 0), 3.7, 3.7, 0.15, 20, STONE * 1.08)
	# The tower, in painted bands.
	var height := 0.7
	for i in 6:
		var low := lerpf(3.0, 1.9, i / 6.0)
		var high := lerpf(3.0, 1.9, (i + 1) / 6.0)
		made.column(_at(0, height, 0), low, high, 2.5, 10, RED if i % 2 == 1 else PLASTER)
		height += 2.5
	# Where the paint came off, one sees the bricks.
	for patch: Array in [[2.1, 2.4], [4.9, 7.9], [3.6, 11.6], [0.9, 8.7], [5.6, 3.9], [2.7, 13.7]]:
		var radius := lerpf(3.0, 1.9, (patch[1] - 0.7) / 15.0) * cos(PI / 10.0)
		var turn := Basis(Vector3.UP, floorf(patch[0] / TAU * 10.0) * TAU / 10.0) * Basis(Vector3.RIGHT, -0.073)
		for brick: Vector2 in [Vector2(-0.24, 0.0), Vector2(0.2, 0.0), Vector2(-0.03, 0.2), Vector2(0.38, 0.2), Vector2(0.0, -0.2)]:
			made.box(Transform3D(turn, turn * Vector3(brick.x, 0, radius) + Vector3(0, patch[1] + brick.y, 0)), Vector3(0.4, 0.17, 0.07), Color(0.44, 0.3, 0.24) * rng.randf_range(0.85, 1.12))
	made.column(_at(0, height - 0.5, 0), 2.0, 2.8, 0.6, 10, STONE)
	for i in 10:
		var out := Vector2.from_angle(TAU * i / 10.0)
		made.beam(Vector3(out.x * 1.92, height - 0.95, out.y * 1.92), Vector3(out.x * 2.72, height + 0.08, out.y * 2.72), 0.09, DARK_WOOD * 1.2, -1.0, 4)
	made.column(_at(0, height + 0.1, 0), 2.9, 2.9, 0.15, 10, DARK_WOOD)
	for i in 10:
		var spoke := Vector2.from_angle(TAU * i / 10.0) * 2.7
		var next := Vector2.from_angle(TAU * (i + 1) / 10.0) * 2.7
		made.column(_at(spoke.x, height + 0.2, spoke.y), 0.05, 0.05, 1.0, 4, SLATE)
		made.beam(Vector3(spoke.x, height + 1.2, spoke.y), Vector3(next.x, height + 1.2, next.y), 0.05, SLATE, -1.0, 4)
		made.beam(Vector3(spoke.x, height + 0.72, spoke.y), Vector3(next.x, height + 0.72, next.y), 0.03, SLATE, -1.0, 4)
	made.column(_at(0, height + 0.25, 0), 1.35, 1.35, 1.9, 8, LAMP, true)
	for i in 8:
		var spoke := Vector2.from_angle(TAU * i / 8.0) * 1.38
		made.column(_at(spoke.x, height + 0.25, spoke.y), 0.08, 0.08, 1.9, 4, SLATE)
		var next := Vector2.from_angle(TAU * (i + 1) / 8.0) * 1.38
		for y: float in [0.32, 1.2, 2.08]:
			made.beam(Vector3(spoke.x, height + y, spoke.y), Vector3(next.x, height + y, next.y), 0.045, SLATE, -1.0, 4)
		# Seams of the roof.
		made.beam(Vector3(spoke.x, height + 2.15, spoke.y) * Vector3(1.38, 1, 1.38), Vector3(spoke.x * 0.09, height + 3.66, spoke.y * 0.09), 0.045, RED * 0.75, 0.03, 4)
	made.column(_at(0, height + 2.12, 0), 1.96, 1.92, 0.1, 8, SLATE)
	made.column(_at(0, height + 2.15, 0), 1.9, 0.12, 1.5, 8, RED)
	made.boulder(_at(0, height + 3.72, 0), Vector3.ONE * 0.17, SLATE, 0.02)
	made.column(_at(0, height + 3.6, 0), 0.06, 0.03, 1.2, 4, SLATE)
	# Door and windows face +Z, where the trail arrives.
	made.box(_at(0, 1.75, 2.85), Vector3(1.4, 2.3, 0.5), DARK_WOOD)
	for i in 4:
		made.box(_at(-0.375 + i * 0.25, 1.65, 3.0), Vector3(0.235, 1.95, 0.35), WOOD * (1.08 if i % 2 else 0.92))
	for y: float in [1.1, 2.2]:
		made.box(_at(-0.12, y, 3.185), Vector3(0.7, 0.08, 0.03), SLATE * 0.75)
	made.box(_at(0.36, 1.62, 3.2), Vector3(0.06, 0.18, 0.06), Color(0.62, 0.46, 0.22))
	# Dressed stones around the door.
	for side: float in [-1.0, 1.0]:
		for i in 5:
			made.box(_at(side * 0.78, 0.94 + i * 0.44, 2.95), Vector3(0.36 if i % 2 else 0.26, 0.42, 0.52), STONE * (1.15 if i % 2 else 1.02))
	made.box(_at(0, 3.04, 2.9), Vector3(1.95, 0.3, 0.62), STONE * 1.12)
	Houses.wall_lantern(made, _at(1.12, 2.5, 2.75))
	made.box(_at(0, -0.4, 3.9), Vector3(2.0, 2.2, 1.4), STONE)
	for i in 3:
		var y := 5.0 + i * 4.1
		var front := lerpf(3.0, 1.9, (y - 0.7) / 15.0) * 0.96
		made.box(_at(0, y, front - 0.05), Vector3(0.75, 1.1, 0.3), DARK_WOOD)
		made.box(_at(0, y, front + 0.06), Vector3(0.5, 0.85, 0.16), LAMP, 1.0, true)
		made.box(_at(0, y, front + 0.12), Vector3(0.05, 0.85, 0.07), DARK_WOOD)
		made.box(_at(0, y + 0.08, front + 0.12), Vector3(0.5, 0.05, 0.07), DARK_WOOD)
		made.box(_at(0, y - 0.6, front + 0.08), Vector3(0.95, 0.13, 0.4), STONE * 1.1)
		made.box(_at(0, y + 0.62, front + 0.05), Vector3(0.95, 0.16, 0.36), STONE * 1.1)
	Houses.steps(made, _at(0, 0.7, 4.6), 2.0)
	return made.build()


static func cabin(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(7, ground)
	var plan := Houses.Plan.new()
	plan.size = Vector3(6.4, 2.9, 7.4)
	plan.wall = WOOD
	plan.paint = Houses.PAINTS[2]
	plan.has_canopy = false
	Houses.house(made, plan)
	# Log ends at the corners.
	for x: float in [-3.25, 3.25]:
		for z: float in [-3.75, 3.75]:
			made.column(_at(x, -1.0, z), 0.2, 0.18, 4.0, 6, DARK_WOOD)
	# Porch.
	made.box(_at(0, 0.11, 4.9), Vector3(5.94, 0.3, 2.34), DARK_WOOD)
	for i in 16:
		made.box(_at(-2.8125 + i * 0.375, 0.26, 4.9), Vector3(0.35, 0.08, 2.4), GREY_WOOD * [0.88, 1.04, 0.95, 1.1][i * 3 % 4])
	made.box(_at(0, -0.9, 4.9), Vector3(5.7, 1.8, 2.2), STONE)
	Houses.steps(made, _at(0, 0.3, 6.1), 1.9)
	for x: float in [-2.8, 2.8]:
		made.column(_at(x, 0.2, 5.9), 0.11, 0.1, 2.5, 5, DARK_WOOD)
		made.beam(Vector3(x, 2.0, 5.9), Vector3(x * 0.78, 2.6, 5.9), 0.06, DARK_WOOD * 1.15, -1.0, 4)
	made.box(_at(0, 2.66, 5.9), Vector3(6.1, 0.16, 0.16), DARK_WOOD * 1.1)
	for i in 6:
		var x := -2.9 + i * 1.16
		made.beam(Vector3(x, 3.12, 3.7), Vector3(x, 2.62, 6.2), 0.06, DARK_WOOD, -1.0, 4)
	Houses.tile_slope(made, Vector3(0, 2.7, 6.28), Vector3(0, 3.24, 3.64), Vector3.RIGHT, 6.4, SLATE, Vector2i(11, 5))
	# Firewood along the wall.
	made.stand_at(4.0, -1.2, 0.0, Vector2(0.6, 1.2))
	for row in 3:
		for i in 7 - row:
			var z := -1.02 + i * 0.34 + row * 0.17
			made.beam(Vector3(-0.5, 0.12 + row * 0.28, z), Vector3(0.5, 0.12 + row * 0.28, z), 0.16, WOOD * (0.8 + 0.08 * ((i + row * 2) % 4)), -1.0, 6, WOOD * 1.4)
	barrel(made, -4.6, 2.0)
	return made.build()


## A shed for nets and boats, next to the jetty.
static func shed(ground := Callable(), is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(8, ground)
	var plan := Houses.Plan.new()
	plan.size = Vector3(4.2, 2.5, 5.2)
	plan.wall = GREY_WOOD
	plan.tiles = Houses.ROOFS[1]
	plan.paint = Houses.PAINTS[0]
	if is_poor:
		plan.is_worn = true
		plan.tiles = Houses.POOR_ROOFS[0]
		plan.paint = Houses.POOR_PAINTS[0]
		plan.has_shutters = false
	plan.has_chimney = false
	plan.has_canopy = false
	Houses.house(made, plan)
	Houses.steps(made, _at(0, 0.2, 2.75), 1.7)
	made.stand_at(3.0, 1.0, 0.0, Vector2(0.6, 1.0))
	for spot: Vector3 in [Vector3(0, 0.38, 0.5), Vector3(0.05, 0.38, -0.48), Vector3(0, 1.17, 0.05)]:
		Houses.box_crate(made, Transform3D(Basis(Vector3.UP, spot.z * 0.3), spot), Vector3(0.85, 0.79, 0.85), WOOD * (1.0 + spot.z * 0.12))
	barrel(made, -2.8, 1.9)
	barrel(made, -3.2, 1.0)
	# An upturned rowing boat.
	made.stand_at(4.9, -1.6, 0.5, Vector2(0.7, 1.9), true)
	_boat(made, Transform3D(Basis(Vector3.RIGHT, -0.05) * Basis(Vector3.BACK, PI), Vector3(0, 0.72, 0)), BOAT_PAINTS[1 if is_poor else 0], false)
	# On two poles, or it would rot.
	for z: float in [-1.0, 1.0]:
		made.beam(Vector3(-0.95, 0.06, z), Vector3(0.95, 0.06, z + 0.06), 0.08, WOOD * 0.8, -1.0, 6, WOOD * 1.3)
	return made.build()


static func well(ground := Callable(), is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(121, ground)
	made.shade_variation = 0.09
	var rng := _random(121)
	# A ring of rough stones that goes on below the ground.
	made.column(_at(0, -1.2, 0), 1.0, 0.98, 1.24, 12, STONE * 0.7)
	for row in 3:
		for i in 9:
			var turn := Basis(Vector3.UP, TAU * (i + 0.5 * (row % 2)) / 9.0 + rng.randf_range(-0.02, 0.02))
			made.box(Transform3D(turn, turn * Vector3(0, 0.12 + row * 0.26, 0.84 + rng.randf_range(-0.015, 0.02))), Vector3(0.63, 0.25, 0.29), STONE * rng.randf_range(0.76, 1.06), 0.97)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		made.box(Transform3D(turn, turn * Vector3(0, 0.82, 0.83)), Vector3(0.7, 0.11, 0.38), STONE * rng.randf_range(1.0, 1.18), 0.96)
	# Its inside, which is dark, with the water further down.
	for i in 9:
		var a := Vector3(cos(TAU * i / 9.0), 0, sin(TAU * i / 9.0)) * 0.72
		var b := Vector3(cos(TAU * (i + 1) / 9.0), 0, sin(TAU * (i + 1) / 9.0)) * 0.72
		made.quad(a, b, b + Vector3(0, 0.84, 0), a + Vector3(0, 0.84, 0), STONE * (0.36 + 0.05 * (i % 2)), -(a + b))
	made.column(_at(0, 0.26, 0), 0.72, 0.72, 0.02, 9, Color(0.06, 0.14, 0.16))
	for i in 3:
		var out := Vector2.from_angle(i * 2.2 + 0.5) * 0.93
		made.boulder(_at(out.x, 0.08 + 0.3 * (i % 2), out.y), Vector3(0.17, 0.09, 0.17), Houses.MOSS, 0.2)
	# Two posts carry the roof, with its ridge from one to the other.
	for x: float in [-0.88, 0.88]:
		made.box(_at(x, 1.62, 0), Vector3(0.15, 1.9, 0.15), DARK_WOOD * 1.15)
		made.plank(Vector3(x, 2.13, -0.8), Vector3(x, 2.13, 0.8), 0.1, 0.1, Vector3.UP, DARK_WOOD * 1.25)
		for z: float in [-1.0, 1.0]:
			made.beam(Vector3(x, 1.72, 0), Vector3(x, 2.12, z * 0.42), 0.04, DARK_WOOD * 1.2, -1.0, 4)
			made.beam(Vector3(x, 2.08, z * 0.8), Vector3(x, 2.68, 0), 0.05, DARK_WOOD, -1.0, 4)
	made.beam(Vector3(-1.08, 2.64, 0), Vector3(1.08, 2.64, 0), 0.06, DARK_WOOD * 1.1, -1.0, 4)
	var tiles: Color = Houses.POOR_ROOFS[0] if is_poor else RED
	for z: float in [-1.0, 1.0]:
		Houses.tile_slope(made, Vector3(0, 2.08, z * 0.95), Vector3(0, 2.78, 0), Vector3.RIGHT, 2.3, tiles, Vector2i(5, 4), is_poor)
	for i in 4:
		made.box(_at(-0.87 + i * 0.58, 2.8 + 0.012 * (i % 2), 0), Vector3(0.6, 0.09, 0.24), tiles * (0.75 if i % 2 else 0.85), 0.75)
	# The rope is wound around a roller with a crank.
	made.beam(Vector3(-0.95, 1.66, 0), Vector3(1.12, 1.66, 0), 0.035, SLATE * 0.7, -1.0, 5)
	made.beam(Vector3(-0.8, 1.66, 0), Vector3(0.8, 1.66, 0), 0.095, WOOD * 0.95, -1.0, 7)
	for i in 7:
		made.beam(Vector3(-0.2 + i * 0.058, 1.66, 0), Vector3(-0.148 + i * 0.058, 1.66, 0), 0.125, Houses.ROPE * (0.72 if i % 2 else 0.84), -1.0, 7)
	made.beam(Vector3(1.1, 1.66, 0), Vector3(1.1, 1.4, 0.16), 0.03, SLATE * 0.7, -1.0, 4)
	made.beam(Vector3(1.08, 1.4, 0.16), Vector3(1.3, 1.4, 0.16), 0.034, WOOD * 1.2, -1.0, 5)
	made.beam(Vector3(0.1, 1.58, 0.115), Vector3(0.1, 1.33, 0.02), 0.014, Houses.ROPE * 0.85, -1.0, 4)
	_bucket(made, _at(0.1, 0.92, 0.02))
	return made.build()


## A bucket of staves that hangs from its handle, 0.41 above its bottom.
static func _bucket(made: LowPoly, at: Transform3D) -> void:
	_staves(made, at, [Vector2(0, 0.13), Vector2(0.27, 0.17)], 9, WOOD)
	made.column(at * _at(0, 0.0, 0), 0.12, 0.12, 0.03, 9, WOOD * 0.6)
	made.column(at * _at(0, 0.19, 0), 0.145, 0.145, 0.01, 9, Color(0.08, 0.17, 0.19))
	for y: float in [0.05, 0.19]:
		made.column(at * _at(0, y, 0), 0.142 + y * 0.15, 0.146 + y * 0.15, 0.028, 9, SLATE * 0.75, false, WOOD * 0.6)
	for side: float in [-1.0, 1.0]:
		made.beam(at * Vector3(side * 0.165, 0.23, 0), at * Vector3(side * 0.1, 0.38, 0), 0.012, SLATE * 0.75, -1.0, 4)
		made.beam(at * Vector3(side * 0.1, 0.38, 0), at * Vector3(0, 0.42, 0), 0.012, SLATE * 0.75, -1.0, 4)


## Upright boards in a ring, seen from outside and inside. The profile has a height and a radius for every bend.
static func _staves(made: LowPoly, at: Transform3D, profile: Array, count: int, color: Color) -> void:
	for i in count:
		var a := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count))
		var b := Vector3(cos(TAU * (i + 1) / count), 0, sin(TAU * (i + 1) / count))
		var tint: Color = color * [0.86, 1.06, 0.95, 1.14, 0.9][i * 3 % 5]
		for j in profile.size() - 1:
			var low: Vector2 = profile[j]
			var high: Vector2 = profile[j + 1]
			var up := [Vector3(0, low.x, 0), Vector3(0, high.x, 0)]
			made.quad(at * (a * low.y + up[0]), at * (b * low.y + up[0]), at * (b * high.y + up[1]), at * (a * high.y + up[1]), tint, at.basis * (a + b))
			made.quad(at * (a * (low.y - 0.025) + up[0]), at * (b * (low.y - 0.025) + up[0]), at * (b * (high.y - 0.025) + up[1]), at * (a * (high.y - 0.025) + up[1]), tint * 0.6, at.basis * -(a + b))
		var top: Vector2 = profile[-1]
		var rim := Vector3(0, top.x, 0)
		made.quad(at * (a * top.y + rim), at * (b * top.y + rim), at * (b * (top.y - 0.025) + rim), at * (a * (top.y - 0.025) + rim), tint * 1.12, at.basis.y)


static func market_stall(ground: Callable, variant: int, is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(variant + 122, ground)
	var stripe: Color = [RED, Color(0.22, 0.42, 0.44), Color(0.72, 0.52, 0.24)][variant % 3]
	if is_poor:
		stripe = Color(0.52, 0.47, 0.37)
	for x: float in [-1.25, 1.25]:
		made.box(_at(x, 0.5, 0.75), Vector3(0.11, 3.4, 0.11), DARK_WOOD)
		made.box(_at(x, 0.72, -0.75), Vector3(0.11, 3.84, 0.11), DARK_WOOD)
		made.beam(Vector3(x, 2.52, -0.95), Vector3(x, 1.97, 0.95), 0.045, DARK_WOOD * 1.15, -1.0, 4)
		made.beam(Vector3(x * 0.99, 1.72, 0.75), Vector3(x * 0.68, 2.13, 0.75), 0.035, DARK_WOOD * 1.15, -1.0, 4)
		made.beam(Vector3(x, 0.25, -0.72), Vector3(x, 0.8, 0.0), 0.035, DARK_WOOD * 1.15, -1.0, 4)
	made.beam(Vector3(-1.4, 2.17, 0.75), Vector3(1.4, 2.17, 0.75), 0.05, DARK_WOOD * 1.1, -1.0, 4)
	made.beam(Vector3(-1.4, 2.6, -0.75), Vector3(1.4, 2.6, -0.75), 0.05, DARK_WOOD * 1.1, -1.0, 4)
	# Cloth that sags between the beams, with a fringe along the front.
	var drop := func(z: float) -> float: return 2.475 - z * 0.287 - 0.11 * (1.0 - pow(z / 1.08, 2.0)) + 0.04
	for i in 6:
		var color := stripe if i % 2 == 0 else stripe * 1.12 if is_poor else PLASTER
		var left := -1.5 + i * 0.5
		for j in 4:
			var z0 := -1.08 + j * 0.54
			var z1 := z0 + 0.54
			var corners := [Vector3(left, drop.call(z0), z0), Vector3(left + 0.5, drop.call(z0), z0), Vector3(left + 0.5, drop.call(z1), z1), Vector3(left, drop.call(z1), z1)]
			made.quad(corners[0], corners[1], corners[2], corners[3], color, Vector3.UP)
			made.quad(corners[0], corners[1], corners[2], corners[3], color * 0.7, Vector3.DOWN)
		var hem: float = drop.call(1.08)
		for facing: float in [-1.0, 1.0]:
			made.quad(Vector3(left, hem, 1.08), Vector3(left + 0.5, hem, 1.08), Vector3(left + 0.5, hem - 0.14, 1.1), Vector3(left, hem - 0.14, 1.1), color * (0.95 if facing > 0.0 else 0.7), Vector3(0, 0, facing))
			made.triangle(Vector3(left, hem - 0.14, 1.1), Vector3(left + 0.5, hem - 0.14, 1.1), Vector3(left + 0.25, hem - 0.25, 1.1), color * (0.95 if facing > 0.0 else 0.7), Vector3(0, 0, facing))
	if is_poor:
		made.plank(Vector3(0.45, drop.call(-0.3) + 0.012, -0.3), Vector3(0.52, drop.call(0.2) + 0.012, 0.2), 0.42, 0.012, Vector3.UP, stripe * 0.82)
	# The counter: boards nailed to a frame, open on the seller's side.
	for i in 9:
		made.box(_at(-1.11 + i * 0.2775, 0.2, 0.66), Vector3(0.255, 1.35, 0.05), WOOD * [0.86, 1.06, 0.95, 1.12, 0.9][i * 3 % 5])
	for side: float in [-1.0, 1.0]:
		for i in 3:
			made.box(_at(side * 1.19, 0.2, 0.04 + i * 0.25), Vector3(0.05, 1.35, 0.235), WOOD * (0.84 + 0.1 * (i % 2)))
	for y: float in [0.16, 0.76]:
		made.box(_at(0, y, 0.7), Vector3(2.5, 0.1, 0.05), DARK_WOOD * 1.3)
	made.box(_at(0, 0.34, 0.25), Vector3(2.3, 0.05, 0.72), WOOD * 0.7)
	for i in 4:
		made.box(_at(0, 0.93, -0.08 + i * 0.255), Vector3(2.7, 0.07, 0.24), GREY_WOOD * [1.0, 0.88, 1.08, 0.94][i])
	# What the seller keeps below.
	for i in 3:
		Houses.box_crate(made, Transform3D(Basis(Vector3.UP, 0.1 * (i - 1)), Vector3(-0.75 + i * 0.7, 0.36 + 0.15, 0.26)), Vector3(0.5, 0.28, 0.4), WOOD * (0.9 + 0.1 * i), false)
	# Trays of fish on ice.
	for tray in 3:
		var x := -0.85 + tray * 0.85
		made.box(_at(x, 1.0, 0.35), Vector3(0.7, 0.07, 0.7), DARK_WOOD)
		for side: float in [-1.0, 1.0]:
			made.box(_at(x + side * 0.345, 1.04, 0.35), Vector3(0.035, 0.13, 0.72), WOOD * 1.1)
			made.box(_at(x, 1.04, 0.35 + side * 0.345), Vector3(0.7, 0.13, 0.035), WOOD)
		made.box(_at(x, 1.05, 0.35), Vector3(0.64, 0.05, 0.64), Houses.ICE * 0.9)
		for i in 4:
			fish(made, Transform3D(Basis(Vector3.UP, 0.15 * (i % 2)), Vector3(x - 0.22 + i * 0.15, 1.13, 0.35)), 0.5, [Color(0.5, 0.6, 0.62), Color(0.72, 0.42, 0.3), Color(0.42, 0.5, 0.42)][(tray + variant) % 3])
	# Scales that hang from the front beam.
	made.beam(Vector3(1.0, 2.15, 0.75), Vector3(1.0, 1.78, 0.75), 0.01, SLATE * 0.8, -1.0, 4)
	made.beam(Vector3(0.82, 1.78, 0.75), Vector3(1.18, 1.78, 0.75), 0.014, Color(0.62, 0.46, 0.22), -1.0, 4)
	for side: float in [-0.17, 0.17]:
		made.beam(Vector3(1.0 + side, 1.78, 0.75), Vector3(1.0 + side, 1.58, 0.75), 0.006, SLATE * 0.8, -1.0, 3)
		made.column(_at(1.0 + side, 1.55, 0.75), 0.04, 0.1, 0.035, 8, Color(0.62, 0.46, 0.22))
	barrel(made, 1.85, -0.2)
	return made.build()


## Two posts and rails with the catch hung up to dry.
static func drying_rack(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(125, ground)
	var rng := _random(125)
	for x: float in [-1.7, 1.7]:
		for z: float in [-0.5, 0.5]:
			made.beam(Vector3(x, -1.5, z * 1.65), Vector3(x, 2.3, -z * 0.12), 0.07, DARK_WOOD, 0.05, 5, WOOD * 1.2)
		made.beam(Vector3(x, 0.55, -0.4), Vector3(x, 0.55, 0.4), 0.035, DARK_WOOD * 1.2, -1.0, 4)
		# Where the poles are tied together.
		made.column(_at(x, 2.05, 0), 0.1, 0.09, 0.18, 6, Houses.ROPE * 0.75)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 1.7, 0.6, -0.3), Vector3(side * 0.75, 1.33, -0.02), 0.03, DARK_WOOD * 1.2, -1.0, 4)
	for y: float in [1.35, 2.15]:
		made.beam(Vector3(-2.0, y, 0), Vector3(2.0, y - 0.02, 0), 0.05, WOOD, 0.04, 6, WOOD * 1.35)
		for i in 9:
			var long := rng.randf_range(0.46, 0.6)
			var x := -1.5 + i * 0.37 + rng.randf_range(-0.04, 0.04)
			made.beam(Vector3(x, y + 0.05, 0.03), Vector3(x, y - 0.1, 0), 0.012, Houses.ROPE * 0.8, -1.0, 3)
			fish(made, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y - 0.07 - long * 0.5, 0)), long, Color(0.55, 0.55, 0.5) * rng.randf_range(0.82, 1.08))
	return made.build()


## Pulled up on the beach, bow towards +Z.
static func rowboat(ground := Callable(), variant := 0) -> ArrayMesh:
	var made := LowPoly.new(126, ground)
	made.stand_at(0, 0, 0, Vector2(0.7, 1.9), true)
	# Uneven ground must not come up through the bottom.
	var bump := 0.0
	if ground.is_valid():
		for i in 9:
			for x: float in [-0.5, 0.0, 0.5]:
				var spot := made.base * Vector3(x, 0, -1.8 + i * 0.4)
				bump = maxf(bump, ground.call(spot.x, spot.z) - spot.y)
	# It leans a little to one side, as boats do without water.
	_boat(made, Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0, maxf(bump - 0.06, 0.0), 0)), BOAT_PAINTS[variant % BOAT_PAINTS.size()])
	return made.build()


const BOAT_PAINTS: Array[Color] = [Color(0.5, 0.2, 0.15), Color(0.24, 0.37, 0.4), Color(0.4, 0.42, 0.3)]
## Slices of a rowing boat from stern to bow: where it is, half width and height of the rim, of the edge of the bottom, and
## height of the keel. The bow leans forward, so the last slice has a place of its own at the bottom.
const BOAT_SLICES: Array[Array] = [
	[-1.9, 0.54, 0.6, 0.38, 0.13, 0.06], [-1.15, 0.71, 0.54, 0.52, 0.06, 0.0], [-0.3, 0.78, 0.52, 0.58, 0.04, -0.02],
	[0.5, 0.73, 0.55, 0.53, 0.05, -0.02], [1.2, 0.5, 0.62, 0.33, 0.12, 0.03], [1.68, 0.25, 0.69, 0.14, 0.23, 0.13], [2.02, 0.035, 0.76, 0.03, 0.36, 0.3]]


## Half the width of a rowing boat inside, at a place and height.
static func _boat_half(z: float, y: float) -> float:
	for i in BOAT_SLICES.size() - 1:
		var a := BOAT_SLICES[i]
		var b := BOAT_SLICES[i + 1]
		if z <= b[0]:
			var t := clampf(inverse_lerp(a[0], b[0], z), 0.0, 1.0)
			return lerpf(lerpf(a[3], b[3], t), lerpf(a[1], b[1], t), clampf(inverse_lerp(lerpf(a[4], b[4], t), lerpf(a[2], b[2], t), y), 0.0, 1.0)) - 0.03
	return 0.0


## Built of three planks on each side that overlap. Upside down it has no gear.
static func _boat(made: LowPoly, at: Transform3D, paint: Color, is_upright := true) -> void:
	var around := made.base
	made.base = around * at
	var rng := _random(int(paint.r * 1000.0))
	var bare := GREY_WOOD * 0.95
	# A point on the side: 0 is the edge of the bottom, 1 the rim.
	var skin := func(slice: Array, side: float, t: float, out: float) -> Vector3:
		var foot: float = slice[0] - (0.24 if slice[1] < 0.1 else 0.0)
		return Vector3(side * (lerpf(slice[3], slice[1], pow(t, 0.8)) + out), lerpf(slice[4], slice[2], t), lerpf(foot, slice[0], t))
	for i in BOAT_SLICES.size() - 1:
		var a := BOAT_SLICES[i]
		var b := BOAT_SLICES[i + 1]
		for side: float in [-1.0, 1.0]:
			for row in 3:
				var t := row / 3.0
				var color: Color = paint * [0.8, 0.95, 1.1][row] if rng.randf() > 0.16 else (paint * 0.9).lerp(bare, 0.55)
				var low := [skin.call(a, side, t, 0.03), skin.call(b, side, t, 0.03)]
				var high := [skin.call(a, side, t + 0.334, 0.008), skin.call(b, side, t + 0.334, 0.008)]
				made.quad(low[0], low[1], high[1], high[0], color, Vector3(side, -0.1, 0))
				# The edge of the plank over the one below.
				made.quad(low[0], low[1], skin.call(b, side, t, 0.0), skin.call(a, side, t, 0.0), color * 0.6, Vector3.DOWN)
				made.quad(skin.call(a, side, t, -0.015), skin.call(b, side, t, -0.015), skin.call(b, side, t + 0.334, -0.015), skin.call(a, side, t + 0.334, -0.015),
						WOOD * [0.78, 0.86, 0.94][row], Vector3(-side, 0.2, 0))
			# The bottom, from below, and a little higher from inside.
			var foot_a: Vector3 = skin.call(a, side, 0.0, 0.03)
			var foot_b: Vector3 = skin.call(b, side, 0.0, 0.03)
			made.quad(foot_a, foot_b, Vector3(0, b[5], foot_b.z), Vector3(0, a[5], foot_a.z), paint * 0.62, Vector3.DOWN)
			var t := 0.12
			var in_a: Vector3 = skin.call(a, side, t, -0.01)
			var in_b: Vector3 = skin.call(b, side, t, -0.01)
			made.quad(in_a, in_b, Vector3(0, in_b.y - 0.01, in_b.z), Vector3(0, in_a.y - 0.01, in_a.z), WOOD * 0.62, Vector3.UP)
			# The rim, in one piece from stern to bow.
			var rim := []
			for slice: Array in [a, b]:
				var top := Vector3(side * slice[1], slice[2], slice[0])
				rim.append([top + Vector3(-side * 0.03, -0.04, 0), top + Vector3(-side * 0.03, 0.025, 0), top + Vector3(side * 0.05, 0.025, 0), top + Vector3(side * 0.05, -0.045, 0)])
			var facings := [Vector3(-side, 0, 0), Vector3.UP, Vector3(side, 0, 0), Vector3.DOWN]
			for j in 4:
				made.quad(rim[0][j], rim[1][j], rim[1][(j + 1) % 4], rim[0][(j + 1) % 4], bare * 1.2, facings[j])
		made.beam(Vector3(0, a[5], a[0] - (0.0 if i else -0.03)), Vector3(0, b[5], b[0] - (0.24 if b[1] < 0.1 else 0.0)), 0.035, DARK_WOOD * 1.2, -1.0, 4)
	# The board that closes the stern, and the post at the bow.
	var stern := BOAT_SLICES[0]
	var board := PackedVector3Array()
	for corner: Vector2 in [Vector2(0, stern[5]), Vector2(stern[3] + 0.03, stern[4]), Vector2(lerpf(stern[3], stern[1], 0.57) + 0.02, lerpf(stern[4], stern[2], 0.5)), Vector2(stern[1] + 0.05, stern[2] + 0.025), Vector2(0.24, 0.68),
			Vector2(-0.24, 0.68), Vector2(-stern[1] - 0.05, stern[2] + 0.025), Vector2(-lerpf(stern[3], stern[1], 0.57) - 0.02, lerpf(stern[4], stern[2], 0.5)), Vector2(-stern[3] - 0.03, stern[4])]:
		board.append(Vector3(corner.x, corner.y, -1.95))
	made.slab(board, Vector3(0, 0, 0.07), paint * 0.92)
	made.box(_at(0, 0.36, -1.965), Vector3(0.09, 0.62, 0.04), DARK_WOOD * 1.2)
	made.plank(Vector3(0, 0.24, 1.76), Vector3(0, 0.88, 2.07), 0.085, 0.11, Vector3.BACK, DARK_WOOD * 1.3)
	# Ribs against the planks.
	for z: float in [-1.5, -0.75, -0.05, 0.62, 1.15]:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * (_boat_half(z, 0.12) - 0.01), 0.12, z)
			made.plank(foot, Vector3(side * (_boat_half(z, 0.5) + 0.005), 0.52, z), 0.05, 0.04, Vector3(-side, 0.2, 0), WOOD * 0.72)
	if is_upright:
		_boat_gear(made, bare)
	made.base = around


## Floorboards, seats, oars and a rope.
static func _boat_gear(made: LowPoly, bare: Color) -> void:
	for i in 5:
		var x := (i - 2) * 0.17
		var ends: Vector2 = [Vector2(-1.2, 0.75), Vector2(-1.65, 1.15), Vector2(-1.75, 1.4), Vector2(-1.65, 1.15), Vector2(-1.2, 0.75)][i]
		made.box(_at(x, 0.15, (ends.x + ends.y) * 0.5), Vector3(0.15, 0.03, ends.y - ends.x), bare * [0.8, 0.92, 0.84, 0.96, 0.78][i])
	for seat: Array in [[-1.62, 0.2], [-0.45, 0.14], [0.72, 0.13]]:
		var from: float = seat[0] - seat[1]
		var to: float = seat[0] + seat[1]
		var wide := [_boat_half(from, 0.38) + 0.005, _boat_half(to, 0.38) + 0.005]
		made.slab(PackedVector3Array([Vector3(-wide[0], 0.36, from), Vector3(wide[0], 0.36, from), Vector3(wide[1], 0.36, to), Vector3(-wide[1], 0.36, to)]), Vector3(0, 0.04, 0), bare * 1.08)
		if seat[0] > -1.0:
			made.box(_at(0, 0.26, seat[0]), Vector3(0.07, 0.2, 0.14), WOOD * 0.8)
	for side: float in [-1.0, 1.0]:
		# Where the oars go: a block with two pins.
		var rim := Vector3(side * (_boat_half(0.1, 0.6) + 0.035), 0.565, 0.1)
		made.box(Transform3D(Basis.IDENTITY, rim), Vector3(0.09, 0.05, 0.26), WOOD)
		for z: float in [-0.06, 0.06]:
			made.beam(rim + Vector3(0, 0.02, z), rim + Vector3(0, 0.12, z), 0.013, SLATE * 0.8, -1.0, 4)
	# The oars lie on the seats.
	for oar: Array in [[Vector3(0.2, 0.43, -1.35), Vector3(0.12, 0.43, 1.2)], [Vector3(-0.3, 0.43, -1.3), Vector3(-0.14, 0.43, 1.22)]]:
		var along: Vector3 = (oar[1] - oar[0]).normalized()
		made.beam(oar[0], oar[1], 0.026, WOOD * 1.25, 0.022, 6)
		made.plank(oar[0] - along * 0.42, oar[0] + along * 0.12, 0.14, 0.022, Vector3.UP, WOOD * 1.35)
		made.beam(oar[0] + along * 1.38, oar[0] + along * 1.5, 0.033, DARK_WOOD, -1.0, 6)
	for i in 3:
		made.column(_at(0.0, 0.165 + 0.035 * i, 0.98), 0.17 - 0.02 * i, 0.16 - 0.02 * i, 0.035, 9, Houses.ROPE * (0.8 + 0.08 * (i % 2)), false, Houses.ROPE * 0.7)


static func fish(made: LowPoly, at: Transform3D, length: float, color: Color) -> void:
	# It lies on its side, with the head towards +Z: half widths along the body.
	var outline := [Vector2(0.5, 0.015), Vector2(0.32, 0.1), Vector2(0.05, 0.135), Vector2(-0.2, 0.075), Vector2(-0.34, 0.03), Vector2(-0.5, 0.14)]
	var rings := []
	for i in outline.size():
		var z: float = outline[i].x * length
		var wide: float = outline[i].y * length
		var thick := length * (0.012 if i == outline.size() - 1 else minf(outline[i].y, 0.075))
		rings.append([Vector3(-wide, 0, z), Vector3(0, thick, z), Vector3(wide, 0, z), Vector3(0, -thick, z)])
	for i in outline.size() - 1:
		for j in 4:
			var k := (j + 1) % 4
			var out: Vector3 = rings[i][j] + rings[i][k] + rings[i + 1][j] + rings[i + 1][k]
			# The back is darker than the belly.
			made.quad(at * rings[i][j], at * rings[i][k], at * rings[i + 1][k], at * rings[i + 1][j], color * (0.75 if j == 1 or j == 2 else 1.2) if i < 4 else color * 0.7,
					at.basis * (out * Vector3(1, 1, 0)))
	made.boulder(at * _at(length * 0.035, length * 0.06, length * 0.36), Vector3.ONE * length * 0.016, DARK_WOOD * 0.5, 0.0)


static func barrel(made: LowPoly, x: float, z: float) -> void:
	made.stand_at(x, z, (x * 3.1 + z * 1.7), Vector2(0.35, 0.35))
	_staves(made, Transform3D.IDENTITY, [Vector2(-0.12, 0.3), Vector2(0.06, 0.33), Vector2(0.28, 0.385), Vector2(0.6, 0.385), Vector2(0.9, 0.32)], 11, WOOD)
	for hoop: Array in [[0.05, 0.34, 0.352], [0.24, 0.386, 0.396], [0.58, 0.396, 0.386], [0.79, 0.352, 0.34]]:
		made.column(_at(0, hoop[0], 0), hoop[1], hoop[2], 0.055, 11, SLATE * 0.72, false, WOOD * 0.5)
	# The lid lies a little below the rim.
	made.box(_at(0, 0.85, 0), Vector3(0.19, 0.03, 0.54), WOOD * 1.1)
	for side: float in [-1.0, 1.0]:
		made.slab(PackedVector3Array([Vector3(side * 0.105, 0.835, -0.26), Vector3(side * 0.2, 0.835, -0.2), Vector3(side * 0.275, 0.835, -0.05), Vector3(side * 0.275, 0.835, 0.05), Vector3(side * 0.2, 0.835, 0.2), Vector3(side * 0.105, 0.835, 0.26)]),
				Vector3(0, 0.03, 0), WOOD * (0.97 + 0.04 * side))
	made.column(_at(0, 0.8, 0), 0.31, 0.31, 0.03, 11, WOOD * 0.55)
	made.base = Transform3D.IDENTITY


static func stone_circle(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(9, ground)
	var rng := _random(9)
	for i in 9:
		var spoke := Vector2.from_angle(TAU * i / 9.0) * 7.0
		var height := rng.randf_range(3.6, 5.4)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.13, 0.13)))
		var at := Transform3D(lean, Vector3(0, height * 0.5 - 0.8, 0))
		if i == 5:  # One has fallen.
			made.stand_at(spoke.x, spoke.y, 0.6, Vector2(0.7, height * 0.5), true)
			at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.3, 0))
		else:
			made.stand_at(spoke.x, spoke.y, -TAU * i / 9.0 + PI * 0.5)
		_standing_stone(made, at, Vector3(1.5, height, 0.8), rng.randi() % 3)
		if i != 5:
			made.boulder(_at(0.5 - 0.3 * (i % 3), 0.02, 0.35), Vector3(0.45, 0.2, 0.35), STONE * 0.8, 0.25)
			made.boulder(_at(-0.45 + 0.2 * (i % 2), 0.04, 0.4), Vector3(0.4, 0.22, 0.22), Houses.MOSS, 0.25)
		# Marks that glow faintly on the inner side.
		if i % 2 == 0:
			for mark in 3:
				made.box(at * Transform3D(Basis(Vector3.BACK, 0.7 * (mark - 1)), Vector3(0, 0.55 - mark * 0.5, -0.36 - mark * 0.025)), Vector3(0.42, 0.08, 0.1), RUNE, 1.0, true)
	made.base = Transform3D.IDENTITY
	made.column(_at(0, -1.2, 0), 1.7, 1.45, 1.7, 7, STONE * 0.85)
	var altar := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1.7, -0.6), Vector2(-1.1, -1.0), Vector2(0.9, -0.95), Vector2(1.65, -0.5), Vector2(1.55, 0.6), Vector2(0.7, 1.0), Vector2(-1.2, 0.9), Vector2(-1.75, 0.3)]:
		altar.append(Basis(Vector3.UP, 0.4) * Vector3(corner.x, 0.5, corner.y))
	made.slab(altar, Vector3(0, 0.38, 0), STONE)
	# Rings cut into its top, and a crack.
	for ring: Vector2 in [Vector2(0.62, 0.62), Vector2(0.5, 1.02), Vector2(0.28, 0.62), Vector2(0.17, 1.02)]:
		made.column(_at(0, 0.87, 0), ring.x, ring.x, 0.02 + (0.62 - ring.x) * 0.03, 10, STONE * ring.y)
	for moss: Vector3 in [Vector3(-1.2, 0.87, 0.75), Vector3(1.3, 0.87, -0.65)]:
		made.boulder(_at(moss.x, moss.y, moss.z), Vector3(0.38, 0.05, 0.26), Houses.MOSS, 0.2)
	return made.build()


## A rough slab, narrower at the top, which is worn away on one side. The marks are on its flat back, at -Z.
static func _standing_stone(made: LowPoly, at: Transform3D, size: Vector3, kind: int) -> void:
	var outline: Array[Vector2] = [Vector2(-0.98, -0.45), Vector2(-0.8, -1.0), Vector2(0.8, -1.0), Vector2(1.0, -0.4), Vector2(0.86, 0.55), Vector2(0.3, 1.0), Vector2(-0.5, 0.92), Vector2(-0.94, 0.4)]
	var levels: Array = [[-0.5, 1.0], [-0.1, 0.93], [0.24, 0.8], [0.44, 0.7], [0.5, 0.46]]
	var rings: Array[PackedVector3Array] = []
	for l in levels.size():
		var ring := PackedVector3Array()
		var level: Array = levels[l]
		for i in outline.size():
			var corner: Vector2 = outline[i] * level[1]
			# Bumps, but not on the back.
			if i > 2 and l < 4:
				corner *= 1.0 + 0.07 * ((i * 5 + l * 3 + kind * 7) % 3 - 1)
			var tall: float = level[0]
			if l > 2:
				tall -= 0.055 * (1.0 + outline[i].x * (1.0 if kind == 1 else -1.0))
			if outline[i].y == -1.0:
				corner.y = -lerpf(1.0, 0.75, tall + 0.5)
			ring.append(at * Vector3(corner.x * size.x * 0.5, tall * size.y, corner.y * size.z * 0.5))
		rings.append(ring)
	for l in rings.size() - 1:
		for i in outline.size():
			var j := (i + 1) % outline.size()
			var middle := (rings[l][i] + rings[l][j]) * 0.5
			made.quad(rings[l][i], rings[l][j], rings[l + 1][j], rings[l + 1][i], STONE * [0.86, 0.98, 1.06, 1.1][l], middle - at * Vector3(0, levels[l][0] * size.y, 0))
	var top := Vector3.ZERO
	for corner in rings[-1]:
		top += corner / outline.size()
	for i in outline.size():
		made.triangle(rings[-1][i], rings[-1][(i + 1) % outline.size()], top, STONE * 1.12, at.basis.y)


## The ribs of an old ship.
static func wreck(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(11, ground)
	made.stand_at(0, 0, 0, Vector2(2.0, 6.0), true)
	made.beam(Vector3(0, 0.0, -7), Vector3(0, 0.3, 6), 0.3, DARK_WOOD, 0.25, 5)
	made.beam(Vector3(0, 0.3, 6), Vector3(0, 3.4, 8.4), 0.28, DARK_WOOD, 0.16, 5)
	for i in 8:
		var z := -6.0 + i * 1.6
		var width := 2.6 * sin(PI * clampf((i + 1.6) / 9.5, 0.0, 1.0))
		for side: float in [-1.0, 1.0]:
			if (i == 2 and side > 0.0) or (i == 5 and side < 0.0):
				continue
			var height := 3.1 - 1.3 * float((i * 7 + int(side)) % 3) / 2.0
			var elbow := Vector3(side * width, 0.9, z)
			made.beam(Vector3(0, 0.1, z), elbow, 0.17, GREY_WOOD, 0.15, 4)
			made.beam(elbow, Vector3(side * width * 1.12, height, z), 0.15, GREY_WOOD, 0.08, 4)
	# The planks that the sea has left, from rib to rib.
	var rng := _random(11)
	var wide := func(z: float) -> float: return 2.6 * sin(PI * clampf(((z + 6.0) / 1.6 + 1.6) / 9.5, 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for row in 6:
			# Up to the bend of the ribs, and then up along them.
			var skin := func(z: float) -> Vector3:
				var half: float = wide.call(z)
				if row < 3:
					return Vector3(side * half * (0.3 + 0.26 * row), 0.1 + 0.8 * (0.3 + 0.26 * row), z) + Vector3(side * 0.08, -0.17, 0)
				return Vector3(side * (half * (1.0 + 0.035 * (row - 3)) + 0.19), 0.98 + (row - 3) * 0.4, z)
			var from := rng.randi_range(0, 2)
			var last := 7 - rng.randi_range(0, 2)
			for i in range(from, last):
				# Holes, more of them further up and to starboard.
				if rng.randf() < 0.1 + 0.07 * row + (0.16 if side > 0.0 else 0.0):
					continue
				var a: Vector3 = skin.call(-6.0 + i * 1.6 - 0.12)
				var b: Vector3 = skin.call(-6.0 + (i + 1) * 1.6 + 0.06)
				if rng.randf() < 0.25:
					b = a.lerp(b, rng.randf_range(0.45, 0.8))
				made.plank(a, b, 0.33 if row < 3 else 0.35, 0.06, Vector3(side * 0.5, -1.0, 0) if row < 3 else Vector3(side, 0.0, 0), (GREY_WOOD if rng.randf() < 0.6 else WOOD * 0.8) * rng.randf_range(0.76, 1.06))
	# Two deck beams still hold, with a few boards on them, and the rudder hangs at the stern.
	for z: float in [-2.8, -1.2]:
		var half: float = wide.call(z)
		made.plank(Vector3(-half * 1.03, 1.55, z), Vector3(half * 1.03, 1.5, z), 0.2, 0.18, Vector3.UP, DARK_WOOD * 1.2)
	for i in 4:
		made.plank(Vector3(-1.5 + i * 0.3, 1.66, -3.1 - 0.15 * (i % 2)), Vector3(-1.46 + i * 0.3, 1.63, -0.7 + 0.35 * (i % 3)), 0.26, 0.05, Vector3.UP, GREY_WOOD * (0.85 + 0.09 * (i * 3 % 4)))
	made.beam(Vector3(0, 0.05, -6.9), Vector3(0, 2.5, -7.35), 0.17, DARK_WOOD, 0.13, 5)
	made.slab(PackedVector3Array([Vector3(-0.05, 0.1, -7.15), Vector3(-0.05, 0.05, -7.9), Vector3(-0.05, 0.75, -8.0), Vector3(-0.05, 1.7, -7.4)]), Vector3(0.1, 0, 0), WOOD * 0.8)
	# The stump of the mast.
	made.beam(Vector3(0, 0.1, 1.0), Vector3(0.15, 2.3, 0.85), 0.2, GREY_WOOD * 0.9, 0.16, 7, WOOD * 1.2)
	for i in 3:
		made.beam(Vector3(0.06 + 0.07 * i, 2.2, 0.8 + 0.06 * i), Vector3(0.08 + 0.09 * i, 2.5 + 0.13 * (i % 2), 0.78 + 0.07 * i), 0.06, WOOD * 1.1, 0.008, 4)
	made.stand_at(4.6, -2.0, 1.15, Vector2(0.3, 2.3), true)
	made.beam(Vector3(0, 0.14, -2.3), Vector3(0, 0.12, 2.3), 0.2, GREY_WOOD, 0.12, 6)
	made.stand_at(3.6, 3.4, 0.5)
	for i in 5:
		var turn := Basis(Vector3.UP, i * 1.3 + 0.4)
		made.plank(turn * Vector3(-0.2, 0.05 + 0.05 * i, -0.8), turn * Vector3(0.1, 0.1 + 0.045 * i, 0.65 + 0.12 * (i % 3)), 0.24, 0.05, Vector3.UP, GREY_WOOD * (0.8 + 0.08 * (i * 3 % 4)))
	return made.build()


static func camp(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(12, ground)
	for i in 8:
		var spoke := Vector2.from_angle(TAU * i / 8.0) * 0.75
		made.stand_at(spoke.x, spoke.y, 0.0, Vector2(0.2, 0.2))
		made.boulder(_at(0, 0.08, 0), Vector3(0.24, 0.2, 0.22), STONE)
	made.stand_at(0, 0, 0, Vector2(0.4, 0.4))
	for i in 4:
		var spoke := Vector2.from_angle(TAU * i / 4.0 + 0.3) * 0.5
		made.beam(Vector3(spoke.x, 0.02, spoke.y), Vector3(-spoke.x * 0.1, 0.5, -spoke.y * 0.1), 0.08, DARK_WOOD)
	for flame: Array in [[0.0, 0.0, 0.2, 0.7, 0.0], [0.16, 0.07, 0.13, 0.46, 0.2], [-0.13, 0.12, 0.14, 0.52, -0.2], [0.02, -0.17, 0.13, 0.42, 0.12]]:
		made.column(Transform3D(Basis(Vector3.BACK, -flame[4]), Vector3(flame[0], 0.08, flame[1])), flame[2], 0.0, flame[3], 5, Color(1.0, 0.5, 0.16), true)
	made.column(_at(0.05, 0.1, 0.16), 0.12, 0.0, 0.36, 5, Color(1.0, 0.83, 0.4), true)
	# A kettle over the fire, on three poles.
	for i in 3:
		var out := Vector2.from_angle(i * TAU / 3.0 + 0.9)
		made.beam(Vector3(out.x * 0.85, -0.1, out.y * 0.85), Vector3(-out.x * 0.06, 1.72, -out.y * 0.06), 0.03, WOOD * 0.9, 0.022, 5)
	made.beam(Vector3(0, 1.6, 0), Vector3(0, 1.17, 0), 0.01, SLATE * 0.7, -1.0, 4)
	made.column(_at(0, 0.85, 0), 0.13, 0.17, 0.13, 8, SLATE * 0.6)
	made.column(_at(0, 0.98, 0), 0.17, 0.14, 0.08, 8, SLATE * 0.68)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.14, 1.05, 0), Vector3(0, 1.18, 0), 0.01, SLATE * 0.6, -1.0, 4)
	for seat: Vector3 in [Vector3(0, 2.25, 1.53), Vector3(-2.35, 0.1, 0.15)]:
		made.stand_at(seat.x, seat.y, seat.z, Vector2(0.25, 1.1), true)
		_log(made, Vector3(0, 0.2, -1.1), Vector3(0, 0.2, 1.1), 0.28, 0.26)
	# A tent.
	made.stand_at(2.6, -2.6, -0.5, Vector2(1.4, 1.7), true)
	_tent(made)
	return made.build()


## Canvas over a pole between two pairs of sticks. Its open end is at +Z.
static func _tent(made: LowPoly) -> void:
	var canvas := Color(0.53, 0.47, 0.35)
	var sag := func(side: float, t: float, z: float) -> Vector3:
		# It hangs down between the sticks, and stands out at the foot.
		var bend := 1.0 - pow(z / 1.7, 2.0)
		return Vector3(side * (1.45 * t - 0.12 * sin(PI * t) * (0.6 + 0.4 * bend)), 1.95 * (1.0 - t) + 0.02 - 0.1 * bend * (1.0 - t) - 0.09 * sin(PI * t), z)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var z0 := -1.7 + i * 0.85
			var z1 := z0 + 0.85
			for j in 3:
				var corners := [sag.call(side, j / 3.0, z0), sag.call(side, j / 3.0, z1), sag.call(side, (j + 1) / 3.0, z1), sag.call(side, (j + 1) / 3.0, z0)]
				made.quad(corners[0], corners[1], corners[2], corners[3], canvas * [0.94, 1.03, 0.97, 1.05][i], Vector3(side, 0.7, 0))
				made.quad(corners[0], corners[1], corners[2], corners[3], canvas * 0.45, Vector3(-side, -0.7, 0))
		# The back is closed, and the front is folded away from the opening.
		for facing: float in [-1.0, 1.0]:
			var tint := canvas * (0.86 if facing < 0.0 else 0.45)
			for j in 3:
				made.quad(sag.call(side, j / 3.0, -1.7), sag.call(side, (j + 1) / 3.0, -1.7), Vector3(0, 0.02 + 1.95 * (2 - j) / 3.0, -1.7), Vector3(0, 0.02 + 1.95 * (3 - j) / 3.0, -1.7), tint, Vector3(0, 0, facing))
			made.triangle(sag.call(side, 0.05, 1.7), sag.call(side, 1.0, 1.7), Vector3(side * 0.62, 0.04, 1.84), canvas * (0.9 if facing > 0.0 else 0.6), Vector3(0, 0, facing))
		for z: float in [-1.74, 1.74]:
			made.beam(Vector3(side * 0.95, -0.15, z), Vector3(-side * 0.13, 2.18, z), 0.04, WOOD * 0.85, 0.03, 5)
		# Ropes and pegs.
		for z: float in [-1.7, 0.0, 1.7]:
			var from: Vector3 = sag.call(side, 0.66, z)
			var peg := Vector3(side * 1.95, 0.04, z * 1.08)
			made.beam(from, peg, 0.012, Houses.ROPE * 0.8, -1.0, 3)
			made.beam(peg + Vector3(-side * 0.03, -0.15, 0), peg + Vector3(side * 0.05, 0.12, 0), 0.028, WOOD * 1.1, -1.0, 4)
	made.beam(Vector3(0, 1.98, -1.95), Vector3(0, 1.98, 1.95), 0.035, WOOD * 0.95, -1.0, 5)
	# A patch, and somebody's bed.
	var spot: Vector3 = sag.call(1.0, 0.45, 0.55)
	var up: Vector3 = (sag.call(1.0, 0.3, 0.55) - sag.call(1.0, 0.6, 0.55)).normalized()
	made.plank(spot - up * 0.22 + Vector3(0.02, 0.02, 0), spot + up * 0.22 + Vector3(0.02, 0.02, 0), 0.5, 0.02, up.cross(Vector3.FORWARD), Color(0.43, 0.3, 0.24))
	made.box(_at(-0.25, 0.09, -0.2), Vector3(0.85, 0.14, 2.3), Color(0.33, 0.36, 0.3))
	made.box(_at(-0.25, 0.14, -0.75), Vector3(0.88, 0.1, 1.1), Color(0.42, 0.26, 0.2))
	made.box(_at(-0.25, 0.2, 0.75), Vector3(0.55, 0.13, 0.32), Color(0.55, 0.5, 0.4), 0.8)


## The player's home stands beside the lighthouse. This leads from the one to the other.
const HOME_PLACE := Transform3D(Vector3(0.97, 0, -0.24), Vector3(0, 1, 0), Vector3(0.24, 0, 0.97), Vector3(-9.6, 0, 0.4))


## Reeds and bulrushes for the edge of a lake.
static func reeds(green: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 60)
	var rng := _random(variant + 60)
	for i in 11:
		var out := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.05, 0.55)
		var foot := Vector3(out.x, -0.5, out.y)
		var tip := Vector3(out.x * 1.35 + 0.1, rng.randf_range(1.1, 1.9), out.y * 1.35)
		if i % 4 == 0:
			made.beam(foot, tip, 0.016, green * 1.2, 0.01, 3)
			made.column(Transform3D(Basis.IDENTITY, tip - Vector3(0, 0.1, 0)), 0.045, 0.04, 0.28, 5, Color(0.36, 0.22, 0.13))
		else:
			made.beam(foot, tip, 0.032, green * rng.randf_range(1.1, 1.6), 0.004, 3)
	return made.build()


## Leaves that lie on still water, some with a flower.
static func water_lilies(variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 65)
	var rng := _random(variant + 65)
	for i in 6:
		var out := Vector2.from_angle(i * 1.9 + rng.randf()) * rng.randf_range(0.15, 1.1)
		var size := rng.randf_range(0.2, 0.36)
		var turn := rng.randf() * TAU
		var middle := Vector3(out.x, 0.035, out.y)
		# A round leaf with a notch.
		for j in 7:
			var a := turn + (j + 0.25) * TAU / 7.6
			var b := turn + (j + 1.25) * TAU / 7.6
			made.triangle(middle, middle + Vector3(cos(a), 0.0, sin(a)) * size, middle + Vector3(cos(b), 0.0, sin(b)) * size, Color(0.3, 0.46, 0.24) * (0.9 + 0.1 * (i % 3)), Vector3.UP)
		if i % 3 == 0:
			made.column(Transform3D(Basis.IDENTITY, middle), 0.05, 0.13, 0.1, 6, Color(0.93, 0.8, 0.82))
			made.column(Transform3D(Basis.IDENTITY, middle + Vector3(0, 0.07, 0)), 0.04, 0.03, 0.06, 5, Color(0.9, 0.7, 0.3))
	return made.build()


static func sight(ground: Callable, kind: Island.Sight) -> ArrayMesh:
	match kind:
		Island.Sight.LIGHTHOUSE: return lighthouse(ground)
		Island.Sight.CABIN: return cabin(ground)
		Island.Sight.STONE_CIRCLE: return stone_circle(ground)
		Island.Sight.WRECK: return wreck(ground)
		Island.Sight.CAMP: return camp(ground)
		Island.Sight.MINE: return Ruins.mine(ground)
		Island.Sight.CHAPEL: return Ruins.chapel(ground)
		Island.Sight.LOOKOUT: return Ruins.lookout(ground)
	return null


## Where a sight gives off light: position and range, or a range of 0 for none.
static func light_of(kind: Island.Sight) -> Vector4:
	match kind:
		Island.Sight.LIGHTHOUSE: return Vector4(0, 17.5, 0, 26)
		Island.Sight.CABIN: return Vector4(0, 2.3, 6.4, 11)
		Island.Sight.STONE_CIRCLE: return Vector4(0, 2.2, 0, 11)
		Island.Sight.CAMP: return Vector4(0, 1.1, 0, 11)
		Island.Sight.CHAPEL: return Vector4(Ruins.CHAPEL_LAMP.x, 2.0, Ruins.CHAPEL_LAMP.z + 0.6, 12)
	return Vector4.ZERO


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _random(random_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	return rng
