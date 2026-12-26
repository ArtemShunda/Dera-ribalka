class_name DeckStorage
## What the catch is seen in on deck: every boat has something of its own, from two crates on the skiff to
## the big chests on the trawler. All but the skiff have a second one, long enough for big fish. They are only
## for show. How much there is room for is up to the hold.
## Local x runs along a container, y begins at its foot, and an open lid leans to -Z.

## See BoatModel.storage.
## A hatch is sunk into the deck: its foot is under the boards, and two leaves fold away to bow and stern.
enum Kind { CRATES, BOX, TUBS, BIN, CHEST, HATCH }

const WALL := 0.03
const CHUTE_WALL := 0.4
## Things do not lie on the very bottom, or nobody would see the first ones.
const FALSE_BOTTOM := 0.42
## Big fish need the depth.
const FALSE_BOTTOM_FOR_BIG := 0.16
## One looks straight down into a hatch.
const FALSE_BOTTOM_OF_HATCH := 0.12
const LEAF := 0.03
## So many are drawn in each. Then it looks full.
const MOST := 36
## How much of the room is really filled when things lie across each other.
const PACKING := 0.55
## What a big fish takes, lying flat: length, height and width.
const BIG_ROOM := Vector3(0.82, 0.13, 0.215)

var kind := Kind.BOX
## Where it stands on the hull: x, height, z and turn.
var place := Vector4.ZERO
var size := Vector3.ONE
var is_for_big := false
var color := Color.WHITE
## The insides, seen from above.
var wells: Array[Rect2] = []


func _init(of_kind: Kind, at: Vector4, how_large: Vector3, for_big: bool, paint: Color) -> void:
	kind = of_kind
	place = at
	size = how_large
	is_for_big = for_big
	color = paint
	var count := { Kind.CRATES: 2, Kind.TUBS: 3 }.get(kind, 2 if size.x > 1.0 and not is_for_big else 1) as int
	for i in count:
		var part := Rect2(-size.x * 0.5 + size.x * i / count, -size.z * 0.5, size.x / count, size.z)
		wells.append(part.grow(-WALL - (0.03 if kind == Kind.TUBS else 0.0)))


## All containers of a boat. The one for big fish comes last.
static func of(model: BoatModel) -> Array[DeckStorage]:
	var found: Array[DeckStorage] = [DeckStorage.new(model.storage, model.storage_place, model.storage_size, false, model.hold_color)]
	if model.big_storage_size != Vector3.ZERO:
		found.append(DeckStorage.new(model.big_storage, model.big_storage_place, model.big_storage_size, true, model.hold_color))
	return found


## Which container something goes into. "filled" says how much room is taken in each, see room_for().
static func choose(containers: Array[DeckStorage], filled: Array[float], thing: Cargo) -> int:
	var last := containers.size() - 1
	if last == 0 or thing.is_big():
		return last
	if filled[0] + room_for(thing) <= containers[0].room():
		return 0
	# When both are full, the heaps grow together.
	return 0 if filled[0] / containers[0].room() < filled[last] / containers[last].room() else last


## The room that something takes, in cubic metres.
static func room_for(thing: Cargo) -> float:
	if thing.is_big():
		return BIG_ROOM.x * BIG_ROOM.y * BIG_ROOM.z * PACKING
	var long: Vector2 = thing.look().get("model", Vector2(0.18, 0.14))
	return long.x * 0.8 * long.y * long.y * 0.55 if thing.is_fish() else 0.003


func room() -> float:
	var sum := 0.0
	for well in wells:
		sum += well.get_area()
	return sum * size.y * (1.0 - _false_bottom()) * PACKING


## Where its foot stands, as seen from the hull.
func stand() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y, place.z))


## Whether a point, as seen from the hull, is in it or on its heap.
func holds(point: Vector3) -> bool:
	var spot := stand().affine_inverse() * point
	return absf(spot.x) < size.x * 0.5 and absf(spot.z) < size.z * 0.5 and spot.y > 0.0 and spot.y < size.y + 0.2


## The container with these things in it.
func filled_with(things: Array[Cargo], is_closed: bool) -> Node3D:
	var node := Node3D.new()
	var shown := MeshInstance3D.new()
	shown.mesh = _container(is_closed)
	node.add_child(shown)
	# The leaves of a hatch take a while to shut.
	if is_closed and kind != Kind.HATCH:
		return node
	var big := things.filter(func(thing: Cargo) -> bool: return thing.is_big())
	var small := things.filter(func(thing: Cargo) -> bool: return not thing.is_big())
	for i in big.size():
		var fish := CargoModels.lying(big[i])
		fish.transform = _lay_big(i)
		node.add_child(fish)
	# On top of the big ones, if there are any.
	var from := ceilf(big.size() / 2.0) * BIG_ROOM.y if is_for_big else 0.0
	for i in mini(small.size(), MOST):
		var thing := CargoModels.lying(small[i])
		thing.transform = _lay(small[i], i / wells.size(), wells[i % wells.size()])
		thing.position.y += from
		node.add_child(thing)
	return node


## Where a body begins that is to fall into the container, as the so-manyth, from this height above its foot.
## See CargoAshore.
func place_of(thing: Cargo, index: int, height: float) -> Transform3D:
	var flat := Basis(Vector3.BACK, PI / 2) if thing.is_fish() else Basis.IDENTITY
	if thing.is_big():
		var lying := _lay_big(index)
		return Transform3D(lying.basis * flat, Vector3(lying.origin.x, height + index * 0.25, lying.origin.z))
	var at := _lay(thing, index / wells.size(), _chute_well(wells[index % wells.size()]))
	# None may begin inside another.
	at.origin.y = height + index / wells.size() * 0.15
	if kind == Kind.TUBS:
		# Tubs are round: near a corner it would begin in the staves.
		var middle := wells[index % wells.size()].get_center()
		at.origin.x = middle.x
		at.origin.z = middle.y
	return Transform3D(at.basis * flat, at.origin)


## Two big fish beside each other in every layer, head to tail. Without a container of their own they lie
## across the top.
func _lay_big(index: int) -> Transform3D:
	var turn := PI / 2 + (PI if index % 4 in [1, 2] else 0.0)
	if is_for_big:
		var side := (1.0 if index % 2 else -1.0) * (size.z * 0.5 - WALL - BIG_ROOM.z * 0.5)
		return Transform3D(Basis(Vector3.UP, turn), Vector3(0, size.y * _false_bottom() + BIG_ROOM.y * (0.5 + index / 2), side))
	return Transform3D(Basis(Vector3.UP, turn + 0.12 - 0.3 * (index % 2)), Vector3(0, size.y + 0.07 + index * 0.12, 0))


func _false_bottom() -> float:
	if kind == Kind.HATCH:
		return FALSE_BOTTOM_OF_HATCH
	return FALSE_BOTTOM_FOR_BIG if is_for_big else FALSE_BOTTOM


## Where the crates stand that the player can take ashore, as seen from the hull. On the skiff they are the
## container itself, elsewhere two empty ones are stacked beside it.
static func crates(model: BoatModel) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	if model.storage == Kind.CRATES:
		var place := model.storage_place
		for side: float in [-1.0, 1.0]:
			found.append(Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y + 0.01, place.z)) * _at(side * model.storage_size.x * 0.25, 0, 0))
	else:
		var place := model.crate_place
		for i in 2:
			found.append(Transform3D(Basis(Vector3.UP, place.w), Vector3(place.x, place.y + 0.02 + i * (CargoModels.CRATE.y + 0.02), place.z)))
	return found


## The height above its foot at which things lie on the bottom of the empty container.
func bottom() -> float:
	return size.y * _false_bottom() + 0.06


## Tall walls on top of the container's own, between which things fall into it and nowhere else: pairs of
## a place and a size, like walls().
func chute(height: float) -> Array:
	var found := []
	for well in wells:
		var inside := _chute_well(well)
		if kind == Kind.CRATES:
			# Nothing is squeezed through their thin bottoms.
			var floor_top := CrateBody.BOARD / Island.DOCK + 0.005
			found.append([_at(inside.get_center().x, floor_top - 0.15, inside.get_center().y), Vector3(inside.size.x, 0.3, inside.size.y)])
		if kind == Kind.TUBS:
			found.append_array(_sides(inside, height))
			continue
		# Thick towards the outside, or a crowd of things would press some through.
		var middle := inside.get_center()
		for s: float in [-1.0, 1.0]:
			found.append([_at(middle.x, height * 0.5, middle.y + s * (inside.size.y + CHUTE_WALL) * 0.5), Vector3(size.x + CHUTE_WALL, height, CHUTE_WALL)])
			var is_outer := s * middle.x > 0.01 or wells.size() == 1
			var thick := CHUTE_WALL if is_outer else WALL
			found.append([_at(middle.x + s * (inside.size.x + thick) * 0.5, height * 0.5, middle.y), Vector3(thick, height, inside.size.y)])
	return found


## Where things may fall into one well.
func _chute_well(well: Rect2) -> Rect2:
	if kind == Kind.CRATES:
		# The crates are a little smaller than their share of the place.
		var inside := Vector2(CargoModels.CRATE.x, CargoModels.CRATE.z) - Vector2.ONE * 0.075
		return Rect2(well.get_center() - inside * 0.5, inside)
	# Snouts and tails are longer than the bodies that fall, and must not end up in the boards.
	return well.grow_individual(-0.07, 0, -0.07, 0) if is_for_big else well


## The container as boxes to bump into: pairs of a place and a size.
func walls() -> Array:
	if kind == Kind.CRATES:
		return []
	var found := []
	var low := size.y * _false_bottom()
	for well in wells:
		var middle := well.get_center()
		# There is nothing under a hatch that would hold what breaks through.
		var thick := 0.3 if kind == Kind.HATCH else low
		found.append([_at(middle.x, low - thick * 0.5, middle.y), Vector3(well.size.x, thick, well.size.y)])
		found.append_array(_sides(well, size.y))
	if kind == Kind.CHEST:
		found.append([_open_lid(size), Vector3(size.x, 0.05, size.z)])
	return found


## The walls around one well, up to this height.
func _sides(well: Rect2, height: float) -> Array:
	var middle := well.get_center()
	var found := []
	if kind == Kind.TUBS:
		var radius := minf(size.x / 6.0, size.z * 0.5) - 0.01
		for i in 10:
			var around := Basis(Vector3.UP, TAU * i / 10.0)
			found.append([Transform3D(around, Vector3(middle.x, height * 0.5, middle.y) + around * Vector3(0, 0, radius * 0.95)), Vector3(radius * 0.7, height, 0.05)])
		return found
	for s: float in [-1.0, 1.0]:
		found.append([_at(middle.x, height * 0.5, middle.y + s * (well.size.y * 0.5 + WALL * 0.5)), Vector3(well.size.x + WALL * 2.0, height, WALL)])
		found.append([_at(middle.x + s * (well.size.x * 0.5 + WALL * 0.5), height * 0.5, middle.y), Vector3(WALL, height, well.size.y)])
	return found


static func _open_lid(size: Vector3) -> Transform3D:
	# Leaning back a little on its hinges.
	var lean := Basis(Vector3.RIGHT, -1.7)
	return Transform3D(lean, Vector3(0, size.y + 0.01, -size.z * 0.5 - 0.02) + lean * Vector3(0, 0, size.z * 0.5))


## One more thing on the heap in a well.
func _lay(thing: Cargo, index: int, well: Rect2) -> Transform3D:
	var long: Vector2 = thing.look().get("model", Vector2(0.18, 0.14))
	# Fish lie along the longer side.
	var is_along := well.size.x >= well.size.y
	var room := well.size if is_along else Vector2(well.size.y, well.size.x)
	var layer_size := maxi(floori(room.x / 0.34), 1) * maxi(floori(room.y / 0.12), 1)
	var free := (room - Vector2(long.x, long.y)).max(Vector2.ZERO)
	var at := Vector2(fmod(0.5 + index * 0.7549, 1.0) - 0.5, fmod(0.5 + index * 0.5698, 1.0) - 0.5) * free
	var turn := (fmod(index * 0.618, 1.0) - 0.5) * 0.5 * clampf(free.y / 0.15, 0.2, 1.0) + (PI if index % 3 == 1 else 0.0)
	if not is_along:
		at = Vector2(at.y, at.x)
	var level := minf(float(index) / layer_size * 0.055, size.y * 0.62)
	return Transform3D(Basis(Vector3.UP, turn + (PI / 2 if is_along else 0.0)), Vector3(well.get_center().x + at.x, size.y * _false_bottom() + 0.04 + level, well.get_center().y + at.y))


func _container(is_closed: bool) -> Mesh:
	var made := BoatBuilder.new(7)
	made.shade_variation = 0.05
	var wood := BoatBuilder.PALE_WOOD * 0.85
	match kind:
		Kind.CRATES:
			for side: float in [-1.0, 1.0]:
				_slats(made, side * size.x * 0.25, Vector3(size.x * 0.5 - 0.06, size.y, size.z), wood)
		Kind.BOX:
			_walls(made, BoatBuilder.WOOD, 2)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					made.box(_at(x * size.x * 0.5, size.y * 0.52, z * size.z * 0.5), Vector3(0.06, size.y * 1.08, 0.06), BoatBuilder.DARK_WOOD)
				# Handles of rope.
				var out := x * (size.x * 0.5 + 0.02)
				made.beam(Vector3(out, size.y * 0.75, -0.1), Vector3(out + x * 0.03, size.y * 0.55, 0), 0.014, BoatBuilder.ROPE)
				made.beam(Vector3(out + x * 0.03, size.y * 0.55, 0), Vector3(out, size.y * 0.75, 0.1), 0.014, BoatBuilder.ROPE)
		Kind.TUBS:
			for i in 3:
				_tub(made, size.x * ((i + 0.5) / 3.0 - 0.5), minf(size.x / 6.0, size.z * 0.5) - 0.01, size.y)
		Kind.BIN:
			var paint := color.darkened(0.25)
			_walls(made, paint, 1)
			for z: float in [-1.0, 1.0]:
				made.box(_at(0, size.y, z * size.z * 0.5), Vector3(size.x + 0.05, 0.035, 0.05), paint * 1.2)
				for x: float in [-0.3, 0.0, 0.3]:
					made.box(_at(x * size.x, size.y * 0.45, z * (size.z * 0.5 + 0.012)), Vector3(0.035, size.y * 0.8, 0.02), paint * 0.8)
			for x: float in [-1.0, 1.0]:
				made.box(_at(x * size.x * 0.5, size.y, 0), Vector3(0.05, 0.035, size.z), paint * 1.2)
		Kind.CHEST:
			_walls(made, BoatBuilder.WOOD * 0.85, 3)
			_chest_iron(made, size)
		Kind.HATCH:
			_walls(made, BoatBuilder.WOOD * 0.8, 2)
			for s: float in [-1.0, 1.0]:
				made.box(_at(0, size.y - 0.01, s * (size.z * 0.5 + 0.015)), Vector3(size.x + 0.1, 0.04, 0.05), BoatBuilder.DARK_WOOD * 1.2)
				made.box(_at(s * (size.x * 0.5 + 0.015), size.y - 0.01, 0), Vector3(0.05, 0.04, size.z), BoatBuilder.DARK_WOOD * 1.2)
	if is_closed and kind != Kind.HATCH:
		_lid(made, Transform3D(Basis.IDENTITY, Vector3(0, size.y + 0.02, 0)), size, kind == Kind.CHEST)
	elif kind == Kind.CHEST:
		_lid(made, _open_lid(size), size, true)
	return made.build()


## One of the two leaves of a hatch. Its hinge is at the origin, and it reaches to +Z.
func leaf() -> Mesh:
	var made := BoatBuilder.new(9)
	made.shade_variation = 0.05
	var deep := size.z * 0.5
	for i in 4:
		made.box(_at(size.x * (i - 1.5) / 4.0, 0, deep * 0.5), Vector3(size.x / 4.0 - 0.008, LEAF, deep - 0.008), BoatBuilder.PALE_WOOD * (0.78 if i % 2 else 0.86))
	for along: float in [0.2, 0.75]:
		made.box(_at(0, 0, deep * along), Vector3(size.x - 0.03, LEAF + 0.01, 0.04), BoatBuilder.IRON)
	made.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, LEAF * 0.5 + 0.008, deep * 0.87)), 0.035, 0.008, [BoatBuilder.IRON * 1.4], 8)
	return made.build()


## Where the leaf at the bow (-1) or the stern (1) is: "open" goes from 0 to 1, when it lies flat on the deck.
func leaf_place(side: float, open: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, -PI * open)
	return Transform3D(Basis(Vector3.UP, PI) * turn if side > 0.0 else turn, Vector3(0, size.y + 0.008, side * size.z * 0.5))


## Whether a point, as seen from the hull, is on the leaves or in the hold under them.
func is_at_hatch(point: Vector3, is_open: bool) -> bool:
	var spot := stand().affine_inverse() * point
	var reach := size.z * (1.0 if is_open else 0.5) + 0.03
	return absf(spot.x) < size.x * 0.5 + 0.03 and absf(spot.z) < reach and spot.y < size.y + 0.1 and spot.y > (0.0 if is_open else size.y - 0.06)


## Boards all around and a bottom at the height of the things in it.
func _walls(made: LowPoly, paint: Color, boards: int) -> void:
	made.box(_at(0, size.y * _false_bottom() * 0.5, 0), Vector3(size.x - WALL, size.y * _false_bottom(), size.z - WALL), BoatBuilder.DARK_WOOD * 0.6)
	var high := size.y / boards
	for i in boards:
		var shade := paint * (1.0 if i % 2 else 0.9)
		for s: float in [-1.0, 1.0]:
			made.box(_at(0, high * (i + 0.5), s * (size.z - WALL) * 0.5), Vector3(size.x, high - 0.008, WALL), shade)
			made.box(_at(s * (size.x - WALL) * 0.5, high * (i + 0.5), 0), Vector3(WALL, high - 0.008, size.z - WALL * 2.0), shade * 0.94)
	if wells.size() > 1:
		made.box(_at(0, size.y * 0.48, 0), Vector3(WALL, size.y * 0.96, size.z - WALL * 2.0), paint * 0.9)


static func _slats(made: LowPoly, x: float, size: Vector3, color: Color) -> void:
	made.box(_at(x, size.y * FALSE_BOTTOM * 0.5, 0), Vector3(size.x - 0.03, size.y * FALSE_BOTTOM, size.z - 0.03), BoatBuilder.DARK_WOOD * 0.6)
	for level: float in [0.24, 0.78]:
		for s: float in [-1.0, 1.0]:
			made.box(_at(x, size.y * level, s * size.z * 0.5), Vector3(size.x + 0.02, size.y * 0.4, 0.02), color)
			made.box(_at(x + s * size.x * 0.5, size.y * level, 0), Vector3(0.02, size.y * 0.4, size.z), color * 0.92)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			made.box(_at(x + s * (size.x * 0.5 - 0.02), size.y * 0.5, z * (size.z * 0.5 - 0.02)), Vector3(0.04, size.y, 0.04), BoatBuilder.DARK_WOOD * 1.2)


## Half a barrel: staves with two hoops.
static func _tub(made: LowPoly, x: float, radius: float, height: float) -> void:
	made.column(_at(x, 0, 0), radius * 0.86, radius * 0.92, height * FALSE_BOTTOM, 10, BoatBuilder.DARK_WOOD * 0.6)
	for i in 10:
		var around := Basis(Vector3.UP, TAU * i / 10.0)
		var lean := around * Basis(Vector3.RIGHT, 0.07)
		var color := BoatBuilder.WOOD * (1.0 if i % 2 else 0.88)
		made.box(Transform3D(lean, Vector3(x, height * 0.5, 0) + around * Vector3(0, 0, radius * 0.93)), Vector3(radius * 0.63, height, 0.025), color)
		for level: float in [0.24, 0.76]:
			made.box(Transform3D(lean, Vector3(x, height * level, 0) + around * Vector3(0, 0, radius * (0.93 + (level - 0.5) * 0.07) + 0.012)), Vector3(radius * 0.66, 0.03, 0.02), BoatBuilder.IRON)


static func _chest_iron(made: LowPoly, size: Vector3) -> void:
	for x: float in [-0.36, 0.36]:
		for s: float in [-1.0, 1.0]:
			made.box(_at(x * size.x, size.y * 0.5, s * (size.z * 0.5 + 0.006)), Vector3(0.05, size.y, 0.02), BoatBuilder.IRON)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			made.box(_at(x * size.x * 0.5, size.y * 0.1, z * size.z * 0.5), Vector3(0.07, size.y * 0.2, 0.07), BoatBuilder.IRON)
	made.box(_at(0, size.y * 0.82, size.z * 0.5 + 0.012), Vector3(0.09, 0.1, 0.025), BoatBuilder.BRASS * 0.75)


static func _lid(made: LowPoly, at: Transform3D, size: Vector3, has_iron: bool) -> void:
	for i in 3:
		made.box(at * _at(0, 0.0, size.z * (i - 1) / 3.0), Vector3(size.x + 0.04, 0.035, size.z / 3.0 - 0.006), BoatBuilder.WOOD * (0.95 if i % 2 else 0.84))
	for x: float in [-0.36, 0.36]:
		made.box(at * _at(x * size.x, 0.0, 0), Vector3(0.05, 0.05, size.z + 0.02), BoatBuilder.IRON if has_iron else BoatBuilder.DARK_WOOD)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
