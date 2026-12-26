class_name Explorer
extends CharacterBody3D
## The player on foot, seen through their own eyes or over the right shoulder.

@export var walk_speed := 5.0
@export var run_speed := 9.0
@export var acceleration := 9.0
## With a crate or a big fish in the arms. Nobody runs or jumps with that, but with a small one.
@export var carrying_speed := 3.6
@export var crouching_speed := 2.2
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

## While somebody talks to the player, the player stands still and looks at them.
const LISTENING_FOV := 50.0
## Seconds after which a player who hangs between boat and jetty is put back on firm ground.
const HELP_AFTER := 0.5
## They are seen right of the middle and above it, beside the portrait and over the words.
const LISTENING_AIM := Vector2(0.15, -0.09)

## How far the dot may be beside a person to talk to them: in metres, or further away as a share of the distance.
const LOOKING_ROOM := 0.45
const LOOKING_ANGLE := 0.2

## Seconds to lie down in a bed, or to get up again.
const LYING_TIME := 2.4

## Seconds to fall when it was too much, and how high the eyes are above the ground then.
const FALLING_TIME := 1.5
const FALLEN_EYES := 0.3

## Where the view from outside is, seen from the eyes: to the right, and back.
const SHOULDER := Vector2(0.75, 2.4)
## Seconds to change between the views.
const CHANGING_TIME := 0.35
## The view keeps this far from walls and the ground, and above water.
const VIEW_ROOM := 0.2
## How far the eyes come down in a crouch, how tall the player is then, and seconds to get there.
const CROUCH_DROP := 0.6
const CROUCHED_HEIGHT := 1.15
const CROUCHING_TIME := 0.22
## Crouching in the water, the eyes stay this far above it.
const DRY_EYES := 0.3
## How far the lantern in the hand shines, in metres.
const LANTERN_REACH := 10.0

## Whether the player is seen from outside. Kept from one level to the next.
static var from_outside := false

## Where the player walks: an IslandLevel or a HomeLevel.
var level: Node
var listening_to: Villager:
	set(who):
		if who == null and listening_to != null:
			# The key that ended the talk must not make the player jump.
			_until_free = 0.2
		listening_to = who
## What the player has in their arms, or null. See take().
var burden: Burden
## What the player has with them, and the thing from it that is seen in their right hand.
var satchel := Voyage.satchel
## How the player is. It is seen on the body, and slows them down.
var condition := Voyage.condition
var _has_collapsed := false
var _fallen := 0.0
## How much the body limps, holds its side and its stomach, from 0 to 1.
var _limping := 0.0
var _aching := 0.0
var _starved := 0.0
var _prop := MeshInstance3D.new()
var _prop_lamp := Lamp.new()
var _prop_yaw := 0.0
## How far the hand is raised with it: 0 to 1.
var _holding := 0.0
## The last place where the player stood safely, and for how long they have been somewhere impossible.
var _firm := Vector3.INF
## The same, but not on the boat, which moves.
var _shore := Vector3.INF
var _hanging := 0.0
var _until_free := 0.0
## How far the arms have closed around it: 0 to 1.
var _grasp := 0.0
## 1 while listening.
var _closeness := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _walked := 0.0
var _bob := 0.0
var _eyes_y := 0.0
var _steps := 0
var _time := 0.0
var _body := FolkBody.dressed(PlayerLook.mine())
var _body_yaw := 0.0
## How much the body walks, runs and hangs in the air, from 0 to 1.
var _moving := 0.0
var _running := 0.0
var _in_air := 0.0
## Where the body is heading as it sees it: x to the right, y ahead.
var _way := Vector2(0, 1)
## How far the hips turn towards the way.
var _twist := 0.0
## Steps taken while turning on the spot, and how much the body does that now.
var _turn_steps := 0.0
var _turning := 0.0
## The knees give after a fall.
var _landing := 0.0
var _fall_speed := 0.0
var _idle_time := 0.0
## 0 in the player's eyes, 1 over the shoulder, and how far out that is now, to the right and back.
var _outside := 0.0
var _reach := Vector2.ZERO
var _view_shape := SphereShape3D.new()
var _is_in_bed := false
## Whether the player crouches, whether the key for it was switched on, and how far down they are: 0 to 1.
var is_crouching := false
var _wants_crouch := false
var _crouch := 0.0
## The bed as somebody's place in it, see Rooms.beds, and how far the player lies in it: 0 to 1.
var _bed := Transform3D.IDENTITY
var _lying := 0.0

@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _height: float = (_collider.shape as CapsuleShape3D).height
@onready var _camera: Camera3D = $Camera
@onready var _usual_fov := _camera.fov
@onready var _soft_step: AudioStreamPlayer = $SoftStep
@onready var _wood_step: AudioStreamPlayer = $WoodStep
@onready var _step_volumes := { _soft_step: _soft_step.volume_linear, _wood_step: _wood_step.volume_linear }


func _ready() -> void:
	collision_mask |= BoatDeck.STEPS_LAYER
	GameInput.ensure()
	# It changes its height, and scenes share it.
	_collider.shape = _collider.shape.duplicate()
	_body.top_level = true
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	_body.hide_head()
	_body.add_to_group("my_body")
	add_to_group("explorer")
	_add_prop()
	_view_shape.radius = VIEW_ROOM
	_outside = 1.0 if from_outside else 0.0
	SoundGroups.assign(_soft_step, SoundGroups.STEPS)
	SoundGroups.assign(_wood_step, SoundGroups.STEPS)
	if capture_on_start:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Moves the player somewhere, looking in a direction (radians).
func place(spot: Vector3, yaw: float) -> void:
	global_position = spot
	_firm = spot
	_hanging = 0.0
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = 0.0
	_eyes_y = spot.y
	_body_yaw = yaw
	_has_collapsed = false
	_fallen = 0.0


func _input(event: InputEvent) -> void:
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and locked and listening_to == null and not _has_collapsed and not _is_in_bed and _lying <= 0.0:
		turn(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed and not locked \
			and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.VIEW) and not event.is_echo() and not _is_in_bed:
		from_outside = not from_outside
		get_viewport().set_input_as_handled()


## Where the player looks, over the ground.
func view() -> Vector3:
	return Basis(Vector3.UP, _yaw) * Vector3.FORWARD


func eyes() -> Vector3:
	return global_position + Vector3.UP * (eye_height - CROUCH_DROP * _crouch)


## Where the dot in the middle of the view points: from where, and in which direction.
func aim() -> Array[Vector3]:
	return [_camera.global_position, -_camera.global_basis.z]


## Whom the player looks at and can talk to within so many metres, or null. The dot does not have to be right
## on them, but nobody is talked to behind the player's back or through a wall.
func person_in_view(people: Array, reach: float) -> Villager:
	var ray := aim()
	var from := eyes()
	# From over the shoulder, the dot lies further to the right of whom the player faces.
	var room := LOOKING_ROOM + _reach.x * 0.6
	var chosen: Villager = null
	var best := 1.0
	for who: Villager in people:
		if who.global_position.distance_to(global_position) >= reach or not who.can_talk():
			continue
		var face := who.face()
		# Beside or behind the player, though perhaps in front of the view from outside.
		if view().dot(((face - from) * Vector3(1, 0, 1)).normalized()) < 0.5:
			continue
		var feet := Vector3(face.x, minf(who.global_position.y, face.y - 0.5), face.z)
		var far := ray[0] + ray[1] * (ray[0].distance_to(face) + 2.0)
		# Children and people who sit are also meant by a look straight ahead, over their heads.
		var top := Vector3(face.x, maxf(face.y, from.y), face.z)
		var points := Geometry3D.get_closest_points_between_segments(ray[0], far, feet, top)
		# After a talk they stand a little beside the dot, see LISTENING_AIM, and can be talked to again.
		var off := points[0].distance_to(points[1]) / maxf(room, ray[0].distance_to(points[1]) * LOOKING_ANGLE)
		if off < best and _can_see(from, face):
			best = off
			chosen = who
	return chosen


func _can_see(from: Vector3, face: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, face, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# What blocks the way right at the face is the person's own body.
	return hit.is_empty() or (hit.position as Vector3).distance_to(face) < 0.6


func _is_loaded() -> bool:
	return burden != null and burden.bundle.is_heavy()


## Picks something up. It must not be in the tree.
func take(what: Burden) -> void:
	burden = what
	_grasp = 0.0
	_body.add_child(what)


## Lets go of it. It is gone after this frame.
func let_go() -> Burden:
	var what := burden
	burden = null
	_body.remove_child(what)
	what.queue_free()
	return what


func lie_down(bed: Transform3D) -> void:
	_bed = bed
	_is_in_bed = true


## Already in a bed, for somebody who wakes up in it.
func wake_in(bed: Transform3D) -> void:
	lie_down(bed)
	_lying = 1.0


## Falls where they stand, and does nothing any more until place() puts them somewhere else.
func collapse() -> void:
	_has_collapsed = true
	listening_to = null


func has_collapsed() -> bool:
	return _has_collapsed


## Back to where the player stood before, now looking into the room.
func get_up() -> void:
	_is_in_bed = false
	_yaw = atan2(_bed.basis.y.x, _bed.basis.y.z)
	_pitch = 0.0
	_body_yaw = _yaw


## 0 while the player is on their feet, 1 in bed.
func lying() -> float:
	return _lying


## Puts on what was chosen in the menu while this one was not there.
func dress() -> void:
	_body.wear(PlayerLook.mine())


func _add_prop() -> void:
	# It would shut its own light in.
	_prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prop.hide()
	_prop_lamp.position = Vector3(0, -0.28, 0)
	_prop_lamp.omni_range = LANTERN_REACH
	_prop_lamp.light_color = IslandProps.LAMP
	_prop_lamp.light_energy = 1.1
	_prop_lamp.light_specular = 0.0
	_prop_lamp.light_size = 0.1
	_prop_lamp.only_at_night = true
	_prop_lamp.casts_shadows = true
	_prop.add_child(_prop_lamp)
	_body.add_child(_prop)


## Raises the right hand with what was taken out of the satchel. Both hands are needed for a load.
func _hold_out(pose: BodyPose, delta: float) -> BodyPose:
	var thing := satchel.in_hand if burden == null and _lying <= 0.0 else null
	_holding = move_toward(_holding, 1.0 if thing else 0.0, delta * 4.0)
	_prop.visible = thing != null and _holding > 0.35
	if thing:
		_prop.mesh = SmallThing.mesh_of(thing.kind)
		# A light inside a hidden thing is hidden too, but not every thing is a lantern.
		_prop_lamp.position.y = -0.28 if thing.kind == "Lantern" else -1000.0
	if _holding <= 0.0:
		return pose
	var held := BodyPose.mix(pose, pose, 0.0)
	var rise := pose.hips.y - BodyPose.HIP_HEIGHT
	# Through one's own eyes it is held higher, or it would not be seen.
	var outside := clampf(_reach.length() / 0.7, 0.0, 1.0)
	var spot := Vector3(0.4, 1.55, -0.76).lerp(Vector3(0.29, 1.2, -0.4), outside)
	# In a crouch the eyes come closer to it: they go down further than the hips. The arm cannot reach much further out.
	spot += Vector3(0, -0.07, -0.12) * _crouch * (1.0 - outside)
	# So close to the eyes, the whole lantern would not fit in the view.
	_prop.scale = Vector3.ONE * (lerpf(0.62, 1.0, outside) if thing and thing.kind == "Lantern" else 1.0)
	var is_lantern := thing == null or thing.kind == "Lantern"
	if not is_lantern:
		spot += Vector3(-0.06, -0.12, 0.04)
	spot.y += rise + 0.008 * sin(_time * 1.7)
	# Through one's own eyes it stays at the lower right of the view: the body follows a turned head late, and does
	# not look down, so the arm would lie across the middle. Looking up leaves it below.
	var within := 1.0 - outside
	var aside := Basis(Vector3.UP, angle_difference(_body_yaw, _yaw) * within)
	var eyes := Vector3(0, eye_height - CROUCH_DROP * smoothstep(0.0, 1.0, _crouch), -0.2)
	spot = aside * (eyes + Basis(Vector3.RIGHT, minf(_pitch, 0.0) * within) * (spot - eyes))
	if is_lantern:
		held.grip(1, spot, aside * Vector3(-1, 0.25, 0), 1.0, aside * Vector3(-0.1, -0.1, -1))
	else:
		# On the open hand.
		held.hands[1] = spot
		held.point(1, aside * Vector3(1, 0.1, 0.1), aside * Vector3(-0.35, 0.1, -1), 0.3)
	_prop_yaw = aside.get_euler().y
	return BodyPose.mix(pose, held, smoothstep(0.0, 1.0, _holding))


## The hand is where the body put it.
func _place_prop() -> void:
	if not _prop.visible:
		return
	_prop.position = _body.palm(1)
	if satchel.in_hand.kind == "Lantern":
		_prop.rotation = Vector3(sin((_steps + _walked / step_length) * PI) * 0.1 * _moving, _prop_yaw, 0)
	else:
		_prop.position.y += 0.03
		# Turned towards the eyes.
		_prop.rotation = Vector3(0.5, _prop_yaw, 0)


## Turns the view by a mouse movement in pixels.
func turn(pixels: Vector2) -> void:
	var angle := pixels * deg_to_rad(sensitivity) * GameInput.mouse_speed
	_yaw = wrapf(_yaw - angle.x, -PI, PI)
	_pitch = clampf(_pitch + (angle.y if invert_y != GameInput.is_y_inverted else -angle.y), deg_to_rad(-85.0), deg_to_rad(85.0))


func _physics_process(delta: float) -> void:
	_until_free -= delta
	var is_free := not _has_collapsed and listening_to == null and _until_free <= 0.0 and not _is_in_bed and _lying <= 0.0
	var wish := Input.get_vector("turn_left", "turn_right", "move_forward", "move_back") if is_free else Vector2.ZERO
	# The key that gets up does not jump as well.
	var was_crouching := is_crouching
	_choose_crouch(is_free)
	var speed := crouching_speed if is_crouching else carrying_speed if _is_loaded() else run_speed if Input.is_action_pressed(GameInput.RUN) and condition.can_run() else walk_speed
	condition.run(delta, speed == run_speed and wish != Vector2.ZERO)
	speed *= condition.pace()
	var target := Basis(Vector3.UP, _yaw) * Vector3(wish.x, 0.0, wish.y) * speed
	var weight := 1.0 - exp(-(acceleration if is_on_floor() else acceleration * 0.25) * delta)
	velocity.x = lerpf(velocity.x, target.x, weight)
	velocity.z = lerpf(velocity.z, target.z, weight)
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif is_free and not _is_loaded() and not was_crouching and Input.is_action_just_pressed(GameInput.JUMP):
		velocity.y = jump_speed

	var before := global_position
	var was_in_air := not is_on_floor()
	var falling := -velocity.y
	move_and_slide()
	if was_in_air and is_on_floor():
		condition.land(falling)
	_stay_ashore(before)
	_step(Vector2(global_position.x - before.x, global_position.z - before.z).length())


## Down while the key is held, or from one press to the next. Under something low the player stays down.
func _choose_crouch(is_free: bool) -> void:
	if not GameInput.is_crouch_switched:
		_wants_crouch = Input.is_action_pressed(GameInput.CROUCH)
	elif is_free and Input.is_action_just_pressed(GameInput.CROUCH):
		_wants_crouch = not is_crouching
	elif is_free and Input.is_action_just_pressed(GameInput.JUMP):
		_wants_crouch = false
	if _is_in_bed or _lying > 0.0:
		_wants_crouch = false
	if _wants_crouch == is_crouching or is_crouching and not _can_stand_up():
		return
	is_crouching = _wants_crouch
	var shape := _collider.shape as CapsuleShape3D
	shape.height = CROUCHED_HEIGHT if is_crouching else _height
	_collider.position.y = shape.height * 0.5


func _can_stand_up() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	# A little thinner than the player, who may lean on a wall.
	ball.radius = (_collider.shape as CapsuleShape3D).radius - 0.04
	query.shape = ball
	query.transform.origin = global_position + Vector3.UP * (CROUCHED_HEIGHT - ball.radius - 0.04)
	query.motion = Vector3.UP * (_height - CROUCHED_HEIGHT + 0.04)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0


## Moves the eyes and the body down or up, but not into the waves.
func _sink(delta: float, feet: Vector3) -> void:
	var goal := 1.0 if is_crouching else 0.0
	if is_crouching and level:
		var above := feet.y + eye_height - float(level.call("water_height", feet)) - DRY_EYES
		goal = clampf(above / CROUCH_DROP, 0.0, 1.0)
	_crouch = move_toward(_crouch, goal, delta / CROUCHING_TIME)


# Runs every drawn frame (not every physics tick) so mouse movement feels immediate.
func _process(delta: float) -> void:
	var feet := get_global_transform_interpolated().origin
	# Small ledges are smoothed out, falls are not.
	_eyes_y = lerpf(_eyes_y, feet.y, 1.0 - exp(-22.0 * delta))
	_eyes_y = clampf(_eyes_y, feet.y - 0.4, feet.y + 0.4)
	_sink(delta, feet)
	var eyes := Vector3(feet.x, _eyes_y + eye_height - CROUCH_DROP * smoothstep(0.0, 1.0, _crouch), feet.z)
	# People are looked at from where the view was, which is not in the eyes when it is outside.
	_listen(delta, eyes if _outside <= 0.0 else _camera.global_position)
	# Seen from outside, the view does not nod with every step.
	_camera.global_position = eyes + Vector3.UP * (_bob - _landing * 0.16) * (1.0 - _outside)
	_camera.global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	_step_back(delta)
	_lying = move_toward(_lying, 1.0 if _is_in_bed else 0.0, delta / LYING_TIME)
	if _lying > 0.0:
		_lay_camera()
	_fallen = move_toward(_fallen, 1.0 if _has_collapsed else 0.0, delta / FALLING_TIME)
	if _fallen > 0.0 and _outside <= 0.0:
		_drop_camera(feet)
	_move_body(delta, Vector3(feet.x, _eyes_y, feet.z))


## Turns to whoever is talking, and looks a little closer.
func _listen(delta: float, from: Vector3) -> void:
	_closeness = move_toward(_closeness, 1.0 if listening_to else 0.0, delta * 2.2)
	_camera.fov = lerpf(_usual_fov, LISTENING_FOV, smoothstep(0.0, 1.0, _closeness))
	if listening_to == null:
		return
	var way := listening_to.face() - from
	var weight := 1.0 - exp(-6.0 * delta)
	_yaw = lerp_angle(_yaw, atan2(-way.x, -way.z) + LISTENING_AIM.x, weight)
	_pitch = lerpf(_pitch, atan2(way.y, Vector2(way.x, way.z).length()) + LISTENING_AIM.y, weight)


## Moves the view from the eyes to its place behind the right shoulder, as far as there is room.
func _step_back(delta: float) -> void:
	# In bed, and on the way there and back, one looks through one's own eyes.
	var is_wanted := from_outside and not _is_in_bed and _lying <= 0.0
	_outside = move_toward(_outside, 1.0 if is_wanted else 0.0, delta / CHANGING_TIME)
	if _outside <= 0.0:
		_reach = Vector2.ZERO
		return
	var wish := SHOULDER * smoothstep(0.0, 1.0, _outside)
	var eyes := _camera.global_position
	var axes := _camera.global_basis
	# Closer at once when something is in the way, but gently out again.
	var weight := 1.0 - exp(-9.0 * delta)
	var room := wish.x * _free_share(eyes, axes.x * wish.x)
	_reach.x = minf(room, lerpf(_reach.x, room, weight))
	var shoulder := eyes + axes.x * _reach.x
	room = wish.y * _free_share(shoulder, axes.z * wish.y)
	_reach.y = minf(room, lerpf(_reach.y, room, weight))
	var place := shoulder + axes.z * _reach.y
	if level:
		place.y = maxf(place.y, float(level.call("water_height", place)) + VIEW_ROOM)
	_camera.global_position = place


## How much of a way the view can go before it touches something. It stops a little earlier, as a way
## that begins in touch with a wall would lead through it.
func _free_share(from: Vector3, way: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _view_shape
	query.transform.origin = from
	query.motion = way
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var share := get_world_3d().direct_space_state.cast_motion(query)[0]
	return 1.0 if share >= 1.0 else maxf(share - 0.04 / maxf(way.length(), 0.04), 0.0)


## Between standing and lying on the back, with a look over the quilt into the room.
func _lay_camera() -> void:
	var share := smoothstep(0.0, 1.0, _lying)
	var eyes := _bed.origin + Vector3.UP * 0.43
	var view := Basis.looking_at(-_bed.basis.y + Vector3.UP * 0.25)
	if listening_to:
		# The head turns on the pillow.
		view = view.slerp(Basis.looking_at(listening_to.face() - eyes), smoothstep(0.0, 1.0, _closeness) * 0.8)
	_camera.global_position = _camera.global_position.lerp(eyes, share) + Vector3.UP * sin(share * PI) * 0.2
	_camera.global_basis = Basis(_camera.global_basis.get_rotation_quaternion().slerp(view.get_rotation_quaternion(), share))


## The eyes sink to the ground, and the world tips over.
func _drop_camera(feet: Vector3) -> void:
	var share := _fallen * _fallen
	_camera.global_position.y = lerpf(_camera.global_position.y, feet.y + FALLEN_EYES, share)
	_camera.global_basis = _camera.global_basis * Basis(Vector3.BACK, 1.25 * share) * Basis(Vector3.RIGHT, 0.2 * sin(_fallen * PI))


## Walks the body under the camera, so that looking down shows the coat and boots. The head only
## shows when the view is far enough outside of it.
func _move_body(delta: float, feet: Vector3) -> void:
	_time += delta
	var speed := Vector2(velocity.x, velocity.z).length()
	_moving = move_toward(_moving, clampf(speed / walk_speed * 1.4, 0.0, 1.0), delta * 6.0)
	_running = move_toward(_running, clampf((speed - walk_speed) / (run_speed - walk_speed), 0.0, 1.0), delta * 4.0)
	_in_air = move_toward(_in_air, 0.0 if is_on_floor() else 1.0, delta * 7.0)
	if is_on_floor():
		_landing = maxf(_landing, smoothstep(3.0, 11.0, _fall_speed))
		_fall_speed = 0.0
	else:
		_fall_speed = -velocity.y
	_landing = move_toward(_landing, 0.0, delta * 3.2)
	_find_way(delta, speed)

	# On the spot, the feet only follow once the head has turned far enough.
	var goal := _yaw + _twist
	var turned := angle_difference(_body_yaw, goal)
	if absf(turned) > 0.8:
		_turning = 1.0
	elif absf(turned) < 0.06:
		_turning = move_toward(_turning, 0.0, delta * 5.0)
	if _moving > 0.1:
		_body_yaw = lerp_angle(_body_yaw, goal, 1.0 - exp(-10.0 * delta))
	elif _turning > 0.0:
		var angle := clampf(turned * 6.0, -4.5, 4.5) * delta
		_body_yaw += angle
		_turn_steps += absf(angle) * 1.5

	_idle_time = _idle_time + delta if _moving <= 0.0 and _turning <= 0.0 and burden == null and satchel.in_hand == null else 0.0
	_feel(delta)
	var pose := BodyPose.stand(_time)
	# After a while of waiting, a gesture now and then. Only seen from outside: through one's own eyes, the hands
	# would come up in the middle of the view.
	var wait := fmod(_idle_time, 12.0)
	var fidget := smoothstep(7.0, 7.6, wait) * (1.0 - smoothstep(10.8, 11.6, wait)) * smoothstep(0.5, 1.0, _outside)
	if fidget > 0.0:
		pose = BodyPose.mix(pose, BodyPose.gesture(int(_idle_time / 12.0) % BodyPose.GESTURES, _time), fidget)
	pose = BodyPose.mix(pose, BodyPose.walk(_turn_steps, 0.0, Vector2.ZERO), _turning * (1.0 - _moving))
	pose = BodyPose.mix(pose, BodyPose.walk(_steps + _walked / step_length, 0.45 + 0.55 * _running, _way), _moving)
	if _limping > 0.0:
		pose.limp(_steps + _walked / step_length, _limping * _moving)
	# The chest and the head keep facing the view when the hips turn away from it.
	var away := angle_difference(_body_yaw, _yaw)
	pose.spine.y += away * 0.75
	pose.head.y += away * 0.25
	pose.head.x += _pitch * 0.35 * _outside
	pose = BodyPose.mix(pose, BodyPose.jump(clampf(velocity.y / jump_speed, -1.0, 1.0)), smoothstep(0.0, 1.0, _in_air))
	pose.hips.y -= _landing * 0.26
	pose.spine.x -= _landing * 0.3
	pose.duck(smoothstep(0.0, 1.0, _crouch) * (1.0 - _in_air))
	# Not through one's own eyes: the hands would come into the view.
	pose.hold_belly(_starved * smoothstep(0.5, 1.0, _outside))
	pose.hold_side(_aching * smoothstep(0.5, 1.0, _outside))
	if burden:
		_grasp = move_toward(_grasp, 1.0, delta * 5.0)
		var holding := BodyPose.mix(pose, pose, 0.0)
		burden.hold_in(holding)
		pose = BodyPose.mix(pose, holding, _grasp)
	pose = _hold_out(pose, delta)
	# In first person, the camera sits where the eyes are, a little ahead of the neck.
	var distance := _reach.length()
	_body.hide_head(distance < 0.55)
	var within := 1.0 - smoothstep(0.2, 0.7, distance)
	_body.global_transform = Transform3D(Basis(Vector3.UP, _body_yaw), feet)
	_body.global_position += Basis(Vector3.UP, _yaw).z * (0.2 - pose.spine.x * 0.5) * within
	if _lying > 0.0:
		var share := smoothstep(0.0, 1.0, _lying)
		var rest := BodyPose.new()
		rest.hands = [Vector3(-0.27, 0.8, -0.04), Vector3(0.27, 0.8, -0.04)]
		pose = BodyPose.mix(pose, rest, share)
		var lie := _bed.translated_local(Vector3.DOWN * 1.6)
		_body.global_transform = _body.global_transform.interpolate_with(lie, share)
	if _fallen > 0.0:
		_lie_on_ground(pose, feet)
	_body.apply(pose, delta)
	_place_prop()


## Shows on the body how the player is. Whoever stands still for a while feels their stomach.
func _feel(delta: float) -> void:
	var health := condition.health_state()
	_limping = move_toward(_limping, 1.0 if health == Condition.Health.BADLY_HURT else 0.45 if health == Condition.Health.HURT else 0.0, delta)
	var are_hands_free := burden == null and _lying <= 0.0 and not _has_collapsed
	_aching = move_toward(_aching, 1.0 if health == Condition.Health.BADLY_HURT and are_hands_free else 0.0, delta * 2.0)
	var hunger := condition.hunger_state()
	var is_belly_held := hunger >= Condition.Hunger.HUNGRY and are_hands_free and satchel.in_hand == null and _aching <= 0.0 and _moving <= 0.0 \
			and fmod(_time, 11.0) > (5.0 if hunger == Condition.Hunger.STARVING else 8.0)
	_starved = move_toward(_starved, 1.0 if is_belly_held else 0.0, delta * 2.5)


## Over on the back, with the limbs where they fall.
func _lie_on_ground(pose: BodyPose, feet: Vector3) -> void:
	var share := _fallen * _fallen
	var lie := Transform3D(Basis(Vector3.UP, _body_yaw) * Basis(Vector3.RIGHT, PI * 0.5), feet + Vector3.UP * 0.16)
	pose.hips.y -= 0.3 * sin(_fallen * PI)
	pose.hands[0] = pose.hands[0].lerp(Vector3(-0.62, 1.15, 0.05), share)
	pose.hands[1] = pose.hands[1].lerp(Vector3(0.45, 0.8, 0.05), share)
	_body.global_transform = Transform3D(Basis(_body.global_basis.get_rotation_quaternion().slerp(lie.basis.get_rotation_quaternion(), share)), _body.global_position.lerp(lie.origin, share))


## Which way the legs go. People turn their hips half towards where they walk, but walk
## backwards rather than turn around.
func _find_way(delta: float, speed: float) -> void:
	if speed < 0.4:
		_twist = lerpf(_twist, 0.0, 1.0 - exp(-8.0 * delta))
		return
	var heading := Basis(Vector3.UP, -_yaw) * Vector3(velocity.x, 0, velocity.z)
	var angle := atan2(-heading.x, -heading.z)
	var twist := angle
	if absf(angle) > deg_to_rad(100.0):
		twist = angle - signf(angle) * PI
	twist = clampf(twist * 0.5, -0.7, 0.7)
	var weight := 1.0 - exp(-9.0 * delta)
	_twist = lerpf(_twist, twist, weight)
	_way = _way.lerp(Vector2(-sin(angle - _twist), cos(angle - _twist)), weight)


## Stops at deep water, sliding along its edge.
func _stay_ashore(before: Vector3) -> void:
	if level == null:
		return
	if level.call("is_walkable", global_position):
		_hanging = 0.0
		if is_on_floor():
			_firm = global_position
			if level.call("is_ashore", global_position):
				_shore = global_position
		return
	if not level.call("is_walkable", before):
		# The boat moved away under the feet. Let the player get back, or help them.
		_hanging += get_physics_process_delta_time()
		if _hanging > HELP_AFTER and _firm != Vector3.INF:
			var is_there: bool = level.call("is_walkable", _firm)
			global_position = (_firm if is_there or _shore == Vector3.INF else _shore) + Vector3.UP * 0.4
			velocity = Vector3.ZERO
			_eyes_y = global_position.y
			_hanging = 0.0
			reset_physics_interpolation()
		return
	var now := global_position
	for spot: Vector3 in [Vector3(now.x, now.y, before.z), Vector3(before.x, now.y, now.z)]:
		if level.call("is_walkable", spot):
			global_position = spot
			return
	global_position = Vector3(before.x, now.y, before.z)
	velocity.x = 0.0
	velocity.z = 0.0


func _step(distance: float) -> void:
	if not is_on_floor():
		return
	# Bent knees make shorter steps.
	_walked += distance * lerpf(1.0, 1.6, _crouch)
	_bob = -absf(sin(_walked / step_length * PI)) * head_bob * (1.0 + 1.7 * _limping * (_steps % 2))
	if _walked < step_length:
		return
	_walked = fmod(_walked, step_length)
	_steps += 1
	var on_wood: bool = level != null and level.call("is_on_wood", global_position)
	var player := _wood_step if on_wood else _soft_step
	player.volume_linear = _step_volumes[player] * lerpf(1.0, 0.4, _crouch)
	player.pitch_scale = randf_range(0.88, 1.12)
	player.play()
