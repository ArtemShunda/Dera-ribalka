class_name Houses
## Everything that people build to live and work in, in real metres, with the front towards +Z.
## See IslandProps for the rest. All of it is one mesh per building, made from simple solids.

const FLOOR := 0.2
const TIMBER := Color(0.3, 0.21, 0.16)
const PALE_WOOD := Color(0.62, 0.47, 0.31)
const IRON := Color(0.2, 0.21, 0.23)
const CLAY := Color(0.6, 0.33, 0.22)
const LEAVES := Color(0.27, 0.4, 0.2)
const ICE := Color(0.8, 0.88, 0.9)
const ROPE := Color(0.66, 0.56, 0.38)
const BLOSSOMS: Array[Color] = [Color(0.8, 0.3, 0.25), Color(0.9, 0.75, 0.4), Color(0.75, 0.45, 0.6), Color(0.9, 0.88, 0.8)]
const PAINTS: Array[Color] = [Color(0.2, 0.38, 0.42), Color(0.58, 0.21, 0.15), Color(0.32, 0.42, 0.28), Color(0.25, 0.3, 0.45), Color(0.72, 0.5, 0.2)]
const WALLS: Array[Color] = [IslandProps.PLASTER, Color(0.46, 0.33, 0.22), Color(0.62, 0.66, 0.62), Color(0.74, 0.6, 0.44), Color(0.36, 0.48, 0.5), Color(0.62, 0.33, 0.26)]
const ROOFS: Array[Color] = [IslandProps.SLATE, Color(0.52, 0.22, 0.16), Color(0.24, 0.36, 0.37), Color(0.45, 0.29, 0.21)]

## What a poor village is built of: bare weathered wood, a little faded paint, old shingles and thatch.
const POOR_WALLS: Array[Color] = [Color(0.45, 0.4, 0.34), Color(0.35, 0.29, 0.24), Color(0.5, 0.46, 0.39), Color(0.39, 0.4, 0.37), Color(0.4, 0.45, 0.44), Color(0.41, 0.34, 0.27)]
const POOR_ROOFS: Array[Color] = [Color(0.34, 0.31, 0.28), Color(0.48, 0.41, 0.27), Color(0.3, 0.29, 0.29), Color(0.37, 0.29, 0.23)]
const POOR_PAINTS: Array[Color] = [Color(0.35, 0.42, 0.41), Color(0.43, 0.29, 0.24), Color(0.36, 0.38, 0.3), Color(0.37, 0.31, 0.25)]
const MOSS := Color(0.3, 0.35, 0.2)

## The fish shop, which can be entered: inner size of the room, and where its keeper stands.
const SHOP := Vector3(6.8, 3.0, 6.0)
const SHOPKEEPER := Vector3(0.0, FLOOR, -1.75)
const SHOP_LAMP := Vector3(0.0, 2.55, 0.9)
const SHOP_DOOR := Vector2(1.4, 2.25)
## Where the boat builder works, and where the boat for sale lies on the slipway.
const BUILDER := Vector3(-5.0, 0.0, 2.1)
const SLIP_BOAT := Vector3(0.6, 1.45, 1.7)
## Middle of the lantern in the workshop.
const YARD_LAMP := Vector3(-2.6, 2.75, -4.2)
## In front of the door of the player's home.
const HOME_DOORSTEP := Vector3(0.0, 0.0, 5.6)


## How one house differs from the next.
class Plan:
	var size := Vector3(5.0, 2.8, 5.6)
	var wall := IslandProps.PLASTER
	var tiles := IslandProps.SLATE
	## Doors and shutters.
	var paint := PAINTS[0]
	## A frame of beams filled with plaster, instead of boards.
	var is_timbered := false
	var has_chimney := true
	var has_canopy := true
	var has_shutters := true
	var has_flowers := false
	var left_windows := true
	var right_windows := true
	## Height of a second floor, or 0.
	var upper := 0.0
	## Old and mended: uneven boards, missing shingles, and windows that are boarded up.
	var is_worn := false

	func eaves() -> float:
		return FLOOR + size.y + upper

	## Frames and corners. Next to pale walls they are dark, and the other way round.
	func trim() -> Color:
		if is_worn:
			return Color(0.29, 0.25, 0.21)
		return TIMBER * 1.15 if wall.get_luminance() > 0.5 else IslandProps.PLASTER * 0.95

	func ridge() -> float:
		return eaves() + size.x * 0.45


static func house(made: LowPoly, plan: Plan) -> void:
	var w := plan.size.x * 0.5
	var d := plan.size.z * 0.5
	_foundation(made, plan.size)
	_walls(made, Vector3(plan.size.x, plan.size.y, plan.size.z), FLOOR, plan)
	if plan.upper > 0.0:
		# The upper floor stands out a little over the lower one.
		_walls(made, Vector3(plan.size.x + 0.24, plan.upper, plan.size.z + 0.24), FLOOR + plan.size.y, plan)
		for z: float in [-d - 0.1, d + 0.1]:
			made.box(_at(0, FLOOR + plan.size.y, z), Vector3(plan.size.x + 0.4, 0.2, 0.16), TIMBER)
			for i in 5:
				made.box(_at(lerpf(-w, w, i / 4.0), FLOOR + plan.size.y - 0.16, z), Vector3(0.14, 0.16, 0.24), TIMBER)
		for x: float in [-w - 0.1, w + 0.1]:
			made.box(_at(x, FLOOR + plan.size.y, 0), Vector3(0.16, 0.2, plan.size.z + 0.4), TIMBER)
	roof(made, plan)
	if plan.has_chimney:
		_chimney(made, chimney_top(plan))
	_door(made, _at(0, FLOOR, d), plan)
	for side: float in [-1.0, 1.0]:
		_window(made, _at(side * w * 0.63, 1.75, d), plan, plan.has_flowers)
		if side < 0.0 and not plan.left_windows or side > 0.0 and not plan.right_windows:
			continue
		for z: float in [-d * 0.45, d * 0.45]:
			_window(made, Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * w, 1.75, z)), plan)
	_window(made, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 1.75, -d)), plan)
	if plan.upper > 0.0:
		var y := FLOOR + plan.size.y + plan.upper * 0.53
		for side: float in [-1.0, 1.0]:
			_window(made, _at(side * w * 0.45, y, d + 0.12), plan)
			_window(made, Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (w + 0.12), y, 0.0)), plan)
	# A little round window under the ridge.
	var gable := d + (0.12 if plan.upper > 0.0 else 0.0)
	var round_one := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, lerpf(plan.eaves(), plan.ridge(), 0.38), gable))
	made.column(round_one, 0.36, 0.36, 0.08, 8, TIMBER)
	made.column(round_one, 0.27, 0.27, 0.11, 8, IslandProps.LAMP, true)
	made.box(round_one.translated_local(Vector3(0, 0.11, 0)), Vector3(0.05, 0.04, 0.54), TIMBER)
	made.box(round_one.translated_local(Vector3(0, 0.11, 0)), Vector3(0.54, 0.04, 0.05), TIMBER)


## The mouth of the chimney.
static func chimney_top(plan: Plan) -> Vector3:
	return Vector3(plan.size.x * 0.25, plan.ridge() + 1.0, -plan.size.z * 0.2)


## Rough stones of different sizes around a solid core that reaches deep into a slope.
static func _foundation(made: LowPoly, size: Vector3) -> void:
	made.box(_at(0, -0.8, 0), Vector3(size.x + 0.14, 2.0, size.z + 0.14), IslandProps.STONE * 0.85)
	made.box(_at(0, -2.3, 0), Vector3(size.x + 0.1, 2.0, size.z + 0.1), IslandProps.STONE * 0.8)
	var rng := _random(int(size.x * 10.0 + size.z * 100.0))
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var long := size.x if side % 2 == 0 else size.z
		var out := (size.z if side % 2 == 0 else size.x) * 0.5
		for row in 2:
			var x := -long * 0.5 - 0.1
			while x < long * 0.5:
				var wide := minf(rng.randf_range(0.45, 0.95), long * 0.5 + 0.1 - x)
				var deep := rng.randf_range(0.18, 0.26)
				made.box(Transform3D(turn, turn * Vector3(x + wide * 0.5, 0.02 - row * 0.4, out + 0.02)), Vector3(wide - 0.04, 0.37, deep), IslandProps.STONE * rng.randf_range(0.86, 1.14), 0.97)
				x += wide


static func _walls(made: LowPoly, size: Vector3, floor_height: float, plan: Plan) -> void:
	var w := size.x * 0.5
	var d := size.z * 0.5
	if plan.is_timbered:
		made.box(_at(0, floor_height + size.y * 0.5, 0), size, plan.wall)
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			var half := w if side % 2 == 0 else d
			var out := d if side % 2 == 0 else w
			for y: float in [0.09, size.y - 0.09]:
				made.box(Transform3D(turn, turn * Vector3(0, floor_height + y, out)), Vector3(half * 2.0 + 0.1, 0.18, 0.12), TIMBER)
			made.box(Transform3D(turn, turn * Vector3(half, floor_height + size.y * 0.5, out)), Vector3(0.22, size.y, 0.22), TIMBER * 1.1)
			for x: float in [-half * 0.3, half * 0.3]:
				made.box(Transform3D(turn, turn * Vector3(x, floor_height + size.y * 0.5, out)), Vector3(0.14, size.y, 0.1), TIMBER)
			for end: float in [-1.0, 1.0]:
				made.box(Transform3D(turn, turn * Vector3(end * half * 0.65, floor_height + 0.62, out)), Vector3(half * 0.7, 0.13, 0.1), TIMBER)
				var foot := turn * Vector3(end * half * 0.93, floor_height + 0.12, out)
				made.beam(foot, turn * Vector3(end * half * 0.42, floor_height + 0.6, out), 0.07, TIMBER, -1.0, 4)
		return
	# Boards that overlap, each one leaning out at its foot.
	var courses := int(size.y / 0.27)
	if plan.is_worn:
		_old_boards(made, size, floor_height, plan)
		courses = 0
	for i in courses:
		var tall := size.y / courses
		made.box(_at(0, floor_height + (i + 0.5) * tall, 0), Vector3(size.x + 0.08, tall, size.z + 0.08), plan.wall * (0.93 if i % 2 else 1.04), 0.982)
	for x: float in [-w, w]:
		for z: float in [-d, d]:
			made.box(_at(x, floor_height + size.y * 0.5, z), Vector3(0.26, size.y, 0.26), plan.trim())


## Boards of different age and length, a few of them loose, and some nailed over the gaps.
static func _old_boards(made: LowPoly, size: Vector3, floor_height: float, plan: Plan) -> void:
	var rng := _random(int(size.x * 53.0 + size.z * 71.0))
	made.box(_at(0, floor_height + size.y * 0.5, 0), size, plan.wall * 0.7)
	var courses := int(size.y / 0.29)
	var tall := size.y / courses
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var half := (size.x if side % 2 == 0 else size.z) * 0.5
		var out := (size.z if side % 2 == 0 else size.x) * 0.5
		for i in courses:
			var x := -half
			while x < half - 0.05:
				var long := minf(rng.randf_range(1.1, 2.6), half - x)
				var tilt := rng.randf_range(-0.012, 0.012) if rng.randf() < 0.8 else rng.randf_range(-0.035, 0.035)
				made.box(Transform3D(turn * Basis(Vector3.BACK, tilt), turn * Vector3(x + long * 0.5, floor_height + (i + 0.5) * tall, out)),
						Vector3(long - 0.03, tall * 0.95, rng.randf_range(0.06, 0.1)), plan.wall * rng.randf_range(0.78, 1.16))
				x += long
		for i in 2:
			var spot := Vector3(rng.randf_range(-0.8, 0.8) * half, floor_height + rng.randf_range(0.25, 0.9) * size.y, out + 0.06)
			made.box(Transform3D(turn * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)), turn * spot), Vector3(rng.randf_range(0.6, 1.0), 0.2, 0.05), PALE_WOOD * rng.randf_range(0.6, 0.85))


## Rows of single tiles over a closed prism, with boards along the gables.
static func roof(made: LowPoly, plan: Plan) -> void:
	var grown := 0.24 if plan.upper > 0.0 else 0.0
	var size := plan.size + Vector3(grown, 0, grown)
	var w := size.x * 0.5
	var eaves := plan.eaves()
	var rise := plan.ridge() - eaves
	var rng := _random(int(size.x * 37.0 + size.z * 91.0))
	made.roof(_at(0, eaves, 0), Vector3(size.x, rise, size.z), plan.wall, plan.wall * (0.97 if plan.is_timbered else 0.6))
	for end: float in [-1.0, 1.0]:
		var gable := Transform3D(Basis(Vector3.UP, 0.0 if end > 0.0 else PI), Vector3(0, eaves, end * size.z * 0.5))
		if not plan.is_timbered:
			_gable_boards(made, gable, size.x, rise, plan)
			continue
		made.box(gable * _at(0, 0.06, 0.03), Vector3(size.x, 0.16, 0.1), TIMBER)
		for side: float in [-1.0, 1.0]:
			made.box(gable * _at(side * w * 0.42, rise * 0.29, 0.02), Vector3(0.14, rise * 0.58, 0.08), TIMBER)
			made.beam(gable * Vector3(side * w * 0.42, 0.1, 0.02), gable * Vector3(side * w * 0.78, rise * 0.2, 0.02), 0.06, TIMBER, -1.0, 4)
	var long := size.z + 0.9
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (w + 0.5), eaves - 0.42, 0)
		var ridge := Vector3(0, plan.ridge() + 0.08, 0)
		var slope := foot.distance_to(ridge)
		var turn := Basis(Vector3.BACK, atan2(ridge.y - foot.y, -foot.x))
		made.box(Transform3D(turn, foot.lerp(ridge, 0.5)), Vector3(slope, 0.07, long - 0.06), plan.tiles * 0.7)
		var rows := maxi(int(slope / 0.55), 4)
		var count := int(long / 0.62)
		var lean := Basis(Vector3.BACK, -side * 0.09)
		for row in rows:
			var spot := foot.lerp(ridge, (row + 0.5) / rows) + turn.y * 0.07 * signf(turn.y.y)
			for i in count:
				# Every other row is shifted by half a tile.
				var from := maxf((i - 0.5 * (row % 2)) / count, 0.0)
				var to := 1.0 if i == count - 1 else (i + 1 - 0.5 * (row % 2)) / count
				var z := ((from + to) * 0.5 - 0.5) * long
				var color := plan.tiles * rng.randf_range(0.86, 1.12)
				var slip := Basis.IDENTITY
				if plan.is_worn:
					var luck := rng.randf()
					if luck < 0.07:
						continue
					slip = Basis(Vector3.UP, rng.randf_range(-0.09, 0.09))
					color = MOSS * rng.randf_range(0.85, 1.1) if luck > 0.93 else plan.tiles * rng.randf_range(0.72, 1.2)
				made.box(Transform3D(turn * lean * slip, spot + Vector3(0, rng.randf_range(-0.012, 0.018), z)),
						Vector3(slope / rows * 1.14, 0.07, (to - from) * long - 0.025), color)
		if plan.is_worn:
			# Planks nailed over a leak.
			var place := rng.randf_range(-0.25, 0.25)
			# Not where the chimney stands.
			if plan.has_chimney and side > 0.0:
				place = 0.1 + absf(place)
			var leak := foot.lerp(ridge, 0.55) + Vector3(0, 0.17, place * long)
			for i in 3:
				made.box(Transform3D(turn * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), leak + Vector3(0, 0, (i - 1) * 0.27)), Vector3(1.3, 0.05, 0.25), PALE_WOOD * rng.randf_range(0.55, 0.8))
		for end: float in [-1.0, 1.0]:
			# Boards along the gable, and rafters under the eaves.
			made.box(Transform3D(turn, foot.lerp(ridge, 0.5) + Vector3(0, -0.1, end * long * 0.5)), Vector3(slope + 0.1, 0.24, 0.07), plan.trim())
		var rafters := int(size.z / 0.8)
		for i in rafters + 1:
			made.box(Transform3D(turn, foot.lerp(ridge, 0.1) + Vector3(0, -0.12, lerpf(-0.5, 0.5, float(i) / rafters) * size.z)), Vector3(0.62, 0.12, 0.1), TIMBER)
	var caps := int(long / 0.5)
	for i in caps:
		made.box(_at(0, plan.ridge() + 0.14 + 0.02 * (i % 2), ((i + 0.5) / caps - 0.5) * long), Vector3(0.36, 0.14, long / caps * 1.02), plan.tiles * (0.74 if i % 2 else 0.82), 0.7)


static func _chimney(made: LowPoly, top: Vector3) -> void:
	var rng := _random(int(top.y * 100.0))
	for i in 7:
		var stone := Vector3(0.78 + rng.randf_range(-0.05, 0.05), 0.35, 0.78 + rng.randf_range(-0.05, 0.05))
		made.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), top + Vector3(0, -0.45 - i * 0.34, 0)), stone, IslandProps.STONE * rng.randf_range(0.85, 1.15))
	made.box(Transform3D(Basis.IDENTITY, top + Vector3(0, -0.22, 0)), Vector3(1.0, 0.14, 1.0), IslandProps.STONE * 0.8)
	made.column(Transform3D(Basis.IDENTITY, top + Vector3(0, -0.15, 0)), 0.24, 0.19, 0.42, 7, CLAY)


## A door of planks in its frame, with a lantern beside it. "at" is the middle of the threshold.
static func _door(made: LowPoly, at: Transform3D, plan: Plan) -> void:
	var trim := plan.trim()
	for i in 4:
		made.box(at * _at(-0.375 + i * 0.25, 1.02, 0.05), Vector3(0.24, 2.0, 0.09), plan.paint * (1.06 if i % 2 else 0.94))
	for x: float in [-0.6, 0.6]:
		made.box(at * _at(x, 1.05, 0.08), Vector3(0.18, 2.12, 0.18), trim)
	made.box(at * _at(0, 2.16, 0.09), Vector3(1.52, 0.2, 0.22), trim)
	for y: float in [0.45, 1.6]:
		made.box(at * _at(-0.22, y, 0.11), Vector3(0.55, 0.07, 0.03), IRON)
	made.box(at * _at(0.34, 1.0, 0.13), Vector3(0.07, 0.18, 0.06), IslandProps.LAMP * 0.8)
	made.box(at * _at(0.0, 1.45, 0.1), Vector3(0.3, 0.3, 0.04), IRON)
	made.box(at * _at(0.0, 1.45, 0.115), Vector3(0.22, 0.22, 0.04), IslandProps.LAMP, 1.0, true)
	wall_lantern(made, at * _at(0.86, 1.9, 0.05))
	if not plan.has_canopy:
		return
	for x: float in [-0.75, 0.75]:
		made.box(at * _at(x, 2.42, 0.45), Vector3(0.1, 0.1, 0.95), TIMBER)
		made.beam(at * Vector3(x, 1.95, 0.05), at * Vector3(x, 2.4, 0.75), 0.05, TIMBER, -1.0, 4)
	var slant := Basis(Vector3.RIGHT, 0.36)
	for i in 5:
		made.box(at * Transform3D(slant, Vector3(-0.84 + i * 0.42, 2.62, 0.5)), Vector3(0.4, 0.08, 1.2), plan.tiles * (1.08 if i % 2 else 0.92))


static func wall_lantern(made: LowPoly, at: Transform3D) -> void:
	made.box(at * _at(0, 0.16, 0.14), Vector3(0.05, 0.05, 0.3), IRON)
	made.box(at * _at(0, -0.02, 0.26), Vector3(0.15, 0.22, 0.15), IslandProps.LAMP, 0.85, true)
	made.column(at * _at(0, 0.09, 0.26), 0.14, 0.03, 0.09, 4, IRON)
	made.box(at * _at(0, -0.15, 0.26), Vector3(0.18, 0.04, 0.18), IRON)


## What became of a window of an old house: 0 is boarded up, 1 has lost a shutter, 2 has a crooked one.
static func window_luck(at: Vector3, depth: float, is_worn: bool) -> int:
	return posmod(roundi(at.x * 7.0 + at.z * 11.0 + depth * 10.0), 5) if is_worn else 9


## "at" is the middle of the window on the wall, which faces its +Z.
static func _window(made: LowPoly, at: Transform3D, plan: Plan, flowers := false) -> void:
	var trim := plan.trim()
	# Which one is broken depends on where it is.
	var luck := window_luck(at.origin, plan.size.z, plan.is_worn)
	made.box(at * _at(0, 0, 0.02), Vector3(0.94, 1.06, 0.14), trim)
	if luck == 0:
		made.box(at * _at(0, 0, 0.05), Vector3(0.74, 0.86, 0.12), Color(0.1, 0.1, 0.11))
		for i in 3:
			made.box(at * Transform3D(Basis(Vector3.BACK, [0.12, -0.2, 0.07][i]), Vector3(0, -0.3 + i * 0.3, 0.14)), Vector3(1.1, 0.19, 0.05), PALE_WOOD * (0.6 + 0.08 * i))
		return
	made.box(at * _at(0, 0, 0.05), Vector3(0.74, 0.86, 0.12), IslandProps.LAMP, 1.0, true)
	made.box(at * _at(0, 0, 0.08), Vector3(0.06, 0.88, 0.1), trim)
	made.box(at * _at(0, 0.08, 0.08), Vector3(0.76, 0.06, 0.1), trim)
	made.box(at * _at(0, -0.57, 0.1), Vector3(1.1, 0.09, 0.28), trim * 0.92)
	made.box(at * _at(0, 0.57, 0.07), Vector3(1.06, 0.1, 0.2), trim * 0.92)
	if plan.has_shutters:
		for side: float in [-1.0, 1.0]:
			if luck == 1 and side > 0.0:
				continue
			var leaf := at * Transform3D(Basis(Vector3.BACK, 0.13 if luck == 2 and side < 0.0 else 0.0), Vector3(side * 0.7, 0, 0.09))
			made.box(leaf, Vector3(0.4, 1.02, 0.06), plan.paint)
			for y: float in [-0.32, 0.0, 0.32]:
				made.box(leaf * _at(0, y, 0.035), Vector3(0.3, 0.22, 0.03), plan.paint * 1.14)
	if flowers:
		made.box(at * _at(0, -0.66, 0.24), Vector3(0.96, 0.2, 0.26), TIMBER * 1.3)
		for i in 5:
			var spot := at * _at(-0.38 + i * 0.19, -0.5, 0.25)
			made.boulder(spot, Vector3(0.13, 0.12, 0.12), LEAVES * (1.0 + 0.1 * (i % 2)), 0.2)
			made.boulder(spot * _at(0.02, 0.11, 0.04), Vector3.ONE * 0.06, BLOSSOMS[(i + int(plan.size.z * 2.0)) % 4], 0.1)


## Stone steps from the edge of a floor down to the ground, however far that is, going towards +Z.
## An unseen slope lies over them, because nobody could walk up otherwise.
static func steps(made: LowPoly, edge: Transform3D, width: float) -> void:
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
		made.box(edge * _at(0, (top + foot) * 0.5, (count - 0.5) * run), Vector3(width, top - foot, run), IslandProps.STONE * (1.08 if count % 2 else 0.98))
	var end := (count + 1) * run
	var low := -rise * (count + 1)
	var half := width * 0.5
	var corners := [edge * Vector3(-half, 0.01, -0.02), edge * Vector3(half, 0.01, -0.02), edge * Vector3(half, low, end), edge * Vector3(-half, low, end)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		made.slopes.append(corners[i])


# --- The village ---


static func village_plan(variant: int, is_poor := false) -> Plan:
	var plan := Plan.new()
	plan.size = Vector3(4.6 + 0.4 * (variant % 3), 2.7 + 0.2 * (variant % 2), 5.0 + 0.4 * (variant % 4))
	plan.wall = WALLS[variant % WALLS.size()]
	plan.is_timbered = variant % 6 == 0 or variant % 6 == 3
	plan.tiles = ROOFS[variant % ROOFS.size()]
	plan.paint = PAINTS[(variant * 2) % PAINTS.size()]
	plan.has_flowers = variant % 3 != 1
	plan.has_shutters = variant % 4 != 3
	plan.upper = 2.3 if variant % 4 == 2 else 0.0
	plan.right_windows = variant % 2 == 1
	if is_poor:
		plan.size = Vector3(4.2 + 0.3 * (variant % 3), 2.4 + 0.15 * (variant % 2), 4.6 + 0.35 * (variant % 4))
		_make_poor(plan, variant)
		plan.has_shutters = variant % 3 == 0
		plan.has_canopy = variant % 3 == 1
	return plan


static func _make_poor(plan: Plan, variant: int) -> void:
	plan.is_worn = true
	plan.wall = POOR_WALLS[variant % POOR_WALLS.size()]
	plan.tiles = POOR_ROOFS[variant % POOR_ROOFS.size()]
	plan.paint = POOR_PAINTS[variant % POOR_PAINTS.size()]
	plan.is_timbered = false
	plan.has_flowers = false
	plan.upper = 0.0


static func village_house(ground: Callable, variant: int, is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(variant + 100, ground)
	var plan := village_plan(variant, is_poor)
	var w := plan.size.x * 0.5
	var d := plan.size.z * 0.5
	house(made, plan)
	_landing(made, Vector3(0, 0.15, d + 0.6), Vector2(1.7, 1.0))
	steps(made, _at(0, 0.15, d + 1.1), 1.7)
	match variant % 4:
		0:  # A lean-to for firewood.
			var side := w + 0.78
			for i in 5:
				made.box(Transform3D(Basis(Vector3.BACK, -0.3), Vector3(side, 2.05 + 0.012 * (i % 2), -1.6 + i * 0.6)), Vector3(1.75, 0.09, 0.58), plan.tiles * (0.9 if i % 2 else 1.05))
			for z: float in [-1.75, 0.9]:
				made.box(_at(side + 0.6, 0.0, z), Vector3(0.14, 3.6, 0.14), TIMBER)
			made.beam(Vector3(side + 0.6, 1.76, -1.8), Vector3(side + 0.6, 1.76, 0.95), 0.07, TIMBER, -1.0, 4)
			made.stand_at(side, -0.45, 0.0, Vector2(0.5, 0.9))
			for i in 15:
				var spot := Vector3(0, 0.13 + 0.25 * floorf(i / 5.0), -0.62 + 0.3 * (i % 5))
				made.beam(spot - Vector3(0.45, 0, 0), spot + Vector3(0.45, 0, 0), 0.145, IslandProps.WOOD * (0.78 + 0.08 * (i % 4)), -1.0, 6, IslandProps.WOOD * 1.4)
		1:  # Nets and floats hung up to dry on the wall.
			_net(made, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-w - 0.12, 1.75, -d * 0.0)), Vector2(1.0, 1.7))
			IslandProps.barrel(made, w - 0.45, d + 0.75)
			_crate(made, -w + 0.45, d + 0.75, 0.3)
		2:  # A bench by the wall, and a small garden.
			_bench(made, -w * 0.62, d + 0.45, 0.0, w * 0.75)
			_garden(made, w + 0.85, 0.0, Vector2(1.1, plan.size.z * 0.7), is_poor)
		3:  # A low side room.
			var side := w + 0.8
			var deep := plan.size.z * 0.6
			made.box(_at(side, 0.1, -0.5), Vector3(1.6, 3.1, deep - 0.1), plan.wall * 0.6)
			made.base = _at(side, 0, -0.5)
			_walls(made, Vector3(1.6, 1.5, deep - 0.1), 0.14, plan)
			made.base = Transform3D.IDENTITY
			# Up to the roof, which rises towards the house.
			for end: float in [-1.0, 1.0]:
				for i in 5:
					var x0 := side - 0.8 + i * 0.32
					var under := func(x: float) -> float: return 2.03 - (x - side) * 0.365
					made.slab(PackedVector3Array([Vector3(x0 + 0.01, 1.6, -0.5 + end * (deep * 0.5 - 0.07)), Vector3(x0 + 0.31, 1.6, -0.5 + end * (deep * 0.5 - 0.07)), Vector3(x0 + 0.31, under.call(x0 + 0.31), -0.5 + end * (deep * 0.5 - 0.07)), Vector3(x0 + 0.01, under.call(x0), -0.5 + end * (deep * 0.5 - 0.07))]),
							Vector3(0, 0, end * 0.05), plan.wall * (0.9 if i % 2 else 1.04))
			made.box(_at(side, -1.0, -0.5), Vector3(1.8, 2.3, plan.size.z * 0.6 + 0.1), IslandProps.STONE * 0.9)
			for i in 6:
				made.box(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(side + 0.05, 2.1 + 0.012 * (i % 2), -0.5 + (i - 2.5) * plan.size.z * 0.12)),
						Vector3(2.1, 0.09, plan.size.z * 0.12 - 0.02), plan.tiles * (0.9 if i % 2 else 1.05))
			_window(made, _at(side, 1.15, -0.5 + plan.size.z * 0.3), plan)
			IslandProps.barrel(made, -w + 0.4, d + 0.75)
	made.base = Transform3D.IDENTITY
	return made.build()


## The village hall, with a bell tower that can be seen from the sea.
static func hall(ground := Callable(), is_poor := false) -> ArrayMesh:
	if is_poor:
		return _meeting_house(ground)
	var made := LowPoly.new(120, ground)
	var plan := Plan.new()
	plan.size = Vector3(6.6, 3.6, 6.8)
	plan.tiles = IslandProps.RED
	plan.paint = PAINTS[0]
	plan.is_timbered = true
	plan.has_chimney = false
	house(made, plan)
	_landing(made, Vector3(0, 0.2, 4.1), Vector2(2.6, 1.5))
	steps(made, _at(0, 0.2, 4.85), 2.6)
	var tower := Vector3(0, 0, -1.8)
	made.box(_at(tower.x, 4.2, tower.z), Vector3(2.7, 8.4, 2.7), IslandProps.PLASTER)
	for x: float in [-1.35, 1.35]:
		for z: float in [-1.35, 1.35]:
			made.box(_at(x, 4.2, tower.z + z), Vector3(0.24, 8.4, 0.24), TIMBER * 1.1)
	for turn in 4:
		var side := Transform3D(Basis(Vector3.UP, turn * PI * 0.5), tower)
		made.box(side * _at(0, 5.9, 1.36), Vector3(2.7, 0.18, 0.12), TIMBER)
		made.box(side * _at(0, 8.5, 1.5), Vector3(3.3, 0.28, 0.3), TIMBER)
		# The clock can be read from every side.
		var clock := side * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 7.1, 1.34))
		made.column(clock, 0.72, 0.72, 0.1, 10, TIMBER)
		made.column(clock, 0.6, 0.6, 0.14, 10, IslandProps.LAMP, true)
		made.box(side * _at(0, 7.26, 1.5), Vector3(0.08, 0.42, 0.06), TIMBER)
		made.box(side * _at(0.14, 7.1, 1.5), Vector3(0.34, 0.08, 0.06), TIMBER)
		made.beam(side * Vector3(-1.15, 9.85, 1.15), side * Vector3(1.15, 9.85, 1.15), 0.1, TIMBER)
		made.box(side * _at(0, 8.95, 1.2), Vector3(2.3, 0.08, 0.08), TIMBER)
		made.column(side * _at(1.15, 8.6, 1.15), 0.14, 0.14, 1.7, 4, TIMBER)
	made.box(_at(tower.x, 8.5, tower.z), Vector3(2.8, 0.2, 2.8), TIMBER)
	made.beam(Vector3(0, 9.85, tower.z - 1.15), Vector3(0, 9.85, tower.z + 1.15), 0.17, TIMBER)
	made.column(_at(0, 9.05, tower.z), 0.5, 0.2, 0.75, 7, Color(0.75, 0.55, 0.25))
	var width := 2.5
	for i in 5:
		var next := width - 0.5
		made.column(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 10.2 + i * 0.46, tower.z)), width, maxf(next, 0.03) * 0.98, 0.5, 4, IslandProps.RED * (0.92 if i % 2 else 1.08))
		width = next
	made.column(_at(0, 12.3, tower.z), 0.05, 0.03, 1.2, 4, IRON)
	made.box(_at(0.1, 13.1, tower.z), Vector3(0.7, 0.2, 0.05), IRON, 0.6)
	return made.build()


static func meeting_plan() -> Plan:
	var plan := Plan.new()
	plan.size = Vector3(5.6, 3.0, 6.6)
	_make_poor(plan, 2)
	plan.has_chimney = false
	plan.has_shutters = false
	return plan


## What a poor village has for a hall: a plain wooden house with a bell under a little roof.
static func _meeting_house(ground: Callable) -> ArrayMesh:
	var made := LowPoly.new(120, ground)
	var plan := meeting_plan()
	house(made, plan)
	_landing(made, Vector3(0, 0.2, 4.0), Vector2(2.0, 1.4))
	steps(made, _at(0, 0.2, 4.7), 2.0)
	var foot := Vector3(0, plan.ridge() - 0.3, 1.9)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			made.box(Transform3D(Basis.IDENTITY, foot + Vector3(x, 0.75, z)), Vector3(0.13, 1.9, 0.13), TIMBER)
	made.box(Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.25, 0)), Vector3(1.2, 0.6, 1.2), plan.wall * 0.9)
	made.beam(foot + Vector3(-0.5, 1.55, 0), foot + Vector3(0.5, 1.55, 0), 0.06, TIMBER, -1.0, 4)
	made.column(Transform3D(Basis.IDENTITY, foot + Vector3(0, 1.02, 0)), 0.27, 0.11, 0.45, 7, Color(0.45, 0.38, 0.25))
	made.column(Transform3D(Basis(Vector3.UP, PI * 0.25), foot + Vector3(0, 1.68, 0)), 1.12, 0.04, 0.85, 4, plan.tiles)
	return made.build()


## The fish shop. Its door stands open, and there is a room behind it.
static func fish_shop(ground := Callable(), is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(140, ground)
	var plan := Plan.new()
	plan.size = SHOP + Vector3(0.4, 0.0, 0.4)
	plan.wall = Color(0.3, 0.47, 0.5)
	plan.tiles = ROOFS[3]
	var trim := IslandProps.PLASTER * 0.95
	var inside := IslandProps.PLASTER
	var door := IslandProps.RED
	if is_poor:
		_make_poor(plan, 0)
		plan.wall = Color(0.37, 0.43, 0.43)
		trim = plan.trim() * 1.25
		inside = Color(0.53, 0.47, 0.38)
		door = POOR_PAINTS[1]
	var w := plan.size.x * 0.5
	var d := plan.size.z * 0.5
	_foundation(made, plan.size)
	# Openings as they are seen from outside: left edge, lowest edge above the floor, width, height.
	var front: Array[Rect2] = [Rect2(-SHOP_DOOR.x * 0.5, 0, SHOP_DOOR.x, SHOP_DOOR.y), Rect2(-2.75, 1.0, 1.5, 1.25), Rect2(1.25, 1.0, 1.5, 1.25)]
	var side_windows: Array[Rect2] = [Rect2(-1.9, 1.0, 1.0, 1.0), Rect2(0.9, 1.0, 1.0, 1.0)]
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3(0, FLOOR, 0))
		var half := w if i % 2 == 0 else d
		var out := d if i % 2 == 0 else w
		var holes: Array[Rect2] = front if i == 0 else side_windows if i % 2 == 1 else ([] as Array[Rect2])
		_open_wall(made, turn * _at(0, 0, out - 0.05), half, SHOP.y, 0.1, plan.wall, holes)
		_open_wall(made, turn * _at(0, 0, out - 0.15), half - 0.1, SHOP.y, 0.1, inside, holes)
		made.box(turn * _at(half, SHOP.y * 0.5, out), Vector3(0.24, SHOP.y, 0.24), trim)
		for hole in holes:
			if hole.position.y > 0.0:
				_open_window(made, turn * _at(hole.get_center().x, hole.get_center().y, out - 0.1), hole.size, trim)
	roof(made, plan)
	_chimney(made, chimney_top(plan))
	# Door frame, and the door itself, opened inwards against the wall.
	for x: float in [-1.0, 1.0]:
		made.box(_at(x * (SHOP_DOOR.x * 0.5 + 0.06), FLOOR + SHOP_DOOR.y * 0.5, d - 0.08), Vector3(0.14, SHOP_DOOR.y, 0.34), trim)
	made.box(_at(0, FLOOR + SHOP_DOOR.y + 0.06, d - 0.08), Vector3(SHOP_DOOR.x + 0.3, 0.16, 0.36), trim)
	for i in 5:
		made.box(_at(-SHOP_DOOR.x * 0.5 - 0.08, FLOOR + 1.08, d - 0.4 - i * 0.25), Vector3(0.08, 2.1, 0.24), door * (1.05 if i % 2 else 0.93))
	_landing(made, Vector3(0, 0.18, d + 0.6), Vector2(2.4, 1.1))
	steps(made, _at(0, FLOOR - 0.02, d + 1.15), 2.4)
	_awning(made, d, is_poor)
	_shop_sign(made, Vector3(0, 0, d), PALE_WOOD * 0.9 if is_poor else Color(0.85, 0.62, 0.25))
	_shop_room(made, is_poor)
	# Outside: crates of ice, barrels and a rack of rods.
	_crate(made, -w + 0.6, d + 0.6, 0.1)
	_crate(made, -w + 0.75, d + 1.35, -0.2)
	IslandProps.barrel(made, w - 0.6, d + 0.65)
	IslandProps.barrel(made, w - 1.4, d + 0.7)
	_net(made, Transform3D(Basis(Vector3.UP, PI), Vector3(1.4, 1.95, -d - 0.05)), Vector2(1.6, 1.6))
	made.base = Transform3D.IDENTITY
	return made.build()


## A wall of boards with openings. "at" is the middle of its foot; "half" is half its length.
static func _open_wall(made: LowPoly, at: Transform3D, half: float, height: float, thick: float, color: Color, holes: Array[Rect2]) -> void:
	var courses := roundi(height / 0.25)
	for i in courses:
		var middle := (i + 0.5) * height / courses
		var from := -half
		var ends: Array[Vector2] = []
		var sorted := holes.filter(func(hole: Rect2) -> bool: return middle > hole.position.y and middle < hole.end.y)
		sorted.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		for hole: Rect2 in sorted:
			ends.append(Vector2(from, hole.position.x))
			from = hole.end.x
		ends.append(Vector2(from, half))
		for end in ends:
			made.box(at * _at((end.x + end.y) * 0.5, middle, 0), Vector3(end.y - end.x, height / courses, thick + 0.025 * (i % 2)), color * (0.94 if i % 2 else 1.03))


## A frame with bars and no glass, so that one can look through.
static func _open_window(made: LowPoly, at: Transform3D, size: Vector2, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		made.box(at * _at(side * size.x * 0.5, 0, 0), Vector3(0.12, size.y + 0.16, 0.32), color)
		made.box(at * _at(0, side * size.y * 0.5, 0), Vector3(size.x + 0.16, 0.12, 0.36 + (0.12 if side < 0.0 else 0.0)), color)
	var bars := 3 if size.x > 1.2 else 2
	for i in range(1, bars):
		made.box(at * _at((float(i) / bars - 0.5) * size.x, 0, 0), Vector3(0.05, size.y, 0.06), color)
	made.box(at * _at(0, 0.1, 0), Vector3(size.x, 0.05, 0.06), color)


## Striped cloth over the front windows.
static func _awning(made: LowPoly, d: float, is_poor: bool) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var x := side * 2.0 + (i - 2.5) * 0.32
			var stripe := IslandProps.RED if i % 2 == 0 else IslandProps.PLASTER
			if is_poor:
				# Old sailcloth, with a patch.
				stripe = Color(0.5, 0.42, 0.3) if i == 4 and side > 0.0 else Color(0.58, 0.53, 0.43) * (0.94 if i % 2 else 1.0)
			made.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x, 2.68, d + 0.5)), Vector3(0.32, 0.05, 1.05), stripe)
			made.box(_at(x, 2.34, d + 0.95), Vector3(0.32, 0.2, 0.04), stripe, 1.0)
		for end: float in [-0.95, 0.95]:
			made.beam(Vector3(side * 2.0 + end, 2.2, d), Vector3(side * 2.0 + end, 2.42, d + 0.92), 0.025, IRON, -1.0, 4)


## A wooden fish that hangs over the door.
static func _shop_sign(made: LowPoly, at: Vector3, gold: Color) -> void:
	made.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 3.55, 0.55)), Vector3(0.08, 0.08, 1.2), IRON)
	for z: float in [0.35, 0.95]:
		made.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 3.38, z)), Vector3(0.03, 0.3, 0.03), IRON)
	var body := Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(0, 3.1, 0.65))
	var outline := PackedVector2Array([Vector2(-0.62, 0.0), Vector2(-0.3, 0.24), Vector2(0.1, 0.24), Vector2(0.42, 0.06), Vector2(0.72, 0.26), Vector2(0.66, 0.0),
			Vector2(0.72, -0.26), Vector2(0.42, -0.06), Vector2(0.1, -0.22), Vector2(-0.3, -0.2)])
	for side: float in [-0.05, 0.05]:
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			made.triangle(body * Vector3(a.x, a.y, side), body * Vector3(b.x, b.y, side), body * Vector3(0.1 if a.x < 0.4 else 0.5, 0, side), gold, body.basis.z * side)
			if side > 0.0:
				var middle := (a + b) * 0.5
				made.quad(body * Vector3(a.x, a.y, -side), body * Vector3(b.x, b.y, -side), body * Vector3(b.x, b.y, side), body * Vector3(a.x, a.y, side), gold * 0.8, body.basis * Vector3(middle.x, middle.y, 0))
		made.box(body * _at(-0.4, 0.05, side * 1.2), Vector3(0.07, 0.07, 0.03), IRON)


## The room of the fish shop: a counter from wall to wall with the catch on ice, and shelves behind it.
static func _shop_room(made: LowPoly, is_poor: bool) -> void:
	var w := SHOP.x * 0.5
	var d := SHOP.z * 0.5
	var planks := 16
	for i in planks:
		made.box(_at(-w + (i + 0.5) * SHOP.x / planks, FLOOR - 0.03, 0), Vector3(SHOP.x / planks - 0.015, 0.08, SHOP.z + 0.3), PALE_WOOD * (0.78 if i % 3 == 0 else 0.86 if i % 3 == 1 else 0.82))
	for i in 12:
		made.box(_at(0, FLOOR + SHOP.y - 0.02, -d + (i + 0.5) * SHOP.z / 12.0), Vector3(SHOP.x, 0.05, SHOP.z / 12.0 - 0.015), PALE_WOOD * (0.95 if i % 2 else 1.05))
	for i in 4:
		made.box(_at(0, FLOOR + SHOP.y - 0.12, -d + 0.9 + i * 1.4), Vector3(SHOP.x, 0.2, 0.2), TIMBER)
	# The counter, with boards in front and trays of ice in a sloping top.
	var front := -0.35
	made.box(_at(0, FLOOR + 0.5, front - 0.4), Vector3(SHOP.x, 1.0, 0.8), IslandProps.WOOD)
	for i in 14:
		made.box(_at(-w + (i + 0.5) * SHOP.x / 14.0, FLOOR + 0.48, front + 0.03), Vector3(SHOP.x / 14.0 - 0.03, 0.9, 0.06), (POOR_PAINTS[0] if is_poor else PAINTS[0]) * (1.0 if i % 2 else 1.12))
	made.box(_at(0, FLOOR + 1.03, front - 0.42), Vector3(SHOP.x, 0.07, 0.98), PALE_WOOD * 0.95)
	var catch: Array[Color] = [Color(0.5, 0.6, 0.64), Color(0.76, 0.42, 0.3), Color(0.44, 0.52, 0.4), Color(0.62, 0.6, 0.5)]
	for tray: int in ([0, 2] if is_poor else [0, 1, 2, 3]):
		var x: float = [-2.65, -1.6, 1.6, 2.65][tray]
		var at := Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(x, FLOOR + 1.14, front - 0.33))
		made.box(at, Vector3(0.96, 0.12, 0.7), IslandProps.DARK_WOOD)
		made.box(at * _at(0, 0.05, 0), Vector3(0.88, 0.08, 0.62), ICE)
		for i in 4:
			IslandProps.fish(made, at * Transform3D(Basis(Vector3.UP, 0.12 * (i % 2) - 0.06), Vector3(-0.32 + i * 0.21, 0.13, 0)), 0.55 + 0.06 * (tray % 2), catch[tray])
	# Scales, and a sheet of paper to wrap the fish in.
	made.box(_at(0.72, FLOOR + 1.12, front - 0.45), Vector3(0.34, 0.1, 0.26), IRON)
	made.column(_at(0.72, FLOOR + 1.16, front - 0.45), 0.03, 0.03, 0.34, 5, Color(0.75, 0.55, 0.25))
	made.beam(Vector3(0.44, FLOOR + 1.46, front - 0.45), Vector3(1.0, FLOOR + 1.5, front - 0.45), 0.02, Color(0.75, 0.55, 0.25), -1.0, 4)
	for x: float in [0.46, 0.98]:
		made.column(_at(x, FLOOR + 1.28, front - 0.45), 0.06, 0.13, 0.05, 7, Color(0.75, 0.55, 0.25))
	made.box(_at(-0.55, FLOOR + 1.08, front - 0.42), Vector3(0.5, 0.03, 0.42), IslandProps.PLASTER)
	# Shelves with jars, tins and boxes on the back wall.
	var rng := _random(141)
	for row in 3:
		var y := FLOOR + 1.0 + row * 0.58
		made.box(_at(0, y, -d + 0.17), Vector3(SHOP.x - 1.6, 0.06, 0.34), PALE_WOOD * 0.8)
		var x := -w + 1.0
		while x < w - 1.0:
			var color: Color = [PAINTS[0], CLAY, Color(0.75, 0.66, 0.45), PAINTS[2], IslandProps.PLASTER][rng.randi() % 5]
			if rng.randf() < 0.6:
				made.column(_at(x, y + 0.03, -d + 0.18), 0.09, 0.08, 0.22, 7, color)
				made.column(_at(x, y + 0.25, -d + 0.18), 0.07, 0.07, 0.05, 7, TIMBER)
			else:
				made.box(_at(x, y + 0.13, -d + 0.18), Vector3(0.24, 0.2, 0.2), color)
			# Poor shops have half-empty shelves.
			x += rng.randf_range(0.5, 1.5) if is_poor else rng.randf_range(0.27, 0.46)
	# The largest fish ever caught here, on a board.
	made.box(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w + 0.08, FLOOR + 2.45, -1.3)), Vector3(1.7, 0.6, 0.06), TIMBER)
	IslandProps.fish(made, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-w + 0.2, FLOOR + 2.45, -1.3)), 1.45, Color(0.4, 0.5, 0.48))
	# Smoked fish on a line under the beams.
	made.beam(Vector3(-w, FLOOR + 2.6, -1.0), Vector3(w, FLOOR + 2.6, -1.0), 0.02, ROPE, -1.0, 4)
	for i in 9:
		var x := -2.8 + i * 0.7
		if absf(x) > 0.8:
			IslandProps.fish(made, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, FLOOR + 2.32, -1.0)), 0.5, Color(0.68, 0.47, 0.25))
	# Rods for sale, a barrel and boxes in the front corners.
	for i in 4:
		made.beam(Vector3(w - 0.3 - i * 0.2, FLOOR, d - 0.55), Vector3(w - 0.24 - i * 0.2, FLOOR + 2.4, d - 0.14), 0.025, PALE_WOOD * (0.8 + 0.1 * i), 0.008, 5)
		made.boulder(_at(w - 0.29 - i * 0.2, FLOOR + 0.55, d - 0.43), Vector3(0.05, 0.05, 0.04), IRON, 0.05)
	made.box(_at(w - 0.6, FLOOR + 0.12, d - 0.5), Vector3(1.0, 0.24, 0.34), TIMBER)
	made.column(_at(w - 0.55, FLOOR, 0.75), 0.32, 0.38, 0.45, 8, IslandProps.WOOD)
	made.column(_at(w - 0.55, FLOOR + 0.45, 0.75), 0.38, 0.32, 0.45, 8, IslandProps.WOOD)
	made.column(_at(w - 0.55, FLOOR + 0.8, 0.75), 0.29, 0.29, 0.11, 8, ICE)
	for i in 3:
		made.box(Transform3D(Basis(Vector3.UP, 0.1 * i), Vector3(-w + 0.55, FLOOR + 0.22 + 0.4 * (i / 2), 0.6 + 0.8 * (i % 2))), Vector3(0.7, 0.4, 0.6), PALE_WOOD * (0.8 + 0.08 * i))
	if not is_poor:
		made.box(_at(0, FLOOR + 0.02, 1.4), Vector3(1.6, 0.03, 2.0), PAINTS[1] * 0.8)
		made.box(_at(0, FLOOR + 0.026, 1.4), Vector3(1.3, 0.03, 1.7), PAINTS[4] * 0.8)
	# The lamp that hangs from a beam.
	made.beam(Vector3(SHOP_LAMP.x, FLOOR + SHOP.y - 0.1, SHOP_LAMP.z), SHOP_LAMP + Vector3(0, 0.2, 0), 0.015, IRON, -1.0, 4)
	made.column(Transform3D(Basis.IDENTITY, SHOP_LAMP + Vector3(0, 0.1, 0)), 0.3, 0.06, 0.16, 8, IRON)
	made.column(Transform3D(Basis.IDENTITY, SHOP_LAMP + Vector3(0, -0.13, 0)), 0.1, 0.14, 0.2, 7, IslandProps.LAMP, true)


# --- Single buildings ---


static func home_plan(is_poor := false) -> Plan:
	var plan := Plan.new()
	plan.size = Vector3(5.2, 2.8, 5.6)
	plan.wall = Color(0.8, 0.72, 0.58)
	plan.tiles = Color(0.3, 0.42, 0.44)
	plan.paint = Color(0.75, 0.48, 0.18)
	plan.has_flowers = true
	if is_poor:
		_make_poor(plan, 5)
		plan.tiles = POOR_ROOFS[2]
		plan.paint = Color(0.5, 0.37, 0.2)
	plan.has_canopy = false
	return plan


## The player's own house, next to the lighthouse.
static func home(ground := Callable(), is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(150, ground)
	var plan := home_plan(is_poor)
	house(made, plan)
	var d := plan.size.z * 0.5
	# A veranda along the front.
	var deep := 1.9
	made.box(_at(0, -0.85, d + deep * 0.5), Vector3(plan.size.x + 0.2, 1.9, deep - 0.1), IslandProps.STONE * 0.9)
	for i in 14:
		made.box(_at(-2.6 + (i + 0.5) * 5.2 / 14.0, 0.14, d + deep * 0.5), Vector3(0.36, 0.1, deep), PALE_WOOD * (0.85 if i % 2 else 0.95))
	for x: float in [-2.5, -0.95, 0.95, 2.5]:
		made.box(_at(x, 1.35, d + deep - 0.12), Vector3(0.13, 2.4, 0.13), TIMBER)
	made.box(_at(0, 2.5, d + deep - 0.12), Vector3(5.4, 0.14, 0.14), TIMBER)
	for side: float in [-1.0, 1.0]:
		made.box(_at(side * 1.72, 1.0, d + deep - 0.12), Vector3(1.5, 0.09, 0.1), TIMBER * 1.2)
		for i in 5:
			made.box(_at(side * (1.18 + i * 0.27), 0.58, d + deep - 0.12), Vector3(0.05, 0.8, 0.05), TIMBER * 1.2)
	for i in 10:
		made.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-2.7 + i * 0.6, 2.72 + 0.012 * (i % 2), d + 0.98)), Vector3(0.58, 0.08, 2.25), plan.tiles * (0.92 if i % 2 else 1.06))
	steps(made, _at(0, 0.19, d + deep), 1.8)
	# What makes it a home: a chair, boots, a rod against the wall, and a lifebuoy.
	made.box(_at(1.7, 0.62, d + 0.75), Vector3(0.6, 0.07, 0.55), PAINTS[0])
	made.box(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(1.7, 1.0, d + 0.46)), Vector3(0.6, 0.75, 0.06), PAINTS[0])
	for x: float in [1.44, 1.96]:
		for z: float in [0.52, 0.98]:
			made.box(_at(x, 0.4, d + z), Vector3(0.06, 0.45, 0.06), PAINTS[0] * 0.8)
	for x: float in [-0.95, -0.78]:
		made.box(_at(x, 0.36, d + 0.24), Vector3(0.11, 0.34, 0.13), IRON)
		made.box(_at(x, 0.23, d + 0.32), Vector3(0.11, 0.09, 0.26), IRON)
	made.beam(Vector3(-2.35, 0.2, d + 0.6), Vector3(-2.45, 2.4, d + 0.12), 0.025, PALE_WOOD, 0.008, 5)
	# A path of flat stones, a letter box, a fence and beds of vegetables.
	for i in 4:
		made.stand_at(0.12 * (i % 2) - 0.06, d + deep + 1.2 + i * 0.75, i * 0.7, Vector2(0.35, 0.25), true)
		made.column(_at(0, -0.12, 0), 0.42, 0.38, 0.16, 6, IslandProps.STONE * 1.1)
	made.stand_at(1.5, d + deep + 2.7, 0.2, Vector2(0.1, 0.1))
	made.box(_at(0, 0.5, 0), Vector3(0.1, 1.5, 0.1), TIMBER)
	made.box(_at(0, 1.3, 0.05), Vector3(0.32, 0.26, 0.5), plan.paint)
	made.box(_at(0.18, 1.42, 0.05), Vector3(0.03, 0.22, 0.08), IslandProps.RED)
	_garden(made, -3.75, 0.6, Vector2(1.5, 4.0), is_poor)
	made.base = Transform3D.IDENTITY
	return made.build()


## A slipway on the beach with an open workshop behind it. The sea is towards +Z.
## The boat on it is not part of this, see SLIP_BOAT.
static func shipyard(ground := Callable(), is_poor := false) -> ArrayMesh:
	var made := LowPoly.new(160, ground)
	var level := func(x: float, z: float) -> float: return ground.call(x, z) if ground.is_valid() else 0.0
	_workshop(made, POOR_ROOFS[3] if is_poor else IslandProps.RED)
	# Sleepers and rails that carry the boat down into the water.
	var x0 := SLIP_BOAT.x
	var rail := PackedVector3Array()
	for i in 15:
		var z := -2.8 + i * 1.25
		var y: float = level.call(x0, z) if z > 6.5 else 0.0
		if not rail.is_empty():
			y = minf(y, rail[-1].y)
		rail.append(Vector3(x0, maxf(y, rail[-1].y - 0.4) if not rail.is_empty() else y, z))
		made.box(Transform3D(Basis(Vector3.UP, 0.04 * (i % 3 - 1)), rail[-1] + Vector3(0, 0.02, 0)), Vector3(3.4, 0.26, 0.32), TIMBER * (1.0 + 0.1 * (i % 3)))
	for i in rail.size() - 1:
		for side: float in [-0.9, 0.9]:
			made.beam(rail[i] + Vector3(side, 0.22, 0), rail[i + 1] + Vector3(side, 0.22, 0), 0.09, IRON * 1.3, -1.0, 4)
	# The cradle under the boat.
	for z: float in [-1.9, 0.6, 3.1]:
		var spot := Vector3(x0, 0, SLIP_BOAT.z + z - 0.6)
		made.box(Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.38, 0)), Vector3(3.0, 0.22, 0.26), IslandProps.WOOD)
		for side: float in [-1.0, 1.0]:
			made.beam(spot + Vector3(side * 1.45, 0.3, 0), spot + Vector3(side * 1.72, 1.75, 0), 0.1, IslandProps.WOOD, -1.0, 4)
			made.beam(spot + Vector3(side * 0.6, 0.45, 0), spot + Vector3(side * 1.55, 1.2, 0), 0.08, IslandProps.WOOD, -1.0, 4)
			made.column(Transform3D(Basis(Vector3.BACK, PI * 0.5), spot + Vector3(side * 0.9 + 0.06, 0.33, 0.2)), 0.14, 0.14, 0.12, 8, IRON)
	_scaffold(made, x0 + 2.75)
	# A small hull being built: keel, ribs, and the first planks.
	made.stand_at(-5.6, -0.9, 0.0, Vector2(0.8, 1.6))
	_skeleton(made)
	made.base = Transform3D.IDENTITY
	# The trestles where the builder planes a plank, with shavings under them.
	var bench := BUILDER + Vector3(0, 0, 0.72)
	for x: float in [-0.75, 0.75]:
		made.stand_at(bench.x + x, bench.z, 0.0, Vector2(0.2, 0.3))
		for side: float in [-1.0, 1.0]:
			for along: float in [-1.0, 1.0]:
				made.beam(Vector3(along * 0.2, -0.1, side * 0.3), Vector3(along * 0.05, 0.8, side * 0.06), 0.045, IslandProps.WOOD, -1.0, 4)
		made.box(_at(0, 0.8, 0), Vector3(0.16, 0.1, 0.62), IslandProps.WOOD)
	made.stand_at(bench.x, bench.z, 0.0, Vector2(0.4, 0.3))
	made.box(_at(0.1, 0.89, 0), Vector3(2.7, 0.07, 0.34), PALE_WOOD * 1.15)
	for i in 9:
		var turn := Vector2.from_angle(i * 2.4) * (0.25 + 0.08 * i)
		made.box(Transform3D(Basis.from_euler(Vector3(0.3, i, 0.4)), Vector3(turn.x, 0.03, turn.y)), Vector3(0.16, 0.015, 0.05), PALE_WOOD * 1.3)
	_timber_stack(made, 6.6, -1.6)
	_timber_stack(made, 6.9, 2.0)
	IslandProps.barrel(made, -7.4, -0.6)
	IslandProps.barrel(made, -7.5, 0.35)
	_crate(made, -7.3, 4.2, 0.3)
	made.stand_at(-6.4, 4.7, 0.8, Vector2(0.4, 0.4), true)
	for i in 3:
		made.column(_at(0, 0.1 * i, 0), 0.42 - 0.05 * i, 0.4 - 0.05 * i, 0.1, 9, ROPE * (0.9 + 0.1 * (i % 2)))
	# A sign on two posts that faces those who come from the jetty.
	made.stand_at(-7.2, 5.9, -0.6, Vector2(0.9, 0.2))
	for x: float in [-0.85, 0.85]:
		made.box(_at(x, 0.8, 0), Vector3(0.14, 2.8, 0.14), TIMBER)
	made.box(_at(0, 1.75, 0), Vector3(2.0, 0.85, 0.09), PALE_WOOD * 0.85)
	_painted_anchor(made, _at(0, 1.75, 0.06))
	_painted_anchor(made, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.75, -0.06)))
	made.base = Transform3D.IDENTITY
	return made.build()


static func _workshop(made: LowPoly, tiles: Color) -> void:
	var wide := 14.0
	var back := -6.6
	var front := -3.1
	var middle := (back + front) * 0.5
	made.box(_at(0, -0.93, middle), Vector3(wide + 0.3, 2.0, front - back + 0.5), IslandProps.STONE * 0.9)
	for i in 28:
		made.box(_at((i + 0.5) * wide / 28.0 - wide * 0.5, 0.08, middle), Vector3(wide / 28.0 - 0.02, 0.06, front - back + 0.4), PALE_WOOD * (0.74 if i % 2 else 0.8))
	var boards := 10
	for i in boards:
		var y := 0.1 + (i + 0.5) * 0.31
		var color := IslandProps.GREY_WOOD * (0.95 if i % 2 else 1.08)
		made.box(_at(0, y, back), Vector3(wide, 0.31, 0.14 + 0.02 * (i % 2)), color)
		for x: float in [-wide * 0.5, wide * 0.5]:
			made.box(_at(x, y, middle), Vector3(0.14 + 0.02 * (i % 2), 0.31, front - back), color)
	for i in 5:
		var x := lerpf(-wide * 0.5, wide * 0.5, i / 4.0)
		made.box(_at(x, 1.85, front), Vector3(0.24, 3.7, 0.24), TIMBER)
		if i < 4:
			for end: float in [0.0, 1.0]:
				made.beam(Vector3(x + end * wide * 0.25, 2.9, front), Vector3(x + lerpf(0.75, wide * 0.25 - 0.75, end), 3.6, front), 0.08, TIMBER, -1.0, 4)
		made.beam(Vector3(x, 3.2, back), Vector3(x, 3.9, front + 0.5), 0.1, TIMBER, -1.0, 4)
	made.box(_at(0, 3.68, front), Vector3(wide + 0.3, 0.22, 0.24), TIMBER)
	# One slope of tarred boards that rises towards the slipway.
	var foot := Vector3(0, 3.28, back - 0.5)
	var top := Vector3(0, 4.28, front + 1.0)
	var turn := Basis(Vector3.RIGHT, -atan2(top.y - foot.y, top.z - foot.z))
	var long := foot.distance_to(top)
	for row in 4:
		for i in 14:
			var spot := foot.lerp(top, (row + 0.5) / 4.0) + Vector3((i + 0.5) * (wide + 1.0) / 14.0 - (wide + 1.0) * 0.5, 0.015 * ((i + row) % 2), 0)
			made.box(Transform3D(turn * Basis(Vector3.RIGHT, 0.04), spot), Vector3((wide + 1.0) / 14.0 - 0.02, 0.08, long / 4.0 * 1.1), tiles * (0.88 + 0.07 * ((i * 5 + row * 3) % 4)))
	made.box(Transform3D(turn, foot.lerp(top, 0.5) - Vector3(0, 0.07, 0)), Vector3(wide + 0.9, 0.05, long), TIMBER)
	# A long bench with a vice, tools on the wall, oars, and paint.
	made.box(_at(-3.4, 1.0, back + 0.5), Vector3(5.6, 0.12, 0.8), PALE_WOOD * 0.85)
	for x: float in [-6.0, -3.4, -0.8]:
		made.box(_at(x, 0.52, back + 0.5), Vector3(0.14, 0.9, 0.7), TIMBER)
	made.box(_at(-5.4, 1.18, back + 0.75), Vector3(0.2, 0.24, 0.34), IRON)
	for i in 8:
		var x := -5.8 + i * 0.62
		made.box(_at(x, 1.95, back + 0.12), Vector3(0.05, 0.5, 0.04), PALE_WOOD)
		made.box(_at(x, 1.72 if i % 2 else 2.2, back + 0.13), Vector3(0.24 if i % 2 else 0.1, 0.12 if i % 2 else 0.3, 0.05), IRON * 1.4)
	for i in 5:
		made.column(_at(-2.6 + i * 0.3, 1.06, back + 0.4 + 0.1 * (i % 2)), 0.1, 0.1, 0.2, 7, PAINTS[i])
	for i in 4:
		var x := 1.6 + i * 0.42
		made.beam(Vector3(x, 0.12, back + 0.8), Vector3(x + 0.1, 2.5, back + 0.2), 0.035, PALE_WOOD, -1.0, 5)
		made.box(Transform3D(Basis.from_euler(Vector3(-0.25, 0, -0.04)), Vector3(x + 0.12, 2.6, back + 0.17)), Vector3(0.18, 0.6, 0.03), PALE_WOOD * 1.1)
	for i in 6:
		made.beam(Vector3(3.6, 0.22 + 0.22 * (i / 3), back + 0.5 + 0.26 * (i % 3)), Vector3(6.6, 0.22 + 0.22 * (i / 3), back + 0.5 + 0.26 * (i % 3)), 0.11, IslandProps.WOOD * (1.0 + 0.1 * (i % 3)), 0.09, 6)
	made.beam(YARD_LAMP + Vector3(0, 1.0, 0), YARD_LAMP + Vector3(0, 0.2, 0), 0.015, IRON, -1.0, 4)
	made.column(Transform3D(Basis.IDENTITY, YARD_LAMP + Vector3(0, 0.12, 0)), 0.28, 0.05, 0.15, 8, IRON)
	made.column(Transform3D(Basis.IDENTITY, YARD_LAMP + Vector3(0, -0.12, 0)), 0.1, 0.14, 0.24, 7, IslandProps.LAMP, true)


## Planks on trestles beside the boat, with a ladder.
static func _scaffold(made: LowPoly, x: float) -> void:
	for z: float in [-1.2, 1.4, 4.0]:
		made.stand_at(x, z, 0.0, Vector2(0.4, 0.2))
		for side: float in [-0.42, 0.42]:
			made.box(_at(side, 0.95, 0), Vector3(0.1, 2.3, 0.1), PALE_WOOD * 0.8)
		made.box(_at(0, 1.35, 0), Vector3(1.0, 0.1, 0.1), PALE_WOOD * 0.8)
	made.base = Transform3D.IDENTITY
	for i in 3:
		made.box(_at(x - 0.3 + i * 0.3, 1.44, 1.4), Vector3(0.28, 0.06, 5.9), PALE_WOOD * (0.9 + 0.07 * i))
	for side: float in [-0.22, 0.22]:
		made.beam(Vector3(x + side, 0.0, 5.1), Vector3(x + side, 1.9, 4.3), 0.04, IslandProps.WOOD, -1.0, 4)
	for i in 5:
		var spot := Vector3(x, 0, 5.1).lerp(Vector3(x, 1.9, 4.3), 0.12 + i * 0.17)
		made.beam(spot - Vector3(0.22, 0, 0), spot + Vector3(0.22, 0, 0), 0.03, IslandProps.WOOD, -1.0, 4)
	made.column(_at(x, 1.47, 0.4), 0.12, 0.15, 0.24, 7, PAINTS[1])


## A small boat of which only the keel, the ribs and two rows of planks are there.
static func _skeleton(made: LowPoly) -> void:
	made.box(_at(0, 0.3, 0), Vector3(0.16, 0.3, 3.4), TIMBER)
	for z: float in [-1.0, 1.0]:
		made.box(_at(0, 0.1, z), Vector3(1.1, 0.2, 0.2), IslandProps.WOOD)
	made.beam(Vector3(0, 0.4, 1.65), Vector3(0, 1.3, 2.1), 0.09, PALE_WOOD, 0.07, 4)
	var sides := [PackedVector3Array(), PackedVector3Array()]
	for i in 7:
		var z := -1.6 + i * 0.52
		var half := 0.78 * sqrt(clampf(1.0 - pow((z + 0.5) / 2.7, 2.0), 0.02, 1.0))
		for side in 2:
			var way := side * 2.0 - 1.0
			made.beam(Vector3(0, 0.42, z), Vector3(way * half * 0.8, 0.6, z), 0.045, PALE_WOOD, -1.0, 4)
			made.beam(Vector3(way * half * 0.8, 0.6, z), Vector3(way * half, 1.15, z), 0.045, PALE_WOOD, -1.0, 4)
			sides[side].append(Vector3(way * half * 0.84, 0.62, z))
	for side in 2:
		for i in 6:
			made.beam(sides[side][i], sides[side][i + 1], 0.07, PALE_WOOD * 1.1, -1.0, 4)
			if i < 4:
				made.beam(sides[side][i] + Vector3((side * 2.0 - 1.0) * 0.05, 0.17, 0), sides[side][i + 1] + Vector3((side * 2.0 - 1.0) * 0.05, 0.17, 0), 0.07, PALE_WOOD, -1.0, 4)


static func _timber_stack(made: LowPoly, x: float, z: float) -> void:
	made.stand_at(x, z, 0.0, Vector2(0.6, 1.5))
	for end: float in [-1.0, 1.0]:
		made.box(_at(0, 0.06, end), Vector3(1.4, 0.18, 0.16), TIMBER)
	for row in 4:
		for i in 4 - row / 2:
			made.box(_at(-0.48 + i * 0.32 + 0.1 * (row % 2), 0.2 + row * 0.13, 0.05 * ((i + row) % 3)), Vector3(0.3, 0.11, 3.0), PALE_WOOD * (0.88 + 0.07 * ((i * 3 + row) % 4)))


static func _painted_anchor(made: LowPoly, at: Transform3D) -> void:
	var paint := PAINTS[0] * 0.8
	made.box(at, Vector3(0.09, 0.56, 0.03), paint)
	made.box(at * _at(0, 0.16, 0), Vector3(0.36, 0.08, 0.03), paint)
	for side: float in [-1.0, 1.0]:
		made.box(at * Transform3D(Basis(Vector3.BACK, side * 0.6), Vector3(side * 0.15, -0.21, 0)), Vector3(0.34, 0.08, 0.03), paint)
		made.box(at * _at(side * 0.7, 0, 0), Vector3(0.1, 0.5, 0.02), paint)


# --- Things beside houses ---


static func _crate(made: LowPoly, x: float, z: float, yaw: float) -> void:
	made.stand_at(x, z, yaw, Vector2(0.35, 0.35))
	box_crate(made, _at(0, 0.3, 0), Vector3(0.74, 0.68, 0.7), PALE_WOOD * 0.8)
	made.base = Transform3D.IDENTITY


## A box that is nailed shut: boards with gaps, battens at the corners and across the lid. "at" is its middle.
static func box_crate(made: LowPoly, at: Transform3D, size: Vector3, color: Color, is_braced := true) -> void:
	made.box(at, size * 0.92, color * 0.4)
	var rows := maxi(roundi(size.y / 0.21), 2)
	for side in 4:
		var turn := at * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
		var wide := size.x if side % 2 == 0 else size.z
		var out := (size.z if side % 2 == 0 else size.x) * 0.5
		for i in rows:
			made.box(turn * _at(0, ((i + 0.5) / rows - 0.5) * size.y, out - 0.03), Vector3(wide - 0.06, size.y / rows - 0.022, 0.04), color * [0.9, 1.06, 0.97, 1.13][(i * 3 + side) % 4])
		for end: float in [-1.0, 1.0]:
			made.box(turn * _at(end * (wide * 0.5 - 0.045), 0, out), Vector3(0.085, size.y, 0.035), color * 0.74)
		if is_braced:
			var reach := Vector2(wide - 0.2, size.y - 0.06)
			made.box(turn * Transform3D(Basis(Vector3.BACK, atan2(reach.y, reach.x) * (1.0 if side % 2 else -1.0)), Vector3(0, 0, out - 0.002)), Vector3(reach.length() - 0.05, 0.08, 0.03), color * 0.82)
	for i in 4:
		made.box(at * _at(0, size.y * 0.5 - 0.015, ((i + 0.5) / 4.0 - 0.5) * size.z), Vector3(size.x - 0.02, 0.035, size.z / 4.0 - 0.018), color * [1.12, 0.98, 1.06, 0.92][i])
	for end: float in [-1.0, 1.0]:
		made.box(at * _at(end * size.x * 0.32, size.y * 0.5 + 0.015, 0), Vector3(0.085, 0.03, size.z - 0.04), color * 0.78)


## Overlapping tiles on one slope of a small roof, over a thin board. "along" runs along the ridge, "count" is tiles per row and rows.
static func tile_slope(made: LowPoly, eaves: Vector3, ridge: Vector3, along: Vector3, long: float, color: Color, count: Vector2i, is_worn := false) -> void:
	var rng := _random(int(long * 100.0) + count.x)
	var up := (ridge - eaves).normalized()
	var out := along.cross(up)
	if out.y < 0.0:
		out = -out
	made.plank(eaves + up * 0.03, ridge, long - 0.05, 0.04, out, color * 0.55)
	# Every tile lies with its lower edge on the one below.
	var lean := (up - out * 0.09).normalized()
	var face := along.cross(lean)
	if face.y < 0.0:
		face = -face
	var tall := eaves.distance_to(ridge) / count.y
	for row in count.y:
		var middle := eaves + up * (row + 0.5) * tall + out * 0.055
		for i in count.x + row % 2:
			var from := maxf((i - 0.5 * (row % 2)) / count.x, 0.0)
			var to := minf((i + 1 - 0.5 * (row % 2)) / count.x, 1.0)
			var slip := Basis(face, rng.randf_range(-0.07, 0.07) if is_worn else 0.0)
			var tint := color * (rng.randf_range(0.74, 1.18) if is_worn else rng.randf_range(0.86, 1.12))
			if is_worn and rng.randf() < 0.08:
				tint = MOSS
			var spot := middle + along * ((from + to) * 0.5 - 0.5) * long
			made.box(Transform3D(slip * Basis(along, face, along.cross(face)), spot), Vector3((to - from) * long - 0.02, 0.045, tall * 1.16), tint)


## Upright boards that fill the triangle under a roof. "at" is the middle of its foot on the wall.
static func _gable_boards(made: LowPoly, at: Transform3D, wide: float, rise: float, plan: Plan) -> void:
	var rng := _random(int(wide * 61.0 + at.origin.z * 7.0) + 500)
	var count := maxi(roundi(wide / 0.34), 4)
	var top := func(x: float) -> float: return rise * (1.0 - absf(x) / (wide * 0.5)) - 0.02
	for i in count:
		var a := (float(i) / count - 0.5) * wide + 0.012
		var b := (float(i + 1) / count - 0.5) * wide - 0.012
		var outline := PackedVector3Array([at * Vector3(a, 0, 0), at * Vector3(b, 0, 0)])
		for corner: Vector2 in [Vector2(b, top.call(b)), Vector2(0, top.call(0.0)), Vector2(a, top.call(a))]:
			# Only the board in the middle has a point.
			if corner.y > 0.01 and (corner.x != 0.0 or a < 0.0 and b > 0.0):
				outline.append(at * Vector3(corner.x, corner.y, 0))
		if outline.size() > 2:
			made.slab(outline, at.basis.z * rng.randf_range(0.025, 0.045), plan.wall * (rng.randf_range(0.78, 1.14) if plan.is_worn else rng.randf_range(0.93, 1.05)))
	made.box(at * _at(0, 0.0, 0.05), Vector3(wide + 0.06, 0.13, 0.09), plan.trim())


## A block of stone in front of a door, with flat stones on it. "top" is the middle of its upper side.
static func _landing(made: LowPoly, top: Vector3, size: Vector2) -> void:
	made.box(_at(top.x, top.y - 0.83, top.z), Vector3(size.x - 0.04, 1.6, size.y - 0.04), IslandProps.STONE * 0.8)
	var rng := _random(int(size.x * 100.0))
	for row in 2:
		var x := -size.x * 0.5
		var count := 3 if row else 2
		for i in count:
			var end := size.x * 0.5 if i == count - 1 else x + size.x / count * rng.randf_range(0.85, 1.12)
			made.box(_at(top.x + (x + end) * 0.5, top.y - 0.06, top.z + (row - 0.5) * size.y * 0.5), Vector3(end - x - 0.025, 0.12, size.y * 0.5 - 0.025), IslandProps.STONE * rng.randf_range(0.9, 1.14), 0.985)
			x = end


static func _bench(made: LowPoly, x: float, z: float, yaw: float, wide: float) -> void:
	made.stand_at(x, z, yaw, Vector2(wide * 0.5, 0.2))
	for i in 3:
		made.box(_at(0.012 * (i - 1), 0.505, 0.14 - i * 0.122), Vector3(wide, 0.05, 0.112), PALE_WOOD * [0.86, 0.78, 0.9][i])
	var lean := Basis(Vector3.RIGHT, -0.12)
	for i in 2:
		made.box(Transform3D(lean, Vector3(0.01 * i, 0.77 + i * 0.17, -0.165 - i * 0.02)), Vector3(wide - 0.02, 0.145, 0.04), PALE_WOOD * [0.8, 0.9][i])
	for side: float in [-1.0, 1.0]:
		var end := side * wide * 0.4
		made.box(_at(end, 0.17, 0.12), Vector3(0.09, 0.62, 0.09), TIMBER)
		made.box(_at(end, 0.43, 0.0), Vector3(0.08, 0.09, 0.36), TIMBER * 1.15)
		made.beam(Vector3(end, -0.12, -0.1), Vector3(end, 0.5, -0.16), 0.055, TIMBER, -1.0, 4)
		made.box(Transform3D(lean, Vector3(end, 0.72, -0.2)), Vector3(0.08, 0.6, 0.05), TIMBER)
	made.box(_at(0, 0.24, 0.05), Vector3(wide * 0.78, 0.07, 0.05), TIMBER * 1.1)
	made.base = Transform3D.IDENTITY


## A public bench, for places with a view.
static func bench(ground := Callable()) -> ArrayMesh:
	var made := LowPoly.new(170, ground)
	_bench(made, 0, 0, 0, 1.9)
	return made.build()


## Rows of cabbages and flowers in dark soil behind a low fence.
static func _garden(made: LowPoly, x: float, z: float, size: Vector2, is_poor := false) -> void:
	var rows := maxi(int(size.y / 0.55), 2)
	for row in rows:
		var at_z := z + ((row + 0.5) / rows - 0.5) * size.y
		made.stand_at(x, at_z, 0.0, Vector2(size.x * 0.4, 0.2), true)
		made.box(_at(0, 0.03, 0), Vector3(size.x * 0.8, 0.22, 0.34), Color(0.3, 0.21, 0.15), 0.85)
		var count := int(size.x / 0.34)
		for i in count:
			var spot := _at(((i + 0.5) / count - 0.5) * size.x * 0.76, 0.2, 0)
			if row % 3 == 2 and not is_poor:
				made.boulder(spot, Vector3(0.08, 0.14, 0.08), LEAVES, 0.2)
				made.boulder(spot * _at(0, 0.15, 0), Vector3.ONE * 0.07, BLOSSOMS[(row + i) % 4], 0.1)
			else:
				made.boulder(spot, Vector3(0.14, 0.13, 0.14), LEAVES * (1.25 if row % 3 else 1.6), 0.2)
	var posts := maxi(int(size.y / 0.32), 4)
	for i in posts + 1:
		made.stand_at(x + signf(x) * (size.x * 0.5 + 0.05), z + (float(i) / posts - 0.5) * size.y, 0.0, Vector2(0.05, 0.05))
		if is_poor:
			# Crooked sticks, and gaps where some are missing.
			if i % 5 != 3:
				made.beam(Vector3(0, -0.1, 0), Vector3(0.06 * (i % 3 - 1), 0.5 + 0.09 * (i % 3), 0.05 * (i % 2)), 0.03, IslandProps.GREY_WOOD * 0.85, -1.0, 4)
		else:
			made.box(_at(0, 0.3, 0), Vector3(0.05, 0.85, 0.13), IslandProps.PLASTER * 0.95)
	made.base = Transform3D.IDENTITY


## A net with floats, spread over a wall that faces the +Z of "at".
static func _net(made: LowPoly, at: Transform3D, half: Vector2) -> void:
	var tall := half.y
	for i in 7:
		var x := lerpf(-half.x, half.x, i / 6.0)
		made.beam(at * Vector3(x, tall * 0.5, 0.06), at * Vector3(x * 0.92, -tall * 0.4 + 0.1 * absf(i - 3.0), 0.09), 0.012, ROPE * 0.8, -1.0, 3)
	for i in 5:
		var y := lerpf(tall * 0.4, -tall * 0.28, i / 4.0)
		made.beam(at * Vector3(-half.x, y, 0.07), at * Vector3(half.x, y, 0.07), 0.012, ROPE * 0.8, -1.0, 3)
	made.beam(at * Vector3(-half.x - 0.1, tall * 0.5, 0.06), at * Vector3(half.x + 0.1, tall * 0.5, 0.06), 0.035, TIMBER, -1.0, 4)
	for i in 5:
		made.boulder(at * _at(lerpf(-half.x, half.x, (i + 0.5) / 5.0), tall * 0.42, 0.13), Vector3(0.1, 0.12, 0.1), [CLAY, PAINTS[4], IslandProps.PLASTER][i % 3], 0.05)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _random(random_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	return rng
