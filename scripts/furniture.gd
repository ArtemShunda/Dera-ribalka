class_name Furniture
## Things that stand in people's houses, in real metres. "at" is the middle of a thing's back, on
## the floor against the wall, and the thing reaches out along +Z. See Rooms for where they go.

const CLOTHS: Array[Color] = [Color(0.45, 0.24, 0.2), Color(0.27, 0.36, 0.4), Color(0.55, 0.47, 0.32), Color(0.34, 0.38, 0.27), Color(0.42, 0.31, 0.38)]
const LINEN := Color(0.68, 0.64, 0.54)
const BRASS := Color(0.62, 0.47, 0.22)
const BREAD := Color(0.66, 0.44, 0.23)
const PAPER := Color(0.74, 0.68, 0.54)
const SOOT := Color(0.13, 0.12, 0.12)
const COAL := Color(0.62, 0.2, 0.08)
## Where the fire burns in a hearth, and the top of a mattress.
const FIRE := Vector3(0, 0.22, 0.34)
const MATTRESS := 0.5
const BED := Vector2(0.98, 2.1)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## An open fireplace of rough stones, with its chimney going up through the ceiling.
static func hearth(made: LowPoly, at: Transform3D, ceiling: float) -> void:
	made.base = at
	var stone := IslandProps.STONE * 0.8
	made.box(_at(0, 0.05, 0.42), Vector3(1.5, 0.1, 0.9), stone * 0.85)
	made.box(_at(0, 0.6, 0.06), Vector3(1.0, 1.1, 0.12), SOOT)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			made.box(Transform3D(Basis(Vector3.UP, 0.05 * (i % 3 - 1)), Vector3(side * 0.56, 0.24 + i * 0.28, 0.3)), Vector3(0.32, 0.27, 0.6), stone * (0.9 + 0.09 * ((i * 3 + int(side)) % 4)))
	made.box(_at(0, 1.3, 0.32), Vector3(1.6, 0.18, 0.72), Houses.TIMBER)
	made.box(_at(0, (1.39 + ceiling) * 0.5, 0.26), Vector3(1.25, ceiling - 1.39, 0.52), stone * 0.95, 0.72)
	for i in 3:
		made.beam(Vector3(-0.28, 0.16 + 0.05 * (i / 2), 0.24 + 0.14 * (i % 2)), Vector3(0.28, 0.18 + 0.06 * (i % 2), 0.36 - 0.1 * (i % 2)), 0.055, SOOT * 1.6, -1.0, 5)
	for i in 5:
		made.box(Transform3D(Basis(Vector3.UP, i), Vector3(-0.2 + 0.1 * i, 0.13, 0.32 + 0.05 * (i % 2))), Vector3(0.1, 0.05, 0.09), COAL, 0.8, true)
	made.base = Transform3D.IDENTITY


## Flames, around the place of the fire.
static func flames(made: LowPoly) -> void:
	for flame: Array in [[-0.12, 0.2, 0.09], [0.02, 0.34, 0.12], [0.14, 0.23, 0.08], [0.05, 0.2, 0.1]]:
		var spot := _at(flame[0], -0.02, 0.05 * signf(flame[0]))
		made.column(spot, flame[2], 0.0, flame[1], 5, Color(0.93, 0.45, 0.14), true)
		made.column(spot * _at(0, 0.0, 0.05), flame[2] * 0.55, 0.0, flame[1] * 0.6, 5, Color(1.0, 0.74, 0.32), true)


## A pot hanging over the fire. "at" is that of the hearth.
static func pot(made: LowPoly, at: Transform3D) -> void:
	made.base = at
	made.beam(Vector3(0, 1.15, 0.36), Vector3(0, 0.86, 0.36), 0.012, Houses.IRON, -1.0, 4)
	made.column(_at(0, 0.58, 0.36), 0.12, 0.19, 0.12, 8, Houses.IRON * 0.8)
	made.column(_at(0, 0.7, 0.36), 0.19, 0.17, 0.12, 8, Houses.IRON * 0.8)
	made.column(_at(0, 0.81, 0.36), 0.15, 0.15, 0.02, 8, Color(0.42, 0.3, 0.17))
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.17, 0.8, 0.36), Vector3(0, 0.92, 0.36), 0.01, Houses.IRON, -1.0, 4)
	made.base = Transform3D.IDENTITY


## The same pot on a table, with a ladle and a few bowls.
static func soup(made: LowPoly, at: Transform3D) -> void:
	made.base = at
	made.column(_at(0, 0, 0), 0.13, 0.18, 0.09, 8, Houses.IRON * 0.8)
	made.column(_at(0, 0.09, 0), 0.18, 0.165, 0.11, 8, Houses.IRON * 0.8)
	made.column(_at(0, 0.195, 0), 0.145, 0.145, 0.012, 8, Color(0.46, 0.33, 0.18))
	made.beam(Vector3(0.05, 0.2, 0.0), Vector3(0.17, 0.36, 0.05), 0.011, Houses.PALE_WOOD, -1.0, 5)
	for i in 3:
		made.column(_at(-0.33, i * 0.035, 0.05), 0.045, 0.085, 0.05, 8, Houses.CLAY * (0.8 + 0.07 * i))
	made.base = Transform3D.IDENTITY


## A bed with its head against the wall. The quilt is not part of it, see quilt().
static func bed(made: LowPoly, at: Transform3D, wood: Color, size := 1.0) -> void:
	made.base = at.scaled_local(Vector3(minf(size * 1.1, 1.0), 1, size))
	made.box(_at(0, 0.5, 0.05), Vector3(BED.x + 0.08, 1.0, 0.08), wood)
	made.box(_at(0, 0.36, BED.y), Vector3(BED.x + 0.08, 0.72, 0.08), wood)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * BED.x * 0.5, 0.33, BED.y * 0.5), Vector3(0.06, 0.2, BED.y), wood * 0.9)
	made.box(_at(0, MATTRESS - 0.09, BED.y * 0.5), Vector3(BED.x - 0.06, 0.18, BED.y - 0.12), LINEN * 0.85)
	made.box(_at(0, MATTRESS + 0.03, 0.3), Vector3(0.62, 0.09, 0.36), LINEN * 1.1, 0.86)
	made.base = Transform3D.IDENTITY


## The quilt of a bed, flat, or over somebody who sleeps under it.
static func quilt(made: LowPoly, color: Color, is_in_use: bool, size := 1.0) -> void:
	made.base = Transform3D(Basis.from_scale(Vector3(minf(size * 1.1, 1.0), 1, size)), Vector3.ZERO)
	var rows := 7
	var from := 0.64
	for i in rows:
		var ends := []
		for j in 2:
			var part := float(i + j) / rows
			var rise := 0.06
			if is_in_use:
				# Above the coat, which stands out further than the chest.
				rise = 0.41 + 0.02 * sin(part * PI)
			ends.append([lerpf(from, BED.y - 0.05, part), rise])
		var profile := func(end: Array) -> PackedVector3Array:
			var top: float = MATTRESS + end[1]
			return PackedVector3Array([Vector3(-0.53, 0.33, end[0]), Vector3(-0.53, MATTRESS + 0.03, end[0]), Vector3(-0.31, top, end[0]), Vector3(0.31, top, end[0]), Vector3(0.53, MATTRESS + 0.03, end[0]), Vector3(0.53, 0.33, end[0])])
		var a: PackedVector3Array = profile.call(ends[0])
		var b: PackedVector3Array = profile.call(ends[1])
		for k in 5:
			var patch := color * (1.16 if (i + k) % 3 == 0 else 0.86 if (i + k) % 3 == 1 else 1.0)
			made.quad(a[k], a[k + 1], b[k + 1], b[k], patch, Vector3([-1, -1, 0, 1, 1][k], [0, 1, 1, 1, 0][k], 0))
		if i == 0 or i == rows - 1:
			var edge := a if i == 0 else b
			var out := Vector3(0, 0, -1 if i == 0 else 1)
			made.quad(edge[1], edge[2], edge[3], edge[4], LINEN if i == 0 else color * 0.8, out)
			made.quad(edge[0], edge[1], edge[4], edge[5], color * 0.8, out)
	made.base = Transform3D.IDENTITY


static func table(made: LowPoly, at: Transform3D, size: Vector2, wood: Color, height := 0.76) -> void:
	made.base = at
	for i in 4:
		made.box(_at(0, height - 0.03, size.y * (i + 0.5) / 4.0), Vector3(size.x, 0.06, size.y / 4.0 - 0.012), wood * (1.06 if i % 2 else 0.95))
	made.box(_at(0, height - 0.11, size.y * 0.5), Vector3(size.x - 0.14, 0.1, size.y - 0.14), wood * 0.75)
	for x: float in [-1.0, 1.0]:
		for z: float in [0.09, size.y - 0.09]:
			made.box(_at(x * (size.x * 0.5 - 0.09), height * 0.5 - 0.04, z), Vector3(0.08, height - 0.08, 0.08), wood * 0.7)
	made.base = Transform3D.IDENTITY


## "at" is the middle of the seat, and whoever sits there looks along -Z, like people do.
static func chair(made: LowPoly, at: Transform3D, wood: Color, cushion := Color.TRANSPARENT) -> void:
	made.base = at
	made.box(_at(0, 0.48, -0.03), Vector3(0.46, 0.05, 0.44), wood)
	for x: float in [-0.19, 0.19]:
		made.box(_at(x, 0.23, -0.21), Vector3(0.05, 0.46, 0.05), wood * 0.85)
		made.box(_at(x, 0.5, 0.2), Vector3(0.05, 1.0, 0.05), wood * 0.85)
	for y: float in [0.72, 0.93]:
		made.box(_at(0, y, 0.2), Vector3(0.4, 0.09, 0.03), wood * 1.05)
	if cushion.a > 0.0:
		made.box(_at(0, 0.52, -0.03), Vector3(0.4, 0.05, 0.38), cushion, 0.9)
	made.base = Transform3D.IDENTITY


static func armchair(made: LowPoly, at: Transform3D, cloth: Color) -> void:
	made.base = at
	made.box(_at(0, 0.25, 0.0), Vector3(0.72, 0.36, 0.66), cloth * 0.8)
	made.box(_at(0, 0.47, -0.05), Vector3(0.52, 0.11, 0.56), cloth * 1.12, 0.94)
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.78, 0.33)), Vector3(0.7, 0.86, 0.16), cloth, 0.88)
	for x: float in [-0.35, 0.35]:
		made.box(_at(x, 0.52, -0.02), Vector3(0.14, 0.34, 0.62), cloth * 0.92)
		for z: float in [-0.27, 0.27]:
			made.box(_at(x * 0.86, 0.04, z), Vector3(0.06, 0.08, 0.06), Houses.TIMBER)
	made.base = Transform3D.IDENTITY


static func stool(made: LowPoly, at: Transform3D, wood: Color) -> void:
	made.base = at
	made.column(_at(0, 0.45, 0), 0.19, 0.19, 0.05, 8, wood)
	for i in 3:
		var out := Vector2.from_angle(TAU * i / 3.0 + 0.4)
		made.beam(Vector3(out.x * 0.19, 0, out.y * 0.19), Vector3(out.x * 0.1, 0.46, out.y * 0.1), 0.024, wood * 0.8, -1.0, 4)
	made.base = Transform3D.IDENTITY


static func bench(made: LowPoly, at: Transform3D, wide: float, wood: Color) -> void:
	made.base = at
	made.box(_at(0, 0.46, 0), Vector3(wide, 0.07, 0.34), wood)
	for x: float in [-0.4, 0.4]:
		made.box(_at(x * wide, 0.21, 0), Vector3(0.08, 0.43, 0.28), wood * 0.75)
	made.base = Transform3D.IDENTITY


## A board on the wall. "goods" says what stands on it: jars, books, pots, bread, stones or tins.
static func shelf(made: LowPoly, at: Transform3D, height: float, wide: float, goods := "", fullness := 0.8) -> void:
	made.base = at
	made.box(_at(0, height, 0.14), Vector3(wide, 0.045, 0.28), Houses.PALE_WOOD * 0.72)
	for x: float in [-0.4, 0.4]:
		made.beam(Vector3(x * wide, height - 0.2, 0.01), Vector3(x * wide, height - 0.02, 0.22), 0.02, Houses.TIMBER, -1.0, 4)
	if goods == "":
		made.base = Transform3D.IDENTITY
		return
	var rng := Houses._random(int(wide * 100.0 + height * 1000.0 + at.origin.x * 37.0))
	var x := -wide * 0.5 + 0.1
	while x < wide * 0.5 - 0.1:
		var spot := _at(x, height + 0.022, 0.14)
		var step := 0.17
		if rng.randf() < fullness:
			match goods:
				"jars":
					made.column(spot, 0.06, 0.055, 0.15, 7, [Color(0.5, 0.34, 0.2), Color(0.36, 0.42, 0.26), Color(0.56, 0.5, 0.36), Color(0.44, 0.2, 0.18)][rng.randi() % 4])
					made.column(spot * _at(0, 0.15, 0), 0.048, 0.048, 0.03, 7, Houses.TIMBER * 1.2)
				"books":
					var tall := rng.randf_range(0.17, 0.25)
					made.box(spot * _at(0, tall * 0.5, 0), Vector3(0.045, tall, 0.17), CLOTHS[rng.randi() % 5] * rng.randf_range(0.8, 1.2))
					step = 0.055
				"pots":
					made.column(spot, 0.06, 0.1, 0.1, 8, [Houses.CLAY * 0.8, Houses.IRON, LINEN * 0.9][rng.randi() % 3])
					step = 0.24
				"bread":
					made.boulder(spot * _at(0, 0.06, 0), Vector3(0.13, 0.09, 0.1), BREAD * rng.randf_range(0.85, 1.1), 0.1)
					step = 0.29
				"stones":
					made.boulder(spot * _at(0, 0.05, 0), Vector3.ONE * rng.randf_range(0.05, 0.09), [IslandProps.STONE * 0.7, Color(0.25, 0.36, 0.38), Color(0.5, 0.36, 0.22)][rng.randi() % 3], 0.35)
					step = 0.2
				"tins":
					made.box(spot * _at(0, 0.07, 0), Vector3(0.12, 0.14, 0.12), Houses.POOR_PAINTS[rng.randi() % 4] * rng.randf_range(0.9, 1.25))
				"lanterns":
					lantern(made, at * spot, rng.randf() < 0.3)
					made.base = at
					step = 0.3
		x += step
	made.base = Transform3D.IDENTITY


## A small lantern that stands somewhere. "spot" is in the room, not on a thing.
static func lantern(made: LowPoly, spot: Transform3D, is_lit: bool) -> void:
	made.base = spot
	made.box(_at(0, 0.02, 0), Vector3(0.14, 0.04, 0.14), Houses.IRON)
	if is_lit:
		made.box(_at(0, 0.12, 0), Vector3(0.09, 0.16, 0.09), IslandProps.LAMP, 0.9, true)
	else:
		made.box(_at(0, 0.12, 0), Vector3(0.09, 0.16, 0.09), Color(0.34, 0.37, 0.36), 0.9)
	made.column(_at(0, 0.2, 0), 0.09, 0.02, 0.07, 4, Houses.IRON)
	made.base = Transform3D.IDENTITY


static func candle(made: LowPoly, spot: Transform3D, is_lit := true) -> void:
	made.base = spot
	made.column(_at(0, 0, 0), 0.06, 0.05, 0.02, 7, BRASS)
	made.column(_at(0, 0.02, 0), 0.02, 0.018, 0.11, 6, LINEN * 1.15)
	if is_lit:
		made.column(_at(0, 0.13, 0), 0.012, 0.0, 0.05, 5, IslandProps.LAMP, true)
	made.base = Transform3D.IDENTITY


## Bowls, a mug and half a loaf, on a table of this height.
static func meal(made: LowPoly, spot: Transform3D) -> void:
	made.base = spot
	made.column(_at(-0.14, 0, 0.05), 0.05, 0.1, 0.06, 8, Houses.CLAY * 0.85)
	made.column(_at(0.1, 0, 0.12), 0.04, 0.045, 0.1, 7, LINEN * 0.9)
	made.boulder(_at(0.2, 0.05, -0.1), Vector3(0.12, 0.08, 0.08), BREAD, 0.1)
	made.base = Transform3D.IDENTITY


static func cupboard(made: LowPoly, at: Transform3D, size: Vector3, paint: Color) -> void:
	made.base = at
	made.box(_at(0, size.y * 0.5, size.z * 0.5), size, paint * 0.85)
	made.box(_at(0, size.y + 0.03, size.z * 0.5), Vector3(size.x + 0.08, 0.06, size.z + 0.06), Houses.TIMBER)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * size.x * 0.245, size.y * 0.52, size.z + 0.01), Vector3(size.x * 0.45, size.y * 0.86, 0.03), paint)
		made.box(_at(side * size.x * 0.245, size.y * 0.52, size.z + 0.026), Vector3(size.x * 0.32, size.y * 0.68, 0.02), paint * 1.14)
		made.box(_at(side * 0.05, size.y * 0.52, size.z + 0.05), Vector3(0.025, 0.08, 0.03), BRASS)
	made.base = Transform3D.IDENTITY


static func chest(made: LowPoly, at: Transform3D, wood: Color, size := Vector3(0.95, 0.42, 0.5)) -> void:
	made.base = at
	made.box(_at(0, size.y * 0.5, size.z * 0.5), size, wood)
	made.box(_at(0, size.y + 0.06, size.z * 0.5), Vector3(size.x + 0.04, 0.12, size.z + 0.04), wood * 1.12, 0.9)
	for x: float in [-0.32, 0.32]:
		made.box(_at(x * size.x, size.y * 0.5 + 0.05, size.z * 0.5), Vector3(0.06, size.y + 0.14, size.z + 0.05), Houses.IRON)
	made.box(_at(0, size.y - 0.02, size.z + 0.02), Vector3(0.1, 0.12, 0.04), BRASS)
	made.base = Transform3D.IDENTITY


static func rug(made: LowPoly, x: float, z: float, size: Vector2, color: Color) -> void:
	made.base = _at(x, 0, z)
	for i in 6:
		made.box(_at(0, 0.012, ((i + 0.5) / 6.0 - 0.5) * size.y), Vector3(size.x, 0.024, size.y / 6.0), color * [0.8, 1.15, 0.95, 0.95, 1.15, 0.8][i])
	made.base = Transform3D.IDENTITY


static func crate(made: LowPoly, x: float, z: float, yaw: float, size := 0.55, y := 0.0) -> void:
	made.base = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
	made.box(_at(0, size * 0.5, 0), Vector3(size, size, size), Houses.PALE_WOOD * 0.62)
	for side in 4:
		var turn := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(0, size * 0.5, 0))
		for end: float in [-0.42, 0.42]:
			made.box(turn * _at(0, end * size, size * 0.5), Vector3(size * 1.06, size * 0.15, 0.04), Houses.PALE_WOOD * 0.52)
	made.base = Transform3D.IDENTITY


static func barrel(made: LowPoly, x: float, z: float) -> void:
	made.base = _at(x, 0, z)
	made.column(_at(0, 0, 0), 0.26, 0.32, 0.4, 8, IslandProps.WOOD)
	made.column(_at(0, 0.4, 0), 0.32, 0.26, 0.4, 8, IslandProps.WOOD)
	for y: float in [0.16, 0.6]:
		made.column(_at(0, y, 0), 0.325, 0.325, 0.05, 8, Houses.IRON)
	made.base = Transform3D.IDENTITY


static func basket(made: LowPoly, x: float, z: float, fill: Color, size := 1.0) -> void:
	made.base = _at(x, 0, z).scaled_local(Vector3.ONE * size)
	made.column(_at(0, 0, 0), 0.2, 0.27, 0.3, 8, Houses.ROPE * 0.75)
	made.column(_at(0, 0.27, 0), 0.29, 0.29, 0.05, 8, Houses.ROPE * 0.9)
	for i in 5:
		var out := Vector2.from_angle(i * 1.26) * 0.12
		made.boulder(_at(out.x, 0.31, out.y), Vector3(0.1, 0.08, 0.1), fill * (0.85 + 0.08 * i), 0.2)
	made.base = Transform3D.IDENTITY


static func firewood(made: LowPoly, at: Transform3D) -> void:
	made.base = at
	for i in 9:
		var row := i / 4 if i < 8 else 2
		made.beam(Vector3(-0.27, 0.09 + row * 0.15, 0.12 + 0.16 * (i % 4) + 0.05 * row), Vector3(0.27, 0.09 + row * 0.15, 0.12 + 0.16 * (i % 4) + 0.05 * row), 0.08, IslandProps.WOOD * (0.75 + 0.08 * (i % 4)), -1.0, 6)
	made.base = Transform3D.IDENTITY


## Coats and hats on hooks.
static func hooks(made: LowPoly, at: Transform3D, coats: Array[Color]) -> void:
	made.base = at
	var wide := coats.size() * 0.36
	made.box(_at(0, 1.72, 0.03), Vector3(wide + 0.1, 0.1, 0.05), Houses.TIMBER * 1.2)
	for i in coats.size():
		var x := (i + 0.5) * 0.36 - wide * 0.5
		made.box(_at(x, 1.7, 0.09), Vector3(0.03, 0.03, 0.1), Houses.IRON)
		if coats[i].a > 0.0:
			made.box(_at(x, 1.24, 0.12), Vector3(0.36, 0.86, 0.13), coats[i], 0.62)
			made.box(_at(x + 0.15, 1.3, 0.13), Vector3(0.09, 0.62, 0.1), coats[i] * 0.85, 0.8)
	made.base = Transform3D.IDENTITY


## A picture in a frame: "face", "ship", "house" or "sun".
static func picture(made: LowPoly, at: Transform3D, height: float, size: Vector2, what: String) -> void:
	made.base = at * _at(0, height, 0.02)
	made.box(_at(0, 0, 0), Vector3(size.x, size.y, 0.04), Houses.TIMBER * 1.1)
	made.box(_at(0, 0, 0.012), Vector3(size.x - 0.08, size.y - 0.08, 0.04), PAPER * 0.85)
	var z := 0.036
	match what:
		"face":
			made.box(_at(0, -size.y * 0.24, z), Vector3(size.x * 0.5, size.y * 0.26, 0.01), Color(0.2, 0.26, 0.32), 0.7)
			made.box(_at(0, size.y * 0.04, z), Vector3(size.x * 0.24, size.y * 0.32, 0.012), Color(0.62, 0.45, 0.34), 0.9)
			made.box(_at(0, size.y * 0.22, z), Vector3(size.x * 0.34, size.y * 0.1, 0.016), Color(0.2, 0.26, 0.32), 0.8)
		"ship":
			made.box(_at(0, -size.y * 0.26, z), Vector3(size.x * 0.78, size.y * 0.2, 0.01), Color(0.25, 0.4, 0.43))
			made.box(_at(0, -size.y * 0.13, z), Vector3(size.x * 0.4, size.y * 0.12, 0.014), Color(0.4, 0.22, 0.16))
			made.box(_at(-size.x * 0.03, size.y * 0.1, z), Vector3(size.x * 0.26, size.y * 0.32, 0.014), Color(0.8, 0.76, 0.64), 0.3)
		"house":
			made.box(_at(0, -size.y * 0.12, z), Vector3(size.x * 0.4, size.y * 0.3, 0.01), Color(0.55, 0.25, 0.2))
			made.box(_at(0, size.y * 0.13, z), Vector3(size.x * 0.54, size.y * 0.22, 0.01), Color(0.25, 0.32, 0.42), 0.15)
		"sun":
			made.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(size.x * 0.14, size.y * 0.14, z - 0.01)), size.x * 0.15, size.x * 0.15, 0.015, 8, Color(0.82, 0.62, 0.22))
			made.box(_at(0, -size.y * 0.26, z), Vector3(size.x * 0.76, size.y * 0.22, 0.01), Color(0.3, 0.45, 0.3))
	made.base = Transform3D.IDENTITY


## A sheet of paper with a drawing in lines: "boat", "map" or nothing.
static func sheet(made: LowPoly, at: Transform3D, height: float, size: Vector2, what := "") -> void:
	made.base = at * _at(0, height, 0.012)
	made.box(_at(0, 0, 0), Vector3(size.x, size.y, 0.012), PAPER)
	var ink := Color(0.25, 0.24, 0.26)
	match what:
		"boat":
			var hull := [Vector2(-0.38, 0.1), Vector2(-0.3, -0.12), Vector2(0.26, -0.14), Vector2(0.4, 0.14), Vector2(-0.38, 0.1)]
			for i in 4:
				_ink_line(made, hull[i] * size, hull[i + 1] * size, ink)
			for x: float in [-0.2, -0.05, 0.1, 0.24]:
				_ink_line(made, Vector2(x, -0.12) * size, Vector2(x, 0.11) * size, ink)
		"map":
			made.box(_at(-0.12 * size.x, 0.08 * size.y, 0.004), Vector3(0.24 * size.x, 0.26 * size.y, 0.012), Color(0.52, 0.5, 0.34), 0.7)
			made.box(_at(0.24 * size.x, -0.2 * size.y, 0.004), Vector3(0.16 * size.x, 0.14 * size.y, 0.012), Color(0.52, 0.5, 0.34), 0.7)
			_ink_line(made, Vector2(-0.05, 0) * size, Vector2(0.2, -0.16) * size, Color(0.6, 0.18, 0.12))
	made.base = Transform3D.IDENTITY


static func _ink_line(made: LowPoly, a: Vector2, b: Vector2, color: Color) -> void:
	var way := b - a
	made.box(Transform3D(Basis(Vector3.BACK, way.angle()), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0.008)), Vector3(way.length(), 0.012, 0.008), color)


## Two halves of cloth beside a window.
static func curtains(made: LowPoly, at: Transform3D, middle: float, color: Color, drawn := false) -> void:
	made.base = at
	made.beam(Vector3(-0.68, middle + 0.58, 0.16), Vector3(0.68, middle + 0.58, 0.16), 0.014, Houses.IRON, -1.0, 4)
	for side: float in [-1.0, 1.0]:
		var count := 5 if drawn else 3
		for i in count:
			var x := side * (0.62 - i * (0.13 if drawn else 0.09))
			made.box(Transform3D(Basis(Vector3.UP, 0.35 * (i % 2 * 2 - 1)), Vector3(x, middle - 0.02, 0.16)), Vector3(0.14, 1.2, 0.03), color * (1.1 if i % 2 else 0.9))
	made.base = Transform3D.IDENTITY


static func workbench(made: LowPoly, at: Transform3D, wide: float) -> void:
	made.base = at
	for i in 3:
		made.box(_at(0, 0.88, 0.12 + i * 0.22), Vector3(wide, 0.08, 0.215), Houses.PALE_WOOD * (0.68 + 0.06 * i))
	for x: float in [-0.45, 0.45]:
		for z: float in [0.08, 0.58]:
			made.box(_at(x * wide, 0.42, z), Vector3(0.1, 0.84, 0.1), Houses.TIMBER)
	made.box(_at(0, 0.24, 0.33), Vector3(wide * 0.9, 0.04, 0.5), Houses.PALE_WOOD * 0.55)
	made.box(_at(-wide * 0.4, 1.0, 0.5), Vector3(0.12, 0.16, 0.2), Houses.IRON)
	made.base = Transform3D.IDENTITY


## Hammers, saws and chisels on the wall.
static func tools(made: LowPoly, at: Transform3D, count: int) -> void:
	made.base = at
	for i in count:
		var x := (i - (count - 1) * 0.5) * 0.23
		made.box(_at(x, 1.5, 0.04), Vector3(0.035, 0.34, 0.03), Houses.PALE_WOOD * 0.8)
		if i % 3 == 0:
			made.box(_at(x, 1.67, 0.05), Vector3(0.16, 0.07, 0.05), Houses.IRON * 1.3)
		elif i % 3 == 1:
			made.box(_at(x + 0.02, 1.28, 0.04), Vector3(0.11, 0.24, 0.015), Houses.IRON * 1.7, 0.6)
		else:
			made.box(_at(x, 1.29, 0.04), Vector3(0.05, 0.13, 0.02), Houses.IRON * 1.5)
	made.base = Transform3D.IDENTITY


static func pickaxe(made: LowPoly, at: Transform3D, height: float) -> void:
	made.base = at * Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0, height, 0.06))
	made.beam(Vector3(0, -0.45, 0), Vector3(0, 0.45, 0), 0.022, Houses.PALE_WOOD * 0.8, -1.0, 5)
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(0, 0.42, 0), Vector3(side * 0.32, 0.33, 0), 0.034, Houses.IRON * 1.2, 0.01, 4)
	made.base = Transform3D.IDENTITY


## A wide tub with foam in it.
static func washtub(made: LowPoly, x: float, z: float) -> void:
	made.base = _at(x, 0, z)
	made.column(_at(0, 0, 0), 0.4, 0.47, 0.48, 10, IslandProps.WOOD * 0.9)
	for y: float in [0.1, 0.36]:
		made.column(_at(0, y, 0), 0.47 if y > 0.2 else 0.43, 0.48 if y > 0.2 else 0.44, 0.04, 10, Houses.IRON)
	made.column(_at(0, 0.44, 0), 0.42, 0.42, 0.05, 10, Color(0.38, 0.48, 0.5))
	for i in 7:
		var out := Vector2.from_angle(i * 2.4) * (0.08 + 0.04 * i)
		made.boulder(_at(out.x, 0.49, out.y), Vector3(0.1, 0.05, 0.1), Color(0.72, 0.74, 0.7), 0.15)
	made.box(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0.1, 0.6, -0.26)), Vector3(0.34, 0.6, 0.04), Houses.PALE_WOOD)
	made.base = Transform3D.IDENTITY


## Clothes on a line across the room, from one place to another. The line sags.
static func laundry(made: LowPoly, from: Vector3, to: Vector3, count: int) -> void:
	made.base = Transform3D.IDENTITY
	var way := (to - from).normalized()
	var turn := Basis(way, Vector3.UP, way.cross(Vector3.UP))
	var place := func(part: float) -> Vector3: return from.lerp(to, part) - Vector3(0, 0.12 * sin(part * PI), 0)
	for i in 6:
		made.beam(place.call(i / 6.0), place.call((i + 1) / 6.0), 0.01, Houses.ROPE, -1.0, 4)
	for i in count:
		var spot: Vector3 = place.call((i + 0.7) / (count + 0.4))
		var color := WashingLine.CLOTH[i % 5]
		var tall := [0.52, 0.4, 0.46][i % 3] as float
		made.box(Transform3D(turn, spot - Vector3(0, tall * 0.5, 0)), Vector3(0.36, tall, 0.03), color, 0.96)
		if i % 3 == 1:
			for side: float in [-1.0, 1.0]:
				made.box(Transform3D(turn * Basis(Vector3.BACK, side * 0.4), spot + turn.x * side * 0.21 - Vector3(0, 0.17, 0)), Vector3(0.11, 0.34, 0.028), color * 0.9)
	made.base = Transform3D.IDENTITY


static func ropes(made: LowPoly, at: Transform3D, height: float, count: int) -> void:
	for i in count:
		made.base = at * _at((i - (count - 1) * 0.5) * 0.42, height, 0.07)
		var ring := PackedVector3Array()
		for j in 9:
			var out := Vector2.from_angle(TAU * j / 8.0)
			ring.append(Vector3(out.x * 0.14, out.y * 0.2 - 0.18, 0))
		for j in 8:
			made.beam(ring[j], ring[j + 1], 0.035, Houses.ROPE * (0.8 + 0.1 * (i % 3)), -1.0, 5)
	made.base = Transform3D.IDENTITY


## Fishing rods that lean in a corner.
static func rods(made: LowPoly, at: Transform3D, count: int) -> void:
	made.base = at
	for i in count:
		var x := (i - (count - 1) * 0.5) * 0.16
		made.beam(Vector3(x, 0, 0.42), Vector3(x + 0.05, 2.25, 0.05), 0.02, Houses.PALE_WOOD * (0.6 + 0.1 * (i % 3)), 0.006, 5)
		made.boulder(_at(x, 0.55, 0.33), Vector3(0.045, 0.045, 0.04), Houses.IRON, 0.05)
	made.base = Transform3D.IDENTITY


static func trophy(made: LowPoly, at: Transform3D, height: float, length: float, color: Color) -> void:
	made.base = at * _at(0, height, 0.03)
	made.box(_at(0, 0, 0), Vector3(length * 1.2, length * 0.42, 0.05), Houses.TIMBER)
	IslandProps.fish(made, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0, 0.07)), length, color)
	made.base = Transform3D.IDENTITY


## Bundles of herbs, or fish, on a string under the ceiling.
static func hanging(made: LowPoly, from: Vector3, to: Vector3, count: int, what: String) -> void:
	made.base = Transform3D.IDENTITY
	made.beam(from, to, 0.01, Houses.ROPE, -1.0, 4)
	for i in count:
		var spot := from.lerp(to, (i + 0.5) / count)
		if what == "fish":
			IslandProps.fish(made, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), spot - Vector3(0, 0.22, 0)), 0.42, Color(0.58, 0.44, 0.27))
			continue
		var green := [Color(0.34, 0.42, 0.22), Color(0.45, 0.42, 0.24), Color(0.36, 0.32, 0.42), Color(0.27, 0.36, 0.25)][i % 4] as Color
		made.column(Transform3D(Basis(Vector3.RIGHT, PI), spot - Vector3(0, 0.03, 0)), 0.025, 0.1, 0.24, 6, green)
		made.column(Transform3D(Basis(Vector3.RIGHT, PI), spot - Vector3(0, 0.27, 0)), 0.1, 0.03, 0.1, 6, green * 1.2)
	made.base = Transform3D.IDENTITY


## A boat small enough for a shelf, along X.
static func model_boat(made: LowPoly, spot: Transform3D, paint: Color, has_sail := true) -> void:
	made.base = spot
	made.box(_at(0, 0.03, 0), Vector3(0.2, 0.06, 0.08), Houses.TIMBER)
	made.box(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.1, 0)), Vector3(0.44, 0.1, 0.13), paint, 0.72)
	made.box(_at(0, 0.155, 0), Vector3(0.4, 0.015, 0.11), Houses.PALE_WOOD)
	if has_sail:
		made.beam(Vector3(0.03, 0.15, 0), Vector3(0.03, 0.56, 0), 0.008, Houses.TIMBER, -1.0, 4)
		made.box(_at(-0.05, 0.36, 0), Vector3(0.2, 0.32, 0.012), LINEN * 1.1, 0.25)
	else:
		made.box(_at(-0.07, 0.21, 0), Vector3(0.12, 0.1, 0.08), LINEN)
	made.base = Transform3D.IDENTITY


static func clock(made: LowPoly, at: Transform3D, height: float) -> void:
	made.base = at * _at(0, height, 0)
	made.box(_at(0, 0, 0.07), Vector3(0.34, 0.56, 0.14), Houses.TIMBER * 1.2)
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, 0.135))
	made.column(face, 0.125, 0.125, 0.015, 10, PAPER * 1.1)
	made.box(_at(0, 0.14, 0.155), Vector3(0.014, 0.09, 0.008), SOOT)
	made.box(_at(0.03, 0.1, 0.155), Vector3(0.07, 0.014, 0.008), SOOT)
	made.box(_at(0, -0.15, 0.145), Vector3(0.05, 0.1, 0.01), BRASS)
	made.base = Transform3D.IDENTITY


## A baker's oven: a dome of clay on a base of stones, with a fire of its own.
static func oven(made: LowPoly, at: Transform3D) -> void:
	made.base = at
	made.box(_at(0, 0.4, 0.45), Vector3(1.25, 0.8, 0.9), IslandProps.STONE * 0.75)
	made.box(_at(0, 0.83, 0.48), Vector3(1.35, 0.08, 1.0), IslandProps.STONE * 0.9)
	made.column(_at(0, 0.86, 0.42), 0.58, 0.5, 0.35, 9, Houses.CLAY * 0.75)
	made.column(_at(0, 1.21, 0.42), 0.5, 0.2, 0.28, 9, Houses.CLAY * 0.8)
	made.box(_at(0, 1.04, 0.94), Vector3(0.48, 0.34, 0.1), SOOT, 0.8)
	made.box(_at(0, 0.94, 0.985), Vector3(0.34, 0.08, 0.03), COAL * 1.2, 0.8, true)
	made.base = Transform3D.IDENTITY


static func net(made: LowPoly, at: Transform3D, half: Vector2, height: float) -> void:
	made.base = at
	Houses._net(made, _at(0, height, 0.0), half)
	made.base = Transform3D.IDENTITY


## The rope of the bell over the meeting house.
static func bell_rope(made: LowPoly, x: float, z: float, ceiling: float) -> void:
	made.base = Transform3D.IDENTITY
	made.box(_at(x, ceiling - 0.02, z), Vector3(0.4, 0.06, 0.4), Houses.TIMBER)
	made.beam(Vector3(x, ceiling, z), Vector3(x, 1.05, z), 0.018, Houses.ROPE, -1.0, 5)
	made.beam(Vector3(x, 1.6, z), Vector3(x, 1.15, z), 0.035, Color(0.5, 0.22, 0.18), -1.0, 6)
	made.base = Transform3D.IDENTITY
