class_name CargoHold
extends RefCounted
## What one boat carries. There is one list for everything: the page in the journal (HoldPage) moves
## things about in it, and the deck (DeckCargo) shows it. Things lie in a crate, or freely in the hold.
## The hold is seen from behind and cut open. Lengths are pixels of the page, x goes to starboard and y
## down, from the middle of the rim.

signal changed

## The inside from the left rim to the keel, as shares of half the width and of the depth.
const PROFILE: Array[Vector2] = [Vector2(-1, 0), Vector2(-0.97, 0.42), Vector2(-0.82, 0.74), Vector2(-0.44, 0.94), Vector2(0, 1)]
const WALL := 18.0

var model: BoatModel
## Everything on board, also what is in the crates.
var things: Array[Cargo] = []
var crates: Array[CargoCrate] = []
## The hatch is closed (on the skiff, the canvas is tied down).
var is_covered := false
## How hard the boat was hit since the player last looked. The load shows it when the page opens.
var shaken := 0.0


func _init(of_boat: BoatModel) -> void:
	model = of_boat
	_set_up_crates()
	update()


func inside() -> PackedVector2Array:
	var points := PackedVector2Array()
	for spot in PROFILE:
		points.append(spot * model.hold_size)
	for i in range(PROFILE.size() - 2, -1, -1):
		points.append(PROFILE[i] * model.hold_size * Vector2(-1, 1))
	return points


func outside() -> PackedVector2Array:
	var points := inside()
	var out := PackedVector2Array()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		out.append(points[i] + Vector2(-along.y, along.x) * WALL)
	return out


## How hard it is to make the boat lean.
func steadiness() -> float:
	return 5200.0 * pow(model.hold_size.x * model.hold_size.y / 22440.0, 1.45)


func weight() -> float:
	var sum := crates.size() * CargoCrate.WEIGHT
	for thing in things:
		sum += thing.weight()
	return sum


## How far the load makes the boat lean to starboard, in radians.
func lean() -> float:
	var moment := 0.0
	for thing in things:
		if thing.is_stowed:
			moment += thing.weight() * thing.spot().x
	for crate in crates:
		if crate.is_stowed:
			moment += CargoCrate.WEIGHT * crate.place.x
	return clampf(moment / steadiness(), -0.26, 0.26)


## How deep the load presses the boat into the water, from 0 to 1.
func depth() -> float:
	return clampf(weight() / steadiness() * 105.0, 0.0, 1.0)


func in_crate(crate: CargoCrate) -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == crate)


## What lies on deck by itself.
func loose() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == null and not thing.is_stowed)


func big_ones() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.is_big())


## What is in no crate, but would fit in one.
func small_ones() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool: return thing.crate == null and not thing.is_big())


## What can go overboard: everything loose, and what sticks out of an open hold. Crates themselves
## never do, only what is in them.
func at_risk() -> Array[Cargo]:
	return things.filter(func(thing: Cargo) -> bool:
		if not thing.is_stowed:
			return true
		return not is_covered and (thing.crate.sticks_out() if thing.crate else thing.top() < 0.0))


## Something new comes aboard. It lies on deck until it is stowed.
func add(thing: Cargo) -> void:
	thing.is_stowed = false
	thing.crate = null
	things.append(thing)
	update()


func remove(gone: Array[Cargo]) -> void:
	for thing in gone:
		things.erase(thing)
	update()


## Stows a crate with all that is in it, or puts it on deck.
func stow_crate(crate: CargoCrate, is_stowed: bool) -> void:
	crate.is_stowed = is_stowed
	for thing in in_crate(crate):
		thing.is_stowed = is_stowed


## Takes a crate with all that is in it, or a single thing, to be carried ashore.
func take(taken: Array[Cargo], crate: CargoCrate = null) -> CargoLoad:
	var bundle := CargoLoad.new()
	bundle.things = taken.duplicate()
	bundle.crate = crate
	bundle.source = self
	crates.erase(crate)
	remove(bundle.things)
	return bundle


## A load comes on board. It goes back to where it was if that is still free, a crate also to
## anywhere else in the hold. Otherwise it stays on deck.
func put_back(bundle: CargoLoad) -> void:
	things.append_array(bundle.things)
	var crate := bundle.crate
	if crate == null:
		for thing in bundle.things:
			thing.is_stowed = thing.is_stowed and bundle.source == self and _is_free(Transform2D(thing.turn, thing.place) * Cargo.outline_of(thing.kind), thing)
	elif crates.size() < model.crates.size():
		crates.append(crate)
		var fits := crate.is_stowed and bundle.source == self and _is_free(crate.area(), crate)
		stow_crate(crate, fits or not is_covered and _find_room(crate))
	else:
		# All places for crates are taken: this one belongs to another boat, and is sent back there.
		for thing in bundle.things:
			thing.crate = null
			thing.is_stowed = false
		if bundle.source and bundle.source != self:
			var empty := CargoLoad.new()
			empty.crate = crate
			empty.source = bundle.source
			bundle.source.put_back(empty)
	update()


## Whether nothing else lies in this part of the hold. Things that only touch it do not count.
func _is_free(area: PackedVector2Array, whose: Object) -> bool:
	var middle := Vector2.ZERO
	for point in area:
		middle += point / area.size()
	var core := PackedVector2Array()
	for point in area:
		core.append(middle + (point - middle) * 0.92)
		if not Geometry2D.is_point_in_polygon(core[-1], inside()) and core[-1].y > 0.0:
			return false
	if model.hold_wall > 0.0:
		var top := model.hold_size.y - model.hold_wall
		var wall := PackedVector2Array([Vector2(-6, top), Vector2(6, top), Vector2(6, top + 300), Vector2(-6, top + 300)])
		if not Geometry2D.intersect_polygons(core, wall).is_empty():
			return false
	for crate in crates:
		if crate != whose and crate.is_stowed and not Geometry2D.intersect_polygons(core, crate.area()).is_empty():
			return false
	for thing in things:
		if thing != whose and thing.crate == null and thing.is_stowed and not Geometry2D.intersect_polygons(core, Transform2D(thing.turn, thing.place) * Cargo.outline_of(thing.kind)).is_empty():
			return false
	return true


## Puts a crate as low in the hold as there is room, close to the middle.
func _find_room(crate: CargoCrate) -> bool:
	var half := CargoCrate.SIZE * 0.5
	crate.turn = 0.0
	var y := model.hold_size.y - half.y
	while y > half.y:
		for i in ceili((model.hold_size.x - half.x) / 8.0):
			for side: float in [-8.0, 8.0]:
				crate.place = Vector2(i * side, y)
				if _is_free(crate.area(), crate):
					return true
		y -= 6.0
	return false


## The crates of a new boat stand in rows, from the bottom up.
func _set_up_crates() -> void:
	var half := CargoCrate.SIZE * 0.5
	var left := model.crate_count()
	var gap := 16.0 if model.hold_wall > 0.0 else 2.0
	var floor_y := model.hold_size.y
	while left > 0 and floor_y > 0.0:
		var width := _width_at(floor_y) * 2.0 - 6.0
		var fitting := floori((width - gap) / (CargoCrate.SIZE.x + 2.0))
		if gap > 2.0:
			fitting -= fitting % 2
		# A pair at the bottom, instead of one in the way of the other.
		if fitting < mini(left, 2):
			floor_y -= 2.0
			continue
		var count := mini(left, fitting)
		for i in count:
			var crate := CargoCrate.new()
			var x := (i - (count - 1) * 0.5) * (CargoCrate.SIZE.x + 2.0)
			if gap > 2.0:
				# By turns on both sides of the wall in the middle.
				x = (half.x + gap * 0.5 + i / 2 * (CargoCrate.SIZE.x + 2.0)) * (1.0 if i % 2 else -1.0)
			crate.place = Vector2(x, floor_y - half.y - 1.0)
			crates.append(crate)
		left -= count
		floor_y -= CargoCrate.SIZE.y + 2.0


## Half the inner width at a height.
func _width_at(y: float) -> float:
	for i in PROFILE.size() - 1:
		var a := PROFILE[i] * model.hold_size
		var b := PROFILE[i + 1] * model.hold_size
		if y <= b.y:
			return -lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return 0.0


## Finds a place on deck for every crate: one on the left of the hold stands on the left. Those lower
## in the hold come first, as some places are on top of others.
func update() -> void:
	var order := crates.duplicate()
	order.sort_custom(func(a: CargoCrate, b: CargoCrate) -> bool:
		return a.place.y > b.place.y + 20.0 if absf(a.place.y - b.place.y) > 20.0 else a.place.x < b.place.x)
	var widest := 0.1
	for spot in model.crates:
		widest = maxf(widest, absf(spot.x))
	var taken := {}
	for crate: CargoCrate in order:
		var best := INF
		for i in model.crates.size():
			var cost := absf(model.crates[i].x / widest - crate.place.x / model.hold_size.x * 1.6) + i * 0.01
			if not taken.has(i) and cost < best and _stands(i, taken):
				best = cost
				crate.spot = i
		taken[crate.spot] = true
	changed.emit()


## Whether a crate would stand on the deck or on another one.
func _stands(index: int, taken: Dictionary) -> bool:
	var spot := model.crates[index]
	for i in index:
		var below := model.crates[i]
		if below.y < spot.y - 0.1 and Vector2(below.x - spot.x, below.z - spot.z).length() < 0.2 and not taken.has(i):
			return false
	return true


## What a crash throws overboard. "strength" goes from 0 to 1.
func lose_in_crash(strength: float) -> Array[Cargo]:
	shaken = maxf(shaken, strength)
	var risky := at_risk()
	var gone: Array[Cargo] = []
	for thing in things:
		var chance := strength * 1.3 if thing in risky else 0.0
		# A hard blow also throws out what lies high up in an open hold, but not out of a crate.
		if chance == 0.0 and not is_covered and thing.crate == null and thing.top() < model.hold_size.y * 0.3:
			chance = (strength - 0.45) * 0.9
		if randf() < chance:
			gone.append(thing)
	if not gone.is_empty():
		remove(gone)
	return gone
