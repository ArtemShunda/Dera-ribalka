class_name Explorer
extends CharacterBody3D
## The player on foot, in first person.

@export var walk_speed := 5.0
@export var run_speed := 9.0
@export var acceleration := 9.0
@export var jump_speed := 5.0
@export var gravity := 14.0
@export var eye_height := 1.65
@export var capture_on_start := true

@export_group("Mouse")
## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.12
@export var invert_y := false

@export_group("Steps")
@export var step_length := 2.1
## How far the view dips with every step, in metres.
@export var head_bob := 0.045

var level: IslandLevel
var _yaw := 0.0
var _pitch := 0.0
var _walked := 0.0
var _bob := 0.0
var _eyes_y := 0.0
var _steps := 0
var _time := 0.0
var _body := PlayerBody.new()
var _body_yaw := 0.0
## How much the body walks, runs and hangs in the air, from 0 to 1.
var _moving := 0.0
var _running := 0.0
var _in_air := 0.0

@onready var _camera: Camera3D = $Camera
@onready var _soft_step: AudioStreamPlayer = $SoftStep
@onready var _wood_step: AudioStreamPlayer = $WoodStep


func _ready() -> void:
	GameInput.ensure()
	_body.top_level = true
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	_body.hide_head()
	SoundGroups.assign(_soft_step, SoundGroups.STEPS)
	SoundGroups.assign(_wood_step, SoundGroups.STEPS)
	if capture_on_start:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Moves the player somewhere, looking in a direction (radians).
func place(spot: Vector3, yaw: float) -> void:
	global_position = spot
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = 0.0
	_eyes_y = spot.y
	_body_yaw = yaw


func _input(event: InputEvent) -> void:
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and locked:
		turn(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed and not locked \
			and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


## Turns the view by a mouse movement in pixels.
func turn(pixels: Vector2) -> void:
	var angle := pixels * deg_to_rad(sensitivity)
	_yaw = wrapf(_yaw - angle.x, -PI, PI)
	_pitch = clampf(_pitch + (angle.y if invert_y else -angle.y), deg_to_rad(-85.0), deg_to_rad(85.0))


func _physics_process(delta: float) -> void:
	var wish := Input.get_vector("turn_left", "turn_right", "move_forward", "move_back")
	var speed := run_speed if Input.is_action_pressed(GameInput.RUN) else walk_speed
	var target := Basis(Vector3.UP, _yaw) * Vector3(wish.x, 0.0, wish.y) * speed
	var weight := 1.0 - exp(-(acceleration if is_on_floor() else acceleration * 0.25) * delta)
	velocity.x = lerpf(velocity.x, target.x, weight)
	velocity.z = lerpf(velocity.z, target.z, weight)
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed(GameInput.JUMP):
		velocity.y = jump_speed

	var before := global_position
	move_and_slide()
	_stay_ashore(before)
	_step(Vector2(global_position.x - before.x, global_position.z - before.z).length())


# Runs every drawn frame (not every physics tick) so mouse movement feels immediate.
func _process(delta: float) -> void:
	var feet := get_global_transform_interpolated().origin
	# Small ledges are smoothed out, falls are not.
	_eyes_y = lerpf(_eyes_y, feet.y, 1.0 - exp(-22.0 * delta))
	_eyes_y = clampf(_eyes_y, feet.y - 0.4, feet.y + 0.4)
	_camera.global_position = Vector3(feet.x, _eyes_y + eye_height + _bob, feet.z)
	_camera.global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	_move_body(delta, Vector3(feet.x, _eyes_y, feet.z))


## Walks the body under the camera, so that looking down shows the coat and boots.
func _move_body(delta: float, feet: Vector3) -> void:
	_time += delta
	var speed := Vector2(velocity.x, velocity.z).length()
	_moving = move_toward(_moving, clampf(speed / walk_speed * 1.4, 0.0, 1.0), delta * 6.0)
	_running = move_toward(_running, clampf((speed - walk_speed) / (run_speed - walk_speed), 0.0, 1.0), delta * 4.0)
	_in_air = move_toward(_in_air, 0.0 if is_on_floor() else 1.0, delta * 7.0)
	# On the spot, the feet only follow once the head has turned far enough.
	var turned := angle_difference(_body_yaw, _yaw)
	if _moving > 0.1 or absf(turned) > 0.8:
		_body_yaw = lerp_angle(_body_yaw, _yaw, 1.0 - exp(-10.0 * delta))
	var pose := BodyPose.mix(BodyPose.stand(_time), BodyPose.walk(_steps + _walked / step_length, 0.45 + 0.55 * _running), _moving)
	pose = BodyPose.mix(pose, BodyPose.jump(clampf(velocity.y / jump_speed, -1.0, 1.0)), smoothstep(0.0, 1.0, _in_air))
	# The camera sits where the eyes are, a little ahead of the neck.
	_body.global_transform = Transform3D(Basis(Vector3.UP, _body_yaw), feet)
	_body.global_position += _body.global_basis.z * (0.2 - pose.spine.x * 0.5)
	_body.apply(pose)


## Stops at deep water, sliding along its edge.
func _stay_ashore(before: Vector3) -> void:
	if level == null or level.is_walkable(global_position):
		return
	var now := global_position
	for spot: Vector3 in [Vector3(now.x, now.y, before.z), Vector3(before.x, now.y, now.z)]:
		if level.is_walkable(spot):
			global_position = spot
			return
	global_position = Vector3(before.x, now.y, before.z)
	velocity.x = 0.0
	velocity.z = 0.0


func _step(distance: float) -> void:
	if not is_on_floor():
		return
	_walked += distance
	_bob = -absf(sin(_walked / step_length * PI)) * head_bob
	if _walked < step_length:
		return
	_walked = fmod(_walked, step_length)
	_steps += 1
	var on_wood := level != null and level.is_on_jetty(global_position)
	var player := _wood_step if on_wood else _soft_step
	player.pitch_scale = randf_range(0.88, 1.12)
	player.play()
