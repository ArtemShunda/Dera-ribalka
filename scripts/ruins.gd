class_name Ruins
extends RefCounted
## Models of what stands in the wilds of an island: things that people built and left behind.
## All are in real metres, and their front is at +Z.

const ROCK := Color(0.42, 0.38, 0.37)
const DARK := Color(0.045, 0.04, 0.045)
const RUST := Color(0.36, 0.23, 0.17)
const SOIL := Color(0.3, 0.25, 0.19)
const MOSS := Color(0.3, 0.35, 0.2)
const OLD_STONE := Color(0.47, 0.46, 0.44)
## The lantern that somebody still lights in the chapel.
const CHAPEL_LAMP := Vector3(-3.6, 1.45, -6.6)


## The way into a mine that was given up: a timbered hole in the rock, boarded up.
static func mine(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(31, ground)
	# The rock around the hole joins the hill behind.
	for lump: Array in [[Vector3(-4.3, 1.3, -2.7), Vector3(2.9, 4.2, 2.9)], [Vector3(4.35, 1.2, -2.7), Vector3(2.9, 4.0, 2.9)],
			[Vector3(0.2, 4.7, -3.7), Vector3(4.4, 2.2, 3.0)], [Vector3(-3.0, 4.4, -5.4), Vector3(3.6, 3.0, 3.4)],
			[Vector3(3.6, 4.0, -5.6), Vector3(3.6, 2.9, 3.2)], [Vector3(0.0, 2.0, -9.0), Vector3(6.0, 5.6, 3.6)],
			[Vector3(-2.9, 0.1, -0.5), Vector3(0.9, 0.9, 0.8)], [Vector3(3.3, 0.0, 0.1), Vector3(0.8, 0.6, 0.9)]]:
		made.boulder(_at(lump[0].x, lump[0].y, lump[0].z), lump[1], ROCK * (1.0 if lump[1].x > 1.0 else 1.15), 0.2)
	# The tunnel, which is lost in the dark after a few steps.
	made.box(_at(-1.85, 1.4, -3.6), Vector3(0.4, 3.4, 3.8), ROCK * 0.45)
	made.box(_at(1.85, 1.4, -3.6), Vector3(0.4, 3.4, 3.8), ROCK * 0.45)
	made.box(_at(0, 3.2, -3.6), Vector3(3.9, 0.3, 3.8), ROCK * 0.4)
	made.box(_at(0, 1.5, -5.2), Vector3(4.0, 4.0, 0.4), DARK)
	made.box(_at(0, -0.12, -3.3), Vector3(3.6, 0.3, 4.2), SOIL * 0.5)
	for i in 3:
		var z := -1.35 - i * 1.4
		var dark := 1.0 - 0.3 * i
		for side: float in [-1.0, 1.0]:
			made.beam(Vector3(side * 1.62, -0.4, z), Vector3(side * 1.4, 2.8, z), 0.2, IslandProps.DARK_WOOD * dark, 0.17, 6)
		made.beam(Vector3(-1.95, 2.86, z + 0.02), Vector3(1.95, 2.98 - 0.1 * i, z), 0.2, IslandProps.DARK_WOOD * 1.1 * dark, 0.19, 6)
	# Boards nailed across, one of them broken.
	for board: Array in [[0.65, 0.09, 3.5], [1.25, -0.13, 3.4], [2.25, -0.06, 3.5]]:
		made.box(Transform3D(Basis(Vector3.BACK, board[1]), Vector3(0.05, board[0], -1.08)), Vector3(board[2], 0.27, 0.07), IslandProps.GREY_WOOD * (0.8 + 0.15 * board[0]))
	made.box(Transform3D(Basis(Vector3.BACK, 0.42), Vector3(-0.85, 1.75, -1.02)), Vector3(1.5, 0.24, 0.07), IslandProps.GREY_WOOD)
	# A warning sign that hangs from one nail.
	var sign := Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0.25, 2.55, -0.98))
	made.box(sign, Vector3(1.3, 0.5, 0.06), IslandProps.WOOD * 1.25)
	for turn: float in [-0.75, 0.75]:
		made.box(sign * Transform3D(Basis(Vector3.BACK, turn), Vector3(0, 0, 0.04)), Vector3(0.52, 0.08, 0.03), IslandProps.RED)
	# Rails lead out of the hole and end in the grass.
	for i in 11:
		var z := -2.6 + i * 0.75
		if i == 8:
			continue
		made.box(Transform3D(Basis(Vector3.UP, 0.05 * (i % 3 - 1)), Vector3(0, 0.04, z)), Vector3(1.5, 0.12, 0.2), IslandProps.DARK_WOOD * (1.0 + 0.1 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 0.48, 0.14, 0.7), Vector3(0.07, 0.1, 6.6 + side * 0.5), RUST)
	# Nobody should stumble over them: an unseen slope on every side.
	var top := [Vector3(-0.8, 0.2, -1.2), Vector3(0.8, 0.2, -1.2), Vector3(0.8, 0.2, 5.2), Vector3(-0.8, 0.2, 5.2)]
	var rim := [Vector3(-1.7, -0.15, -1.2), Vector3(1.7, -0.15, -1.2), Vector3(1.7, -0.15, 6.4), Vector3(-1.7, -0.15, 6.4)]
	made.slopes.append_array([top[0], top[1], top[2], top[0], top[2], top[3]])
	for i in 4:
		var j := (i + 1) % 4
		made.slopes.append_array([rim[i], rim[j], top[j], rim[i], top[j], top[i]])
	_cart(made, Transform3D(Basis.from_euler(Vector3(0.0, 1.25, 1.35)), Vector3(3.1, 0.6, 3.1)))
	made.stand_at(4.0, 3.2)
	for i in 6:
		made.boulder(_at(0.35 * (i % 3) - 0.2, 0.1 + 0.16 * (i % 2), 0.4 * floorf(i / 3.0) - 0.2), Vector3(0.26, 0.2, 0.24), Color(0.2, 0.2, 0.22), 0.25)
	# The heap of stone that came out of the mountain.
	made.stand_at(-4.6, 2.6, 0.0, Vector2(1.2, 1.2))
	made.boulder(_at(0, 0.15, 0), Vector3(1.9, 0.9, 1.5), ROCK * 0.85, 0.2)
	for i in 7:
		var out := Vector2.from_angle(i * 0.95) * (1.5 + 0.35 * (i % 3))
		made.stand_at(-4.6 + out.x, 2.6 + out.y)
		made.boulder(_at(0, 0.08, 0), Vector3(0.3, 0.24, 0.28) * (0.8 + 0.25 * (i % 3)), ROCK * (0.85 + 0.08 * (i % 3)), 0.25)
	# Props that were never used, and a forgotten pick.
	made.stand_at(-3.0, 0.9, 0.5, Vector2(0.4, 1.2), true)
	for i in 4:
		made.beam(Vector3(-0.34 + 0.32 * (i % 3), 0.14 + 0.26 * floorf(i / 3.0), -1.2), Vector3(-0.34 + 0.32 * (i % 3), 0.14 + 0.26 * floorf(i / 3.0), 1.2), 0.15, IslandProps.WOOD * (0.8 + 0.1 * i), -1.0, 6)
	made.base = Transform3D.IDENTITY
	made.beam(Vector3(2.15, 0.0, -0.35), Vector3(1.9, 1.05, -0.85), 0.035, IslandProps.WOOD, -1.0, 4)
	made.beam(Vector3(1.55, 0.9, -0.95), Vector3(2.25, 0.98, -0.72), 0.045, RUST, 0.015, 4)
	return made.build()


## An ore cart with four wheels.
static func _cart(made: LowPoly, at: Transform3D) -> void:
	made.base = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		made.box(at * _at(side * 0.5, 0.05, 0), Vector3(0.07, 0.75, 1.4), RUST * 1.15)
		made.box(at * _at(0, 0.05, side * 0.68), Vector3(1.0, 0.75, 0.07), RUST)
		for end: float in [-0.42, 0.42]:
			made.column(at * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 0.42 + 0.04, -0.48, end)), 0.2, 0.2, 0.08, 8, IslandProps.SLATE * 0.8)
	made.box(at * _at(0, -0.33, 0), Vector3(1.0, 0.08, 1.4), RUST * 0.8)


## A chapel without a roof, and the graves of those who were lost at sea.
static func chapel(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(32, ground)
	made.shade_variation = 0.09
	var rng := _random(32)
	var middle := CHAPEL_LAMP.x
	var half := 2.9
	var front := 1.6
	var back := -7.8
	# The floor lies level with the grass, or nobody could walk in.
	made.box(_at(middle, -0.45, (front + back) * 0.5), Vector3(half * 2.0, 1.0, front - back), OLD_STONE * 0.72)
	# Side walls fall away towards the back on the right, and are still high on the left.
	for side: float in [-1.0, 1.0]:
		var tops := PackedFloat32Array()
		for i in 10:
			tops.append(maxf((3.7 - 0.12 * i if side < 0.0 else 3.4 - 0.36 * i) + rng.randf_range(-0.35, 0.3), 0.45))
		# This piece carries a rafter.
		tops[1] = 3.2
		# The third one came down on the low wall.
		if side > 0.0:
			tops[6] = 1.5
		for i in 10:
			var z := front - 0.5 - i * 0.94
			var x := middle + side * half
			var color := OLD_STONE * rng.randf_range(0.88, 1.1)
			if i in [2, 5, 8]:
				# The stone over a window only stays up between two high walls.
				var top := minf(tops[i - 1], tops[i + 1])
				tops[i] = minf(tops[i], 1.2)
				if top > 2.9:
					_wall(made, Vector3(x, 2.5, z), Vector3(0.55, top - 2.5, 0.95), color)
			_wall(made, Vector3(x, 0.0, z), Vector3(0.55, tops[i], 0.95), color)
			if (i + int(side)) % 3 == 0:
				made.boulder(_at(x, tops[i] + 0.02, z), Vector3(0.3, 0.1, 0.42), MOSS, 0.15)
	# The back wall, broken in the middle.
	for i in 6:
		var x := middle - half + 0.5 + i * 0.96
		_wall(made, Vector3(x, 0.0, back), Vector3(0.98, [3.3, 3.8, 3.1, 1.9, 1.1, 0.7][i], 0.55), OLD_STONE * rng.randf_range(0.88, 1.08))
	# The gable with the door still stands, and carries a cross.
	for i in 7:
		var off := (i - 3) * 0.86
		# Sloped edges, and a corner that broke off.
		var top := Vector2(6.3 - absf(off - 0.44) * 1.2, 6.3 - absf(off + 0.44) * 1.2)
		if i == 3:
			top = Vector2(5.9, 5.9)
		elif i == 6:
			top = Vector2(3.6, 2.5)
		var color := OLD_STONE * rng.randf_range(0.92, 1.1)
		if i == 3:
			_wall(made, Vector3(middle, 2.7, front), Vector3(0.88, 1.0, 0.6), color)
			_wall(made, Vector3(middle, 4.6, front), Vector3(0.88, top.x - 4.6, 0.6), color)
		elif i == 2 or i == 4:
			# The door is wider than the hole for the bell above it.
			_slanted(made, middle + off, 2.7, top, front, color)
		else:
			_slanted(made, middle + off, -0.8, top, front, color)
	made.box(_at(middle, 2.72, front + 0.04), Vector3(3.0, 0.32, 0.72), OLD_STONE * 1.12)
	for side: float in [-1.0, 1.0]:
		made.box(_at(middle + side * 1.33, 1.25, front + 0.05), Vector3(0.24, 2.7, 0.7), OLD_STONE * 1.14)
	_cross(made, Transform3D(Basis(Vector3.BACK, -0.09), Vector3(middle, 5.8, front)), 1.4, OLD_STONE * 1.15)
	# What is left of the roof: a pair of rafters on the walls, held by a beam from the gable.
	var ridge := Vector3(middle, 5.3, 0.16)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(middle + side * half, 3.1, 0.16), ridge, 0.13, IslandProps.DARK_WOOD * (1.05 + 0.05 * side), -1.0, 5)
	made.beam(Vector3(middle, 5.2, front), Vector3(middle, 5.12, -0.5), 0.12, IslandProps.DARK_WOOD, -1.0, 5)
	made.beam(Vector3(middle + 0.7, 0.14, -4.54), Vector3(middle + 3.2, 2.11, -4.54), 0.14, IslandProps.DARK_WOOD * 1.1, 0.11, 5)
	# The altar, with a lantern that is never out.
	made.box(_at(middle, 0.55, -6.6), Vector3(1.9, 1.2, 0.85), OLD_STONE * 0.95)
	made.box(_at(middle, 1.18, -6.6), Vector3(2.2, 0.16, 1.05), OLD_STONE * 1.15)
	made.box(_at(middle, 1.29, -6.6), Vector3(0.3, 0.06, 0.3), IslandProps.SLATE)
	made.box(_at(middle, 1.48, -6.6), Vector3(0.24, 0.34, 0.24), IslandProps.LAMP, 0.85, true)
	made.column(_at(middle, 1.65, -6.6), 0.22, 0.02, 0.18, 4, IslandProps.SLATE)
	for side: float in [-1.0, 1.0]:
		made.box(_at(middle + side * 1.5, 0.28, -3.2), Vector3(1.5, 0.12, 0.42), IslandProps.GREY_WOOD * 0.8)
		for end: float in [-0.55, 0.55]:
			made.box(_at(middle + side * 1.5 + end, 0.12, -3.2), Vector3(0.1, 0.34, 0.36), IslandProps.DARK_WOOD)
	_graves(made, rng)
	# Fallen stones around the walls.
	for i in 11:
		var side := -1.0 if i % 4 == 0 else 1.0
		var x := middle + side * (half + rng.randf_range(0.5, 1.2))
		made.stand_at(x, rng.randf_range(back, front - 1.5), rng.randf() * TAU, Vector2(0.25, 0.25))
		made.box(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))), Vector3(0, 0.14, 0)), Vector3(0.6, 0.38, 0.45) * rng.randf_range(0.7, 1.15), OLD_STONE * rng.randf_range(0.85, 1.05))
	return made.build()


## Crooked crosses and stones in rows, a low wall around them, and an anchor for those who were never found.
static func _graves(made: LowPoly, rng: RandomNumberGenerator) -> void:
	for row in 3:
		for i in 4:
			if row == 1 and i == 2:
				continue
			var x := 2.2 + i * 1.95 + rng.randf_range(-0.2, 0.2)
			var z := -6.2 + row * 3.0 + rng.randf_range(-0.2, 0.2)
			made.stand_at(x, z + 0.95, 0.0, Vector2(0.4, 0.8), true)
			made.boulder(_at(0, 0.0, 0), Vector3(0.5, 0.2, 0.95), SOIL.lerp(MOSS, 0.55), 0.12)
			made.stand_at(x, z, rng.randf_range(-0.14, 0.14), Vector2(0.2, 0.2))
			var lean := Basis.from_euler(Vector3(rng.randf_range(-0.16, 0.12), 0, rng.randf_range(-0.17, 0.17)))
			if (row + i) % 3 == 0:
				made.box(Transform3D(lean, Vector3(0, 0.35, 0)), Vector3(0.72, 1.25, 0.18), OLD_STONE * rng.randf_range(0.85, 1.05), 0.82)
			else:
				_cross(made, Transform3D(lean, Vector3(0, -0.3, 0)), 1.65, IslandProps.GREY_WOOD * rng.randf_range(0.7, 1.0))
	made.stand_at(6.0, -2.35, 0.35)
	made.box(_at(0, 0.1, 0), Vector3(1.6, 0.6, 1.2), OLD_STONE * 0.9, 0.9)
	var iron := Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0, 0.3, 0))
	made.beam(iron * Vector3(0, 0, 0), iron * Vector3(0, 2.1, 0), 0.09, RUST, -1.0, 5)
	made.beam(iron * Vector3(-0.6, 1.75, 0), iron * Vector3(0.6, 1.75, 0), 0.07, RUST * 1.1, -1.0, 5)
	for side: float in [-1.0, 1.0]:
		made.beam(iron * Vector3(0, 0.12, 0), iron * Vector3(side * 0.62, 0.55, 0), 0.09, RUST, 0.07, 5)
		made.beam(iron * Vector3(side * 0.62, 0.55, 0), iron * Vector3(side * 0.74, 0.92, 0), 0.12, RUST, 0.02, 4)
	# The wall is open towards the trail.
	var posts: Array[Vector2] = []
	for i in 9:
		posts.append(Vector2(0.9 + i * 1.05, -8.2))
	for i in 9:
		posts.append(Vector2(9.7, -7.4 + i * 1.05))
	for i in 3:
		posts.append(Vector2(9.0 - i * 1.05, 2.5))
	for i in posts.size():
		if i == 5 or i == 13:
			continue
		made.stand_at(posts[i].x, posts[i].y, (0.0 if i < 9 or i > 17 else PI * 0.5) + rng.randf_range(-0.07, 0.07), Vector2(0.5, 0.2))
		made.box(_at(0, 0.2, 0), Vector3(1.08, rng.randf_range(0.8, 1.15), 0.42), OLD_STONE * rng.randf_range(0.82, 1.0))
	made.base = Transform3D.IDENTITY


## A bench with a view, beside an iron basket in which fires were lit to warn ships.
static func lookout(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(33, ground)
	# On the level ground by the path, well back from the edge.
	Houses._bench(made, 0.9, 3.0, -0.12, 2.0)
	made.stand_at(-1.5, 0.2, 0.0, Vector2(1.0, 1.0))
	made.column(_at(0, -0.5, 0), 1.1, 0.95, 1.0, 8, OLD_STONE * 0.6)
	for row in 4:
		for i in 9:
			var turn := Basis(Vector3.UP, TAU * (i + 0.5 * (row % 2)) / 9.0)
			var radius: float = [1.04, 0.98, 0.92, 0.72][row]
			made.box(Transform3D(turn, turn * Vector3(0, 0.02 + row * 0.24, radius)), Vector3(radius * 0.72, 0.23, 0.36), OLD_STONE * (0.84 + 0.07 * ((i * 5 + row * 3) % 5)), 0.96)
	made.column(_at(0, 0.5, 0), 0.8, 0.7, 0.37, 9, OLD_STONE * 0.92)
	made.column(_at(0, 0.8, 0), 0.14, 0.12, 0.7, 6, RUST)
	for i in 8:
		var out := Vector2.from_angle(TAU * i / 8.0)
		made.beam(Vector3(out.x * 0.3, 1.45, out.y * 0.3), Vector3(out.x * 0.62, 2.3, out.y * 0.62), 0.04, RUST, -1.0, 4)
		var next := Vector2.from_angle(TAU * (i + 1) / 8.0)
		for ring: Vector2 in [Vector2(0.62, 2.28), Vector2(0.46, 1.85)]:
			made.beam(Vector3(out.x * ring.x, ring.y, out.y * ring.x), Vector3(next.x * ring.x, ring.y, next.y * ring.x), 0.035, RUST * 1.1, -1.0, 4)
	made.column(_at(0, 1.42, 0), 0.34, 0.36, 0.06, 8, RUST * 0.8)
	for i in 5:
		var out := Vector2.from_angle(i * 1.3) * 0.32
		made.beam(Vector3(out.x, 1.5, out.y), Vector3(-out.x * 1.1, 2.4 + 0.08 * (i % 3), -out.y * 0.9), 0.09, Color(0.13, 0.11, 0.1), 0.07, 5)
	# Firewood that nobody needs any more.
	made.stand_at(-1.6, -2.1, 0.2, Vector2(0.8, 0.4))
	for i in 9:
		var spot := Vector3(0, 0.13 + 0.25 * floorf(i / 5.0), -0.55 + 0.28 * (i % 5) + 0.14 * floorf(i / 5.0))
		made.beam(spot - Vector3(0.6, 0, 0), spot + Vector3(0.6, 0, 0), 0.14, IslandProps.GREY_WOOD * (0.75 + 0.08 * (i % 4)), -1.0, 6, IslandProps.GREY_WOOD * 1.15)
	# A pole with what the wind left of a flag.
	made.stand_at(3.1, -0.9, 0.0, Vector2(0.4, 0.4))
	made.beam(Vector3(0, -0.6, 0), Vector3(0.12, 5.4, 0.05), 0.08, IslandProps.GREY_WOOD, 0.05, 5)
	for i in 5:
		var out := Vector2.from_angle(TAU * i / 5.0) * 0.36
		made.boulder(_at(out.x, 0.1, out.y), Vector3(0.3, 0.26, 0.3), ROCK, 0.2)
	var cloth := PackedVector3Array([Vector3(0.12, 5.3, 0.05), Vector3(0.75, 5.15, 0.2), Vector3(1.35, 5.0, 0.0), Vector3(0.12, 4.55, 0.05), Vector3(0.72, 4.6, 0.16), Vector3(1.0, 4.75, 0.08)])
	for facing: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		made.quad(cloth[0], cloth[1], cloth[4], cloth[3], IslandProps.RED * 0.95, facing)
		made.quad(cloth[1], cloth[2], cloth[5], cloth[4], IslandProps.RED * 0.85, facing)
	made.base = Transform3D.IDENTITY
	return made.build()


## A footbridge along Z. Its deck is at y = 0, and its ends lie on the banks.
static func bridge(_ground: Callable, length: float) -> ArrayMesh:
	var made := LowPoly.new(34)
	made.shade_variation = 0.1
	var half := length * 0.5
	var wide := 2.3
	var planks := roundi(length / 0.36)
	for i in planks:
		var z := lerpf(-half, half, (i + 0.5) / planks)
		var turn := Basis(Vector3.UP, 0.03 * (i * 7 % 3 - 1))
		made.box(Transform3D(turn, Vector3(0.03 * (i * 5 % 3 - 1), -0.05, z)), Vector3(wide, 0.1, 0.33), IslandProps.GREY_WOOD * (0.82 + 0.07 * (i * 5 % 4)))
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.8, -0.24, -half - 0.2), Vector3(side * 0.8, -0.24, half + 0.2), 0.15, IslandProps.DARK_WOOD, -1.0, 6)
		var posts := 4
		var before := Vector3.ZERO
		for i in posts + 1:
			var z := lerpf(-half + 0.25, half - 0.25, float(i) / posts)
			var top := Vector3(side * (wide * 0.5 + 0.06), 0.98 - 0.05 * (i % 2), z)
			made.beam(Vector3(side * wide * 0.5, -0.5 if i % posts else -1.0, z), top, 0.075, IslandProps.DARK_WOOD, 0.06, 5)
			if i > 0:
				made.beam(before - Vector3(0, 0.08, 0), top - Vector3(0, 0.08, 0), 0.05, IslandProps.GREY_WOOD, -1.0, 5)
				# One of the lower rails is missing.
				if not (side > 0.0 and i == 3):
					made.beam(before - Vector3(0, 0.5, 0), top - Vector3(0, 0.5, 0), 0.04, IslandProps.GREY_WOOD * 0.9, -1.0, 4)
			before = top
	# Stone footings, or the ends would hang over the bank.
	for end: float in [-1.0, 1.0]:
		made.box(_at(0, -0.75, end * (half + 0.02)), Vector3(wide + 0.35, 1.3, 0.6), OLD_STONE * 0.85, 0.94)
	# Unseen: an even floor over the planks, and ramps down to the banks.
	var w := wide * 0.5
	for piece: Array in [[-half, 0.02, half, 0.02], [half, 0.02, half + 1.6, -0.6], [-half - 1.6, -0.6, -half, 0.02]]:
		var a := Vector3(-w, piece[1], piece[0])
		var b := Vector3(w, piece[1], piece[0])
		var c := Vector3(w, piece[3], piece[2])
		var d := Vector3(-w, piece[3], piece[2])
		made.slopes.append_array([a, b, c, a, c, d])
	return made.build()


## Boards on a post, one for each direction in radians: 0 points to +Z.
static func signpost(ground: Callable, ways: PackedFloat32Array) -> ArrayMesh:
	var made := LowPoly.new(35 + ways.size(), ground)
	made.stand_at(0, 0, 0, Vector2(0.15, 0.15))
	made.beam(Vector3(0, -0.6, 0), Vector3(0.06, 2.5, 0), 0.085, IslandProps.DARK_WOOD, 0.07, 6)
	for i in ways.size():
		var at := Transform3D(Basis(Vector3.UP, ways[i] - PI * 0.5) * Basis(Vector3.BACK, 0.05 * (i % 2 * 2 - 1)), Vector3(0.05, 2.15 - i * 0.36, 0))
		var color := IslandProps.GREY_WOOD * (1.05 - 0.1 * (i % 2))
		made.box(at * _at(0.42, 0, 0.09), Vector3(0.95, 0.26, 0.05), color)
		# The pointed end.
		var tip := [Vector3(0.89, 0.13, 0.065), Vector3(0.89, -0.13, 0.065), Vector3(1.1, 0, 0.065), Vector3(0.89, 0.13, 0.115), Vector3(0.89, -0.13, 0.115), Vector3(1.1, 0, 0.115)]
		made.triangle(at * tip[0], at * tip[1], at * tip[2], color, -at.basis.z)
		made.triangle(at * tip[3], at * tip[4], at * tip[5], color, at.basis.z)
		made.quad(at * tip[0], at * tip[2], at * tip[5], at * tip[3], color, at.basis * Vector3(1, 1, 0))
		made.quad(at * tip[1], at * tip[2], at * tip[5], at * tip[4], color, at.basis * Vector3(1, -1, 0))
	for i in 4:
		var out := Vector2.from_angle(TAU * i / 4.0 + 0.4) * 0.22
		made.boulder(_at(out.x, 0.05, out.y), Vector3(0.18, 0.15, 0.17), ROCK, 0.2)
	return made.build()


## A piece of wall whose foot goes into the ground, if it starts there.
static func _wall(made: LowPoly, foot: Vector3, size: Vector3, color: Color) -> void:
	var sunk := 0.8 if foot.y == 0.0 else 0.0
	made.box(_at(foot.x, foot.y + (size.y - sunk) * 0.5, foot.z), Vector3(size.x, size.y + sunk, size.z), color)


## A piece of the gable whose top is higher on one side: x is the height on the left, y on the right.
static func _slanted(made: LowPoly, x: float, foot: float, top: Vector2, z: float, color: Color) -> void:
	var l := x - 0.44
	var r := x + 0.44
	for side: float in [-0.3, 0.3]:
		made.quad(Vector3(l, foot, z + side), Vector3(r, foot, z + side), Vector3(r, top.y, z + side), Vector3(l, top.x, z + side), color, Vector3(0, 0, side))
	made.quad(Vector3(l, top.x, z - 0.3), Vector3(r, top.y, z - 0.3), Vector3(r, top.y, z + 0.3), Vector3(l, top.x, z + 0.3), color * 1.08, Vector3.UP)
	made.quad(Vector3(l, foot, z - 0.3), Vector3(l, top.x, z - 0.3), Vector3(l, top.x, z + 0.3), Vector3(l, foot, z + 0.3), color, Vector3.LEFT)
	made.quad(Vector3(r, foot, z - 0.3), Vector3(r, top.y, z - 0.3), Vector3(r, top.y, z + 0.3), Vector3(r, foot, z + 0.3), color, Vector3.RIGHT)


static func _cross(made: LowPoly, at: Transform3D, tall: float, color: Color) -> void:
	var thick := tall * 0.09
	made.box(at * _at(0, tall * 0.5, 0), Vector3(thick, tall, thick), color)
	made.box(at * _at(0, tall * 0.7, 0), Vector3(tall * 0.5, thick, thick * 0.95), color * 1.05)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _random(random_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	return rng
