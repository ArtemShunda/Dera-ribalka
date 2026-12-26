class_name FishingRod
extends Node3D
## Hold "cast" to charge, release to throw the bobber where the camera looks, press again to reel in.

## The bobber has landed on the water and is ready for fish.
signal landed(position: Vector3)
## The bobber is back at the rod.
signal reeled_in

enum State { IDLE, CHARGING, FLYING, FLOATING, REELING }

@export var min_distance := 4.0
@export var max_distance := 18.0
## Seconds to reach a full-power cast.
@export var charge_time := 1.2
@export var throw_speed := 14.0
@export var reel_speed := 9.0
## The boat drags the bobber along when it gets further away than this.
@export var line_length := 22.0

const REST_ANGLE := deg_to_rad(-40.0)
const CHARGE_ANGLE := deg_to_rad(35.0)
const THROW_ANGLE := deg_to_rad(-75.0)
const LINE_SEGMENTS := 16

var state := State.IDLE
## Nobody fishes from a boat under way. See Boat.
var is_boat_still := true
var _cast_pressed := false
var _charge := 0.0
var _flight := 0.0
var _flight_time := 1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _line_mesh := ImmediateMesh.new()

@onready var _pivot: Node3D = $Pivot
@onready var _tip: Node3D = $Pivot/Tip
@onready var _bobber: Node3D = $Bobber
@onready var _marker: Node3D = $Marker
@onready var _line: MeshInstance3D = $Line
@onready var _splash: CPUParticles3D = $Splash
@onready var _cast_sound: AudioStreamPlayer = $CastSound
@onready var _splash_sound: AudioStreamPlayer3D = $Splash/SplashSound
@onready var _reel_sound: AudioStreamPlayer = $ReelSound
@onready var _sea: Sea = get_tree().get_first_node_in_group("sea")


func _ready() -> void:
	for player: Node in [_cast_sound, _splash_sound, _reel_sound]:
		SoundGroups.assign(player, SoundGroups.FISHING)
	_line.mesh = _line_mesh
	Climate.follow_daylight(_line.material_override)
	_line.global_transform = Transform3D.IDENTITY
	_pivot.rotation.x = REST_ANGLE
	_bobber.hide()
	_marker.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cast"):
		_cast_pressed = true


func _physics_process(delta: float) -> void:
	if _sea == null:
		return
	match state:
		State.IDLE:
			if _cast_pressed and is_boat_still:
				_charge = 0.0
				state = State.CHARGING
			elif _cast_pressed:
				var hud := get_tree().get_first_node_in_group("hud") as Hud
				if hud:
					hud.tell("Stop the boat to fish")
		State.CHARGING:
			_charge_up(delta)
		State.FLYING:
			_fly(delta)
		State.FLOATING:
			_drift()
			if _cast_pressed:
				bring_in()
		State.REELING:
			_reel(delta)
	_cast_pressed = false
	_pose_rod(delta)


func _process(_delta: float) -> void:
	_draw_line()


## Ends the fishing: gives up a cast that has not been thrown yet, or reels in the line.
func bring_in() -> void:
	if state == State.CHARGING:
		_marker.hide()
		state = State.IDLE
	elif state == State.FLOATING:
		state = State.REELING
		_reel_sound.play()


## The way the rod points, seen from the hull.
func facing() -> float:
	return _pivot.rotation.y


## How far the rod leans back; negative is forward.
func lean() -> float:
	return _pivot.rotation.x


## A point on the rod, this far up from its end, seen from this node.
func grip(distance: float) -> Vector3:
	return _pivot.transform * Vector3(0, distance, 0)


## Throws the bobber so that it lands at a point on the sea.
func cast_to(point: Vector3) -> void:
	_from = _tip.global_position
	_to = point
	_flight = 0.0
	_flight_time = maxf(_from.distance_to(point) / throw_speed, 0.35)
	_bobber.global_position = _from
	_bobber.reset_physics_interpolation()
	_bobber.show()
	_marker.hide()
	_play_varied(_cast_sound)
	state = State.FLYING


func _charge_up(delta: float) -> void:
	_charge = minf(_charge + delta / charge_time, 1.0)
	var reach := lerpf(min_distance, max_distance, _charge)
	var target := global_position + _aim_direction() * reach
	# Never cast onto an island: stop at its shore.
	while reach > 1.0 and _sea.is_land(target):
		reach -= 0.5
		target = global_position + _aim_direction() * reach
	target.y = _sea.get_height(target)
	_marker.global_position = target + Vector3.UP * 0.08
	if not _marker.visible:
		_marker.show()
		_marker.reset_physics_interpolation()
	if not Input.is_action_pressed("cast"):
		cast_to(target)


## Flat direction the camera is looking in.
func _aim_direction() -> Vector3:
	var direction := -get_viewport().get_camera_3d().global_basis.z
	direction.y = 0.0
	return direction.normalized()


func _fly(delta: float) -> void:
	_flight = minf(_flight + delta / _flight_time, 1.0)
	_to.y = _sea.get_height(_to)
	var spot := _from.lerp(_to, _flight)
	spot.y += 4.0 * _flight * (1.0 - _flight) * (0.8 + _from.distance_to(_to) * 0.12)
	_bobber.global_position = spot
	if _flight >= 1.0:
		state = State.FLOATING
		_splash.global_position = _to
		_splash.restart()
		_play_varied(_splash_sound)
		landed.emit(_to)


func _drift() -> void:
	var spot := _bobber.global_position
	var away := spot - global_position
	away.y = 0.0
	if away.length() > line_length:
		away = away.normalized() * line_length
		spot = global_position + away
	spot.y = _sea.get_height(spot)
	_bobber.global_position = spot


func _reel(delta: float) -> void:
	var tip := _tip.global_position
	var spot := _bobber.global_position.move_toward(tip, reel_speed * delta)
	# Skim along the water, then lift out next to the boat.
	var flat_distance := Vector2(tip.x - spot.x, tip.z - spot.z).length()
	if flat_distance > 1.5:
		spot.y = _sea.get_height(spot)
	_bobber.global_position = spot
	if spot.distance_to(tip) < 0.3:
		_bobber.hide()
		_reel_sound.stop()
		state = State.IDLE
		reeled_in.emit()


## Plays a sound at a slightly different pitch each time, so repeats don't feel canned.
func _play_varied(player: Node) -> void:
	player.pitch_scale = randf_range(0.92, 1.08)
	player.play()


func _pose_rod(delta: float) -> void:
	var angle := REST_ANGLE
	var response := 8.0
	match state:
		State.CHARGING:
			angle = lerpf(REST_ANGLE, CHARGE_ANGLE, _charge)
		State.FLYING:
			angle = THROW_ANGLE
			response = 18.0
	_pivot.rotation.x = lerp_angle(_pivot.rotation.x, angle, 1.0 - exp(-response * delta))

	# Point the rod at the marker or bobber; at rest it leans out over the stern.
	var yaw := PI
	if state != State.IDLE:
		var focus := _marker.global_position if state == State.CHARGING else _bobber.global_position
		var local := to_local(focus)
		if Vector2(local.x, local.z).length() > 0.5:
			yaw = atan2(-local.x, -local.z)
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, yaw, 1.0 - exp(-10.0 * delta))


func _draw_line() -> void:
	_line_mesh.clear_surfaces()
	if _sea == null or not _bobber.visible:
		return
	var start := _tip.get_global_transform_interpolated().origin
	var end := _bobber.get_global_transform_interpolated().origin + Vector3.UP * 0.18
	var sag := 0.15 if state == State.REELING else minf(start.distance_to(end) * 0.08, 1.2)
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in LINE_SEGMENTS + 1:
		var t := float(i) / LINE_SEGMENTS
		var spot := start.lerp(end, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		# Slack line rests on the water instead of sinking.
		spot.y = maxf(spot.y, _sea.get_drawn_height(spot) + 0.04)
		_line_mesh.surface_add_vertex(spot)
	_line_mesh.surface_end()
