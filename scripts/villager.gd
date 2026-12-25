class_name Villager
extends Node3D
## Somebody who lives on an island. They go about their work, look up when the player comes near,
## and have a few things to say. Trading with them will come later.

enum Work { MIND_THE_SHOP, HAMMER }

const TALKING_DISTANCE := 4.0
## They look at the player from this far away.
const NOTICING_DISTANCE := 7.0

## What the player calls them, after "the".
var title := ""
var _lines: Array[String] = []
var _work := Work.MIND_THE_SHOP
var _body := PlayerBody.new()
var _hammer: MeshInstance3D
var _next_line := 0
var _time := randf() * 20.0
## 1 while the player is near.
var _attention := 0.0
var _is_noticing := false
## The way to the player, in radians from straight ahead.
var _toward := 0.0


## The old man who keeps the fish shop.
static func fishmonger() -> Villager:
	var who := Villager.new()
	who.title = "old fisherman"
	who._lines = [
		"Come in, come in. Mind the wet floor.",
		"Sixty years I went out in all weathers. Now the fish come to me.",
		"New to fishing? Try the lake first. The perch there forgive a clumsy hand.",
		"Bring me your catch one day, and I'll give you a fair price for it.",
	]
	who._dress({ "skin": 1, "hair": 1, "hair_color": 6, "beard": 4, "hat": 4, "hat_color": 4, "top": 1, "top_color": 4, "trousers": 7, "boots": 10 })
	return who


## The one who builds and mends the boats.
static func builder() -> Villager:
	var who := Villager.new()
	who.title = "boat builder"
	who._work = Work.HAMMER
	who._lines = [
		"Careful, the tar is still wet.",
		"That cutter on the slip? Finest hull I ever laid. She only needs an owner.",
		"Rowing keeps you warm, but an engine gets you home before the storm.",
		"Come back when you have some coins to spare. We'll find you a proper boat.",
	]
	who._dress({ "skin": 2, "hair": 3, "hair_color": 3, "beard": 1, "hat": 3, "hat_color": 7, "top": 3, "top_color": 5, "trousers": 7, "boots": 7 })
	who._hammer = MeshInstance3D.new()
	who._hammer.mesh = _hammer_mesh()
	who._body.add_child(who._hammer)
	return who


func _init() -> void:
	add_child(_body)
	# They are moved in _process, and Godot would smooth that a second time.
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Whether the player can talk to them now.
func can_talk() -> bool:
	return true


func next_line() -> String:
	var line := _lines[_next_line]
	_next_line = (_next_line + 1) % _lines.size()
	return line


## Tells them where the player is.
func notice(player: Vector3) -> void:
	var way := to_local(player)
	_is_noticing = way.length() < NOTICING_DISTANCE
	if _is_noticing:
		_toward = atan2(-way.x, -way.z)


func _process(delta: float) -> void:
	_time += delta
	_attention = move_toward(_attention, 1.0 if _is_noticing else 0.0, delta * 1.6)
	var attention := smoothstep(0.0, 1.0, _attention)
	var pose := BodyPose.stand(_time)
	match _work:
		Work.MIND_THE_SHOP:
			# Hands on the counter, a little bent with age.
			pose.spine.x -= 0.12
			if fmod(_time, 17.0) > 12.0:
				pose = BodyPose.mix(pose, BodyPose.gesture(3, _time), smoothstep(12.0, 12.6, fmod(_time, 17.0)) * (1.0 - smoothstep(16.2, 17.0, fmod(_time, 17.0))))
		Work.HAMMER:
			pose = BodyPose.mix(_hammering(), pose, attention)
	# The head turns first, and the rest of the body follows a little.
	var turn := clampf(_toward, -1.9, 1.9) * attention
	pose.head.y = lerpf(pose.head.y, turn * 0.45, attention)
	pose.spine.y += turn * 0.3
	_body.rotation.y = turn * 0.25
	_body.apply(pose)
	if _hammer:
		_hammer.position = _body.palm(1)
		_hammer.rotation.x = -0.5 + (_swing() * 1.1) * (1.0 - attention) - 0.6 * attention


## From 0 when the hammer is down to 1 when it is up. Three blows, then a rest.
func _swing() -> float:
	var beat := fmod(_time, 4.2)
	if beat > 2.4:
		return 0.15
	return pow(absf(sin(beat / 0.8 * PI)), 0.7)


func _hammering() -> BodyPose:
	var pose := BodyPose.stand(_time)
	var up := _swing()
	pose.spine = Vector3(-0.28 + up * 0.1, -0.1, 0)
	pose.head = Vector3(-0.3, 0.0, 0)
	pose.hands[0] = Vector3(-0.24, 0.98, -0.48)
	pose.hands[1] = Vector3(0.2, 1.02 + up * 0.36, -0.42 + up * 0.08)
	return pose


func _dress(choices: Dictionary) -> void:
	var look := PlayerLook.new()
	for part: String in choices:
		look.choose(part, choices[part])
	_body.look = look


## Held at the end of the handle, with the head ahead of the hand.
static func _hammer_mesh() -> ArrayMesh:
	var made := LowPoly.new(180)
	made.beam(Vector3(0, 0, 0.08), Vector3(0, 0, -0.3), 0.017, Houses.PALE_WOOD, -1.0, 5)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -0.29)), Vector3(0.05, 0.16, 0.055), Houses.IRON * 1.4)
	return made.build()
