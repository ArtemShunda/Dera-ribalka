class_name BoatRigging
extends Node3D
## Everything on a boat that hangs, swings, flaps or turns: tyres, buoys, blocks, lanterns, flags, sails, booms
## and ropes. The waves, turns, crashes and the wind move them. A child of the hull.
## BoatModels says what a boat has: BoatBuilder.moving is saved with the mesh as "moving".

const GRAVITY := 9.8
## Harder jerks than this, in m/s², are cut off.
const HARDEST_JERK := 11.0
## How much of the pull in turns and on waves is felt. All of it would throw everything about on a calm day.
const JERK_SHARE := 0.55
## Metres per second of wind, on a fair day and how much more in a storm.
const BREEZE := 3.2
const GALE := 8.0
## How far the rudder turns.
const RUDDER_ANGLE := 0.3

## The lamp that hangs on something, if any.
var lamp: Node3D

var _boat: Boat
var _hull: Node3D
var _time := randf() * 50.0
var _place := Transform3D.IDENTITY
var _velocity := Vector3.ZERO
var _jerk := Vector3.ZERO
var _is_new := true

var _cords: Array[Cord] = []
var _lamp_cord: Cord
var _lamp_offset := Vector3.ZERO
var _flags: Array[Cloth] = []
var _spinning: Array[Node3D] = []
## Bending rods: [node, bend, speed].
var _rods: Array[Array] = []
var _rudder: Node3D
var _sails: SailPlan


func _init(boat: Boat) -> void:
	_boat = boat


func _ready() -> void:
	_hull = get_parent()
	for part: Dictionary in _boat.model.mesh.get_meta("moving", []):
		match part.kind:
			"hang":
				_hang(part)
			"flag":
				var flag := Cloth.new(part.points, part.columns, part.colors, part.held)
				flag.lightness = 0.9
				add_child(flag)
				_flags.append(flag)
			"spin":
				_spinning.append(_show(part.mesh, part.at))
			"rod":
				_rods.append([_show(part.mesh, part.at), Vector2.ZERO, Vector2.ZERO])
			"rudder":
				_rudder = _show(part.mesh, part.at)
			"sails":
				_sails = SailPlan.new(part)
				add_child(_sails)
				for cord in _sails.sheets:
					_cords.append(cord)
	_place = _hull.global_transform


## Where the tiller is held, for a point given with the rudder amidships.
func tiller(at: Vector3) -> Vector3:
	return _rudder.transform * (at - _rudder.position) if _rudder else at


func _physics_process(delta: float) -> void:
	_time += delta
	var now := _hull.global_transform
	var turn := now.basis.orthonormalized()
	var size := now.basis.x.length()
	var carry := turn.inverse() * _place.basis.orthonormalized()
	var velocity := (now.origin - _place.origin) / delta
	if _is_new or velocity.length() > 60.0 or carry.get_rotation_quaternion().get_angle() > 0.4:
		# The boat was put somewhere else.
		_is_new = false
		carry = Basis.IDENTITY
		velocity = Vector3.ZERO
		_velocity = velocity
	_jerk = _jerk.lerp(((velocity - _velocity) / delta).limit_length(HARDEST_JERK), 0.35)
	_velocity = velocity
	_place = now

	var to_hull := turn.inverse()
	var pull := to_hull * (Vector3.DOWN * GRAVITY - _jerk * JERK_SHARE) / size
	var air := to_hull * (wind() - velocity) / size
	var strength := (1.0 + Climate.gloom)
	for flag in _flags:
		flag.step(delta, carry, pull, air, _time * strength)
	if _sails:
		_sails.step(delta, carry, pull, clampf(_boat.speed / (_boat.model.max_speed * 0.5), 0.0, 1.0), _time)
	for cord in _cords:
		cord.step(delta, carry, pull, air)
	for i in _cords.size() - 1:
		_bump(_cords[i], _cords[i + 1], delta)
	if lamp and _lamp_cord:
		lamp.position = _lamp_cord.load_model.transform * _lamp_offset
	for thing in _spinning:
		thing.rotate_y(2.1 * delta)
	for rod: Array in _rods:
		var push := Vector2(pull.z + air.z * 0.35, -pull.x - air.x * 0.35)
		rod[2] += (push * 2.6 - rod[1] * 190.0 - rod[2] * 2.2) * delta
		rod[1] = (rod[1] + rod[2] * delta).limit_length(0.35)
		(rod[0] as Node3D).rotation = Vector3(rod[1].x, 0, rod[1].y)
	if _rudder:
		_rudder.rotation.y = -RUDDER_ANGLE * _boat.helm() + sin(_time * 0.9) * 0.015


## The wind over the sea. It comes in gusts and slowly turns.
func wind() -> Vector3:
	var gust := 0.75 + 0.25 * sin(_time * 0.43) + 0.2 * sin(_time * 1.17 + 1.0)
	return Vector3.RIGHT.rotated(Vector3.UP, 0.6 + 0.5 * sin(_time * 0.05)) * (BREEZE + GALE * maxf(Climate.chop, Climate.gloom * 0.5)) * gust


func _hang(part: Dictionary) -> void:
	var from: Vector3 = part.from
	var shape := PackedVector3Array([from])
	var rope: float = part.rope
	if rope > 0.0:
		shape.append(from + Vector3.DOWN * rope)
	shape.append(shape[-1] + Vector3.DOWN * (part.reach as float))
	var cord := Cord.new(shape, part.thickness, part.mesh)
	cord.facing = part.facing
	cord.girth = part.girth
	_set_wall(cord, part)
	_add(cord)
	if part.has("lamp"):
		_lamp_cord = cord
		_lamp_offset = part.lamp
		# Or the lantern would shut its own light in.
		for child in cord.get_children():
			(child as MeshInstance3D).layers = Lamp.NO_SHADOW_LAYER


func _set_wall(cord: Cord, part: Dictionary) -> void:
	if part.has("wall"):
		cord.wall = part.wall
		cord.gap = part.gap


func _add(cord: Cord) -> void:
	add_child(cord)
	cord.show_pose()
	_cords.append(cord)


func _show(mesh: Mesh, at: Vector3) -> Node3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.position = at
	add_child(shown)
	return shown


## Two things that hang side by side knock against each other.
func _bump(a: Cord, b: Cord, delta: float) -> void:
	if a.girth <= 0.0 or b.girth <= 0.0:
		return
	var way := b.points[-1] - a.points[-1]
	var least := a.girth + b.girth
	if way.length() < least and way.length() > 0.001:
		var fix := way.normalized() * (least - way.length()) * 0.5
		a.nudge(-fix, delta)
		b.nudge(fix, delta)
