class_name CargoAshore
extends Node3D
## Everything from the boat that the player can handle at an island: fish and crates are bodies that fall,
## slide and can be picked up, put down and thrown. What lies on the boat belongs to its hold (CargoHold),
## what lies on land to the island (Voyage.loads). Both lists are kept up to date from where the bodies are.

## How far from the eyes one can pick something up, or put it down.
const REACH := 2.9
## Small things need not be aimed at exactly.
const AIM_ROOM := 0.13
## Metres a second, for something small, and for a crate or a big fish.
const THROW := 9.5
const HEAVY_THROW := 5.5
## Seconds between two looks at where everything is.
const SORTING := 0.2
## What moved less than this on deck (metres) for so long (seconds) rests: it rides along with the boat
## without being worked out, which would never end on a rocking hull.
const STILL := 0.03
const REST_AFTER := 0.8
## What rests this close to something that changes wakes up.
const NEAR := 1.1
## Seconds behind the loading page in which the catch may come to rest.
const LONGEST_SETTLING := 2.0
## Nobody sees it then, so things count as resting sooner.
const QUICK_REST := 0.2
## Physics layer of the unseen walls that lead things into the first container meanwhile. The second one has the
## next layer, as they stand so close that the walls of one reach over the other.
const CHUTE_LAYER := 16

var deck: BoatDeck
var _level: IslandLevel
var _boat: Boat
var _explorer: Explorer
var _hud: Hud
var _hold: CargoHold
var _things: Array[LooseThing] = []
var _crates: Array[CrateBody] = []
var _creak := AudioStreamPlayer3D.new()
## For everything on deck: where it lies as seen from the hull, and for how long.
var _lying := {}
var _rest_after := REST_AFTER
var _until_sorted := 0.0
var _is_sorting := false
## Before the island is seen: 1 while everything falls into the containers, 2 while the rest is laid on top
## (big fish without a container of their own, or small ones over the big).
var _arrival := 0


func _init(level: IslandLevel, boat: Boat, explorer: Explorer, hud: Hud) -> void:
	_level = level
	_boat = boat
	_explorer = explorer
	_hud = hud


func _ready() -> void:
	deck = BoatDeck.new(_boat)
	_boat.add_child(deck)
	_creak.stream = preload("res://assets/audio/step_wood.ogg")
	_creak.pitch_scale = 0.6
	SoundGroups.assign(_creak, SoundGroups.STEPS)
	add_child(_creak)
	_boat.cargo.show_only_container()
	_hold = _boat.cargo.hold
	_swing_hatch(true, true)
	# Then settle() follows.
	_arrival = 1 if SceneChange.busy else 0
	_hold.changed.connect(_follow_hold)
	_follow_hold()
	for spot in DeckStorage.crates(_boat.model):
		_add_crate(deck.global_transform * Transform3D(spot.basis, spot.origin * _boat.size))
	for bundle: CargoLoad in Voyage.loads_on(_level.island):
		if bundle.is_crate:
			_add_crate(bundle.place)
		for thing in bundle.things:
			_add_thing(thing, bundle.place * (bundle.spots.get(thing, Transform3D.IDENTITY) as Transform3D))


## Lets everything fall into place and come to rest while the loading page still hides it. The game is
## paused meanwhile, which also stops the physics, so only the bodies here go on.
func settle() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rest_after = QUICK_REST
	PhysicsServer3D.set_active(true)
	var chutes := _add_chutes()
	await _come_to_rest()
	_arrival = 2
	if _hold.things.size() > _things.size():
		_follow_hold()
		await _come_to_rest()
	for i in chutes.size():
		chutes[i].free()
		for body in _things:
			body.collision_mask &= ~(CHUTE_LAYER << i)
	_arrival = 0
	if not _is_overfull():
		_swing_hatch(false, true)
	PhysicsServer3D.set_active(not get_tree().paused)
	process_mode = Node.PROCESS_MODE_INHERIT
	_rest_after = REST_AFTER


func _come_to_rest() -> void:
	for i in roundi(LONGEST_SETTLING * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if (_things + _crates).all(func(body: RigidBody3D) -> bool: return body.freeze or not deck.is_aboard(body.global_position) and body.sleeping):
			break
	# Whatever still trembles stays as it is.
	var hull := deck.place()
	for body: RigidBody3D in _things + _crates:
		if not body.freeze and deck.is_aboard(body.global_position):
			_lying[body] = [hull.affine_inverse() * body.global_transform, REST_AFTER]
			body.freeze = true


func _add_chutes() -> Array[StaticBody3D]:
	var chutes: Array[StaticBody3D] = []
	for container in deck.storages:
		var chute := StaticBody3D.new()
		chute.collision_layer = CHUTE_LAYER << chutes.size()
		chute.collision_mask = 0
		chute.physics_material_override = PhysicsMaterial.new()
		chute.physics_material_override.friction = 0.0
		for wall: Array in container.chute(_hold.things.size() * 0.25 + 1.5):
			var shape := BoxShape3D.new()
			shape.size = (wall[1] as Vector3) * _boat.size
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.transform = _enlarged(container.stand() * (wall[0] as Transform3D))
			chute.add_child(collider)
		add_child(chute)
		chute.global_transform = deck.global_transform
		chutes.append(chute)
	return chutes


## A place on the hull, as large as the boat is ashore.
func _enlarged(at: Transform3D) -> Transform3D:
	return Transform3D(at.basis, at.origin * _boat.size)


func _physics_process(delta: float) -> void:
	_let_rest(delta)
	_until_sorted -= delta
	if _until_sorted <= 0.0:
		_until_sorted = SORTING
		_sort_out()


# ---------------------------------------------------------------- the player's hands

## What F does now, in words, or "".
func choice() -> String:
	var aim := _aim()
	if _is_for_hatch(aim):
		return ("Close" if _boat.cargo.is_hatch_open else "Open") + " the hatch"
	if _explorer.burden == null:
		return "Pick up " + _title(aim.what) if aim.what else ""
	var bundle := _explorer.burden.bundle
	if not bundle.is_crate:
		for crate in _crates:
			if crate.holds(aim.spot):
				return "Put %s in the crate" % bundle.title()
		if deck.is_in_storage(aim.spot):
			return "Put %s with the catch" % bundle.title()
	return "Put down " + bundle.title()


func use_hands() -> void:
	var aim := _aim()
	if _is_for_hatch(aim):
		_use_hatch()
	elif _explorer.burden:
		_put_down(aim)
	elif aim.what is LooseThing:
		_pick_up_thing(aim.what)
	elif aim.what is CrateBody:
		_pick_up_crate(aim.what)


## Whether F opens or shuts the hatch now. Whoever carries fish opens it first, a crate can stand on it.
func _is_for_hatch(aim: Dictionary) -> bool:
	if deck.hatch == null or aim.what or not deck.hatch.is_at_hatch(deck.local(aim.spot), _boat.cargo.is_hatch_open):
		return false
	return _explorer.burden == null or not _boat.cargo.is_hatch_open and not _explorer.burden.bundle.is_crate


func _use_hatch() -> void:
	var is_open := _boat.cargo.is_hatch_open
	if not is_open and _crates.any(func(crate: CrateBody) -> bool: return deck.hatch.is_at_hatch(deck.local(crate.global_position), false)):
		_hud.tell("A crate stands on the hatch")
	elif is_open and _is_overfull():
		_hud.tell("It is too full to close")
	else:
		_swing_hatch(not is_open)


func _swing_hatch(is_open: bool, at_once := false) -> void:
	if deck.hatch == null:
		return
	deck.set_hatch(is_open)
	if at_once:
		_boat.cargo.set_hatch_at_once(is_open)
		return
	_boat.cargo.is_hatch_open = is_open
	# Whoever stands in it is lifted onto it.
	if not is_open and deck.hatch.is_at_hatch(deck.local(_explorer.global_position), true):
		_explorer.global_position.y += BoatDeck.HOLLOW * _boat.size + 0.08
	_wake(deck.global_transform * (deck.hatch.stand().origin * _boat.size), NEAR * 1.5)
	_creak.global_position = deck.global_transform * (deck.hatch.stand().origin * _boat.size)
	_creak.play()


## Whether something in the hatch, or a crate, sticks out so far that it does not shut.
func _is_overfull() -> bool:
	if deck.hatch == null:
		return false
	return (_things + _crates).any(func(body: RigidBody3D) -> bool:
		var spot := deck.local(body.global_position)
		var top := deck.hatch.place.y + deck.hatch.size.y
		return deck.hatch.holds(spot) and spot.y > top - (CargoModels.CRATE.y if body is CrateBody else 0.05))


## Throws what the player holds to where they look. Things fly out of a crate.
func throw() -> void:
	if _explorer.burden == null:
		return
	var ray := _explorer.aim()
	var eyes := _explorer.eyes()
	var way: Vector3 = ray[1]
	var speed := HEAVY_THROW if _explorer.burden.bundle.is_heavy() else THROW
	var from := eyes + way * _free_way(eyes, way, 0.9) + Vector3.DOWN * 0.25
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	if not _explorer.burden.bundle.is_crate:
		turn = turn * Basis(Vector3.UP, 0.6)
	_release(Transform3D(turn, from), (way + Vector3.UP * 0.22) * speed + _explorer.velocity * 0.5, true)


## What the player holds comes on board before the boat sails.
func bring_aboard() -> void:
	if _explorer.burden:
		for thing in _explorer.let_go().bundle.things:
			_hold.add(thing)
	_sort_out()


## What the player looks at: "what" is a thing or a crate, or null, and "spot" where the look ends.
func _aim() -> Dictionary:
	var ray := _explorer.aim()
	var from: Vector3 = ray[0]
	var way: Vector3 = ray[1]
	var reach := REACH + from.distance_to(_explorer.eyes())
	var query := PhysicsRayQueryParameters3D.create(from, from + way * reach, 1 | LooseThing.LAYER)
	query.exclude = [_explorer.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var spot: Vector3 = hit.position if hit else from + way * (reach - 1.1)
	var result := { "what": null, "spot": spot, "normal": hit.normal if hit else Vector3.ZERO }
	if hit and hit.collider is LooseThing:
		result.what = hit.collider
		return result
	if hit and hit.collider is CrateBody and (hit.collider as CrateBody).is_outside(hit.position, hit.normal):
		result.what = _upper(hit.collider)
		return result
	# Something small that is almost under the dot.
	var end := from.distance_to(spot)
	var nearest := AIM_ROOM
	for body in _things:
		if deck.hatch and not _boat.cargo.is_hatch_open and deck.hatch.holds(deck.local(body.global_position)) and not _is_above_hatch(body):
			continue
		var along := (body.global_position - from).dot(way)
		if along < 0.3 or along > end + 0.1:
			continue
		var off := (from + way * along).distance_to(body.global_position)
		if off < nearest:
			nearest = off
			result.what = body
	if result.what == null and hit and hit.collider is CrateBody:
		result.what = _upper(hit.collider)
	return result


func _is_above_hatch(body: Node3D) -> bool:
	return deck.local(body.global_position).y > deck.hatch.place.y + deck.hatch.size.y


## The crate on top of this one, or itself.
func _upper(crate: CrateBody) -> CrateBody:
	for other in _crates:
		var way := other.global_position - crate.global_position
		if other != crate and way.y > CrateBody.SIZE.y * 0.6 and way.y < CrateBody.SIZE.y * 1.4 and Vector2(way.x, way.z).length() < 0.35:
			return _upper(other)
	return crate


func _title(what: Node) -> String:
	if what is LooseThing:
		return CargoLoad.single(what.thing).title()
	return _load_of(what).title()


## A crate as it is now, with what lies in it.
func _load_of(crate: CrateBody) -> CargoLoad:
	var bundle := CargoLoad.new()
	bundle.is_crate = true
	bundle.place = crate.global_transform.orthonormalized()
	for body in _things_in(crate):
		bundle.things.append(body.thing)
		bundle.spots[body.thing] = bundle.place.affine_inverse() * body.global_transform.orthonormalized()
	return bundle


func _things_in(crate: CrateBody) -> Array[LooseThing]:
	return _things.filter(func(body: LooseThing) -> bool: return crate.holds(body.global_position))


func _pick_up_thing(body: LooseThing) -> void:
	_drop_from_hold([body.thing])
	_explorer.take(Burden.new(CargoLoad.single(body.thing)))
	var spot := body.global_position
	_remove(body)
	_wake(spot)


func _pick_up_crate(crate: CrateBody) -> void:
	var bundle := _load_of(crate)
	_drop_from_hold(bundle.things)
	for body in _things_in(crate):
		_remove(body)
	_crates.erase(crate)
	_lying.erase(crate)
	_set_in_way(crate, false)
	crate.free()
	_explorer.take(Burden.new(bundle))
	_wake(bundle.place.origin)


func _put_down(aim: Dictionary) -> void:
	var burden := _explorer.burden
	var way: Vector3 = _explorer.aim()[1]
	var yaw := Basis(Vector3.UP, atan2(-way.x, -way.z))
	if not burden.bundle.is_crate:
		# It drops from a little above where the player looks.
		var eyes := _explorer.eyes()
		var spot: Vector3 = aim.spot + Vector3.UP * 0.28
		var there := spot - eyes
		spot = eyes + there.normalized() * _free_way(eyes, there.normalized(), there.length())
		_release(Transform3D(yaw * Basis(Vector3.UP, PI / 2), spot), Vector3.ZERO)
		return
	var place := _place_for_crate(aim, yaw)
	if place == Transform3D.IDENTITY:
		_hud.tell("There is no room for it here")
	else:
		_release(place, Vector3.ZERO)


## Where the player looks if a crate can stand there, or in front of their feet, or the identity.
func _place_for_crate(aim: Dictionary, yaw: Basis) -> Transform3D:
	var spots: Array[Vector3] = []
	if aim.normal.y > 0.8:
		spots.append(aim.spot)
	for distance: float in [1.1, 0.9, 1.35]:
		spots.append(_explorer.global_position + _explorer.view() * distance)
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = CrateBody.SIZE
	room.shape = box
	for spot in spots:
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.9, spot + Vector3.DOWN * 1.2, 1)
		ray.exclude = [_explorer.get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.8 or not _level.is_walkable(hit.position) or hit.position.y < _level.water_height(hit.position):
			continue
		var up: Vector3 = hit.normal
		var back := (yaw.z - up * yaw.z.dot(up)).normalized()
		var turn := Basis(up.cross(back), up, back)
		# Uneven ground may reach a little into it.
		room.transform = Transform3D(turn, hit.position + up * (CrateBody.SIZE.y * 0.5 + 0.12))
		if space.intersect_shape(room, 1).is_empty():
			return Transform3D(turn, hit.position + up * 0.04)
	return Transform3D.IDENTITY


## How far one can reach from a point before a wall is in the way.
func _free_way(from: Vector3, way: Vector3, distance: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * (distance + 0.2), 1)
	ray.exclude = [_explorer.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return maxf(from.distance_to(hit.position) - 0.25, 0.1) if hit else distance


## What was in the hands becomes bodies again.
func _release(place: Transform3D, speed: Vector3, is_thrown := false) -> void:
	var bundle := _explorer.let_go().bundle
	var bodies: Array[RigidBody3D] = []
	if bundle.is_crate:
		bodies.append(_add_crate(place))
	for thing in bundle.things:
		var one := _add_thing(thing, place * (bundle.spots.get(thing, Transform3D.IDENTITY) as Transform3D))
		one.was_handled = true
		bodies.append(one)
	for body in bodies:
		body.linear_velocity = speed
		if is_thrown:
			# Fast things must not pass through thin boards.
			body.continuous_cd = true
			body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)) * (0.6 if bundle.is_crate else 2.0)
	_until_sorted = SORTING
	_wake(place.origin)


# ---------------------------------------------------------------- the bodies

func _add_thing(thing: Cargo, at: Transform3D) -> LooseThing:
	var body := LooseThing.new(thing)
	body.transform = at.orthonormalized()
	add_child(body)
	body.reset_physics_interpolation()
	_things.append(body)
	return body


func _add_crate(at: Transform3D) -> CrateBody:
	var body := CrateBody.new()
	body.transform = at.orthonormalized()
	add_child(body)
	body.reset_physics_interpolation()
	_crates.append(body)
	return body


func _remove(body: LooseThing) -> void:
	_things.erase(body)
	_lying.erase(body)
	body.free()


## What lies near a point where something was taken away or added must notice.
func _wake(spot: Vector3, distance := NEAR) -> void:
	for body: RigidBody3D in _things + _crates:
		if body.global_position.distance_to(spot) < distance:
			_lying.erase(body)
			body.freeze = false
			body.sleeping = false


## What lies still on deck is carried along by the hull.
func _let_rest(delta: float) -> void:
	var hull := deck.place()
	for body: RigidBody3D in _things + _crates:
		if body.freeze:
			body.global_transform = hull * (_lying[body][0] as Transform3D)
			continue
		if not deck.is_aboard(body.global_position):
			_lying.erase(body)
			if not body.sleeping:
				_level.keep_above_ground(body)
			continue
		var now := hull.affine_inverse() * body.global_transform
		if body.linear_velocity.length() > 2.0:
			_wake_hit(body)
		if not _lying.has(body) or now.origin.distance_to((_lying[body][0] as Transform3D).origin) > STILL:
			_lying[body] = [now, 0.0]
			continue
		_lying[body][1] += delta
		if _lying[body][1] > _rest_after:
			_lying[body][0] = now
			body.freeze = true
			body.continuous_cd = false


## Something fast pushes what it hits.
func _wake_hit(fast: RigidBody3D) -> void:
	for body: RigidBody3D in _things + _crates:
		if body.freeze and body.global_position.distance_to(fast.global_position) < 0.6:
			_lying.erase(body)
			body.freeze = false


func _drop_from_hold(gone: Array[Cargo]) -> void:
	_is_sorting = true
	_hold.remove(gone)
	_is_sorting = false


## Something else changed what is on board: the page with the hold, or a switch in the settings.
func _follow_hold() -> void:
	if _is_sorting:
		return
	var known := {}
	for body: LooseThing in _things.duplicate():
		if body.thing not in _hold.things and deck.is_aboard(body.global_position):
			var spot := body.global_position
			_remove(body)
			_wake(spot)
		else:
			known[body.thing] = true
	var stores := deck.storages
	# How much lies in each container already, and how high: on arrival things begin at the bottom, later
	# just above what is there.
	var filled: Array[float] = []
	var heights: Array[float] = []
	var counts: Array[int] = []
	for store in stores:
		filled.append(0.0)
		heights.append(store.bottom() if _arrival == 1 else store.size.y + 0.1)
		counts.append(0)
	for body in _things:
		var spot := deck.local(body.global_position)
		for i in stores.size():
			if stores[i].holds(spot):
				filled[i] += DeckStorage.room_for(body.thing)
				if _arrival != 1:
					heights[i] = maxf(heights[i], spot.y - stores[i].place.y + 0.2)
	# In a container of their own big ones lie at the bottom, otherwise on top.
	var have_own := stores[-1].is_for_big
	var fresh := _hold.things.filter(func(thing: Cargo) -> bool: return not known.has(thing))
	for thing: Cargo in fresh.filter(func(one: Cargo) -> bool: return one.is_big() == have_own) + fresh.filter(func(one: Cargo) -> bool: return one.is_big() != have_own):
		var i := DeckStorage.choose(stores, filled, thing)
		if _arrival == 1 and thing.is_big() != stores[i].is_for_big and (not stores[i].is_for_big or _has_big()):
			# It is laid on top afterwards.
			filled[i] += DeckStorage.room_for(thing)
			continue
		filled[i] += DeckStorage.room_for(thing)
		if _arrival == 0 and stores[i] == deck.hatch and not _boat.cargo.is_hatch_open:
			_swing_hatch(true)
		var at := stores[i].place_of(thing, counts[i], heights[i])
		counts[i] += 1
		var body := _add_thing(thing, deck.global_transform * _enlarged(stores[i].stand() * at))
		if _arrival and (stores[i].is_for_big or not thing.is_big()):
			body.collision_mask |= CHUTE_LAYER << i
	if fresh and _arrival == 0:
		for i in stores.size():
			if counts[i]:
				_wake(deck.global_transform * (stores[i].stand().origin * _boat.size))


func _has_big() -> bool:
	return _hold.things.any(func(thing: Cargo) -> bool: return thing.is_big())


## Finds out where everything is by now.
func _sort_out() -> void:
	_is_sorting = true
	var is_changed := false
	var lost: Array[Cargo] = []
	for body: LooseThing in _things.duplicate():
		body.refresh()
		var spot := body.global_position
		if body.thing.kind == "Ice" and body.thing.freshness <= 0.0:
			is_changed = is_changed or body.thing in _hold.things
			_hold.things.erase(body.thing)
			_remove(body)
			continue
		if deck.is_aboard(spot):
			if body.thing not in _hold.things:
				body.thing.is_stowed = false
				_hold.things.append(body.thing)
				is_changed = true
			continue
		if body.thing in _hold.things:
			_hold.things.erase(body.thing)
			is_changed = true
		if spot.y < _level.water_height(spot) - 0.12:
			_sink(body, lost)
	for crate: CrateBody in _crates.duplicate():
		var spot := crate.global_position
		if spot.y < _level.water_height(spot) - 0.8 and not deck.is_aboard(spot):
			_crates.erase(crate)
			_lying.erase(crate)
			_set_in_way(crate, false)
			crate.queue_free()
		else:
			_set_in_way(crate, not deck.is_aboard(spot))
	if is_changed:
		_hold.update()
	_is_sorting = false
	if lost:
		_hud.tell("Lost in the water: " + CargoLoad.describe(lost))
	_write_loads()


## It fell into the water. Important things come back on board by themselves, and so does what only
## slid off the rocking boat.
func _sink(body: LooseThing, lost: Array[Cargo]) -> void:
	var thing := body.thing
	var spot := body.global_position
	var speed := body.linear_velocity * 0.3
	var was_handled := body.was_handled
	_remove(body)
	if thing.is_important or not was_handled:
		if was_handled:
			_hud.tell("The %s was too important to lose" % thing.kind.to_lower())
		_is_sorting = false
		_hold.add(thing)
		_is_sorting = true
		return
	lost.append(thing)
	# In the sea one sees it sink, the lake is higher up and swallows it at once.
	if _level.water_height(spot) < 0.8:
		_level.add_child(FloatingCargo.new(thing, spot + Vector3.UP * 0.15, speed, Island.DOCK))


## What is on the island belongs to it until the player fetches it, also while they are away.
func _write_loads() -> void:
	var loads := Voyage.loads_on(_level.island)
	loads.clear()
	var packed := {}
	for crate in _crates:
		if deck.is_aboard(crate.global_position):
			continue
		var bundle := _load_of(crate)
		# Empty ones are tidied away when the player leaves.
		if bundle.things:
			loads.append(bundle)
			for thing in bundle.things:
				packed[thing] = true
	for body in _things:
		if not packed.has(body.thing) and body.thing not in _hold.things:
			loads.append(CargoLoad.single(body.thing, body.global_transform.orthonormalized()))
	if _explorer.burden:
		_explorer.burden.show_things()
		_explorer.burden.bundle.place = Transform3D(Basis.IDENTITY, _explorer.global_position + Vector3.UP * 0.3)
		loads.append(_explorer.burden.bundle)


func _set_in_way(crate: CrateBody, is_there: bool) -> void:
	if _level.life():
		_level.life().set_in_way(crate, is_there)
