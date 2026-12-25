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
	made.beam(Vector3(0, -0.6, 0), top, 0.24, GREY_WOOD, 0.05, 6)
	for i in 6:
		var start := top * rng.randf_range(0.35, 0.85)
		var out := Vector2.from_angle(i * 2.4 + rng.randf()) * rng.randf_range(0.8, 1.7)
		var elbow := start + Vector3(out.x, 0.5, out.y) * 0.6
		made.beam(start, elbow, 0.09, GREY_WOOD, 0.06, 4)
		made.beam(elbow, elbow + Vector3(out.x * 0.4, 0.8, out.y * 0.4), 0.06, GREY_WOOD, 0.01, 4)
	return made.build()


static func bush(green: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 50)
	made.boulder(_at(0, 0.35, 0), Vector3(0.9, 0.7, 0.8), green * 1.25, 0.2)
	made.boulder(_at(0.75, 0.2, 0.3), Vector3(0.6, 0.5, 0.6), green * 1.45, 0.2)
	return made.build()


static func rock(color: Color, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 70)
	made.boulder(_at(0, 0.2, 0), Vector3(1.0, 0.8, 0.85), color, 0.28)
	if variant % 2 == 0:
		made.boulder(_at(0.95, 0.0, 0.35), Vector3(0.5, 0.45, 0.55), color * 0.9, 0.25)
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
	made.column(_at(0, 0, 0), 0.02, 0.015, 0.36, 3, Color(0.3, 0.4, 0.2))
	made.column(_at(0, 0.34, 0), 0.03, 0.12, 0.07, 5, petals)
	made.column(_at(0, 0.4, 0), 0.05, 0.03, 0.04, 4, Color(0.8, 0.6, 0.25))
	return made.build()


static func fallen_log(variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 14)
	made.beam(Vector3(-1.9, 0.25, 0), Vector3(1.9, 0.3, 0.2), 0.32, WOOD, 0.25, 7)
	made.beam(Vector3(0.6, 0.4, 0), Vector3(0.95, 0.72, 0.6), 0.09, WOOD, 0.04, 4)
	made.boulder(_at(-0.8, 0.5, 0.05), Vector3(0.5, 0.12, 0.28), Color(0.34, 0.43, 0.22), 0.2)
	return made.build()


static func stump() -> ArrayMesh:
	var made := LowPoly.new(16)
	made.column(_at(0, -0.3, 0), 0.5, 0.33, 0.85, 7, DARK_WOOD)
	made.column(_at(0, 0.55, 0), 0.3, 0.29, 0.02, 7, WOOD * 1.4)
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
		made.boulder(_at(spoke.x, 0.08 + size * 0.2, spoke.y), Vector3(size, size * 0.6, size * 0.85), color * rng.randf_range(0.8, 1.15), 0.15)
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
	made.column(_at(0, -1.0, 0), 0.09, 0.07, 3.5, 5, DARK_WOOD)
	made.beam(Vector3(0, 2.4, 0), Vector3(0.55, 2.45, 0), 0.045, DARK_WOOD)
	made.box(_at(0.5, 2.05, 0), Vector3(0.24, 0.34, 0.24), LAMP, 0.85, true)
	made.column(_at(0.5, 2.22, 0), 0.22, 0.02, 0.18, 4, SLATE)
	made.box(_at(0.5, 1.85, 0), Vector3(0.28, 0.05, 0.28), SLATE)
	return made.build()


## The middle of the glass at the top of the lighthouse.
const LIGHTHOUSE_LAMP := Vector3(0, 16.9, 0)


static func lighthouse(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(6, ground)
	made.column(_at(0, -2.0, 0), 4.2, 3.7, 2.7, 10, STONE)
	# The tower, in painted bands.
	var height := 0.7
	for i in 6:
		var low := lerpf(3.0, 1.9, i / 6.0)
		var high := lerpf(3.0, 1.9, (i + 1) / 6.0)
		made.column(_at(0, height, 0), low, high, 2.5, 10, RED if i % 2 == 1 else PLASTER)
		height += 2.5
	made.column(_at(0, height - 0.5, 0), 2.0, 2.8, 0.6, 10, STONE)
	made.column(_at(0, height + 0.1, 0), 2.9, 2.9, 0.15, 10, DARK_WOOD)
	for i in 10:
		var spoke := Vector2.from_angle(TAU * i / 10.0) * 2.7
		var next := Vector2.from_angle(TAU * (i + 1) / 10.0) * 2.7
		made.column(_at(spoke.x, height + 0.2, spoke.y), 0.05, 0.05, 1.0, 4, SLATE)
		made.beam(Vector3(spoke.x, height + 1.2, spoke.y), Vector3(next.x, height + 1.2, next.y), 0.05, SLATE, -1.0, 4)
	made.column(_at(0, height + 0.25, 0), 1.35, 1.35, 1.9, 8, LAMP, true)
	for i in 8:
		var spoke := Vector2.from_angle(TAU * i / 8.0) * 1.38
		made.column(_at(spoke.x, height + 0.25, spoke.y), 0.08, 0.08, 1.9, 4, SLATE)
	made.column(_at(0, height + 2.15, 0), 1.9, 0.12, 1.5, 8, RED)
	made.column(_at(0, height + 3.6, 0), 0.06, 0.03, 1.2, 4, SLATE)
	# Door and windows face +Z, where the trail arrives.
	made.box(_at(0, 1.75, 2.85), Vector3(1.4, 2.3, 0.5), DARK_WOOD)
	made.box(_at(0, 1.65, 3.0), Vector3(1.0, 1.95, 0.35), WOOD)
	made.box(_at(0, -0.4, 3.9), Vector3(2.0, 2.2, 1.4), STONE)
	for i in 3:
		var y := 5.0 + i * 4.1
		var front := lerpf(3.0, 1.9, (y - 0.7) / 15.0) * 0.96
		made.box(_at(0, y, front - 0.05), Vector3(0.75, 1.1, 0.3), DARK_WOOD)
		made.box(_at(0, y, front + 0.06), Vector3(0.5, 0.85, 0.16), LAMP, 1.0, true)
	# The keeper's house leans against the tower.
	var keeper := Transform3D(Basis(Vector3.UP, 0.25), Vector3(-6.0, 0.0, -0.5))
	_house(made, keeper, Vector3(5.0, 2.8, 6.5), PLASTER, SLATE)
	_steps(made, keeper * _at(0, 0.2, 3.4), 1.7)
	_steps(made, _at(0, 0.7, 4.6), 2.0)
	return made.build()


static func cabin(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(7, ground)
	_house(made, Transform3D.IDENTITY, Vector3(6.4, 2.9, 7.4), WOOD, SLATE)
	# Log ends at the corners.
	for x: float in [-3.25, 3.25]:
		for z: float in [-3.75, 3.75]:
			made.column(_at(x, -1.0, z), 0.2, 0.18, 4.0, 6, DARK_WOOD)
	# Porch.
	made.box(_at(0, 0.15, 4.9), Vector3(6.0, 0.3, 2.4), GREY_WOOD)
	made.box(_at(0, -0.9, 4.9), Vector3(5.7, 1.8, 2.2), STONE)
	_steps(made, _at(0, 0.3, 6.1), 1.9)
	for x: float in [-2.8, 2.8]:
		made.column(_at(x, 0.2, 5.9), 0.11, 0.1, 2.6, 5, DARK_WOOD)
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 2.95, 4.95)), Vector3(6.4, 0.14, 2.7), SLATE)
	# Firewood along the wall.
	made.stand_at(4.0, -1.2, 0.0, Vector2(0.6, 1.2))
	for row in 3:
		for i in 7 - row:
			var z := -1.02 + i * 0.34 + row * 0.17
			made.beam(Vector3(-0.5, 0.12 + row * 0.28, z), Vector3(0.5, 0.12 + row * 0.28, z), 0.16, WOOD * 1.15, -1.0, 6)
	_barrel(made, -4.6, 2.0)
	return made.build()


## A shed for nets and boats, next to the jetty.
static func shed(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(8, ground)
	_house(made, Transform3D.IDENTITY, Vector3(4.2, 2.5, 5.2), GREY_WOOD, RED, false)
	_steps(made, _at(0, 0.2, 2.75), 1.7)
	made.stand_at(3.0, 1.0, 0.0, Vector2(0.6, 1.0))
	for spot: Vector3 in [Vector3(0, 0.38, 0.5), Vector3(0.05, 0.38, -0.48), Vector3(0, 1.17, 0.05)]:
		made.box(Transform3D(Basis(Vector3.UP, spot.z * 0.3), spot), Vector3(0.85, 0.8, 0.85), WOOD)
	_barrel(made, -2.8, 1.9)
	_barrel(made, -3.2, 1.0)
	# An upturned rowing boat.
	made.stand_at(4.9, -1.6, 0.5, Vector2(0.7, 1.9), true)
	_boat(made, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 0.62, 0)))
	return made.build()


const VILLAGE_WALLS: Array[Color] = [PLASTER, WOOD, Color(0.62, 0.66, 0.62), Color(0.72, 0.58, 0.42), GREY_WOOD]
const VILLAGE_ROOFS: Array[Color] = [SLATE, RED, Color(0.24, 0.36, 0.37), Color(0.45, 0.28, 0.2)]


static func village_house(ground: Callable, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 100, ground)
	var size := _village_size(variant)
	_house(made, Transform3D.IDENTITY, size, VILLAGE_WALLS[variant % 5], VILLAGE_ROOFS[variant % 4], true, variant % 2 == 1)
	made.box(_at(0, -0.65, size.z * 0.5 + 0.6), Vector3(1.7, 1.6, 1.0), STONE)
	_steps(made, _at(0, 0.15, size.z * 0.5 + 1.1), 1.7)
	if variant % 2 == 0:  # A lean-to for firewood and nets.
		var side := size.x * 0.5 + 0.75
		made.box(Transform3D(Basis(Vector3.BACK, -0.3), Vector3(side, 2.0, -0.4)), Vector3(1.8, 0.12, 3.0), DARK_WOOD)
		for z: float in [-1.7, 0.9]:
			made.column(_at(side + 0.6, -2.0, z), 0.08, 0.08, 3.8, 5, DARK_WOOD)
		made.stand_at(side, -0.65, 0.0, Vector2(0.5, 0.6))
		for i in 6:
			var spot := Vector3(0, 0.12 + 0.29 * floorf(i / 3.0), -0.36 + 0.36 * (i % 3))
			made.beam(spot - Vector3(0.5, 0, 0), spot + Vector3(0.5, 0, 0), 0.16, WOOD, -1.0, 6)
	else:
		_barrel(made, size.x * 0.5 - 0.5, size.z * 0.5 + 0.75)
		made.stand_at(-size.x * 0.5 + 0.5, size.z * 0.5 + 0.8, 0.3)
		made.box(_at(0, 0.32, 0), Vector3(0.75, 0.7, 0.75), WOOD)
	return made.build()


static func village_chimney(variant: int) -> Vector3:
	var size := _village_size(variant)
	return Vector3(size.x * 0.25, size.y + size.x * 0.4 + 1.7, -size.z * 0.2)


static func _village_size(variant: int) -> Vector3:
	return Vector3(4.6 + 0.4 * (variant % 3), 2.7 + 0.5 * (variant % 2), 5.2 + 0.5 * (variant % 4))


## The village hall, with a bell tower that can be seen from the sea.
static func hall(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(120, ground)
	_house(made, Transform3D.IDENTITY, Vector3(6.6, 3.6, 7.6), PLASTER, RED, false)
	made.box(_at(0, -0.6, 4.6), Vector3(2.4, 1.6, 1.5), STONE)
	_steps(made, _at(0, 0.2, 5.35), 2.4)
	var tower := Vector3(0, 0, -2.0)
	made.box(_at(tower.x, 4.2, tower.z), Vector3(2.7, 8.4, 2.7), PLASTER)
	made.box(_at(tower.x, 8.45, tower.z), Vector3(3.1, 0.25, 3.1), DARK_WOOD)
	for x: float in [-1.15, 1.15]:
		for z: float in [-1.15, 1.15]:
			made.column(_at(x, 8.5, tower.z + z), 0.14, 0.14, 1.7, 4, DARK_WOOD)
	for z: float in [-1.15, 1.15]:
		made.beam(Vector3(-1.15, 9.85, tower.z + z), Vector3(1.15, 9.85, tower.z + z), 0.1, DARK_WOOD)
	made.beam(Vector3(0, 9.85, tower.z - 1.15), Vector3(0, 9.85, tower.z + 1.15), 0.17, DARK_WOOD)
	made.column(_at(0, 9.05, tower.z), 0.5, 0.2, 0.75, 7, Color(0.75, 0.55, 0.25))
	made.column(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 10.2, tower.z)), 2.4, 0.05, 2.3, 4, RED)
	made.column(_at(0, 12.3, tower.z), 0.05, 0.03, 1.0, 4, SLATE)
	made.box(_at(0, 7.0, tower.z + 1.36), Vector3(1.2, 1.2, 0.12), DARK_WOOD)
	made.box(_at(0, 7.0, tower.z + 1.42), Vector3(0.95, 0.95, 0.1), LAMP, 1.0, true)
	made.box(_at(0, 7.15, tower.z + 1.48), Vector3(0.09, 0.42, 0.08), DARK_WOOD)
	made.box(_at(0.14, 7.0, tower.z + 1.48), Vector3(0.34, 0.09, 0.08), DARK_WOOD)
	return made.build()


static func well(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(121, ground)
	made.column(_at(0, -1.2, 0), 1.0, 0.95, 2.0, 9, STONE)
	made.column(_at(0, 0.8, 0), 0.72, 0.72, 0.02, 9, Color(0.08, 0.2, 0.23))
	for x: float in [-0.85, 0.85]:
		made.column(_at(x, 0.5, 0), 0.08, 0.07, 1.9, 5, DARK_WOOD)
	made.beam(Vector3(-0.85, 1.75, 0), Vector3(0.85, 1.75, 0), 0.09, WOOD)
	made.roof(_at(0, 2.35, 0), Vector3(1.6, 0.7, 2.4), RED, DARK_WOOD)
	made.column(_at(0.1, 1.15, 0), 0.16, 0.2, 0.3, 6, WOOD)
	made.beam(Vector3(0.1, 1.45, 0), Vector3(0.1, 1.75, 0), 0.02, GREY_WOOD, -1.0, 4)
	return made.build()


static func market_stall(ground: Callable, variant: int) -> ArrayMesh:
	var made := LowPoly.new(variant + 122, ground)
	var stripe: Color = [RED, Color(0.22, 0.42, 0.44), Color(0.72, 0.52, 0.24)][variant % 3]
	for x: float in [-1.25, 1.25]:
		made.column(_at(x, -1.2, 0.75), 0.06, 0.06, 3.4, 5, DARK_WOOD)
		made.column(_at(x, -1.2, -0.75), 0.06, 0.06, 3.9, 5, DARK_WOOD)
	for i in 6:
		made.box(Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(-1.25 + i * 0.5, 2.45, 0.05)), Vector3(0.5, 0.07, 2.0), stripe if i % 2 == 0 else PLASTER)
	made.box(_at(0, 0.15, 0.3), Vector3(2.5, 1.5, 0.8), WOOD)
	made.box(_at(0, 0.93, 0.3), Vector3(2.7, 0.08, 1.0), GREY_WOOD)
	# Trays of fish.
	for tray in 3:
		var x := -0.85 + tray * 0.85
		made.box(_at(x, 1.02, 0.35), Vector3(0.7, 0.12, 0.7), DARK_WOOD)
		for i in 4:
			_fish(made, Transform3D(Basis(Vector3.UP, 0.15 * (i % 2)), Vector3(x - 0.22 + i * 0.15, 1.13, 0.35)), 0.5, [Color(0.5, 0.6, 0.62), Color(0.72, 0.42, 0.3), Color(0.42, 0.5, 0.42)][(tray + variant) % 3])
	_barrel(made, 1.85, -0.2)
	return made.build()


## Two posts and rails with the catch hung up to dry.
static func drying_rack(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(125, ground)
	for x: float in [-1.7, 1.7]:
		for z: float in [-0.5, 0.5]:
			made.beam(Vector3(x, -1.5, z * 1.65), Vector3(x, 2.3, -z * 0.12), 0.07, DARK_WOOD, 0.05)
	for y: float in [1.35, 2.15]:
		made.beam(Vector3(-2.0, y, 0), Vector3(2.0, y, 0), 0.05, WOOD)
		for i in 9:
			_fish(made, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.5 + i * 0.37, y - 0.33, 0)), 0.55, Color(0.55, 0.55, 0.5))
	return made.build()


## Pulled up on the beach, bow towards +Z.
static func rowboat(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(126, ground)
	made.stand_at(0, 0, 0, Vector2(0.7, 1.9), true)
	_boat(made, Transform3D.IDENTITY)
	return made.build()


static func _boat(made: LowPoly, at: Transform3D) -> void:
	var around := made.base
	made.base = around * at
	var ribs := [Vector3(-1.9, 0.55, 0.62), Vector3(-0.8, 0.75, 0.55), Vector3(0.6, 0.72, 0.56), Vector3(2.1, 0.06, 0.8)]
	for i in 3:
		var a: Vector3 = ribs[i]
		var b: Vector3 = ribs[i + 1]
		for side: float in [-1.0, 1.0]:
			var top_a := Vector3(side * a.y, a.z, a.x)
			var top_b := Vector3(side * b.y, b.z, b.x)
			var low_a := Vector3(side * a.y * 0.55, 0.0, a.x * 0.93)
			var low_b := Vector3(side * b.y * 0.55, 0.0 if i < 2 else 0.15, b.x * 0.93)
			made.quad(low_a, low_b, top_b, top_a, RED, Vector3(side, -0.2, 0))
			made.quad(low_a, low_b, top_b, top_a, WOOD, Vector3(-side, 0.2, 0))
			made.beam(top_a, top_b, 0.05, PLASTER, -1.0, 4)
			# The bottom, seen from inside and from below.
			var keel_a := Vector3(0, 0, a.x * 0.93)
			var keel_b := Vector3(0, low_b.y, b.x * 0.93)
			made.quad(low_a, low_b, keel_b, keel_a, WOOD, Vector3.UP)
			made.quad(low_a, low_b, keel_b, keel_a, RED, Vector3.DOWN)
			if i == 2:
				made.triangle(low_b, top_b, Vector3(0, top_b.y, b.x), RED, Vector3.BACK)
				made.triangle(low_b, keel_b, Vector3(0, top_b.y, b.x), RED, Vector3.BACK)
	made.box(_at(0, 0.32, -1.85), Vector3(1.05, 0.62, 0.08), RED)
	for z: float in [-0.9, 0.4]:
		made.box(_at(0, 0.38, z), Vector3(1.4, 0.06, 0.28), GREY_WOOD)
	made.beam(Vector3(0.35, 0.5, -1.7), Vector3(0.2, 0.62, 1.3), 0.035, WOOD)
	made.base = around


static func _fish(made: LowPoly, at: Transform3D, length: float, color: Color) -> void:
	made.box(at * _at(0, 0, 0), Vector3(length * 0.2, length * 0.12, length * 0.7), color)
	made.box(at * _at(0, 0, -length * 0.45), Vector3(length * 0.26, length * 0.05, length * 0.18), color * 0.8)


static func _barrel(made: LowPoly, x: float, z: float) -> void:
	made.stand_at(x, z, 0.0, Vector2(0.35, 0.35))
	made.column(_at(0, -0.04, 0), 0.32, 0.4, 0.48, 8, WOOD)
	made.column(_at(0, 0.44, 0), 0.4, 0.32, 0.45, 8, WOOD)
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
		made.box(at, Vector3(1.5, height, 0.8), STONE, 0.75)
		# Marks that glow faintly on the inner side.
		if i % 2 == 0:
			for mark in 3:
				made.box(at * Transform3D(Basis(Vector3.BACK, 0.7 * (mark - 1)), Vector3(0, 0.55 - mark * 0.5, -0.36 - mark * 0.025)), Vector3(0.42, 0.08, 0.1), RUNE, 1.0, true)
	made.base = Transform3D.IDENTITY
	made.column(_at(0, -1.2, 0), 1.7, 1.45, 1.7, 7, STONE * 0.85)
	made.box(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.68, 0)), Vector3(3.4, 0.4, 2.0), STONE)
	return made.build()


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
	for y: float in [0.9, 1.4]:
		made.beam(Vector3(-2.35, y, -4.5), Vector3(-2.8, y, 1.8), 0.13, WOOD, 0.13, 4)
	made.stand_at(4.6, -2.0, 1.15, Vector2(0.3, 2.3), true)
	made.beam(Vector3(0, 0.14, -2.3), Vector3(0, 0.12, 2.3), 0.2, GREY_WOOD, 0.12, 6)
	made.stand_at(3.6, 3.4, 0.5)
	made.box(Transform3D(Basis.from_euler(Vector3(0.2, 0, 0.3)), Vector3(0, 0.3, 0)), Vector3(0.9, 0.8, 0.9), WOOD)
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
	made.column(_at(0, 0.1, 0), 0.34, 0.0, 0.95, 5, Color(1.0, 0.5, 0.16), true)
	made.column(_at(0.05, 0.1, 0.05), 0.2, 0.0, 0.6, 5, Color(1.0, 0.83, 0.4), true)
	for seat: Vector3 in [Vector3(0, 2.25, 1.53), Vector3(-2.35, 0.1, 0.15)]:
		made.stand_at(seat.x, seat.y, seat.z, Vector2(0.25, 1.1), true)
		made.beam(Vector3(0, 0.2, -1.1), Vector3(0, 0.2, 1.1), 0.28, WOOD, 0.26, 7)
	# A tent.
	made.stand_at(2.6, -2.6, -0.5, Vector2(1.4, 1.7), true)
	var tent := Transform3D.IDENTITY
	made.roof(tent, Vector3(2.9, 2.0, 3.4), Color(0.6, 0.53, 0.38), Color(0.4, 0.33, 0.25))
	made.triangle(tent * Vector3(-0.6, 0.02, 1.73), tent * Vector3(0.6, 0.02, 1.73), tent * Vector3(0, 1.5, 1.73), Color(0.14, 0.11, 0.1), tent.basis.z)
	return made.build()


static func sight(ground: Callable, kind: Island.Sight) -> ArrayMesh:
	match kind:
		Island.Sight.LIGHTHOUSE: return lighthouse(ground)
		Island.Sight.CABIN: return cabin(ground)
		Island.Sight.STONE_CIRCLE: return stone_circle(ground)
		Island.Sight.WRECK: return wreck(ground)
		Island.Sight.CAMP: return camp(ground)
	return null


## Where a sight gives off light: position and range, or a range of 0 for none.
static func light_of(kind: Island.Sight) -> Vector4:
	match kind:
		Island.Sight.LIGHTHOUSE: return Vector4(0, 17.5, 0, 26)
		Island.Sight.CABIN: return Vector4(0, 2.3, 6.4, 11)
		Island.Sight.STONE_CIRCLE: return Vector4(0, 2.2, 0, 11)
		Island.Sight.CAMP: return Vector4(0, 1.1, 0, 11)
	return Vector4.ZERO


## A house with its front door towards +Z.
static func _house(made: LowPoly, at: Transform3D, size: Vector3, wall: Color, tiles: Color, chimney := true,
		right_windows := true) -> void:
	var w := size.x * 0.5
	var d := size.z * 0.5
	made.box(at * _at(0, -0.8, 0), Vector3(size.x + 0.3, 2.0, size.z + 0.3), STONE)
	made.box(at * _at(0, -2.3, 0), Vector3(size.x + 0.2, 2.0, size.z + 0.2), STONE * 0.9)
	# Walls in horizontal courses, so they read as boards rather than one flat block.
	var courses := 6
	for i in courses:
		made.box(at * _at(0, 0.2 + (i + 0.5) * size.y / courses, 0), Vector3(size.x - 0.05 * (i % 2), size.y / courses, size.z - 0.05 * (i % 2)), wall * (0.94 if i % 2 else 1.03))
	var eaves := size.y + 0.2
	made.roof(at * _at(0, eaves, 0), Vector3(size.x, size.x * 0.45, size.z), wall, wall * 0.95)
	# Roof in overlapping rows of tiles.
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (w + 0.45), eaves - 0.35, 0)
		var ridge := Vector3(0, eaves + size.x * 0.45 + 0.1, 0)
		var angle := atan2(ridge.y - foot.y, -foot.x)
		for i in 4:
			var spot := foot.lerp(ridge, (i + 0.5) / 4.0)
			made.box(at * Transform3D(Basis(Vector3.BACK, angle - side * 0.06), spot), Vector3(foot.distance_to(ridge) / 4.0 * 1.12, 0.12, size.z + 0.8), tiles * (0.92 if i % 2 else 1.08))
	made.box(at * _at(0, eaves + size.x * 0.45 + 0.12, 0), Vector3(0.3, 0.2, size.z + 0.9), tiles * 0.75)
	if chimney:
		made.box(at * _at(w * 0.5, eaves + size.x * 0.4, -d * 0.4), Vector3(0.8, 2.2, 0.8), STONE)
		made.box(at * _at(w * 0.5, eaves + size.x * 0.4 + 1.15, -d * 0.4), Vector3(1.0, 0.2, 1.0), STONE * 0.8)
	made.box(at * _at(0, 1.25, d), Vector3(1.35, 2.2, 0.16), DARK_WOOD)
	made.box(at * _at(0, 1.2, d + 0.06), Vector3(1.0, 1.95, 0.12), RED if wall != RED else WOOD)
	made.box(at * _at(0.35, 1.15, d + 0.14), Vector3(0.09, 0.09, 0.09), LAMP)
	for side: float in [-1.0, 1.0]:
		_window(made, at * _at(side * w * 0.62, 1.75, d))
		if side > 0.0 and not right_windows:
			continue
		for z: float in [-d * 0.45, d * 0.45]:
			_window(made, at * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * w, 1.75, z)))


## Stone steps from the edge of a floor down to the ground, however far that is, going towards +Z.
## An unseen slope lies over them, because nobody could walk up otherwise.
static func _steps(made: LowPoly, edge: Transform3D, width: float) -> void:
	var rise := 0.17
	var run := 0.34
	var ground_at := func(z: float) -> float:
		var spot := edge * Vector3(0, 0, z)
		return (made.ground.call(spot.x, spot.z) if made.ground.is_valid() else 0.0) - edge.origin.y
	var count := 0
	while count < 16 and ground_at.call((count + 0.5) * run) < -rise * (count + 1):
		count += 1
		var foot: float = ground_at.call((count - 0.5) * run) - 0.6
		var top := -rise * count
		made.box(edge * _at(0, (top + foot) * 0.5, (count - 0.5) * run), Vector3(width, top - foot, run), STONE * (1.08 if count % 2 else 0.98))
	var end := (count + 1) * run
	var low := -rise * (count + 1)
	var half := width * 0.5
	var corners := [edge * Vector3(-half, 0.01, -0.02), edge * Vector3(half, 0.01, -0.02), edge * Vector3(half, low, end), edge * Vector3(-half, low, end)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		made.slopes.append(corners[i])


static func _window(made: LowPoly, at: Transform3D) -> void:
	made.box(at, Vector3(1.0, 1.1, 0.14), DARK_WOOD)
	made.box(at * _at(0, 0, 0.04), Vector3(0.78, 0.88, 0.12), LAMP, 1.0, true)
	made.box(at * _at(0, 0, 0.07), Vector3(0.07, 0.9, 0.12), DARK_WOOD)
	made.box(at * _at(0, 0, 0.07), Vector3(0.8, 0.07, 0.12), DARK_WOOD)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _random(random_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	return rng
