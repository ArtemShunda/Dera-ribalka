class_name Gulls
extends Node3D
## Gulls over a harbour. Some glide in circles, others sit on posts until somebody comes near.
## At night all that have no post fly away.

const CALLS: Array[AudioStream] = [preload("res://assets/audio/gull_1.ogg"), preload("res://assets/audio/gull_2.ogg"), preload("res://assets/audio/gull_3.ogg")]
const FLEEING_DISTANCE := 7.0
const AWAKE := Vector2(5.0, 20.6)

class Gull:
	var node := Node3D.new()
	var head := MeshInstance3D.new()
	var wings: Array[MeshInstance3D] = []
	var tips: Array[MeshInstance3D] = []
	var folded: Array[MeshInstance3D] = []
	var legs := MeshInstance3D.new()
	## Where it sits when it is not flying.
	var post: Variant = null
	## 0 when sitting, 1 when circling.
	var aloft := 1.0
	var is_flying := true
	var rest := 0.0
	var angle := randf() * TAU
	var radius := 1.0
	var height := 1.0
	var turn := 1.0
	var time := randf() * 20.0
	## 1 while beating its wings, 0 while gliding.
	var effort := 0.0
	## Where it looks while it sits.
	var gaze := 0.0

var _gulls: Array[Gull] = []
var _open_eyes := Animals.gull_head()
var _shut_eyes := Animals.gull_head(true)
var _size := 1.0
var _call: AudioStreamPlayer3D
var _next_call := randf_range(3.0, 10.0)
var _player := Vector3(0, -1000, 0)
## Grows at dusk, when they leave.
var _away := 0.0


## Circles around "middle". Everything is "size" times as large, posts are where some of them sit.
func _init(middle: Vector3, size: float, count: int, posts: PackedVector3Array) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = middle
	_size = size
	var body_mesh := Animals.gull_body()
	var legs_mesh := Animals.gull_legs()
	var wing_meshes: Array[ArrayMesh] = [Animals.gull_wing(-1.0), Animals.gull_wing(1.0)]
	var tip_meshes: Array[ArrayMesh] = [Animals.gull_wing_tip(-1.0), Animals.gull_wing_tip(1.0)]
	var folded_meshes: Array[ArrayMesh] = [Animals.gull_folded_wing(-1.0), Animals.gull_folded_wing(1.0)]
	for i in count + posts.size():
		var gull := Gull.new()
		gull.radius = randf_range(9.0, 20.0) * size
		gull.height = randf_range(8.0, 15.0) * size
		gull.turn = 1.0 if i % 3 else -1.0
		if i < posts.size():
			gull.post = posts[i] - middle
			gull.aloft = 0.0
			gull.is_flying = false
			gull.node.rotation.y = randf() * TAU
		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		gull.node.add_child(body)
		gull.head.mesh = _open_eyes
		gull.node.add_child(gull.head)
		gull.legs.mesh = legs_mesh
		gull.legs.position = Vector3(0, 0.1, 0)
		gull.node.add_child(gull.legs)
		for k in 2:
			var side := k * 2.0 - 1.0
			var wing := MeshInstance3D.new()
			wing.mesh = wing_meshes[k]
			wing.position = Vector3(side * 0.04, 0.155, -0.02)
			gull.node.add_child(wing)
			gull.wings.append(wing)
			var tip := MeshInstance3D.new()
			tip.mesh = tip_meshes[k]
			tip.position = Vector3(side * Animals.GULL_ELBOW, 0, 0)
			wing.add_child(tip)
			gull.tips.append(tip)
			var folded := MeshInstance3D.new()
			folded.mesh = folded_meshes[k]
			gull.node.add_child(folded)
			gull.folded.append(folded)
		gull.node.scale = Vector3.ONE * size
		add_child(gull.node)
		_gulls.append(gull)
	_away = 0.0 if _is_day() else 1.0
	_call = AudioStreamPlayer3D.new()
	_call.max_distance = 95.0
	_call.unit_size = 14.0
	_call.volume_db = -19.0
	add_child(_call)


func _ready() -> void:
	SoundGroups.assign(_call, SoundGroups.VILLAGE)


## Tells them where the player is.
func notice(player: Vector3) -> void:
	_player = player


func _is_day() -> bool:
	return Climate.hour > AWAKE.x and Climate.hour < AWAKE.y and Climate.chop < 0.6


func _process(delta: float) -> void:
	_away = move_toward(_away, 0.0 if _is_day() else 1.0, delta / 14.0)
	for gull in _gulls:
		_fly(gull, delta)
	_next_call -= delta
	if _next_call < 0.0:
		_next_call = randf_range(14.0, 42.0)
		if _is_day() and Climate.rain < 0.3:
			var gull := _gulls[randi() % _gulls.size()]
			_call.position = gull.node.position
			_call.stream = CALLS[randi() % CALLS.size()]
			_call.pitch_scale = randf_range(0.92, 1.08)
			_call.play()


func _fly(gull: Gull, delta: float) -> void:
	gull.time += delta
	var is_resident := gull.post != null
	gull.node.visible = is_resident or _away < 0.99
	if not gull.node.visible:
		return
	if is_resident:
		var post: Vector3 = gull.post
		var is_scared := (post + global_position).distance_to(_player) < FLEEING_DISTANCE
		gull.rest -= delta
		if gull.is_flying and gull.rest < 0.0 and not is_scared:
			gull.is_flying = false
		elif not gull.is_flying and is_scared:
			if gull.aloft < 0.1:
				var flat := post - Vector3(_player.x, post.y, _player.z) + global_position * Vector3(1, 0, 1)
				gull.angle = atan2(flat.z, flat.x)
			gull.is_flying = true
			gull.rest = randf_range(18.0, 40.0)
		gull.aloft = move_toward(gull.aloft, 1.0 if gull.is_flying else 0.0, delta / (3.0 if gull.is_flying else 5.0))
	var wide := gull.radius * (1.0 + _away * 9.0 * (0.0 if is_resident else 1.0))
	gull.angle += gull.turn * 6.2 * _size / gull.radius * delta
	var before := gull.node.position
	var circle := Vector3(cos(gull.angle) * wide, gull.height + sin(gull.time * 0.45) * 1.2 * _size, sin(gull.angle) * wide)
	if gull.aloft <= 0.0:
		gull.node.position = gull.post
		gull.node.rotation = Vector3(0, gull.node.rotation.y + sin(gull.time * 0.6) * 0.1 * delta, 0)
	else:
		var ease_in := smoothstep(0.0, 1.0, gull.aloft)
		gull.node.position = circle if gull.post == null else (gull.post as Vector3).lerp(circle, ease_in) + Vector3.UP * sin(ease_in * PI) * 0.8
		var way := gull.node.position - before
		if delta > 0.0 and way.length() > 0.0001 and before != Vector3.ZERO:
			var level := Vector2(way.x, way.z).length()
			var weight := 1.0 - exp(-5.0 * delta)
			gull.node.rotation.y = lerp_angle(gull.node.rotation.y, atan2(-way.x, -way.z), weight)
			gull.node.rotation.x = lerpf(gull.node.rotation.x, clampf(atan2(way.y, level), -0.5, 0.5), weight)
			gull.node.rotation.z = lerpf(gull.node.rotation.z, 0.3 * gull.turn * -1.0 * ease_in, weight)
	var is_up := gull.aloft > 0.0
	# Sitting it holds its head up and looks around, flying it stretches its neck and tucks its legs away.
	var flight := smoothstep(0.0, 0.15, gull.aloft)
	var look := sin(floorf(gull.time / 2.3) * 12.9898) * 1.15
	gull.gaze = lerpf(gull.gaze, look, 1.0 - exp(-7.0 * delta))
	gull.head.position = Vector3(0, 0.145, -0.1).lerp(Vector3(0, 0.13, -0.118), flight)
	gull.head.rotation = Vector3(-0.24 * flight, gull.gaze * (1.0 - flight), 0)
	gull.head.mesh = _shut_eyes if Animals.is_blinking(gull.time) else _open_eyes
	gull.legs.rotation.x = -1.45 * flight
	# The wings open in the first moments and fold in the last.
	var spread := smoothstep(0.0, 0.1, gull.aloft)
	for i in 2:
		gull.wings[i].visible = is_up
		gull.folded[i].visible = spread < 0.5
	if is_up:
		# A few beats, then a long glide. Taking off and landing is hard work.
		var is_beating := gull.aloft < 0.95 or fmod(gull.time, 9.0) < 1.7
		gull.effort = move_toward(gull.effort, 1.0 if is_beating else 0.0, delta * 2.5)
		var beat := sin(gull.time * 14.0) * 0.55 * gull.effort + 0.2
		# The outer half follows later, and hangs a little while gliding.
		var bend := sin(gull.time * 14.0 - 1.1) * 0.5 * gull.effort - 0.24
		for i in 2:
			var side := i * 2.0 - 1.0
			gull.wings[i].rotation = Vector3(0, -side * 1.1 * (1.0 - spread), side * beat)
			gull.wings[i].scale = Vector3(lerpf(0.2, 1.0, spread), 1, 1)
			gull.tips[i].rotation = Vector3(0, -side * 0.12 * gull.effort, side * bend)
