class_name Resident
extends Villager
## A villager with a home, who walks about the village and does things in different places.
## They go home when it gets late or rains, and stop to look up when the player comes near.

enum Act { STAND, CHAT, SWEEP, DRAW_WATER, HANG_WASHING, HANG_FISH, SIT, ANGLE, LOOK_OUT, SELL, WARM, COOK, WORK, MEND, GATHER, SLEEP }

const PATIENCE := 7.0
const SITTING: Array[Act] = [Act.SIT, Act.MEND]
const STEP_SOUND: AudioStream = preload("res://assets/audio/step_soft.ogg")
## Their footsteps, and the finer movements, are only for the player's surroundings.
const NEAR := 28.0
const FAR := 70.0
## How much room people leave each other, from middle to middle, and what they never go below.
const ROOM := 0.72
const TOUCHING := 0.5
## How far beside their way they step for somebody, and from how far away they see them.
const MOST_ASIDE := 1.2
const FORESIGHT := 2.2
## If nobody gives way for this long they go elsewhere, and in the end squeeze past, in seconds.
const TURNING_BACK := 2.5
const SQUEEZING := 4.5


## Somewhere to do something.
class Stop:
	var place := Vector3.ZERO
	## Where they walk to. Not the same as the place for a bench, on which they sit down from the front.
	var front := Vector3.ZERO
	## Where they face.
	var yaw := 0.0
	var act := Act.STAND
	var seat := 0.5
	## Who is here or on the way.
	var user: Resident
	## Where the other one stands, if this is a place to talk.
	var partner: Stop

	func _init(where: Vector3, facing: float, doing: Act, seat_height := 0.5) -> void:
		place = where
		front = where
		yaw = facing
		act = doing
		seat = seat_height


## After so many seconds they are simply where they should be at this hour.
const LONG_ABSENCE := 120.0

var stops: Array[Stop] = []
var pace := 1.25
var minds_rain := true
## How long they stay in one place, in seconds.
var stay := Vector2(14.0, 38.0)
## Somebody to run after.
var leader: Resident

## They stop for the player this close by, but not forever.
var stopping_distance := 3.2

## Where others can follow: points, and how far along the walk each lies.
var trail := PackedVector3Array()
var trail_marks := PackedFloat32Array()
var is_inside := false

var _roads: VillageRoads
## Just inside the front door, which is where they vanish.
var _home := Vector3.ZERO
var _stop: Stop
var _route := PackedVector3Array()
var _next := 0
var _is_walking := false
var _is_going_home := false
var _wait := 0.0
var _speed := 0.0
var _steps := 0.0
## 0 standing, 1 walking.
var _stride := 0.0
var _seated := 0.0
## The seat they are on, or are getting up from, and where they stood before.
var _chair: Stop
var _stood := Vector3.ZERO
## Everybody they could bump into: people and the dog. Empty for those who are alone.
var _others: Array[Node3D] = []
var _untouchable: Array[RID] = []
## Where they would be on their way if they had not stepped aside, and how far they have.
var _course := Vector3.ZERO
var _shift := Vector3.ZERO
## The direction they really move in.
var _heading := Vector3.ZERO
## Seconds that somebody has stood in their way, and seconds left to squeeze past.
var _blocked := 0.0
var _squeeze := 0.0
var _has_turned_back := false
var _player_place := Vector3.INF
var _elbow_room: CapsuleShape3D
var _patience := PATIENCE
var _player_distance := INF
var _size := 1.0
var _props := {}
var _post := AnimatableBody3D.new()
var _post_shape := CollisionShape3D.new()
var _step_sound := AudioStreamPlayer3D.new()
var _saved_time := 0.0
var _frame := randi() % 4


func _init(who: String, lines: Array[String], size := 1.0) -> void:
	# The night watchman's day begins in the evening.
	hours = Vector2(6.3, 20.0)
	_lines = lines
	_size = size
	_become_one_of(who)
	_body.scale = Vector3.ONE * size
	if size < 0.9:
		# Children have larger heads.
		_body.head_size = 1.28
	# They are moved in _process, and Godot would smooth that a second time.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.75 * size
	_post_shape.shape = shape
	_post_shape.position.y = shape.height * 0.5
	_post.sync_to_physics = false
	_post.add_child(_post_shape)
	add_child(_post)
	_step_sound.stream = STEP_SOUND
	_step_sound.volume_db = -19.0
	_step_sound.unit_size = 3.0
	_step_sound.max_distance = 16.0
	add_child(_step_sound)


func _ready() -> void:
	SoundGroups.assign(_step_sound, SoundGroups.STEPS)


## Tells them who else is about.
func meet(others: Array[Node3D]) -> void:
	_others = others
	_untouchable.clear()
	for other in others:
		if other is Resident:
			_untouchable.append((other as Resident)._post.get_rid())


## Puts them somewhere at once.
func _put(place: Vector3) -> void:
	position = place
	_course = place
	_shift = Vector3.ZERO


## Moves them in. Whoever should be out is already busy somewhere.
func settle(roads: VillageRoads, home: Vector3) -> void:
	_roads = roads
	_home = home
	_put(home)
	# As if they had just come home, for those who follow.
	if not stops.is_empty():
		for point in _roads.route(stops[0].place, home).slice(-6):
			_mark_trail(point)
	_mark_trail(home)
	if leader:
		if leader.is_inside:
			_enter()
		else:
			_put(leader.trail_behind(1.7))
		return
	if not should_be_out():
		_enter()
		return
	_choose_stop()
	for point in _roads.route(home, _stop.front):
		_mark_trail(point)
	_put(_stop.front)
	_mark_trail(position)
	rotation.y = _stop.yaw
	_wait = randf_range(0.2, 1.0) * stay.y
	_be_seated()


## They have been sitting here for a while.
func _be_seated() -> void:
	_seated = 1.0 if _stop.act in SITTING else 0.0
	if _seated > 0.0:
		_chair = _stop
		_stood = _stop.front
		position = _stop.place


## Something they hold: "bucket", "broom", "rod" or "lantern".
func give(kind: String) -> void:
	var prop := MeshInstance3D.new()
	prop.mesh = _prop_mesh(kind)
	prop.visible = false
	_body.add_child(prop)
	_props[kind] = prop
	if kind == "lantern":
		var light := Lamp.new()
		light.position = Vector3(0, -0.3, 0)
		light.omni_range = 8.0
		light.light_color = IslandProps.LAMP
		light.light_energy = 1.5
		light.light_specular = 0.0
		light.only_at_night = true
		prop.add_child(light)


func notice(player: Vector3) -> void:
	_was_noticed = true
	super(player)
	_player_distance = global_position.distance_to(player) if not is_inside else INF
	_player_place = player
	_is_noticing = _is_noticing and not is_inside


## Whether the player can talk to them: not through a wall, and not while they walk by.
func can_talk() -> bool:
	return not is_inside and _speed < 0.25


func next_line() -> String:
	# They stay for the next line.
	_patience = maxf(_patience, 5.0)
	_wait = maxf(_wait, 5.0)
	return super()


## A point of the walk so far, so many metres back.
func trail_behind(metres: float) -> Vector3:
	var mark := trail_marks[-1] - maxf(metres, 0.0)
	for i in range(trail.size() - 1, 0, -1):
		if trail_marks[i - 1] <= mark:
			return trail[i - 1].lerp(trail[i], (mark - trail_marks[i - 1]) / maxf(trail_marks[i] - trail_marks[i - 1], 0.001))
	return trail[0]


func _process(delta: float) -> void:
	# Whoever is far away moves in fewer, larger steps.
	_saved_time += delta
	_frame += 1
	var camera := get_viewport().get_camera_3d()
	var away := camera.global_position.distance_to(global_position) if camera else 0.0
	if away > NEAR and _frame % (2 if away < FAR else 4):
		return
	delta = _saved_time
	_saved_time = 0.0
	_time += delta
	if is_in_conversation:
		_speed = 0.0
	elif leader:
		_follow(delta)
	else:
		_go_about(delta)
	if is_inside:
		return
	_sit(delta)
	_attention = move_toward(_attention, 1.0 if _is_noticing and _speed < 0.6 else 0.0, delta * 1.6)
	if away > NEAR and camera.global_basis.z.dot(global_position - camera.global_position) > 0.0:
		if leader == null and _stop and not _is_walking:
			rotation.y = _stop.yaw
		return
	_move_body(delta)


## Sits down on the seat they stand in front of, or gets up from it.
func _sit(delta: float) -> void:
	var is_sitting := leader == null and _stop != null and not _is_walking and _stop.act in SITTING
	if is_sitting and _seated <= 0.0:
		if absf(angle_difference(rotation.y, _stop.yaw)) > 0.5:
			# First they turn their back to it.
			return
		_chair = _stop
		_stood = position
	if not is_sitting and _seated <= 0.0:
		return
	_seated = move_toward(_seated, 1.0 if is_sitting else 0.0, delta * 1.4)
	if _chair:
		position = _stood.lerp(_chair.place, smoothstep(0.0, 1.0, _seated))


func is_at_home() -> bool:
	return is_inside


## Nobody drops in or out of sight here: they walk home. See _go_about.
func go_home(_is_home: bool) -> void:
	pass


## What they did while the player was in a house.
func catch_up(seconds: float) -> void:
	if seconds > LONG_ABSENCE:
		# Nobody knows any more what they were doing, for example after a night's sleep.
		_free_stop()
		trail.clear()
		trail_marks.clear()
		_leave_home()
		_is_walking = false
		_is_going_home = false
		_speed = 0.0
		_blocked = 0.0
		_seated = 0.0
		settle(_roads, _home)
		return
	var is_out := should_be_out()
	if leader:
		# After the leader, who is asked first.
		if leader.is_inside and not is_inside:
			_enter()
		elif not leader.is_inside and is_inside:
			_leave_home()
			_put(leader.trail_behind(1.7))
		return
	_wait -= seconds
	if is_inside:
		return
	if not _is_walking:
		return
	if _seated > 0.0:
		_seated = 0.0
		_put(_stood)
	_advance(pace * seconds)
	if _next >= _route.size():
		_is_walking = false
		if _is_going_home and not is_out:
			_enter()
			return
		_is_going_home = false
		_wait = randf_range(stay.x, stay.y)


## For a house that the player has just left: they are in it, or left it so many seconds ago.
func come_from_home(is_home: bool, seconds: float) -> void:
	if is_home:
		if not is_inside:
			_free_stop()
			_enter()
		_wait = maxf(_wait, 6.0)
	elif is_inside and not leader:
		_leave_home()
		_choose_stop()
		_walk_to(_stop.front)
		_advance(pace * maxf(seconds, 3.0))


func should_be_out() -> bool:
	if minds_rain and Climate.rain > 0.25:
		return false
	if hours.x < hours.y:
		return Climate.hour > hours.x and Climate.hour < hours.y
	return Climate.hour > hours.x or Climate.hour < hours.y


func _go_about(delta: float) -> void:
	var is_out := should_be_out()
	_wait -= delta
	if is_inside:
		if is_out and _wait < 0.0:
			_leave_home()
			_choose_stop()
			_walk_to(_stop.front)
		return
	if is_out == _is_going_home:
		# Time to go home, or the rain has stopped on the way there.
		_is_going_home = not is_out
		_free_stop()
		if is_out:
			_choose_stop()
		_walk_to(_stop.front if is_out else _home)
	if _is_walking:
		_walk(delta)
		return
	_speed = 0.0
	if _wait < 0.0:
		if _is_talking():
			_wait = 2.0
			return
		var before := _stop
		_choose_stop()
		if _stop != before:
			_walk_to(_stop.front)
		else:
			_wait = randf_range(stay.x, stay.y)


func _is_talking() -> bool:
	return _player_distance < stopping_distance and _patience > 0.0


func _choose_stop() -> void:
	var others := stops.filter(func(stop: Stop) -> bool: return stop != _stop and stop.user == null)
	# Whoever stands around waiting for a chat is good company.
	var company := others.filter(func(stop: Stop) -> bool: return stop.partner != null and stop.partner.user != null)
	if not company.is_empty() and randf() < 0.5:
		others = company
	if others.is_empty():
		if _stop == null:
			_stop = stops[0]
		# They keep what they have, unless somebody else took it while they were at home.
		if _stop.user == null:
			_stop.user = self
		return
	_free_stop()
	_stop = others[randi() % others.size()]
	_stop.user = self


func _free_stop() -> void:
	if _stop and _stop.user == self:
		_stop.user = null


## Whether the other one has arrived as well.
func _has_company() -> bool:
	return _stop.partner != null and _stop.partner.user != null and not _stop.partner.user._is_walking and not _stop.partner.user.is_inside


func _walk_to(place: Vector3, is_blocked := false) -> void:
	if _seated > 0.0:
		# The way begins in front of the seat, where they get up to.
		_put(_stood)
		position = _stood.lerp(_chair.place, smoothstep(0.0, 1.0, _seated))
	else:
		_put(position)
	_route = _roads.route(_course, place, _obstacle() if is_blocked else Vector3.INF)
	_next = 1
	_is_walking = true


func _walk(delta: float) -> void:
	if _seated > 0.0:
		_speed = 0.0
		return
	var goal := pace * (1.9 if Climate.rain > 0.25 and minds_rain else 1.0)
	# They are polite, but have other things to do as well.
	if _player_distance < stopping_distance:
		_patience -= delta
		if _patience > 0.0:
			goal = 0.0
	elif _player_distance > stopping_distance * 2.0:
		_patience = PATIENCE
	_speed = move_toward(_speed, goal, delta * 3.0)
	var is_there := false
	if goal > 0.0:
		var left := _speed * delta
		var before := _course
		var next := _next
		while next < _route.size() and left > 0.0:
			var far := _course.distance_to(_route[next])
			if far > left:
				_course += (_route[next] - _course) / far * left
				break
			left -= far
			_course = _route[next]
			next += 1
		is_there = next >= _route.size()
		var ahead := (_route[mini(next, _route.size() - 1)] if not is_there else _route[-1]) - before
		if _make_way(before, ahead, delta):
			_next = next
		else:
			is_there = is_there and before.distance_to(_route[-1]) < 0.3
	if _blocked <= 0.0:
		_has_turned_back = false
	if _blocked > TURNING_BACK and not _has_turned_back:
		_has_turned_back = true
		if _is_going_home:
			_walk_to(_home, true)
			return
		# Somebody stands in the road: go somewhere else, if there is anything else.
		_choose_stop()
		_walk_to(_stop.front, true)
		return
	if not is_there or _shift.length() > 0.03 and _blocked < 1.0 and not _is_going_home and not _is_crowded_out():
		return
	_is_walking = false
	_speed = 0.0
	_blocked = 0.0
	if _is_going_home:
		_enter()
	else:
		_wait = randf_range(stay.x, stay.y)


## Whoever is nearest, which is who stands in the way.
func _obstacle() -> Vector3:
	var nearest := _player_place
	for other in _others:
		if other != self and _is_about(other) and other.position.distance_to(position) < nearest.distance_to(position):
			nearest = other.position
	return nearest if nearest.distance_to(position) < 2.0 else Vector3.INF


## Whether somebody stands where they want to stand, so that beside it has to do.
func _is_crowded_out() -> bool:
	return _others.any(func(other: Node3D) -> bool: return other != self and _is_about(other) and other.position.distance_to(_course) < ROOM)


static func _is_about(other: Node3D) -> bool:
	return is_instance_valid(other) and not (other is Resident and (other as Resident).is_inside)


## Goes on from one point of the way to "_course", and steps aside for whoever is in the way.
## False if there was no room, and they stay where they are.
func _make_way(before: Vector3, ahead: Vector3, delta: float) -> bool:
	_squeeze -= delta
	var way := (ahead * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO:
		way = _heading if _heading else Vector3.FORWARD
	var right := way.cross(Vector3.UP)
	var side := _side(before, way, right)
	var shift := _shift
	if not is_nan(side):
		shift = _shift.move_toward(right * side, maxf(pace, 1.2) * 0.9 * delta)
	var moved := _beside(_course, shift)
	var is_free := not is_nan(side) and not _bumps(moved)
	if not is_free and not is_nan(side):
		# Only sideways for now.
		var sideways := _beside(before, shift)
		if shift != _shift and not _bumps(sideways):
			moved = sideways
			_course = before
			_go(moved, shift)
			_speed = minf(_speed, 0.4)
			_blocked += delta
			return false
	if not is_free:
		_course = before
		_speed = 0.0
		_blocked += delta
		if _blocked > SQUEEZING:
			_blocked = 0.0
			_squeeze = 1.5
		return false
	_blocked = maxf(_blocked - delta * 2.0, 0.0)
	_go(moved, shift)
	return true


func _go(place: Vector3, shift: Vector3) -> void:
	var step := place - position
	_shift = shift
	position = place
	_steps += step.length() / _step_length()
	if step.length() > 0.002:
		_heading = (step * Vector3(1, 0, 1)).normalized()
	_mark_trail(position)


## So far beside a point of the way, on the ground there.
func _beside(place: Vector3, shift: Vector3) -> Vector3:
	if shift.length() < 0.01:
		return place + shift
	var there := place + shift
	there.y += _roads.ground(there) - _roads.ground(place)
	return there


## Whether a step brings them too close to somebody.
func _bumps(place: Vector3) -> bool:
	if _player_place.distance_to(place) < TOUCHING and _player_place.distance_to(place) < _player_place.distance_to(position):
		return true
	if _squeeze > 0.0:
		return false
	for other in _others:
		if other == self or not _is_about(other):
			continue
		var distance := other.position.distance_to(place)
		if distance < TOUCHING and distance < other.position.distance_to(position):
			return true
	return false


## How far to the right of the way there is room to go on. NAN if there is none.
func _side(from: Vector3, way: Vector3, right: Vector3) -> float:
	# How far to the right those in the way are.
	var taken := PackedFloat32Array()
	var nearest := INF
	for i in _others.size() + 1:
		var place := _player_place
		var other: Node3D = _others[i] if i < _others.size() else null
		if other:
			if other == self or _squeeze > 0.0 or not _is_about(other):
				continue
			place = other.position
		var to := place - from
		if not to.is_finite() or absf(to.y) > 1.2:
			continue
		var far := to.dot(way)
		var aside := to.dot(right)
		if far < -0.45 or far > FORESIGHT or absf(aside) > MOST_ASIDE + ROOM:
			continue
		if other is Resident and far > ROOM:
			var walker := other as Resident
			if walker._speed > _speed - 0.15 and walker._speed > 0.3 and walker._heading.dot(way) > 0.5:
				# They walk ahead, just as fast.
				continue
		taken.append(aside)
		nearest = minf(nearest, far)
	if taken.is_empty():
		return 0.0
	var now := _shift.dot(right)
	var choices := PackedFloat32Array([0.0])
	for aside in taken:
		choices.append(aside + ROOM)
		choices.append(aside - ROOM)
	var best := NAN
	var least := INF
	for choice in choices:
		if absf(choice) > MOST_ASIDE:
			continue
		var is_open := true
		for aside in taken:
			is_open = is_open and absf(choice - aside) > ROOM - 0.001
		# Everybody rather passes on the right.
		var cost := absf(choice) + absf(choice - now) * 0.5 - (0.2 if choice > 0.0 else 0.0)
		if is_open and cost < least and (absf(choice) < 0.05 or _is_room(from, way, right * choice)):
			least = cost
			best = choice
	if is_nan(best):
		# Far enough away: perhaps they are gone by then. Or there is just enough room beside them.
		var is_tight := false
		for aside in taken:
			is_tight = is_tight or absf(now - aside) < TOUCHING
		if nearest > 1.1 or not is_tight:
			return now
	return best


## Whether nothing solid stands beside the way, here and a step ahead.
func _is_room(from: Vector3, way: Vector3, shift: Vector3) -> bool:
	var floor_height := _roads.ground(from)
	if absf(from.y - floor_height) > 0.06:
		# On a pier or on steps.
		return false
	if not is_inside_tree():
		return true
	if _elbow_room == null:
		_elbow_room = CapsuleShape3D.new()
		_elbow_room.radius = 0.24
		_elbow_room.height = 1.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _elbow_room
	query.exclude = _untouchable
	for step: float in [0.0, 0.7]:
		var place := from + way * step + shift
		var ground := _roads.ground(place)
		if absf(ground - floor_height) > 0.4:
			return false
		query.transform = Transform3D(Basis.IDENTITY, Vector3(place.x, ground + 0.95, place.z))
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return false
	return true


## Moves along the route, however far, and minds nobody: for the time when nobody looks.
func _advance(step: float) -> void:
	while _next < _route.size():
		var way := _route[_next] - _course
		var far := way.length()
		if far > step:
			_put(_course + way / far * step)
			_mark_trail(position)
			return
		step -= far
		_put(_route[_next])
		_mark_trail(position)
		_next += 1


func _step_length() -> float:
	return 2.0 * lerpf(0.26, 0.46, _pace_share()) * _size


## How fast that is for them, from a stroll (0) to a run (1).
func _pace_share() -> float:
	return clampf((_speed / _size - 0.9) / 3.2, 0.0, 1.0)


## Runs in the footsteps of the leader.
func _follow(delta: float) -> void:
	if is_inside:
		if not leader.is_inside and not leader._is_going_home and leader.trail_marks[-1] > 0.0 and leader.position.distance_to(_home) > 2.5:
			_leave_home()
		return
	var goal := leader.trail_behind(0.0 if leader.is_inside else 1.7)
	# There is no room for two on the steps: in again before the leader gets there.
	var is_going_in := leader.is_inside or leader._is_going_home and _course.distance_to(_home) < 3.6
	if is_going_in and not leader.is_inside:
		goal = _home
	var way := goal - _course
	var distance := way.length()
	if is_going_in and distance < 0.2:
		_enter()
		return
	var wish := clampf(distance * 1.6, 0.0, leader.pace * 1.25)
	if wish < 0.25 or _player_distance < 0.9 and absf(_toward) < 1.1:
		wish = 0.0
	_speed = move_toward(_speed, wish, delta * 6.0)
	if _speed > 0.0 and distance > 0.01:
		# Not across the grass, but along the way the leader took.
		var ahead := goal if distance < 1.2 or goal == _home else leader.trail_behind(_marks_to(_course) - 0.6)
		if is_going_in and not leader.is_inside:
			# Up the steps, and not across them.
			ahead = _roads.route(_course, _home)[1]
		var before := _course
		way = ahead - before
		_course += way.limit_length(_speed * delta)
		_make_way(before, way, delta)


## How far back on the leader's trail a place lies.
func _marks_to(place: Vector3) -> float:
	var best := place.distance_squared_to(leader.trail[-1])
	var mark := leader.trail_marks[-1]
	for i in range(leader.trail.size() - 1, 0, -1):
		# Between the points as well, or they would turn round to the one behind them.
		var spot := Geometry3D.get_closest_point_to_segment(place, leader.trail[i - 1], leader.trail[i])
		var away := spot.distance_squared_to(place)
		if away < best:
			best = away
			mark = leader.trail_marks[i - 1] + leader.trail[i - 1].distance_to(spot)
	return leader.trail_marks[-1] - mark


func _mark_trail(place: Vector3) -> void:
	if trail.is_empty():
		trail.append(place)
		trail_marks.append(0.0)
		return
	var step := trail[-1].distance_to(place)
	if step < 0.25 and not is_equal_approx(step, 0.0) and trail.size() > 1 and trail[-2].distance_to(place) < 0.3:
		# Too close to the point before: move the last one along.
		trail_marks[-1] = trail_marks[-2] + trail[-2].distance_to(place)
		trail[-1] = place
		return
	if step < 0.001:
		return
	trail.append(place)
	trail_marks.append(trail_marks[-1] + step)
	if trail.size() > 60:
		trail = trail.slice(20)
		trail_marks = trail_marks.slice(20)


func _enter() -> void:
	is_inside = true
	visible = false
	_speed = 0.0
	_is_walking = false
	_is_going_home = false
	_seated = 0.0
	_put(_home)
	_player_distance = INF
	_is_noticing = false
	# They do not all come out at the same moment.
	_wait = randf_range(1.0, 14.0)
	_post_shape.set_deferred("disabled", true)


func _leave_home() -> void:
	is_inside = false
	visible = true
	_put(_home)
	_post_shape.set_deferred("disabled", false)


func _turn_to(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-7.0 * delta))


func _move_body(delta: float) -> void:
	# Nobody breaks into a walk from one moment to the next.
	_stride = move_toward(_stride, clampf(_speed / 0.7, 0.0, 1.0), delta * 2.4)
	var walking := smoothstep(0.0, 1.0, _stride)
	var act := _stop.act if _stop and not _is_walking and leader == null else Act.STAND
	if _is_walking or leader:
		if _speed > 0.05 and _heading:
			_turn_to(atan2(-_heading.x, -_heading.z), delta)
	elif _stop:
		_turn_to(_stop.yaw, delta)
	var attention := smoothstep(0.0, 1.0, _attention)
	var pose := _act_pose(act, attention)
	if walking > 0.0:
		pose = BodyPose.mix(pose, BodyPose.walk(_steps, _pace_share()), walking)
	var turn := clampf(_toward, -1.7, 1.7) * attention
	pose.head.y = lerpf(pose.head.y, turn * 0.55, attention)
	pose.spine.x -= _stoop * (1.0 - _seated)
	pose.head.x += _stoop * 0.5
	_body.gaze = _glance(turn * 0.35, attention)
	pose.spine.y += turn * (0.12 if act in [Act.SIT, Act.MEND, Act.ANGLE] else 0.3)
	var busy := _hold(pose, act, walking)
	if not busy[0] or not busy[1]:
		_talk_with_hand(pose, 0 if busy[1] else 1)
	_body.apply(pose, delta)
	_place_props()
	if walking > 0.5 and int(_steps) != int(_steps - _speed * delta / _step_length()) and _player_distance < 14.0 and is_inside_tree():
		_step_sound.pitch_scale = randf_range(0.86, 1.06) / sqrt(_size)
		_step_sound.play()


func _act_pose(act: Act, attention: float) -> BodyPose:
	var pose := BodyPose.stand(_time)
	match act:
		Act.CHAT:
			# Talking with the hands, by turns.
			var turn := sin(Time.get_ticks_msec() * 0.0007) * (1.0 if _stop.get_instance_id() > _stop.partner.get_instance_id() else -1.0)
			var speaking := smoothstep(-0.1, 0.3, turn) * (1.0 - attention) if _has_company() else 0.0
			pose.hands[1] = pose.hands[1].lerp(Vector3(0.24, 1.12 + sin(_time * 4.1) * 0.06, -0.38 + sin(_time * 2.7) * 0.04), speaking)
			pose.hands[0] = pose.hands[0].lerp(Vector3(-0.24, 1.02 + sin(_time * 3.3 + 1.0) * 0.05, -0.33), speaking * 0.7)
			# Open hands, the palms turned up a little.
			pose.point(1, Vector3(0.8, 0.5 + sin(_time * 4.1) * 0.2, 0), Vector3(0.05, 0.25, -1), 0.22, speaking)
			pose.point(0, Vector3(-0.6, 0.8, 0), Vector3(0.1, 0.1, -1), 0.3, speaking * 0.7)
			pose.head.x += sin(_time * 3.0) * 0.06 * (1.0 - speaking)
		Act.DRAW_WATER:
			# Hand over hand on the rope.
			for i in 2:
				var pull := fposmod(_time * 0.8 + i * 0.5, 1.0)
				var release := smoothstep(0.72, 0.8, pull) * (1.0 - smoothstep(0.93, 1.0, pull))
				pose.grip(i, Vector3((i * 2 - 1) * (0.012 + 0.05 * release), 1.42 - 0.42 * smoothstep(0.0, 0.75, pull) + 0.42 * smoothstep(0.75, 1.0, pull), -0.4 + 0.05 * release), Vector3.UP)
				pose.curl[i] = 1.25 - 0.8 * release
			pose.spine.x = -0.14 + sin(_time * 10.0) * 0.02
			pose.head.x = -0.25
		Act.HANG_WASHING, Act.HANG_FISH:
			var reach := smoothstep(-0.4, 0.4, sin(_time * 0.9))
			for i in 2:
				var side := i * 2 - 1
				pose.hands[i] = Vector3(side * 0.2, lerpf(1.0, 1.7, reach), -0.36 + 0.02 * sin(_time * 7.0 + i))
				# Between thumb and fingers.
				pose.point(i, Vector3(-side, 0.15, 0.3), Vector3(-side * 0.25, lerpf(-0.3, 0.9, reach), -0.8), 0.55 + 0.15 * sin(_time * 7.0 + i))
			pose.spine.x = lerpf(-0.22, 0.02, reach)
			pose.head.x = lerpf(-0.3, 0.2, reach)
		Act.LOOK_OUT:
			pose = BodyPose.mix(pose, BodyPose.gesture(1 if fmod(_time, 24.0) < 12.0 else 0, _time), smoothstep(0.0, 0.4, sin(_time * TAU / 12.0)) * (1.0 - attention))
		Act.SELL:
			var cycle := fmod(_time, 19.0)
			pose = BodyPose.mix(pose, BodyPose.gesture(3 if cycle < 9.5 else 0, _time), smoothstep(4.0, 4.7, fmod(cycle, 9.5)) * (1.0 - smoothstep(8.6, 9.3, fmod(cycle, 9.5))))
		Act.WARM:
			pose = BodyPose.mix(pose, BodyPose.gesture(3, _time), 1.0 - attention)
		Act.COOK:
			# Stirs what is in the pot.
			var stir := Vector2.from_angle(_time * 2.2) * 0.06
			pose.grip(1, Vector3(0.1 + stir.x, 1.06, -0.44 + stir.y), Vector3(-0.1, 1, 0.3), 1.0, Vector3(-0.4, 0, -1))
			pose.spine.x = -0.12
			pose.head.x = -0.22
		Act.WORK:
			# Both hands are busy on the bench.
			for i in 2:
				var side := i * 2 - 1
				var press := sin(_time * 2.6 + i * 1.1)
				pose.hands[i] = pose.hands[i].lerp(Vector3(side * 0.14 + press * 0.03, 0.99 + 0.02 * absf(press), -0.42 + press * 0.05), 1.0 - attention * 0.6)
				pose.point(i, Vector3(-side, 0.2, -0.2), Vector3(-side * 0.3, -0.15, -1), 0.5 + press * 0.2)
			pose.spine.x = -0.2
			pose.head.x = -0.28
		Act.GATHER:
			# Bent down to the plants.
			pose.hips += Vector3(0, -0.1, 0.12)
			pose.spine.x = lerpf(-0.95, -0.2, attention)
			pose.head.x = 0.1
			for i in 2:
				var side := i * 2 - 1
				var pick := sin(_time * 1.6 + i * PI)
				pose.hands[i] = pose.hands[i].lerp(Vector3(side * 0.13, 0.52 + 0.07 * pick, -0.6), 1.0 - attention)
				pose.point(i, Vector3(-side, 0.1, 0), Vector3(0, -1, -0.4), 0.55 + 0.25 * pick)
	if _seated > 0.0:
		var seated := BodyPose.sit(_chair.seat if _chair else _stop.seat if _stop else 0.5, _time)
		if act == Act.MEND:
			# Needle in one hand, the net or the stocking in the other.
			var pull := smoothstep(-0.2, 0.9, sin(_time * 1.9)) * (1.0 - attention)
			seated.hands = [Vector3(-0.09, 0.86, -0.36), Vector3(0.08 + 0.17 * pull, 0.88 + 0.12 * pull, -0.36 + 0.06 * pull)]
			seated.point(0, Vector3(0.5, 0.8, 0), Vector3(0.5, 0, -1), 0.7)
			seated.point(1, Vector3(-0.6, 0.6, 0), Vector3(-0.5, 0, -1), 0.8)
			seated.head = Vector3(-0.32 * (1.0 - attention), 0.05, 0)
		pose = BodyPose.mix(pose, seated, smoothstep(0.0, 1.0, _seated))
	return pose


## Shows what they need for this, and puts their hands on it. Tells which hands are busy.
func _hold(pose: BodyPose, act: Act, walking: float) -> Array[bool]:
	var busy: Array[bool] = [false, false]
	# They let go before what they held is put away.
	var hold := 1.0 - smoothstep(0.0, 0.6, _stride)
	for kind: String in _props:
		var prop: Node3D = _props[kind]
		match kind:
			"bucket":
				prop.visible = walking > 0.3
				pose.grip(1, Vector3(0.33, 0.775, -0.03 + sin(_steps * PI) * 0.03), Vector3.FORWARD, walking, Vector3(-0.15, -1, 0))
				prop.rotation.x = sin(_steps * PI) * 0.12
				busy[1] = prop.visible
			"lantern":
				prop.visible = true
				pose.grip(1, Vector3(0.27, 1.14 + 0.01 * sin(_time * 1.7), -0.36), Vector3(-1, 0.25, 0), 1.0, Vector3(-0.1, -0.1, -1))
				prop.rotation.x = sin(_steps * PI) * 0.1
				busy[1] = true
			"broom":
				prop.visible = act == Act.SWEEP and _stride < 0.55
				if not prop.visible:
					continue
				var stroke := sin(_time * 3.4) * (1.0 - smoothstep(0.0, 1.0, _attention))
				var top := Vector3(0.12, 1.32, -0.22)
				var foot := Vector3(-0.1 + stroke * 0.32, 0.03 + 0.05 * maxf(cos(_time * 3.4), 0.0), -0.75)
				_lay_along(prop, top, foot)
				pose.grip(0, top.lerp(foot, 0.36), top - foot, hold, Vector3(0.6, 0.0, -0.8))
				pose.grip(1, top.lerp(foot, 0.06), top - foot, hold, Vector3(-0.7, 0.0, -0.7))
				busy = [true, true]
				pose.spine = pose.spine.lerp(Vector3(-0.16, stroke * 0.12, 0), hold)
				pose.head.x = lerpf(pose.head.x, -0.22, hold)
			"rod":
				prop.visible = act == Act.ANGLE and _stride < 0.55
				if not prop.visible:
					continue
				var twitch := pow(maxf(sin(_time * 0.37), 0.0), 40.0) * 0.25
				var butt := Vector3(0.14, 0.92, -0.08)
				var tip := butt + Vector3(-0.02, 0.62 + twitch, -1.0)
				_lay_along(prop, butt, tip)
				pose.grip(0, butt.lerp(tip, 0.34), tip - butt, hold, Vector3(0.6, -0.5, -0.5))
				pose.grip(1, butt.lerp(tip, 0.1), tip - butt, hold, Vector3(-0.5, -0.6, -0.5))
				busy = [true, true]
	return busy


## What hangs from a hand goes where the hand went.
func _place_props() -> void:
	for kind: String in ["bucket", "lantern"]:
		if _props.has(kind):
			_props[kind].position = _body.palm(1)


## The prop's -Z runs from one point to the other.
static func _lay_along(prop: Node3D, from: Vector3, to: Vector3) -> void:
	prop.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)


static func _prop_mesh(kind: String) -> ArrayMesh:
	var made := LowPoly.new(190)
	match kind:
		"bucket":
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0)), 0.1, 0.13, 0.24, 8, IslandProps.WOOD)
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)), 0.112, 0.112, 0.03, 8, Color(0.2, 0.4, 0.43))
			made.beam(Vector3(-0.125, -0.17, 0), Vector3(0, 0, 0), 0.01, Houses.IRON, -1.0, 4)
			made.beam(Vector3(0.125, -0.17, 0), Vector3(0, 0, 0), 0.01, Houses.IRON, -1.0, 4)
		"lantern":
			made.beam(Vector3(0, 0.02, 0), Vector3(0, -0.12, 0), 0.01, Houses.IRON, -1.0, 4)
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.19, 0)), 0.095, 0.02, 0.08, 6, Houses.IRON)
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.36, 0)), 0.06, 0.07, 0.17, 6, IslandProps.LAMP, true)
			made.column(Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0)), 0.085, 0.085, 0.04, 6, Houses.IRON)
		"broom":
			made.beam(Vector3(0, 0, 0.12), Vector3(0, 0, -1.22), 0.017, Houses.PALE_WOOD, -1.0, 5)
			made.beam(Vector3(0, 0, -1.12), Vector3(0, 0, -1.42), 0.04, Houses.ROPE * 0.8, 0.12, 7)
		"rod":
			made.beam(Vector3(0, 0, 0.15), Vector3(0, 0, -2.9), 0.018, Houses.PALE_WOOD * 0.8, 0.006, 5)
	return made.build()
