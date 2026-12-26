class_name Oars
extends Node3D
## Rows the boat: moves a pair of oars through the water and gives the boat its rhythm.

const WATER := [
	preload("res://assets/audio/row_1.ogg"),
	preload("res://assets/audio/row_2.ogg"),
	preload("res://assets/audio/row_3.ogg"),
	preload("res://assets/audio/row_4.ogg"),
	preload("res://assets/audio/row_5.ogg"),
	preload("res://assets/audio/row_6.ogg"),
]
## Angles in radians. Sweep is towards the bow, dip is down towards the water.
const CATCH_SWEEP := 0.35
const FINISH_SWEEP := -0.45
const PULL_DIP := 0.43
const LIFTED_DIP := 0.18
const REST_DIP := 0.2
const STOWED_SWEEP := 1.42
const STOWED_DIP := 0.0
const FLAT_BLADE := 1.4
## The part of a stroke in which the blades are in the water.
const PULL_PART := 0.45
## Distance from the oarlock to the middle of the blade.
const BLADE_DISTANCE := 1.85
## Distance from the oarlock to the hand.
const HANDLE_DISTANCE := 0.52

@export var strokes_per_second := 0.6
## How much the boat surges with every stroke.
@export var surge := 0.14
## Seconds without rowing before the oars are laid along the boat.
@export var stow_delay := 2.5
## Recorded oar strokes, see assets/audio/CREDITS.md.
@export_range(0.0, 1.0) var water_volume := 0.03

var _oars: Array[MeshInstance3D] = []
var _drops: Array[CPUParticles3D] = []
var _sound := AudioStreamPlayer.new()
## Where in the stroke the oars are, from 0 to 1. The pull starts at 0.
var _stroke := 0.0
var _rowing := 0.0
var _stowed := 0.0
var _idle_time := 0.0
var _side_power: Array[float] = [1.0, 1.0]
var _holding: Array[float] = [0.0, 0.0]


func set_up(mesh: Mesh, lock: Vector3, tied_up: bool) -> void:
	_stowed = 1.0 if tied_up else 0.0
	_idle_time = stow_delay if tied_up else 0.0
	for side: float in [-1.0, 1.0]:
		var oar := MeshInstance3D.new()
		oar.mesh = mesh
		oar.position = Vector3(lock.x * side, lock.y, lock.z)
		add_child(oar)
		_oars.append(oar)
		var drops := _make_drops()
		add_child(drops)
		_drops.append(drops)
	SoundGroups.assign(_sound, SoundGroups.BOAT)
	add_child(_sound)
	_pose()
	if tied_up:
		# Both lie on the side away from the jetty, or one would be in the way of the gangplank.
		_oars[1].transform = _oars[0].transform.translated(Vector3(0.085, 0.01, 0.1))


## Rows on. Backwards when the throttle is negative.
func row(delta: float, throttle: float, rudder: float, is_moving: bool) -> void:
	if _oars.is_empty():
		return
	var is_rowing := not is_zero_approx(throttle)
	var is_holding := not is_rowing and is_moving and not is_zero_approx(rudder)
	_idle_time = 0.0 if is_rowing or is_holding else _idle_time + delta
	_stowed = move_toward(_stowed, 1.0 if _idle_time >= stow_delay else 0.0, delta * 1.4)
	# The oars must be out before the first pull.
	_rowing = move_toward(_rowing, 1.0 if is_rowing and _stowed < 0.3 else 0.0, delta * 3.0)
	if is_rowing and _stowed < 0.3:
		var before := _stroke
		_stroke = wrapf(_stroke + throttle * strokes_per_second * delta, 0.0, 1.0)
		var enters := _stroke < before if throttle > 0.0 else before >= PULL_PART and _stroke < PULL_PART
		if enters:
			_splash()
	elif not is_rowing and _rowing <= 0.0:
		# Begin the next time by reaching forward.
		_stroke = 0.75
	for i in 2:
		var side := i * 2.0 - 1.0
		# The oar on the outside of the turn pulls hard, the inner one hardly moves.
		_side_power[i] = move_toward(_side_power[i], clampf(1.0 + rudder * side * 0.65, 0.35, 1.1), delta * 3.0)
		# While gliding, holding one blade in the water turns the boat.
		_holding[i] = move_toward(_holding[i], 1.0 if is_holding and rudder * side < 0.0 else 0.0, delta * 3.0)
	_pose()


## Where an oar is held, seen from the hull: 0 is port, 1 is starboard.
func handle(side: int) -> Vector3:
	return transform * _oars[side].transform * Vector3(-HANDLE_DISTANCE, 0, 0)


## Where the end of the handle points, seen from the hull.
func inward(side: int) -> Vector3:
	return transform.basis * _oars[side].basis * Vector3.LEFT


## 0 while the oars are out, 1 when they lie along the boat.
func stowed() -> float:
	return smoothstep(0.0, 1.0, _stowed)


## How hard the oars push right now, around 1 on average.
func push() -> float:
	return 1.0 + surge * beat()


## From -1 to 1: the rhythm of the strokes, highest in the middle of the pull.
func beat() -> float:
	return sin(TAU * (_stroke - PULL_PART * 0.5 + 0.25)) * _rowing


func _pose() -> void:
	var sweep := 0.0
	if _stroke < PULL_PART:
		sweep = lerpf(CATCH_SWEEP, FINISH_SWEEP, smoothstep(0.0, 1.0, _stroke / PULL_PART))
	else:
		sweep = lerpf(FINISH_SWEEP, CATCH_SWEEP, smoothstep(0.0, 1.0, (_stroke - PULL_PART) / (1.0 - PULL_PART)))
	var wet := smoothstep(0.92, 1.0, _stroke) + 1.0 - smoothstep(PULL_PART - 0.03, PULL_PART + 0.06, _stroke)
	wet = clampf(wet, 0.0, 1.0)
	var dip := lerpf(LIFTED_DIP, PULL_DIP, wet)
	# Blades turn flat on their way back.
	var twist := FLAT_BLADE * smoothstep(PULL_PART + 0.03, PULL_PART + 0.14, _stroke) * (1.0 - smoothstep(0.82, 0.94, _stroke))
	for i in _oars.size():
		var side := i * 2.0 - 1.0
		var out := smoothstep(0.0, 1.0, _stowed)
		var hold := _holding[i] * (1.0 - _rowing)
		var oar_sweep := lerpf(lerpf(0.0, sweep * _side_power[i], _rowing), STOWED_SWEEP, out)
		var oar_dip := lerpf(lerpf(lerpf(REST_DIP, PULL_DIP, hold), dip, _rowing), STOWED_DIP, out)
		var oar_twist := lerpf(lerpf(FLAT_BLADE * (1.0 - hold), twist, _rowing), FLAT_BLADE, out)
		# The oar model points to starboard.
		var turned := Basis(Vector3.UP, side * oar_sweep) * Basis(Vector3.BACK, -side * oar_dip)
		if side < 0.0:
			turned *= Basis(Vector3.UP, PI)
		_oars[i].basis = turned * Basis(Vector3.RIGHT, oar_twist)


func _splash() -> void:
	for i in 2:
		if _side_power[i] < 0.6:
			continue
		_drops[i].global_position = _oars[i].to_global(Vector3(BLADE_DISTANCE, 0, 0))
		_drops[i].restart()
	_sound.stream = WATER.pick_random()
	_sound.volume_linear = water_volume
	_sound.pitch_scale = randf_range(0.94, 1.06)
	_sound.play()


func _make_drops() -> CPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 5
	drop.rings = 2
	var color := StandardMaterial3D.new()
	color.albedo_color = Color(0.78, 0.86, 0.84)
	drop.material = color
	var drops := CPUParticles3D.new()
	drops.mesh = drop
	drops.top_level = true
	drops.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	drops.emitting = false
	drops.one_shot = true
	drops.explosiveness = 0.9
	drops.amount = 6
	drops.lifetime = 0.45
	drops.direction = Vector3.UP
	drops.spread = 40.0
	drops.initial_velocity_min = 1.0
	drops.initial_velocity_max = 1.9
	return drops
