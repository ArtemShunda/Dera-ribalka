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


## Somewhere to do something.
class Stop:
	var place := Vector3.ZERO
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
		yaw = facing
		act = doing
		seat = seat_height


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


## Moves them in. Whoever should be out is already busy somewhere.
func settle(roads: VillageRoads, home: Vector3) -> void:
	_roads = roads
	_home = home
	position = home
	# As if they had just come home, for those who follow.
	if not stops.is_empty():
		for point in _roads.route(stops[0].place, home).slice(-6):
			_mark_trail(point)
	_mark_trail(home)
	if leader:
		if leader.is_inside:
			_enter()
		else:
			position = leader.trail_behind(1.7)
		return
	if not should_be_out():
		_enter()
		return
	_choose_stop()
	for point in _roads.route(home, _stop.place):
		_mark_trail(point)
	position = _stop.place
	_mark_trail(position)
	rotation.y = _stop.yaw
	_wait = randf_range(0.2, 1.0) * stay.y
	_seated = 1.0 if _stop.act in SITTING else 0.0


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
	_attention = move_toward(_attention, 1.0 if _is_noticing and _speed < 0.6 else 0.0, delta * 1.6)
	if away > NEAR and camera.global_basis.z.dot(global_position - camera.global_position) > 0.0:
		return
	_move_body(delta)


func is_at_home() -> bool:
	return is_inside


## Nobody drops in or out of sight here: they walk home. See _go_about.
func go_home(_is_home: bool) -> void:
	pass


## What they did while the player was in a house.
func catch_up(seconds: float) -> void:
	var is_out := should_be_out()
	if leader:
		# After the leader, who is asked first.
		if leader.is_inside and not is_inside:
			_enter()
		elif not leader.is_inside and is_inside:
			_leave_home()
			position = leader.trail_behind(1.7)
		return
	_wait -= seconds
	if is_inside:
		return
	if not _is_walking:
		return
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
		_walk_to(_stop.place)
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
			_walk_to(_stop.place)
		return
	if is_out == _is_going_home:
		# Time to go home, or the rain has stopped on the way there.
		_is_going_home = not is_out
		_free_stop()
		if is_out:
			_choose_stop()
		_walk_to(_stop.place if is_out else _home)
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
			_walk_to(_stop.place)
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


func _walk_to(place: Vector3) -> void:
	_route = _roads.route(position, place)
	_next = 1
	_is_walking = true


func _walk(delta: float) -> void:
	var goal := pace * (1.9 if Climate.rain > 0.25 and minds_rain else 1.0)
	# They are polite, but have other things to do as well.
	if _player_distance < stopping_distance:
		_patience -= delta
		if _patience > 0.0 or _is_in_the_way():
			goal = 0.0
		if _patience < -5.0 and _is_in_the_way():
			# Somebody stands in the road: go somewhere else.
			_patience = 0.0
			if not _is_going_home:
				_choose_stop()
				_walk_to(_stop.place)
	elif _player_distance > stopping_distance * 2.0:
		_patience = PATIENCE
	_speed = move_toward(_speed, goal, delta * 3.0)
	if _advance(_speed * delta):
		return
	_is_walking = false
	_speed = 0.0
	if _is_going_home:
		_enter()
	else:
		_wait = randf_range(stay.x, stay.y)


## Whether the player stands right ahead.
func _is_in_the_way() -> bool:
	return _player_distance < 1.5 and absf(_toward) < 1.1


## Moves along the route. False at its end.
func _advance(step: float) -> bool:
	while _next < _route.size():
		var way := _route[_next] - position
		var far := way.length()
		if far > step:
			position += way / far * step
			_steps += step / _step_length()
			_mark_trail(position)
			return true
		step -= far
		position = _route[_next]
		_next += 1
	_mark_trail(position)
	return false


func _step_length() -> float:
	return 2.0 * lerpf(0.26, 0.46, _pace_share()) * _size


## How fast that is for them, from a stroll (0) to a run (1).
func _pace_share() -> float:
	return clampf((_speed / _size - 0.9) / 3.2, 0.0, 1.0)


## Runs in the footsteps of the leader.
func _follow(delta: float) -> void:
	if is_inside:
		if not leader.is_inside and leader.trail_marks[-1] > 0.0 and leader.position.distance_to(_home) > 2.5:
			_leave_home()
		return
	var goal := leader.trail_behind(0.0 if leader.is_inside else 1.7)
	var way := goal - position
	var distance := way.length()
	if leader.is_inside and distance < 0.15:
		_enter()
		return
	var wish := clampf(distance * 1.6, 0.0, leader.pace * 1.25)
	if wish < 0.25 or _player_distance < 0.9 and absf(_toward) < 1.1:
		wish = 0.0
	_speed = move_toward(_speed, wish, delta * 6.0)
	if _speed > 0.0 and distance > 0.01:
		# Not across the grass, but along the way the leader took.
		var ahead := goal if distance < 1.2 else leader.trail_behind(_marks_to(position) - 0.6)
		way = ahead - position
		position += way.limit_length(_speed * delta)
		_steps += _speed * delta / _step_length()
		_turn_to(atan2(-way.x, -way.z), delta)


## How far back on the leader's trail a place lies.
func _marks_to(place: Vector3) -> float:
	var best := INF
	var mark := leader.trail_marks[-1]
	for i in range(leader.trail.size() - 1, -1, -1):
		var away := leader.trail[i].distance_squared_to(place)
		if away < best:
			best = away
			mark = leader.trail_marks[i]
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
	position = _home
	_player_distance = INF
	_is_noticing = false
	# They do not all come out at the same moment.
	_wait = randf_range(1.0, 14.0)
	_post_shape.set_deferred("disabled", true)


func _leave_home() -> void:
	is_inside = false
	visible = true
	position = _home
	_post_shape.set_deferred("disabled", false)


func _turn_to(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-7.0 * delta))


func _move_body(delta: float) -> void:
	# Nobody breaks into a walk from one moment to the next.
	_stride = move_toward(_stride, clampf(_speed / 0.7, 0.0, 1.0), delta * 2.4)
	var walking := smoothstep(0.0, 1.0, _stride)
	var act := _stop.act if _stop and not _is_walking and leader == null else Act.STAND
	if _is_walking and _next < _route.size():
		var way := _route[_next] - position
		if way.length() > 0.02:
			_turn_to(atan2(-way.x, -way.z), delta)
	elif leader == null and _stop:
		_turn_to(_stop.yaw, delta)
	_seated = move_toward(_seated, 1.0 if act in SITTING else 0.0, delta * 1.4)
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
		var seated := BodyPose.sit(_stop.seat if _stop else 0.5, _time)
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
