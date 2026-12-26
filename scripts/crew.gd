class_name Crew
extends Node3D
## The player on board: rows or steers, walks to the rod, casts and reels in.

## The boat at sea is smaller than the one ashore, and so are the people on it.
const PERSON_SCALE := 1.0 / Island.DOCK
const WALK_SPEED := 1.7
const STEP := 0.42
const BLEND_TIME := 0.28
## Where the end of the rod is held, seen from the body.
const ROD_HOLD := Vector3(0.13, 0.98, -0.27)

var _model: BoatModel
var _rod: FishingRod
var _oars: Oars
var _body := FolkBody.dressed(PlayerLook.mine())
var _path := PackedVector3Array()
var _path_length := 0.0
## Distance walked from the fishing spot towards the helm.
var _along := 0.0
var _goes_to_helm := false
var _time := 0.0
var _rod_in_hand := 0.0
var _doing := &""
var _before := BodyPose.new()
var _shown := BodyPose.new()
## The pose one physics step earlier. What is seen lies between the two.
var _last := BodyPose.new()
var _seen := BodyPose.new()
var _blend := 1.0
var _reeled := 0.0
## Moves the tiller.
var rigging: BoatRigging
## Thrown off balance by a crash: how far, and how fast.
var _sway := Vector2.ZERO
var _sway_speed := Vector2.ZERO
## Hunger or wounds were too much: they sink down where they are.
var has_fallen := false
var _slump := 0.0
## Seconds spent on the same thing.
var _waited := 0.0


func set_up(model: BoatModel, rod: FishingRod, oars: Oars) -> void:
	_model = model
	_rod = rod
	_oars = oars
	_path = model.crew_path
	for i in _path.size() - 1:
		_path_length += _path[i].distance_to(_path[i + 1])
	scale = Vector3.ONE * PERSON_SCALE
	add_child(_body)
	_body.add_to_group("my_body")
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Cabins are entered when the boat sets off; at an open helm there is a seat.
	_goes_to_helm = model.helm == BoatModel.Helm.SEAT
	_along = _path_length if _goes_to_helm else 0.0
	position = _spot(_along)
	rotation.y = model.helm_yaw


func act(delta: float, throttle: float, rudder: float) -> void:
	_time += delta
	var is_driving := not is_zero_approx(throttle) or not is_zero_approx(rudder)
	var is_fishing := _rod.state != FishingRod.State.IDLE
	if is_fishing:
		_goes_to_helm = false
	elif is_driving or _model.helm == BoatModel.Helm.SEAT:
		_goes_to_helm = true

	var goal := _path_length if _goes_to_helm else 0.0
	var is_walking := not is_equal_approx(_along, goal)
	_along = move_toward(_along, goal, WALK_SPEED * delta)
	var next := _spot(_along)
	var way := next - position
	position = next
	visible = _model.helm == BoatModel.Helm.SEAT or _along < _path_length

	var yaw := rotation.y
	if is_fishing:
		yaw = _rod.facing()
	elif is_walking and Vector2(way.x, way.z).length() > 0.0001:
		yaw = atan2(-way.x, -way.z)
	elif _goes_to_helm:
		yaw = _model.helm_yaw
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-11.0 * delta))
	scale = Vector3.ONE * PERSON_SCALE

	_rod_in_hand = move_toward(_rod_in_hand, 1.0 if is_fishing else 0.0, delta * 4.5)
	_rod.position = _model.rod.lerp(transform * ROD_HOLD, smoothstep(0.0, 1.0, _rod_in_hand))

	var doing := &"stand"
	if is_walking:
		doing = &"walk"
	elif is_fishing:
		doing = &"fish"
	elif _goes_to_helm:
		doing = &"helm"
	if doing != _doing:
		_doing = doing
		_waited = 0.0
		_before = _shown
		_blend = 0.0
	_blend = minf(_blend + delta / BLEND_TIME, 1.0)
	var pose := _helm_pose() if doing == &"helm" else BodyPose.walk(_along / STEP, 0.2) if doing == &"walk" else _wait_pose(delta)
	pose = BodyPose.mix(_before, pose, smoothstep(0.0, 1.0, _blend))
	if _rod_in_hand > 0.0:
		_hold_rod(pose, delta)
	_keep_balance(pose, delta)
	_last = _shown
	_shown = pose


func _process(delta: float) -> void:
	_seen = BodyPose.mix(_last, _shown, Engine.get_physics_interpolation_fraction())
	_body.apply(_seen, delta)


## Standing on deck, with a gesture now and then.
func _wait_pose(delta: float) -> BodyPose:
	_waited += delta
	var wait := fmod(_waited, 11.0)
	var fidget := smoothstep(6.0, 6.6, wait) * (1.0 - smoothstep(9.8, 10.6, wait))
	return BodyPose.mix(BodyPose.stand(_time), BodyPose.gesture(int(_waited / 11.0) % BodyPose.GESTURES, _time), fidget)


## The boat stops, the body does not.
func stagger(_strength: float, _point: Vector3, blow: Vector3, _is_solid: bool) -> void:
	var local := Basis(Vector3.UP, -rotation.y) * blow
	_sway_speed += Vector2(-local.z, local.x) * 0.55


func _keep_balance(pose: BodyPose, delta: float) -> void:
	_sway_speed += (-_sway * 38.0 - _sway_speed * 5.0) * delta
	_sway = (_sway + _sway_speed * delta).limit_length(0.7)
	pose.spine += Vector3(_sway.x, 0, _sway.y)
	pose.head.x -= _sway.x * 0.4
	_slump = move_toward(_slump, 1.0 if has_fallen else 0.0, delta * 0.8)
	if _slump > 0.0:
		var share := smoothstep(0.0, 1.0, _slump)
		pose.hips.y -= maxf(pose.hips.y - 0.32, 0.0) * share
		pose.spine.x -= 0.75 * share
		pose.head.x -= 0.55 * share
		for i in 2:
			pose.hands[i] = pose.hands[i].lerp(pose.hips + Vector3((i * 2 - 1) * 0.3, -0.12, -0.42), share)
	# Hands that hold nothing fly out for balance.
	var is_free := _rod_in_hand <= 0.0 and (_doing != &"helm" or _model.oar == null and _model.tiller == Vector3.ZERO)
	if is_free:
		var fright := smoothstep(0.05, 0.4, _sway.length())
		pose.hands[0] = pose.hands[0].lerp(Vector3(-0.58, 1.3, -0.12), fright)
		pose.hands[1] = pose.hands[1].lerp(Vector3(0.58, 1.3, -0.12), fright)


func _helm_pose() -> BodyPose:
	var pose := BodyPose.sit(_model.seat_height / PERSON_SCALE, _time)
	if _model.oar:
		_row(pose)
	elif _model.tiller != Vector3.ZERO:
		pose.grip(1, transform.affine_inverse() * rigging.tiller(_model.tiller), Vector3(-0.4, 0.1, -1))
		pose.spine = Vector3(-0.08, -0.12, 0)
	return pose


## Rowers face the stern: they reach forward with a bent back, and lean back to pull.
func _row(pose: BodyPose) -> void:
	var grip := 1.0 - _oars.stowed()
	if grip <= 0.0:
		return
	var to_body := transform.affine_inverse()
	var ways: Array[Vector3] = [to_body.basis * _oars.inward(1), to_body.basis * _oars.inward(0)]
	var handles: Array[Vector3] = [to_body * _oars.handle(1), to_body * _oars.handle(0)]
	var ahead := -(handles[0].z + handles[1].z) * 0.5
	var rowing := pose.spine
	rowing.x = remap(ahead, 0.15, 0.8, 0.2, -0.68)
	rowing.y = clampf((handles[0].z - handles[1].z) * -0.35, -0.25, 0.25)
	pose.spine = pose.spine.lerp(rowing, grip)
	pose.hips.z += minf(rowing.x, 0.0) * 0.32 * grip
	pose.feet[0] = pose.feet[0].lerp(Vector3(-0.15, 0.03, -0.64), grip)
	pose.feet[1] = pose.feet[1].lerp(Vector3(0.15, 0.03, -0.64), grip)
	# Every few strokes, a look over the shoulder to see where the boat is heading.
	pose.head.y = lerpf(pose.head.y, -1.15 * smoothstep(0.75, 0.95, sin(_time * 0.8)), grip)
	for i in 2:
		pose.grip(i, handles[i], ways[i], grip, Vector3((i * 2 - 1) * 0.7, -0.2, -1))


func _hold_rod(pose: BodyPose, delta: float) -> void:
	var amount := smoothstep(0.0, 1.0, _rod_in_hand)
	var to_body := transform.affine_inverse() * _rod.transform
	var grips: Array[Vector3] = [to_body * _rod.grip(0.24), to_body * _rod.grip(0.02)]
	if _rod.state == FishingRod.State.REELING:
		# The left hand winds the reel.
		_reeled += delta * 11.0
		grips[0] = to_body * (_rod.grip(0.16) + Vector3(0, sin(_reeled), cos(_reeled)) * 0.035)
	# The back goes along with the throw.
	pose.spine.x += _rod.lean() * 0.22 * amount
	pose.spine.y += 0.12 * amount
	pose.hips.y -= 0.045 * amount
	pose.head.y *= 1.0 - amount
	pose.feet[0] = pose.feet[0].lerp(Vector3(-0.13, 0, -0.16), amount)
	pose.feet[1] = pose.feet[1].lerp(Vector3(0.15, 0, 0.14), amount)
	var way := to_body.basis * (_rod.grip(0.24) - _rod.grip(0.02))
	for i in 2:
		pose.grip(i, grips[i], way, amount, Vector3(0.6 - i * 1.2, -0.6, -0.5))


## The largest distance between a hand and the thing it should hold, in metres. For tests.
func grip_error() -> float:
	var worst := 0.0
	for i in 2:
		worst = maxf(worst, _body.palm(i).distance_to(_seen.hands[i]))
	return worst


func _spot(distance: float) -> Vector3:
	for i in _path.size() - 1:
		var length := _path[i].distance_to(_path[i + 1])
		if distance <= length:
			return _path[i].lerp(_path[i + 1], distance / length)
		distance -= length
	return _path[-1]
