class_name Pets
## The dog and the cat of a village.


## Trots behind somebody, sits when they stop, and wags its tail at the player.
class Dog extends Node3D:
	const HIPS: Array[Vector3] = [Vector3(-0.075, 0.4, -0.19), Vector3(0.075, 0.4, -0.19), Vector3(-0.072, 0.41, 0.215), Vector3(0.072, 0.41, 0.215)]
	const ANKLE := 0.025
	## How far it gets with one stride of all four legs.
	const STRIDE := 0.66
	const NECK := Vector3(0, 0.52, -0.23)
	## How quickly the head gets to where it wants to look, and how far it turns.
	const HASTE := 6.5
	## How quickly the whole dog turns, in radians a second.
	const AGILITY := 4.5
	const MOST := 1.1

	## Those it walks around.
	var others: Array[Node3D] = []
	var _master: Resident
	var _neck := MeshInstance3D.new()
	var _head := MeshInstance3D.new()
	var _tail := MeshInstance3D.new()
	var _tail_end := MeshInstance3D.new()
	var _trunk := Node3D.new()
	## Front left and right, then back left and right.
	var _legs: Array[Animals.Leg] = []
	var _open_eyes := Animals.dog_head()
	var _shut_eyes := Animals.dog_head(true)
	var _speed := 0.0
	var _walked := 0.0
	var _sitting := 0.0
	var _still := 0.0
	var _is_glad := false
	var _joy := 0.0
	var _wag := 0.0
	var _time := randf() * 9.0
	## Where the head points (pitch, yaw, tilt), how fast it is turning, and where it wants to point.
	var _gaze := Vector3.ZERO
	var _turning := Vector3.ZERO
	var _wish := Vector3.ZERO
	## Seconds until it looks somewhere else.
	var _dwell := 0.0
	var _to_player := Vector3.ZERO
	var _sees_player := false
	## How far it still has to turn to face the way it is going.
	var _bend := 0.0
	var _height: Callable

	func _init(master: Resident, height: Callable) -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_master = master
		_height = height
		var body := MeshInstance3D.new()
		body.mesh = Animals.dog_body()
		_trunk.add_child(body)
		_head.mesh = _open_eyes
		_neck.mesh = Animals.dog_neck()
		_neck.position = NECK
		_trunk.add_child(_neck)
		_head.position = Animals.DOG_NAPE
		_neck.add_child(_head)
		_tail.mesh = Animals.dog_tail(false)
		_tail.position = Vector3(0, 0.505, 0.3)
		_trunk.add_child(_tail)
		_tail_end.mesh = Animals.dog_tail(true)
		_tail_end.position = Animals.DOG_TAIL
		_tail.add_child(_tail_end)
		add_child(_trunk)
		var front := Animals.dog_leg(true)
		var back := Animals.dog_leg(false)
		for i in 4:
			var leg := Animals.Leg.new(front if i < 2 else back, Animals.DOG_FRONT_LEG if i < 2 else Animals.DOG_BACK_LEG, 1.0)
			add_child(leg)
			_legs.append(leg)
		settle()

	## Puts it behind its master at once.
	func settle() -> void:
		position = _goal()

	func _goal() -> Vector3:
		var spot := _master.trail_behind(2.3 if _master.is_inside else 1.9)
		if _master.is_inside:
			# It waits outside, beside the door.
			var out := _master.trail_behind(3.4) - _master.trail_behind(0.0)
			spot += out.normalized().cross(Vector3.UP) * 1.3
		spot.y = _height.call(spot.x, spot.z)
		return spot

	func notice(player: Vector3) -> void:
		var way := to_local(player)
		_is_glad = way.length() < 4.5
		# At the face, not the feet.
		way += Vector3(0, 1.5, 0) - NECK - Animals.DOG_NAPE
		_to_player = Vector3(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.2, 0.5), atan2(-way.x, -way.z), 0)
		# It does not twist its neck for somebody behind it.
		_sees_player = _is_glad and absf(_to_player.y) < (2.0 if _sees_player else 1.6)

	## Bends a step that would lead into somebody, so that it goes past them.
	func _around(step: Vector3) -> Vector3:
		for other in others:
			if other == self or not Resident._is_about(other):
				continue
			var to := (other.position - position) * Vector3(1, 0, 1)
			if to.length() > 0.6 or to.length() < 0.01 or step.dot(to) <= 0.0:
				continue
			var aside := to.normalized().cross(Vector3.UP)
			if aside.dot(step) < -0.3 * step.length():
				aside = -aside
			step = (aside - to.normalized() * clampf((0.55 - to.length()) * 4.0, 0.0, 1.0)).normalized() * step.length()
		return step

	## A dog holds its head still, looks at something else, and holds still again.
	func _look(delta: float, going: float) -> void:
		_dwell -= delta
		if _dwell < 0.0:
			_dwell = randf_range(2.0, 6.0)
			if _sees_player:
				# Now and then it tilts its head at them.
				_wish = Vector3(0, 0, [-0.26, 0.26].pick_random() if randf() < 0.3 else 0.0)
			else:
				# Mostly ahead, sometimes at something to the side.
				_wish = Vector3(randf_range(-0.12, 0.08), 0.0 if randf() < 0.4 else randf_range(-0.7, 0.7), 0)
		var goal := _wish
		if _sees_player:
			goal = Vector3(_to_player.x, clampf(_to_player.y, -MOST, MOST), _wish.z)
		# On the move it watches where it is going, and the head leads the way into a turn.
		goal *= 1.0 - going * 0.85
		goal.y += clampf(_bend, -0.8, 0.8) * going
		# Starts and stops gently, without swinging past.
		var step := minf(delta, 0.05)
		_turning += ((goal - _gaze) * HASTE * HASTE - _turning * 2.0 * HASTE) * step
		_gaze += _turning * step

	func _process(delta: float) -> void:
		_time += delta
		_joy = move_toward(_joy, 1.0 if _is_glad else 0.0, delta * 2.5)
		var way := _goal() - position
		if _master._blocked > 0.2 and _master.position.distance_to(position) < 1.3:
			# It lets its master pass.
			way = _master._heading.cross(Vector3.UP) * 1.2
		var distance := Vector2(way.x, way.z).length()
		var wish := clampf(distance * 1.7, 0.0, 3.6) if distance > (0.15 if _speed > 0.0 else 0.7) else 0.0
		_speed = move_toward(_speed, wish, delta * 5.0)
		if _speed > 0.05 and distance > 0.02:
			var step := way * Vector3(1, 0, 1) / distance * minf(_speed * delta, distance)
			step = _around(step)
			position += step
			position.y = _height.call(position.x, position.z)
			_walked += step.length()
			var turn := angle_difference(rotation.y, atan2(-way.x, -way.z))
			rotation.y += clampf(turn * (1.0 - exp(-7.0 * delta)), -AGILITY * delta, AGILITY * delta)
			_bend = turn
			_still = 0.0
		else:
			_still += delta
			_bend = 0.0
		_sitting = move_toward(_sitting, 1.0 if _still > 2.0 else 0.0, delta * 2.2)
		var sit := smoothstep(0.0, 1.0, _sitting)
		var going := clampf(_speed / 0.8, 0.0, 1.0)
		var strides := _walked / STRIDE
		# Sitting, the rump goes down and the chest up.
		_trunk.rotation.x = 0.8 * sit
		var rump := Vector3(0, 0.44, 0.22)
		_trunk.position = rump - _trunk.basis * rump + Vector3(0, -0.285 * sit + (cos(strides * TAU * 2.0) * 0.012 - 0.012) * going, 0)
		for i in 4:
			var is_front := i < 2
			# Opposite legs move together.
			var foot := Animals.step(strides + (0.0 if i in [0, 3] else 0.5)) * going
			var hip := _trunk.transform * HIPS[i]
			var spot := Vector3(hip.x, ANKLE, HIPS[i].z + (0.0 if is_front else 0.03))
			if is_front:
				spot.z = lerpf(spot.z, -0.115, sit)
			else:
				# Shifts its paws under itself with a little step.
				spot.z = lerpf(spot.z, 0.02, sit)
				spot.y += sin(sit * PI) * 0.03
				hip.x *= 1.0 + 0.35 * sit
				spot.x = hip.x
			_legs[i].reach(hip, spot + Vector3(0, foot.y * 0.085, -foot.x * STRIDE * 0.25), foot.y * 0.7)
		_look(delta, going)
		# The neck does a part of every turn, the head the rest.
		_neck.rotation = Vector3(-0.42 * sit - 0.1 * going + _gaze.x * 0.3, _gaze.y * 0.35, 0)
		_head.rotation = Vector3(-0.32 * sit + _gaze.x * 0.7, _gaze.y * 0.65, _gaze.z)
		_head.mesh = _shut_eyes if Animals.is_blinking(_time) else _open_eyes
		_wag += delta * (6.0 + 9.0 * _joy)
		var wag := 0.12 + 0.4 * _joy + 0.12 * going
		_tail.rotation = Vector3(0.45 * sit, 0, sin(_wag) * wag)
		# The end swings after the rest.
		_tail_end.rotation = Vector3(0, 0, sin(_wag - 0.9) * wag * 1.1)


## Sits in one place, day and night, and watches.
class Cat extends Node3D:
	var _head := MeshInstance3D.new()
	var _tail_end := MeshInstance3D.new()
	var _open_eyes := Animals.cat_head()
	var _shut_eyes := Animals.cat_head(true)
	var _toward := 0.0
	var _interest := 0.0
	var _time := randf() * 9.0

	func _init() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var body := MeshInstance3D.new()
		body.mesh = Animals.cat_body()
		add_child(body)
		_head.mesh = _open_eyes
		_head.position = Vector3(0, 0.28, -0.04)
		add_child(_head)
		var tail := MeshInstance3D.new()
		tail.mesh = Animals.cat_tail(false)
		add_child(tail)
		_tail_end.mesh = Animals.cat_tail(true)
		_tail_end.position = Animals.CAT_TAIL
		add_child(_tail_end)

	func notice(player: Vector3) -> void:
		var way := to_local(player)
		_interest = 1.0 if way.length() < 7.0 else 0.0
		_toward = clampf(atan2(-way.x, -way.z), -1.3, 1.3)

	func _process(delta: float) -> void:
		_time += delta
		# It does not come in from the rain by itself, but it does not sit in it either.
		visible = Climate.rain < 0.25
		var goal := lerpf(sin(_time * 0.4) * 0.8, _toward, _interest)
		_head.rotation.y = lerp_angle(_head.rotation.y, goal, 1.0 - exp(-4.0 * delta))
		_head.rotation.x = -0.05 + sin(_time * 0.7) * 0.05
		# Cats blink slowly.
		_head.mesh = _shut_eyes if fmod(_time, 6.1) < 0.35 else _open_eyes
		# Only the end of the tail moves: a flick outwards, now and then.
		var flick := pow(maxf(sin(_time * 0.9), 0.0), 6.0)
		_tail_end.rotation = Vector3(0.35 * flick, -0.1 + sin(_time * 1.3) * 0.08 - 0.45 * flick, 0)
