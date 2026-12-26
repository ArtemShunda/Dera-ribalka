class_name Rooms
extends RefCounted
## The room behind the door of a house, furnished for whoever lives there. It is a little larger
## than the house looks from outside. The door is in the middle of the wall towards +Z, and windows
## are where they are outside. The hearth is always on the right, where the chimney is.

const Act := Resident.Act
const Stop := Resident.Stop
const GROWN := 1.25
const DOOR := Vector2(1.1, 2.1)
const WINDOW := Vector2(0.8, 0.95)
const WINDOW_HEIGHT := 1.5

var home: Home
## Inner size of the room.
var size := Vector3.ZERO
## What blocks the player, and what does not: things that hang, or lie on tables.
var solid := LowPoly.new(300)
var soft := LowPoly.new(301)
## Where people do things, and the way there. Everything is on the floor.
var stops: Array[Stop] = []
var streets: Array[PackedVector3Array] = []
## Each bed as the transform of somebody who sleeps in it, that of its quilt, its cloth and its size.
var beds: Array[Dictionary] = []
## The middle of the lamp that people light when they are at home, and of the fire.
var lamp := Vector3.ZERO
var fire: Variant = null
## Candles and the like that always burn: x, y, z and reach.
var candles: Array[Vector4] = []
## The pot of soup in the meeting house, that everybody may eat from, or null.
var soup: Variant = null
## Windows as transforms that look into the room along +Z.
var windows: Array[Transform3D] = []

var _w := 0.0
var _d := 0.0
var _wood := Houses.PALE_WOOD * 0.62


func _init(of: Home) -> void:
	home = of
	size = Vector3(home.plan.size.x * GROWN, home.plan.size.y + 0.15, home.plan.size.z * GROWN)
	_w = size.x * 0.5
	_d = size.z * 0.5
	lamp = Vector3(0, size.y - 0.6, 0.35)
	streets.append(PackedVector3Array([door_place(), Vector3(0, 0, _d - 0.6), Vector3(0, 0, 0.8), Vector3(0, 0, -_d * 0.38)]))
	match home.kind:
		"old miner": _miner()
		"widow": _widow()
		"washerwoman": _washerwoman()
		"deckhand": _deckhand()
		"pedlar": _pedlar()
		"angler": _angler()
		"children": _children()
		"night watchman": _watchman()
		"baker": _baker()
		"net mender": _net_mender()
		"herb woman": _herb_woman()
		"bell ringer": _bell_ringer()
		"old fisherman": _fisherman()
		"boat builder": _builder()
		"player": _player()
		_: _hall()
	_hang_lamp()


## Just outside the door, where people come from and go to.
func door_place() -> Vector3:
	return Vector3(0, 0, _d + 0.75)


# --- The room itself ---


func _shell(wall: Color, planks: Color, ceiling := Color(0.36, 0.28, 0.21)) -> void:
	var plan := home.plan
	var count := int(size.x / 0.34)
	for i in count:
		var x := -_w + (i + 0.5) * size.x / count
		solid.box(_at(x, -0.05, 0), Vector3(size.x / count - 0.014, 0.1, size.z + 0.2), planks * [0.92, 1.04, 0.97, 1.08, 0.9][i * 3 % 5])
	solid.box(_at(0, -0.17, 0.3), Vector3(size.x + 0.6, 0.12, size.z + 1.8), Houses.TIMBER * 0.6)
	for i in 9:
		solid.box(_at(0, size.y + 0.03, -_d + (i + 0.5) * size.z / 9.0), Vector3(size.x, 0.05, size.z / 9.0 - 0.014), ceiling * (1.06 if i % 2 else 0.94))
	# Nothing shines in through the gaps between boards.
	solid.box(_at(0, size.y + 0.16, 0), Vector3(size.x + 0.8, 0.16, size.z + 0.8), Houses.TIMBER)
	for i in 4:
		soft.box(_at(0, size.y - 0.07, lerpf(-_d + 0.5, _d - 0.5, i / 3.0)), Vector3(size.x, 0.17, 0.17), Houses.TIMBER)
	var outer := plan.size
	for side in 4:
		var turn := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
		var half := _w if side % 2 == 0 else _d
		var out := _d if side % 2 == 0 else _w
		var holes: Array[Rect2] = []
		var middles: Array[float] = []
		match side:
			0:
				middles = [-_w * 0.63, _w * 0.63]
			2:
				middles = [0.0]
			_:
				if plan.right_windows if side == 1 else plan.left_windows:
					middles = [-_d * 0.45, _d * 0.45]
		if side == 0:
			holes.append(Rect2(-DOOR.x * 0.5, 0, DOOR.x, DOOR.y))
		for x in middles:
			holes.append(Rect2(x - WINDOW.x * 0.5, WINDOW_HEIGHT - WINDOW.y * 0.5, WINDOW.x, WINDOW.y))
		Houses._open_wall(solid, turn * _at(0, 0, out + 0.05), half + 0.1, size.y + 0.05, 0.1, wall, holes)
		Houses._open_wall(solid, turn * _at(0, -0.1, out + 0.17), half + 0.3, size.y + 0.25, 0.13, Houses.TIMBER, _raised(holes, 0.1))
		solid.box(turn * _at(half - 0.03, size.y * 0.5, out - 0.03), Vector3(0.16, size.y, 0.16), Houses.TIMBER * 1.15)
		if side != 0:
			solid.box(turn * _at(0, 0.07, out - 0.015), Vector3(half * 2.0, 0.14, 0.03), Houses.TIMBER * 1.1)
		for x in middles:
			var place := turn * _at(x, WINDOW_HEIGHT, out + 0.08)
			Houses._open_window(solid, place, WINDOW, Houses.TIMBER * 1.35)
			windows.append(place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
			# Those that are boarded up outside are so in here as well, and the light falls through the gaps.
			var there := turn * Vector3(x / GROWN, 1.75, out / GROWN)
			if Houses.window_luck(there, outer.z, plan.is_worn) == 0:
				for i in 4:
					solid.box(place * Transform3D(Basis(Vector3.BACK, [0.05, -0.08, 0.03, -0.04][i]), Vector3(0, -0.36 + i * 0.24, 0.14)), Vector3(1.0, 0.18, 0.03), Houses.PALE_WOOD * (0.5 + 0.06 * (i % 3)))
	# The frame of the door, and a doorstep outside.
	for x: float in [-1.0, 1.0]:
		solid.box(_at(x * (DOOR.x * 0.5 + 0.05), DOOR.y * 0.5, _d + 0.06), Vector3(0.13, DOOR.y, 0.36), Houses.TIMBER * 1.35)
	solid.box(_at(0, DOOR.y + 0.06, _d + 0.06), Vector3(DOOR.x + 0.24, 0.14, 0.38), Houses.TIMBER * 1.35)
	solid.box(_at(0, -0.12, _d + 0.8), Vector3(1.9, 0.2, 1.3), IslandProps.STONE * 0.8)


static func _raised(holes: Array[Rect2], by: float) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for hole in holes:
		# The door's opening goes down to the floor.
		found.append(Rect2(hole.position + Vector2(0, by if hole.position.y > 0.0 else 0.0), hole.size + Vector2(0, 0.0 if hole.position.y > 0.0 else by)))
	return found


## The door itself, hinged at its left edge.
func door_leaf() -> ArrayMesh:
	var made := LowPoly.new(302)
	for i in 4:
		made.box(_at(DOOR.x * (i + 0.5) / 4.0, DOOR.y * 0.5, 0), Vector3(DOOR.x / 4.0 - 0.008, DOOR.y - 0.02, 0.07), home.plan.paint * (0.95 if i % 2 else 0.82))
	for y: float in [0.35, 1.65]:
		made.box(_at(DOOR.x * 0.5, y, -0.05), Vector3(DOOR.x - 0.08, 0.13, 0.04), home.plan.paint * 0.7)
	made.box(_at(DOOR.x - 0.12, 1.0, -0.06), Vector3(0.05, 0.16, 0.06), Houses.IRON)
	return made.build()


## Where the door's hinge is.
func hinge() -> Vector3:
	return Vector3(-DOOR.x * 0.5, 0.01, _d + 0.08)


# --- Where things go. On a wall, +Z points into the room. ---


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func _back(x: float) -> Transform3D:
	return _at(x, 0, -_d)


func _front(x: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, _d))


func _left(z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-_w, 0, z))


func _right(z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(_w, 0, z))


## Something to do at a place, looking at a point. "by" are corners on the way there.
func _do(act: Act, x: float, z: float, view: Vector2, by: Array[Vector2] = []) -> Stop:
	var stop := Stop.new(Vector3(x, 0, z), atan2(x - view.x, z - view.y), act)
	stops.append(stop)
	var way := PackedVector3Array()
	for corner in by:
		way.append(Vector3(corner.x, 0, corner.y))
	way.append(stop.place)
	streets.append(way)
	return stop


## A chair with somebody's place on it.
func _seat(act: Act, x: float, z: float, view: Vector2, cloth := Color.TRANSPARENT, is_soft := false, by: Array[Vector2] = []) -> void:
	var stop := _do(act, x, z, view, by)
	var at := Transform3D(Basis(Vector3.UP, stop.yaw), stop.place)
	if is_soft:
		Furniture.armchair(solid, at, cloth)
	else:
		Furniture.chair(solid, at, _wood, cloth)


## The fire, with somebody's place in front of it to warm their hands or to cook.
func _hearth(z := 0.0, has_pot := true) -> void:
	Furniture.hearth(solid, _right(z), size.y)
	fire = _right(z) * Transform3D(Basis.IDENTITY, Furniture.FIRE)
	if has_pot:
		Furniture.pot(soft, _right(z))
	_do(Act.COOK if has_pot else Act.WARM, _w - 1.12, z, Vector2(_w, z))
	for tool in 2:
		soft.base = _right(z)
		soft.beam(Vector3(0.82 + tool * 0.08, 0.02, 0.2), Vector3(0.8 + tool * 0.1, 0.85, 0.05), 0.012, Houses.IRON, -1.0, 4)
	soft.base = Transform3D.IDENTITY


## A bed with its head against a wall, and the place beside it where its owner gets up:
## "aside" is 1 for the right side of the bed, seen from its head.
func _bed(at: Transform3D, aside: float, cloth: Color, wood := Houses.TIMBER * 1.5, scale := 1.0) -> void:
	Furniture.bed(solid, at, wood, scale)
	var beside := at * Vector3(aside * 0.92, 0, 1.25 * scale)
	var middle := at * Vector3(0, 0, 1.25 * scale)
	var stop := Stop.new(beside, atan2(middle.x - beside.x, middle.z - beside.z), Act.SLEEP)
	# On the back: up is towards the head of the bed, and the face looks up.
	var lying := at.basis * Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))
	beds.append({ stop = stop, lie = Transform3D(lying, at * Vector3(0, Furniture.MATTRESS + 0.14, 0.36 * scale)), quilt = at, cloth = cloth, size = scale })
	streets.append(PackedVector3Array([beside]))


func _hang_lamp() -> void:
	soft.base = Transform3D.IDENTITY
	soft.beam(Vector3(lamp.x, size.y, lamp.z), lamp + Vector3(0, 0.16, 0), 0.012, Houses.IRON, -1.0, 4)
	soft.column(Transform3D(Basis.IDENTITY, lamp + Vector3(0, 0.07, 0)), 0.2, 0.05, 0.11, 8, Houses.IRON)


func _candle(spot: Vector3, reach := 2.6) -> void:
	Furniture.candle(soft, Transform3D(Basis.IDENTITY, spot))
	candles.append(Vector4(spot.x, spot.y + 0.2, spot.z, reach))


## The table by the window next to the door, with one place at it.
func _table_by_window(act := Act.SIT, cloth := Color.TRANSPARENT) -> Vector3:
	var z := _d * 0.42
	Furniture.table(solid, _left(z), Vector2(1.2, 0.72), _wood)
	_seat(act, -_w + 1.12, z, Vector2(-_w, z), cloth)
	lamp = Vector3(-_w + 0.75, size.y - 0.75, z)
	return Vector3(-_w + 0.36, 0.76, z)


# --- Everybody's own ---


## Low and dark, with stones from the mine and the tools he cannot part with.
func _miner() -> void:
	_shell(Color(0.4, 0.35, 0.29), Color(0.37, 0.28, 0.2))
	_hearth()
	var table := _table_by_window()
	Furniture.meal(soft, _at(table.x, table.y, table.z - 0.2))
	Furniture.lantern(soft, _at(table.x, table.y, table.z + 0.4), false)
	_bed(_back(-_w + 0.56), 1.0, Color(0.4, 0.33, 0.27))
	_seat(Act.SIT, _w - 1.35, 0.98, Vector2(_w - 0.3, 0.1), Furniture.CLOTHS[0], true)
	Furniture.shelf(solid, _back(_w - 1.1), 1.35, 1.4, "stones", 0.95)
	Furniture.shelf(solid, _back(_w - 1.1), 1.8, 1.4, "stones", 0.6)
	Furniture.chest(solid, _back(_w - 1.1), Houses.TIMBER * 1.4)
	_do(Act.STAND, _w - 1.1, -_d + 1.05, Vector2(_w - 1.1, -_d))
	Furniture.pickaxe(soft, _left(-0.1), 1.65)
	Furniture.sheet(soft, _left(-_d * 0.45 - 0.85), 1.55, Vector2(0.5, 0.4), "map")
	Furniture.crate(solid, _w - 0.42, _d - 0.42, 0.1)
	Furniture.basket(solid, _w - 1.15, _d - 0.38, Color(0.17, 0.17, 0.18), 0.9)
	Furniture.hooks(soft, _front(-0.98), [Color(0.3, 0.27, 0.24)])


## Everything is clean and in its place, and two chairs stand at the table. A lamp burns in the window.
func _widow() -> void:
	_shell(Color(0.55, 0.52, 0.45), Color(0.48, 0.38, 0.28), Color(0.42, 0.35, 0.28))
	_hearth()
	var table := _table_by_window(Act.SIT, Furniture.CLOTHS[1])
	soft.box(_at(table.x, table.y + 0.005, table.z), Vector3(0.6, 0.012, 0.8), Furniture.LINEN * 1.1)
	Furniture.meal(soft, _at(table.x, table.y, table.z))
	# His chair is still there.
	Furniture.chair(solid, _at(-_w + 0.4, 0, table.z + 0.98), _wood, Furniture.CLOTHS[1])
	_bed(_back(-_w + 0.56), 1.0, Color(0.33, 0.38, 0.45))
	Furniture.rug(solid, 0.0, 0.0, Vector2(1.5, 1.9), Color(0.38, 0.3, 0.33))
	Furniture.cupboard(solid, _back(_w - 0.75), Vector3(1.1, 1.05, 0.42), Color(0.36, 0.42, 0.42))
	Furniture.picture(soft, _back(_w - 0.75), 1.68, Vector2(0.44, 0.54), "face")
	_candle(Vector3(_w - 1.08, 1.12, -_d + 0.25), 1.9)
	Furniture.model_boat(soft, _at(_w - 0.65, 1.12, -_d + 0.24), Furniture.CLOTHS[1])
	_do(Act.STAND, _w - 0.95, -_d + 1.0, Vector2(_w - 0.8, -_d))
	Furniture.curtains(soft, _left(-_d * 0.45), WINDOW_HEIGHT, Furniture.LINEN * 0.9)
	Furniture.curtains(soft, _left(_d * 0.45), WINDOW_HEIGHT, Furniture.LINEN * 0.9)
	# Her husband's lamp.
	var sill := Vector3(-_w * 0.63, WINDOW_HEIGHT - WINDOW.y * 0.5 + 0.06, _d + 0.02)
	Furniture.lantern(soft, _at(sill.x, sill.y, sill.z), true)
	candles.append(Vector4(sill.x, sill.y + 0.12, sill.z - 0.15, 3.0))
	_seat(Act.MEND, _w - 1.3, 1.1, Vector2(_w - 0.2, 0.1), Furniture.CLOTHS[4], true)
	_do(Act.SWEEP, 0.55, -0.55, Vector2(0.1, -1.6))
	Furniture.hooks(soft, _front(0.98), [Color(0.2, 0.23, 0.28)])


## Lines full of washing under the ceiling, and a tub in the middle of it.
func _washerwoman() -> void:
	_shell(Color(0.46, 0.45, 0.39), Color(0.42, 0.35, 0.28))
	_hearth(0.0, false)
	Furniture.washtub(solid, _w - 1.0, -_d + 0.75)
	_do(Act.WORK, _w - 1.0, -_d + 1.55, Vector2(_w - 1.0, -_d))
	Furniture.laundry(soft, Vector3(-_w, 2.32, -0.35), Vector3(_w - 0.3, 2.32, -0.75), 7)
	Furniture.laundry(soft, Vector3(-_w, 2.32, 0.55), Vector3(-0.7, 2.32, _d), 3)
	Furniture.table(solid, _left(_d * 0.42), Vector2(1.5, 0.72), _wood)
	for i in 4:
		soft.box(_at(-_w + 0.36, 0.8 + i * 0.07, _d * 0.42 + 0.4), Vector3(0.42 - 0.02 * i, 0.06, 0.46), WashingLine.CLOTH[i])
	# A flat iron.
	soft.box(_at(-_w + 0.4, 0.8, _d * 0.42 - 0.2), Vector3(0.12, 0.08, 0.22), Houses.IRON, 0.8)
	_do(Act.WORK, -_w + 1.1, _d * 0.42, Vector2(-_w, _d * 0.42))
	_bed(_back(-_w + 0.56), 1.0, Color(0.36, 0.45, 0.33))
	Furniture.basket(solid, _w - 0.45, _d - 0.45, WashingLine.CLOTH[0], 1.15)
	Furniture.basket(solid, _w - 1.15, _d - 0.42, WashingLine.CLOTH[2])
	Furniture.shelf(solid, _right(-_d * 0.6), 1.5, 1.1, "pots")
	_seat(Act.SIT, _w - 1.3, 1.0, Vector2(_w - 0.2, 0.1), Furniture.CLOTHS[3])


## Lives as if he were still aboard: ropes, a sea chest, and a place for the dog.
func _deckhand() -> void:
	_shell(Color(0.33, 0.39, 0.4), Color(0.4, 0.32, 0.24))
	_hearth()
	var table := _table_by_window()
	Furniture.sheet(soft, _at(table.x, table.y, table.z) * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), 0.0, Vector2(0.5, 0.6), "map")
	_bed(_left(-_d + 0.58), -1.0, Color(0.28, 0.34, 0.42), Color(0.3, 0.38, 0.4))
	Furniture.shelf(soft, _back(-_w + 1.0), 2.0, 1.2, "tins", 0.6)
	Furniture.chest(solid, _back(_w - 0.8), Color(0.28, 0.33, 0.35), Vector3(1.05, 0.45, 0.52))
	_do(Act.STAND, _w - 0.8, -_d + 1.15, Vector2(_w - 0.8, -_d))
	Furniture.ropes(soft, _back(_w - 0.95), 1.85, 3)
	Furniture.hanging(soft, Vector3(-0.9, size.y - 0.22, -_d + 0.75), Vector3(_w - 0.2, size.y - 0.22, -_d + 0.75), 5, "fish")
	# The dog's bed, which is not his.
	solid.base = _at(_w - 0.55, 0, 1.35)
	solid.column(_at(0, 0, 0), 0.42, 0.45, 0.1, 9, Houses.ROPE * 0.6)
	solid.column(_at(0, 0.06, 0), 0.34, 0.32, 0.06, 9, Furniture.CLOTHS[0] * 0.9)
	solid.base = Transform3D.IDENTITY
	soft.column(_at(_w - 1.2, 0, 1.6), 0.09, 0.12, 0.07, 8, Houses.CLAY)
	Furniture.barrel(solid, _w - 0.4, _d - 0.4)
	Furniture.net(soft, _left(-0.2), Vector2(0.5, 1.2), 1.7)
	Furniture.hooks(soft, _front(-0.98), [Color(0.55, 0.42, 0.18)])


## One can hardly move for things that nobody wanted to buy.
func _pedlar() -> void:
	_shell(Color(0.48, 0.38, 0.29), Color(0.4, 0.29, 0.2))
	_hearth()
	var z := _d * 0.42
	Furniture.table(solid, _left(z), Vector2(1.5, 0.75), _wood, 0.8)
	soft.box(_at(-_w + 0.35, 0.85, z - 0.45), Vector3(0.24, 0.08, 0.2), Houses.IRON)
	soft.column(_at(-_w + 0.35, 0.88, z - 0.45), 0.02, 0.02, 0.28, 5, Furniture.BRASS)
	for side: float in [-1.0, 1.0]:
		soft.column(_at(-_w + 0.35, 1.0, z - 0.45 + side * 0.18), 0.04, 0.1, 0.04, 7, Furniture.BRASS)
	soft.beam(Vector3(-_w + 0.35, 1.15, z - 0.63), Vector3(-_w + 0.35, 1.15, z - 0.27), 0.012, Furniture.BRASS, -1.0, 4)
	soft.box(_at(-_w + 0.4, 0.83, z + 0.25), Vector3(0.3, 0.05, 0.24), Furniture.CLOTHS[0])
	_do(Act.WORK, -_w + 1.15, z, Vector2(-_w, z))
	lamp = Vector3(-_w + 0.75, size.y - 0.7, z)
	_bed(_back(-_w + 0.56), 1.0, Color(0.5, 0.25, 0.2))
	for row in 4:
		Furniture.shelf(solid, _back(_w - 0.95), 0.5 + row * 0.46, 1.7, ["pots", "tins", "books", "jars"][row], 0.9)
	_do(Act.STAND, _w - 1.0, -_d + 1.0, Vector2(_w - 1.0, -_d))
	for i in 5:
		Furniture.crate(solid, _w - 0.38 - 0.62 * (i % 2), _d - 0.4, 0.08 * (i - 2), 0.55, 0.55 * (i / 2))
	Furniture.barrel(solid, _w - 0.42, 1.25)
	Furniture.basket(solid, -0.95, _d - 0.36, Color(0.5, 0.3, 0.2), 0.85)
	Furniture.rug(solid, 0.0, 0.1, Vector2(1.6, 2.2), Color(0.5, 0.26, 0.2))
	Furniture.clock(soft, _left(-0.1), 1.75)
	_seat(Act.SIT, _w - 1.4, 0.95, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[2], true)


## Rods, a bench for her flies, and the ones that did not get away on the wall.
func _angler() -> void:
	_shell(Color(0.42, 0.47, 0.4), Color(0.45, 0.36, 0.26))
	_hearth()
	Furniture.workbench(solid, _back(_w - 1.15), 1.7)
	soft.box(_at(_w - 1.3, 0.94, -_d + 0.3), Vector3(0.4, 0.05, 0.26), Houses.TIMBER)
	for i in 6:
		soft.boulder(_at(_w - 1.44 + 0.06 * i, 0.98, -_d + 0.24 + 0.09 * (i % 2)), Vector3.ONE * 0.022, [Houses.CLAY, Furniture.BRASS, Houses.PAINTS[0]][i % 3], 0.2)
	_do(Act.WORK, _w - 1.15, -_d + 1.12, Vector2(_w - 1.15, -_d))
	Furniture.trophy(soft, _back(_w - 1.1), 1.95, 0.85, Color(0.45, 0.46, 0.3))
	Furniture.trophy(soft, _left(-0.05), 1.7, 0.5, Color(0.5, 0.36, 0.25))
	Furniture.rods(solid, _front(_w - 0.5), 4)
	var table := _table_by_window(Act.MEND)
	Furniture.meal(soft, _at(table.x, table.y, table.z - 0.3))
	Furniture.shelf(soft, _left(_d * 0.42 + 0.98), 1.55, 0.7, "jars")
	_bed(_back(-_w + 0.56), 1.0, Color(0.27, 0.42, 0.42))
	Furniture.rug(solid, 0.0, 0.0, Vector2(1.4, 1.7), Color(0.28, 0.4, 0.38))
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[1], true)
	Furniture.hooks(soft, _front(-0.98), [Color(0.5, 0.45, 0.32)])


## Two small beds, and everything the tide and the neighbours have brought to play with.
func _children() -> void:
	_shell(Color(0.5, 0.46, 0.36), Color(0.44, 0.34, 0.25))
	_hearth()
	_bed(_back(-_w + 0.5), 1.0, Color(0.55, 0.32, 0.2), Houses.PALE_WOOD * 0.7, 0.74)
	_bed(_back(_w - 0.5), -1.0, Color(0.24, 0.4, 0.42), Houses.PALE_WOOD * 0.7, 0.74)
	# Low enough for them.
	var z := _d * 0.4
	Furniture.table(solid, _left(z), Vector2(1.1, 0.7), _wood, 0.6)
	Furniture.meal(soft, _at(-_w + 0.35, 0.6, z))
	lamp = Vector3(-_w + 0.9, size.y - 0.65, z)
	Furniture.stool(solid, _at(-_w + 1.05, 0, z + 0.55), _wood)
	Furniture.rug(solid, 0.1, 0.2, Vector2(1.7, 1.7), Color(0.52, 0.36, 0.2))
	_do(Act.STAND, -_w + 1.15, z - 0.15, Vector2(-_w, z))
	_do(Act.STAND, _w - 1.2, _d - 0.95, Vector2(_w - 0.5, _d))
	_do(Act.STAND, 0.2, -_d + 0.8, Vector2(0, -_d))
	for i in 4:
		Furniture.sheet(soft, _left(-0.45 + i * 0.32), 1.35 + 0.17 * (i % 2), Vector2(0.24, 0.2), ["boat", "map", "boat", ""][i])
	Furniture.picture(soft, _left(-0.05), 1.9, Vector2(0.4, 0.32), "sun")
	Furniture.model_boat(soft, _at(_w - 0.42, 0.56, _d - 0.42), Color(0.5, 0.2, 0.16))
	Furniture.crate(solid, _w - 0.42, _d - 0.42, 0.0)
	Furniture.model_boat(soft, Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.55, 0.02, 0.75)), Color(0.24, 0.36, 0.42), false)
	# Blocks, and a ball.
	for i in 5:
		soft.box(Transform3D(Basis(Vector3.UP, i), Vector3(-0.35 + 0.13 * (i % 3), 0.07 + 0.1 * (i / 3), 0.62)), Vector3.ONE * 0.095, Furniture.CLOTHS[i])
	soft.boulder(_at(_w - 1.25, 0.12, 1.55), Vector3.ONE * 0.12, Color(0.55, 0.24, 0.18), 0.03)
	# A kite on the wall.
	soft.base = _right(_d * 0.72) * _at(0, 1.65, 0.05)
	soft.box(Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3.ZERO), Vector3(0.42, 0.42, 0.02), Color(0.6, 0.4, 0.17))
	for i in 3:
		soft.box(_at(0.03 * (i % 2), -0.42 - i * 0.14, 0), Vector3(0.12, 0.05, 0.02), Furniture.CLOTHS[i])
	soft.base = Transform3D.IDENTITY


## Curtains drawn against the day, clocks, and a row of lanterns ready for the night.
func _watchman() -> void:
	_shell(Color(0.34, 0.36, 0.4), Color(0.36, 0.29, 0.23))
	_hearth()
	var table := _table_by_window()
	Furniture.lantern(soft, _at(table.x, table.y, table.z + 0.35), false)
	Furniture.meal(soft, _at(table.x, table.y, table.z - 0.25))
	_bed(_back(-_w + 0.56), 1.0, Color(0.26, 0.31, 0.42))
	for window in windows:
		var inside := window.translated_local(Vector3(0, -WINDOW_HEIGHT, 0.08))
		Furniture.curtains(soft, inside, WINDOW_HEIGHT, Color(0.24, 0.26, 0.33), true)
	Furniture.shelf(solid, _back(_w - 1.05), 0.95, 1.6, "lanterns", 1.0)
	Furniture.shelf(solid, _back(_w - 1.05), 1.5, 1.6, "tins", 0.4)
	_do(Act.STAND, _w - 1.05, -_d + 1.0, Vector2(_w - 1.05, -_d))
	Furniture.clock(soft, _left(-0.05), 1.75)
	Furniture.clock(soft, _right(-_d * 0.45 - 0.82), 1.8)
	Furniture.chest(solid, _front(_w - 0.75), Houses.TIMBER * 1.3)
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[1], true)
	Furniture.hooks(soft, _front(-0.98), [Color(0.2, 0.26, 0.36)])


## An oven that is never quite cold, and flour on everything.
func _baker() -> void:
	_shell(Color(0.54, 0.49, 0.4), Color(0.46, 0.39, 0.31))
	_hearth(0.0, false)
	Furniture.oven(solid, _back(_w - 0.95))
	candles.append(Vector4(_w - 0.95, 1.0, -_d + 1.25, 2.4))
	_do(Act.WARM, _w - 1.0, -_d + 1.6, Vector2(_w - 0.95, -_d))
	var z := _d * 0.36
	Furniture.table(solid, _left(z), Vector2(1.7, 0.85), Houses.PALE_WOOD * 0.8, 0.86)
	for i in 4:
		soft.boulder(_at(-_w + 0.4 + 0.12 * (i % 2), 0.92, z - 0.6 + i * 0.36), Vector3(0.14, 0.08, 0.12), Color(0.72, 0.64, 0.48) if i < 2 else Furniture.BREAD, 0.08)
	soft.box(_at(-_w + 0.5, 0.865, z), Vector3(0.5, 0.01, 1.0), Furniture.LINEN * 1.2)
	_do(Act.WORK, -_w + 1.22, z, Vector2(-_w, z))
	lamp = Vector3(-_w + 0.95, size.y - 0.7, z)
	Furniture.shelf(solid, _left(-0.1), 1.35, 0.9, "bread", 1.0)
	Furniture.shelf(solid, _left(-0.1), 1.75, 0.9, "bread", 0.6)
	_bed(_back(-_w + 0.56), 1.0, Color(0.55, 0.45, 0.26))
	# Sacks of flour.
	for i in 3:
		solid.boulder(_at(_w - 0.42 - 0.55 * (i % 2), 0.28 + 0.38 * (i / 2), _d - 0.42), Vector3(0.3, 0.36, 0.26), Furniture.LINEN * (0.8 + 0.07 * i), 0.1)
	Furniture.barrel(solid, _w - 0.4, 1.45)
	Furniture.firewood(solid, _right(-_d * 0.42))
	Furniture.hooks(soft, _front(-0.98), [Furniture.LINEN])


## Half a net hangs from the beams, and the rest is on his knees.
func _net_mender() -> void:
	_shell(Color(0.39, 0.41, 0.36), Color(0.4, 0.33, 0.25))
	_hearth()
	Furniture.net(soft, _back(_w - 1.1), Vector2(0.95, 1.9), 1.75)
	Furniture.net(soft, _left(-0.15), Vector2(0.55, 1.5), 1.7)
	Furniture.bench(solid, _at(_w - 1.1, 0, -_d + 0.75), 1.5, _wood)
	var here := _do(Act.MEND, _w - 1.25, -_d + 0.75, Vector2(_w - 1.25, _d))
	here.seat = 0.47
	# The net he is working on.
	for i in 6:
		soft.beam(Vector3(_w - 0.95 + i * 0.09, 0.5, -_d + 0.7), Vector3(_w - 1.0 + i * 0.12, 0.03, -_d + 1.2 + 0.08 * (i % 3)), 0.012, Houses.ROPE * 0.8, -1.0, 4)
	Furniture.basket(solid, _w - 0.4, -_d + 1.35, Houses.CLAY, 0.8)
	var table := _table_by_window()
	Furniture.meal(soft, _at(table.x, table.y, table.z))
	_bed(_back(-_w + 0.56), 1.0, Color(0.5, 0.36, 0.2))
	Furniture.ropes(soft, _right(_d * 0.62), 1.8, 2)
	Furniture.barrel(solid, _w - 0.4, _d - 0.4)
	Furniture.barrel(solid, _w - 1.1, _d - 0.42)
	_seat(Act.SIT, _w - 1.35, 0.95, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[3])


## Green things are drying everywhere, and it must smell of thyme.
func _herb_woman() -> void:
	_shell(Color(0.41, 0.42, 0.33), Color(0.42, 0.32, 0.23), Color(0.34, 0.27, 0.2))
	_hearth()
	for row in 3:
		var z := lerpf(-_d + 0.9, _d - 0.9, row / 2.0)
		Furniture.hanging(soft, Vector3(-_w + 0.1, size.y - 0.2, z), Vector3(_w - 0.75, size.y - 0.2, z), 9, "herbs")
	lamp.y = size.y - 0.75
	var z := _d * 0.4
	Furniture.table(solid, _left(z), Vector2(1.6, 0.8), _wood, 0.84)
	for i in 5:
		soft.boulder(_at(-_w + 0.25 + 0.17 * (i % 3), 0.89, z - 0.5 + i * 0.2), Vector3(0.1, 0.05, 0.08), Houses.LEAVES * (0.8 + 0.12 * i), 0.25)
	# Mortar and pestle.
	soft.column(_at(-_w + 0.45, 0.84, z + 0.6), 0.06, 0.1, 0.13, 8, IslandProps.STONE)
	soft.beam(Vector3(-_w + 0.45, 0.9, z + 0.6), Vector3(-_w + 0.55, 1.08, z + 0.65), 0.02, IslandProps.STONE * 1.2, -1.0, 5)
	_do(Act.WORK, -_w + 1.18, z, Vector2(-_w, z))
	for row in 3:
		Furniture.shelf(solid, _back(_w - 1.0), 0.95 + row * 0.42, 1.6, "jars", 1.0)
	Furniture.chest(solid, _back(_w - 1.0), Color(0.34, 0.4, 0.28))
	_do(Act.STAND, _w - 1.0, -_d + 1.05, Vector2(_w - 1.0, -_d))
	_bed(_back(-_w + 0.56), 1.0, Color(0.42, 0.28, 0.36))
	Furniture.rug(solid, 0.0, 0.1, Vector2(1.5, 1.8), Color(0.33, 0.38, 0.25))
	Furniture.basket(solid, _w - 0.45, _d - 0.42, Houses.LEAVES * 1.1)
	Furniture.basket(solid, _w - 1.1, _d - 0.4, Color(0.45, 0.4, 0.2), 0.9)
	_seat(Act.SIT, _w - 1.3, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[4], true)


## Books, and the bells he has collected.
func _bell_ringer() -> void:
	_shell(Color(0.45, 0.4, 0.36), Color(0.41, 0.31, 0.23))
	_hearth()
	var table := _table_by_window()
	soft.box(_at(table.x + 0.05, table.y + 0.02, table.z), Vector3(0.3, 0.035, 0.42), Furniture.PAPER)
	_candle(Vector3(table.x - 0.12, table.y, table.z + 0.42))
	_bed(_back(-_w + 0.56), 1.0, Color(0.3, 0.33, 0.42))
	Furniture.shelf(solid, _back(_w - 1.0), 0.55, 1.7, "books", 0.95)
	Furniture.shelf(solid, _back(_w - 1.0), 0.95, 1.7, "books", 0.8)
	# Bells on a beam, from large to small.
	soft.box(_back(_w - 1.0) * _at(0, 2.0, 0.2), Vector3(1.7, 0.08, 0.08), Houses.TIMBER)
	for i in 6:
		var bell := 0.13 - i * 0.014
		soft.column(_back(_w - 1.0) * _at(-0.7 + i * 0.28, 1.93 - bell * 2.0, 0.2), bell, bell * 0.45, bell * 1.7, 8, Furniture.BRASS * (0.8 + 0.06 * i))
		soft.beam(_back(_w - 1.0) * Vector3(-0.7 + i * 0.28, 1.98, 0.2), _back(_w - 1.0) * Vector3(-0.7 + i * 0.28, 1.9 - bell * 0.3, 0.2), 0.012, Houses.IRON, -1.0, 4)
	_do(Act.STAND, _w - 1.0, -_d + 1.0, Vector2(_w - 1.0, -_d))
	Furniture.picture(soft, _left(-0.05), 1.7, Vector2(0.5, 0.42), "house")
	Furniture.rug(solid, 0.0, 0.0, Vector2(1.4, 1.8), Color(0.3, 0.32, 0.42))
	Furniture.chest(solid, _front(_w - 0.75), Houses.TIMBER * 1.4)
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[2], true)
	Furniture.hooks(soft, _front(-0.98), [Color(0.24, 0.28, 0.36)])


## Sixty years at sea, all on the walls.
func _fisherman() -> void:
	_shell(Color(0.35, 0.42, 0.43), Color(0.42, 0.33, 0.24))
	_hearth()
	var table := _table_by_window()
	Furniture.meal(soft, _at(table.x, table.y, table.z))
	_bed(_back(-_w + 0.56), 1.0, Color(0.52, 0.42, 0.2))
	Furniture.trophy(soft, _back(_w - 1.1), 1.9, 1.1, Color(0.36, 0.45, 0.45))
	Furniture.cupboard(solid, _back(_w - 1.1), Vector3(1.4, 0.95, 0.42), Color(0.3, 0.38, 0.38))
	Furniture.model_boat(soft, _at(_w - 1.4, 1.01, -_d + 0.24), Color(0.5, 0.22, 0.16))
	Furniture.model_boat(soft, _at(_w - 0.8, 1.01, -_d + 0.24), Color(0.24, 0.4, 0.42))
	_do(Act.STAND, _w - 1.1, -_d + 1.05, Vector2(_w - 1.1, -_d))
	Furniture.net(soft, _left(-0.1), Vector2(0.5, 1.2), 1.75)
	Furniture.picture(soft, _right(-_d * 0.45 - 0.82), 1.6, Vector2(0.4, 0.34), "ship")
	Furniture.rods(solid, _front(_w - 0.45), 3)
	Furniture.barrel(solid, _w - 1.15, _d - 0.42)
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[1], true)
	Furniture.rug(solid, 0.0, 0.0, Vector2(1.4, 1.6), Color(0.3, 0.38, 0.4))
	Furniture.hooks(soft, _front(-0.98), [Color(0.6, 0.46, 0.17)])


## Plans of boats on every wall, and shavings on the floor.
func _builder() -> void:
	_shell(Color(0.5, 0.41, 0.3), Color(0.47, 0.37, 0.26))
	_hearth()
	Furniture.workbench(solid, _back(_w - 1.15), 1.8)
	Furniture.tools(soft, _back(_w - 1.15), 7)
	Furniture.model_boat(soft, _at(_w - 1.1, 0.92, -_d + 0.32), Houses.PALE_WOOD, false)
	_do(Act.WORK, _w - 1.15, -_d + 1.12, Vector2(_w - 1.15, -_d))
	var table := _table_by_window()
	soft.box(_at(table.x + 0.05, table.y + 0.008, table.z), Vector3(0.5, 0.012, 0.8), Furniture.PAPER)
	Furniture.sheet(soft, _left(-0.1), 1.85, Vector2(0.75, 0.45), "boat")
	Furniture.sheet(soft, _left(-0.05), 1.35, Vector2(0.6, 0.4), "boat")
	Furniture.sheet(soft, _right(-_d * 0.45 - 0.82), 1.6, Vector2(0.5, 0.4), "boat")
	_bed(_back(-_w + 0.56), 1.0, Color(0.27, 0.4, 0.42))
	for i in 9:
		var turn := Vector2.from_angle(i * 2.4) * (0.2 + 0.09 * i)
		soft.box(Transform3D(Basis.from_euler(Vector3(0.2, i, 0.3)), Vector3(_w - 1.5 + turn.x * 0.8, 0.02, -_d + 1.2 + turn.y * 0.5)), Vector3(0.13, 0.012, 0.045), Houses.PALE_WOOD * 1.2)
	# Planks against the wall.
	for i in 4:
		solid.beam(Vector3(_w - 0.25 - i * 0.2, 0, _d - 0.45), Vector3(_w - 0.25 - i * 0.2, 2.1, _d - 0.08), 0.06, Houses.PALE_WOOD * (0.7 + 0.08 * i), -1.0, 4)
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[0])
	Furniture.hooks(soft, _front(-0.98), [Color(0.24, 0.38, 0.42)])


## The player's own: little yet, but a chart, a stove and a bed.
func _player() -> void:
	_shell(Color(0.5, 0.45, 0.35), Color(0.45, 0.35, 0.25))
	_hearth()
	var table := _table_by_window()
	Furniture.meal(soft, _at(table.x, table.y, table.z - 0.3))
	_candle(Vector3(table.x, table.y, table.z + 0.4))
	_bed(_back(-_w + 0.56), 1.0, Color(0.5, 0.38, 0.2))
	Furniture.cupboard(solid, _back(_w - 1.0), Vector3(1.3, 0.95, 0.42), home.plan.paint * 0.9)
	Furniture.sheet(soft, _back(_w - 1.0), 1.65, Vector2(0.95, 0.65), "map")
	Furniture.model_boat(soft, _at(_w - 0.7, 1.01, -_d + 0.22), home.plan.paint)
	Furniture.rods(solid, _front(_w - 0.4), 2)
	Furniture.chest(solid, _front(_w - 1.25), Houses.TIMBER * 1.4, Vector3(0.8, 0.4, 0.45))
	Furniture.rug(solid, 0.0, 0.0, Vector2(1.6, 2.0), Color(0.24, 0.38, 0.4))
	_seat(Act.SIT, _w - 1.35, 1.0, Vector2(_w - 0.2, 0.0), Furniture.CLOTHS[1], true)
	Furniture.shelf(soft, _left(-0.05), 1.6, 0.8, "books", 0.7)
	Furniture.hooks(soft, _front(-0.98), [Color.TRANSPARENT])


## Benches in rows, a table for whoever leads the talk, and the rope of the bell.
func _hall() -> void:
	_shell(Color(0.44, 0.4, 0.33), Color(0.39, 0.31, 0.23))
	for row in 4:
		for side: float in [-1.0, 1.0]:
			Furniture.bench(solid, _at(side * (_w * 0.5 + 0.12), 0, -0.9 + row * 0.95), _w - 1.0, _wood)
	Furniture.table(solid, _at(0, 0, -_d + 0.95), Vector2(2.2, 0.8), _wood)
	for x: float in [-0.65, 0.0, 0.65]:
		Furniture.chair(solid, Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -_d + 0.6)), _wood)
	_candle(Vector3(-0.85, 0.76, -_d + 1.35))
	_candle(Vector3(0.85, 0.76, -_d + 1.35))
	soft.box(_at(0.1, 0.785, -_d + 1.35), Vector3(0.42, 0.04, 0.3), Furniture.PAPER)
	# A pot of soup for whoever is hungry, with bowls beside it.
	soup = Vector3(0.52, 0.76, -_d + 1.08)
	Furniture.soup(soft, Transform3D(Basis.IDENTITY, soup))
	Furniture.picture(soft, _back(-_w * 0.5), 1.9, Vector2(0.8, 0.6), "ship")
	Furniture.sheet(soft, _back(_w * 0.5), 1.8, Vector2(1.0, 0.7), "map")
	Furniture.bell_rope(soft, _w - 0.75, -_d + 0.8, size.y)
	Furniture.cupboard(solid, _back(-_w + 0.75), Vector3(1.1, 1.1, 0.42), home.plan.paint)
	lamp = Vector3(0, size.y - 0.75, 0.2)
