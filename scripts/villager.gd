class_name Villager
extends Node3D
## Somebody who lives on an island. They go about their work, look up when the player comes near,
## and have a few things to say. Trading with them will come later.

enum Work { MIND_THE_SHOP, HAMMER }

const TALKING_DISTANCE := 4.0
## They look at the player from this far away.
const NOTICING_DISTANCE := 7.0
## From this far away nobody sees them come to work or leave.
const UNSEEN := 24.0
## Where the right hand rests on the counter of the fish shop, seen from its keeper.
const COUNTER := Vector3(0.27, 1.07, -0.56)

## What the player calls them, after "the".
var title := ""
## Painted for the dialogue window. These are large, so it is only fetched when the player comes
## near, and forgotten when they leave.
var portrait: Texture2D:
	get:
		if portrait == null:
			var path := Cast.portrait_path(title)
			if path:
				portrait = ResourceLoader.load_threaded_get(path) if _is_fetching else load(path)
			_is_fetching = false
		return portrait
var _is_fetching := false
## While they talk to the player they stay where they are.
var is_in_conversation := false
## When they are at work, in hours. Otherwise they are at home, see Home.
var hours := Vector2(0.0, 24.0)
var is_away := false
## Blocks the player where they stand.
var post: CollisionShape3D
## Said once, before the usual lines, and what they do for the player after that: called with the Hud. See Favours.
var news: Array[String] = []
var favour := Callable()
var _lines: Array[String] = []
var _work := Work.MIND_THE_SHOP
var _body: FolkBody
## How far they bend forward when they stand.
var _stoop := 0.0
var _hammer: MeshInstance3D
var _next_line := 0
var _time := randf() * 20.0
## Seconds since they last began to say something, and since the player came in sight.
var _since_word := INF
var _since_sight := INF
## 1 while the player is near.
var _attention := 0.0
var _is_noticing := false
var _was_noticed := false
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
	who.hours = Vector2(5.8, 21.0)
	who._become_one_of("old fisherman")
	return who


## The one who builds and mends the boats.
static func builder() -> Villager:
	var who := Villager.new()
	who._work = Work.HAMMER
	who.hours = Vector2(6.6, 19.6)
	who._lines = [
		"Careful, the tar is still wet.",
		"That cutter on the slip? Finest hull I ever laid. She only needs an owner.",
		"Rowing keeps you warm, but an engine gets you home before the storm.",
		"Come back when you have some coins to spare. We'll find you a proper boat.",
	]
	who._become_one_of("boat builder")
	who._hammer = MeshInstance3D.new()
	who._hammer.mesh = _hammer_mesh()
	who._body.add_child(who._hammer)
	return who


## Whether the player can talk to them now.
func can_talk() -> bool:
	return not is_away


## Whether they should be out of their house at this hour and in this weather.
func should_be_out() -> bool:
	return Climate.hour > hours.x and Climate.hour < hours.y


func is_at_home() -> bool:
	return is_away


## They come and go while nobody is looking.
func go_home(is_home: bool) -> void:
	is_away = is_home
	visible = not is_home
	if post:
		post.set_deferred("disabled", is_home)


## For a house that the player has just left.
func come_from_home(is_home: bool, _seconds: float) -> void:
	go_home(is_home)


## Goes on with their day after the player was in a house for so many seconds.
func catch_up(_seconds: float) -> void:
	go_home(not should_be_out())


func next_line() -> String:
	if not news.is_empty():
		_since_word = 0.0
		return news.pop_front()
	var line := _lines[_next_line]
	_next_line = (_next_line + 1) % _lines.size()
	_since_word = 0.0
	return line


## How many lines are left until they begin again from the first.
func lines_left() -> int:
	if not news.is_empty():
		return news.size()
	return _lines.size() - _next_line


## The middle of their face in the world, for whoever looks at them.
func face() -> Vector3:
	return _body.global_transform * _body.head_place() * Vector3(0, 0.16, 0)


## Tells them where the player is.
func notice(player: Vector3) -> void:
	var way := to_local(player)
	if should_be_out() == is_away and (way.length() > UNSEEN or not _was_noticed):
		go_home(not is_away)
	_was_noticed = true
	if is_away:
		_is_noticing = false
		return
	var was_noticing := _is_noticing
	_is_noticing = way.length() < NOTICING_DISTANCE
	if _is_noticing and not was_noticing:
		_since_sight = 0.0
		var path := Cast.portrait_path(title)
		if path and not _is_fetching:
			_is_fetching = ResourceLoader.load_threaded_request(path) == OK
	elif was_noticing and not _is_noticing:
		if _is_fetching and ResourceLoader.load_threaded_get_status(Cast.portrait_path(title)) == ResourceLoader.THREAD_LOAD_LOADED:
			# Fetched, but they never talked: collect it, so that it can go.
			ResourceLoader.load_threaded_get(Cast.portrait_path(title))
			_is_fetching = false
		portrait = null
	if _is_noticing:
		_toward = atan2(-way.x, -way.z)


func _process(delta: float) -> void:
	_time += delta
	_since_word += delta
	_since_sight += delta
	_attention = move_toward(_attention, 1.0 if _is_noticing else 0.0, delta * 1.6)
	var attention := smoothstep(0.0, 1.0, _attention)
	var pose := BodyPose.stand(_time)
	match _work:
		Work.MIND_THE_SHOP:
			pose = _behind_the_counter(attention)
		Work.HAMMER:
			var hammer_down := pose
			hammer_down.point(1, _hammer_way(attention), Vector3(-0.1, -1, -0.15), 1.2)
			pose = BodyPose.mix(_hammering(), hammer_down, attention)
			_talk_with_hand(pose, 0)
	# The head turns first, and the rest of the body follows a little.
	var turn := clampf(_toward, -1.9, 1.9) * attention
	pose.head.y = lerpf(pose.head.y, turn * 0.45, attention)
	_body.gaze = _glance(turn - pose.head.y - turn * 0.55, attention)
	pose.spine.y += turn * 0.3
	_body.rotation.y = turn * 0.25
	_body.apply(pose, delta)
	if _hammer:
		_hammer.position = _body.palm(1)
		_hammer.basis = Basis.looking_at(_hammer_way(attention), Vector3.UP)


## An old man at work: he leans on the counter, strokes his beard, waves when somebody comes in
## and talks with one hand.
func _behind_the_counter(attention: float) -> BodyPose:
	var pose := BodyPose.stand(_time)
	var breath := sin(_time * 1.5)
	pose.hips = Vector3(sin(_time * 0.35) * 0.02, BodyPose.HIP_HEIGHT - 0.025 + breath * 0.003, -0.05)
	pose.spine = Vector3(-0.2 + breath * 0.012 + attention * 0.05, 0, -sin(_time * 0.35) * 0.03)
	pose.head = Vector3(-0.1 * (1.0 - attention) + breath * 0.008, sin(_time * 0.23) * 0.25 * (1.0 - attention), 0)
	pose.feet = [Vector3(-0.13, 0, 0.03), Vector3(0.14, 0, -0.07)]
	for i in 2:
		pose.lean_on(i, COUNTER * Vector3(i * 2 - 1, 1, 1))
	# Deep in thought, while nobody is there.
	var thought := fmod(_time, 16.0)
	var musing := smoothstep(7.0, 8.0, thought) * (1.0 - smoothstep(13.0, 14.0, thought)) * (1.0 - attention)
	if musing > 0.0:
		var part := fposmod(_time * 0.45, 1.0)
		var stroke := smoothstep(0.0, 0.65, part) * (1.0 - smoothstep(0.65, 1.0, part))
		_raise_hand(pose, musing, Vector3(0.035, 1.4 - 0.1 * stroke, -0.34), Vector3(-0.75, 0.65, 0.1), Vector3(-0.1, 0.35, 0.9), 0.5)
		pose.elbows[1] = musing
		pose.head += Vector3(-0.08, 0.12, 0.05) * musing
	# A short wave for whoever comes in.
	var wave := smoothstep(0.4, 1.0, _since_sight) * (1.0 - smoothstep(2.3, 3.0, _since_sight))
	if wave > 0.0:
		var swing := sin(_since_sight * 9.0)
		_raise_hand(pose, wave, Vector3(0.36 + swing * 0.03, 1.55, -0.22), Vector3(0.12 + swing * 0.28, 1, 0), Vector3(-1, 0.1, 0), 0.05)
		pose.head.z -= 0.07 * wave
	_talk_with_hand(pose, 1)
	return pose


## An open hand while they talk, and a nod.
func _talk_with_hand(pose: BodyPose, side: int) -> void:
	var talk := smoothstep(0.0, 0.4, _since_word) * (1.0 - smoothstep(3.2, 4.0, _since_word))
	if talk <= 0.0:
		return
	var beat := sin(_since_word * 4.2)
	_raise_hand(pose, talk, Vector3(0.27, 1.24 + beat * 0.035, -0.42), Vector3(0.1, 0.25, -1), Vector3(0.75, 0.6, 0), 0.2, side)
	pose.head += Vector3(sin(_since_word * 5.0) * 0.05, 0, sin(_since_word * 2.1) * 0.04) * talk


## Described for the right hand; the left one mirrors it.
func _raise_hand(pose: BodyPose, amount: float, spot: Vector3, fingers: Vector3, thumb: Vector3, curl: float, side := 1) -> void:
	var mirror := Vector3(side * 2 - 1, 1, 1)
	# In an arc over the edge of the counter, not through it.
	pose.hands[side] = pose.hands[side].lerp(spot * mirror, amount) + Vector3(0, 0.06, 0.05) * sin(amount * PI)
	pose.fingers[side] = pose.fingers[side].lerp(fingers.normalized() * mirror, amount)
	var from := pose.thumbs[side]
	pose.thumbs[side] = from.lerp(thumb.normalized() * mirror, amount) if from.length() < 0.9 else from.slerp(thumb.normalized() * mirror, amount)
	pose.curl[side] = lerpf(pose.curl[side], curl, amount)


## The eyes are faster than the head, and rest on the player. Alone, they wander.
func _glance(away: float, attention: float) -> Vector2:
	var step := floorf(_time / 1.7)
	var idle := Vector2(sin(step * 12.9) * 0.45, sin(step * 7.3) * 0.12 - 0.1)
	return idle.lerp(Vector2(away, 0.0), attention)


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
	pose.hands[0] = Vector3(-0.2, 1.0, -0.47)
	pose.point(0, Vector3(1, 0.2, 0.1), Vector3(0.35, 0.1, -1), 0.45)
	pose.hands[1] = Vector3(0.2, 1.02 + up * 0.36, -0.42 + up * 0.08)
	pose.point(1, _hammer_way(0.0), Vector3(-0.15, -0.55, -0.7), 1.2)
	return pose


## Where the head of the hammer points: up and down at work, and down while he looks up.
func _hammer_way(attention: float) -> Vector3:
	var angle := lerpf(-0.5 + _swing() * 1.1, -0.35, attention)
	return Vector3(0, sin(angle), -cos(angle))


func _become(body: FolkBody) -> void:
	_body = body
	# They are moved in _process, and Godot would smooth that a second time.
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)


## Somebody from the cast: the title says who.
func _become_one_of(who: String) -> void:
	title = who
	if who == "old fisherman":
		_become(Folk.old_fisherman())
		return
	var look := Cast.look(who)
	_stoop = look.traits.get("stoop", 0.0)
	_become(FolkBody.dressed(look))


## Held at the end of the handle, with the head ahead of the hand.
static func _hammer_mesh() -> ArrayMesh:
	var made := LowPoly.new(180)
	made.beam(Vector3(0, 0, 0.08), Vector3(0, 0, -0.3), 0.017, Houses.PALE_WOOD, -1.0, 5)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -0.29)), Vector3(0.05, 0.16, 0.055), Houses.IRON * 1.4)
	return made.build()
