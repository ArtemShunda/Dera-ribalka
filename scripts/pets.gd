class_name Pets
## The dog and the cat of a village.


## Trots behind somebody, sits when they stop, and wags its tail at the player.
class Dog extends Node3D:
	var _master: Resident
	var _head := MeshInstance3D.new()
	var _tail := MeshInstance3D.new()
	var _trunk := Node3D.new()
	var _legs: Array[MeshInstance3D] = []
	var _speed := 0.0
	var _walked := 0.0
	var _sitting := 0.0
	var _still := 0.0
	var _joy := 0.0
	var _time := randf() * 9.0
	var _toward := 0.0
	var _height: Callable

	func _init(master: Resident, height: Callable) -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_master = master
		_height = height
		var body := MeshInstance3D.new()
		body.mesh = Animals.dog_body()
		_trunk.add_child(body)
		_head.mesh = Animals.dog_head()
		_head.position = Vector3(0, 0.52, -0.25)
		_trunk.add_child(_head)
		_tail.mesh = Animals.dog_tail()
		_tail.position = Vector3(0, 0.48, 0.29)
		_trunk.add_child(_tail)
		add_child(_trunk)
		for i in 4:
			var leg := MeshInstance3D.new()
			leg.mesh = Animals.dog_leg()
			leg.position = Vector3(0.075 * (i % 2 * 2 - 1), 0.4, -0.2 if i < 2 else 0.22)
			add_child(leg)
			_legs.append(leg)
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
		_joy = 1.0 if way.length() < 4.5 else 0.0
		_toward = clampf(atan2(-way.x, -way.z), -1.2, 1.2)

	func _process(delta: float) -> void:
		_time += delta
		var way := _goal() - position
		var distance := Vector2(way.x, way.z).length()
		var wish := clampf(distance * 1.7, 0.0, 3.6) if distance > (0.15 if _speed > 0.0 else 0.7) else 0.0
		_speed = move_toward(_speed, wish, delta * 5.0)
		if _speed > 0.05 and distance > 0.02:
			var step := way * Vector3(1, 0, 1) / distance * minf(_speed * delta, distance)
			position += step
			position.y = _height.call(position.x, position.z)
			_walked += step.length()
			rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-7.0 * delta))
			_still = 0.0
		else:
			_still += delta
		_sitting = move_toward(_sitting, 1.0 if _still > 2.0 else 0.0, delta * 2.2)
		var sit := smoothstep(0.0, 1.0, _sitting)
		var going := clampf(_speed / 0.8, 0.0, 1.0)
		var stride := _walked * 8.0
		# Sitting, the rump goes down and the chest up.
		_trunk.rotation.x = 0.55 * sit
		var rump := Vector3(0, 0.44, 0.22)
		_trunk.position = rump - _trunk.basis * rump + Vector3(0, -0.28 * sit + absf(sin(stride)) * 0.025 * going, 0)
		for i in 4:
			var is_front := i < 2
			var swing := sin(stride + (0.0 if i in [0, 3] else PI)) * 0.55 * going
			_legs[i].rotation.x = swing if is_front else lerpf(swing, 1.35, sit)
			_legs[i].position.y = 0.4 if is_front else lerpf(0.4, 0.13, sit)
			_legs[i].position.z = -0.2 if is_front else lerpf(0.22, 0.27, sit)
		_head.rotation = Vector3(-0.45 * sit + sin(_time * 1.1) * 0.05, lerpf(sin(_time * 0.5) * 0.35, _toward, _joy) * (1.0 - going * 0.7), 0)
		_tail.rotation = Vector3(-0.35 * sit, 0, sin(_time * (6.0 + 9.0 * _joy)) * (0.12 + 0.5 * _joy + 0.15 * going))


## Sits in one place, day and night, and watches.
class Cat extends Node3D:
	var _head := MeshInstance3D.new()
	var _tail := MeshInstance3D.new()
	var _toward := 0.0
	var _interest := 0.0
	var _time := randf() * 9.0

	func _init() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var body := MeshInstance3D.new()
		body.mesh = Animals.cat_body()
		add_child(body)
		_head.mesh = Animals.cat_head()
		_head.position = Vector3(0, 0.28, -0.04)
		add_child(_head)
		_tail.mesh = Animals.cat_tail()
		_tail.position = Vector3(0.05, 0.03, 0.16)
		add_child(_tail)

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
		_tail.rotation.y = sin(_time * 1.3) * 0.25 + 0.4 * pow(maxf(sin(_time * 0.9), 0.0), 8.0)
