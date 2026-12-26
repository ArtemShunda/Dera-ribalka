class_name SailPlan
extends Node3D
## The mainsail between its boom and gaff, and the jib. The boom swings on the mast as far as the
## mainsheet lets it, always on the starboard side, as the player fishes and steers to port.
## See BoatRigging, which moves it, and BoatBuilder.sails() for what "plan" holds.

## How far the boom swings out: hauled in while the boat lies still, let out under sail.
const BOOM_IN := 0.2
const BOOM_OUT := 0.42
const BOOM_LEAST := 0.06

## The ropes that hold the sails. BoatRigging moves them too.
var sheets: Array[Cord] = []

var _plan: Dictionary
var _pivot: Vector3
var _boom := MeshInstance3D.new()
var _gaff := MeshInstance3D.new()
var _main: Cloth
var _jib: Cloth
var _angle := 0.15
var _angle_speed := 0.0
var _gaff_angle := 0.2
var _gaff_speed := 0.0
var _fill := 0.2
var _clew_index := 0


func _init(plan: Dictionary) -> void:
	_plan = plan
	_pivot = plan.pivot
	for spar: Array in [[_boom, plan.boom], [_gaff, plan.gaff]]:
		(spar[0] as MeshInstance3D).mesh = spar[1]
		(spar[0] as MeshInstance3D).position = _pivot
		add_child(spar[0])
	_main = Cloth.new(plan.main, plan.columns, plan.main_colors, _main_held(), 0.03)
	_jib = Cloth.new(plan.jib, plan.columns, plan.jib_colors, _luff(plan.columns, plan.jib.size()), 0.025)
	for cloth: Cloth in [_main, _jib]:
		cloth.lightness = 0.5
		cloth.calm = 2.2
		add_child(cloth)
	_clew_index = plan.columns - 1
	_jib.rounds = 9
	_jib.limit = _hold_clew
	for rope: Array in [[plan.boom_end, plan.main_cleat], [plan.jib[_clew_index], plan.jib_cleat]]:
		var shape := PackedVector3Array()
		for i in 6:
			shape.append((rope[0] as Vector3).lerp(rope[1], i / 5.0))
		var cord := Cord.new(shape, 0.012)
		cord.is_tied = true
		cord.calm = 2.0
		add_child(cord)
		sheets.append(cord)
	_pose_spars()


## "drive" is how much the boat sails: 0 lets the sails hang and flutter, 1 fills them.
func step(delta: float, carry: Basis, pull: Vector3, drive: float, time: float) -> void:
	_fill = lerpf(_fill, drive, 1.0 - exp(-1.2 * delta))
	var rough := 1.0 + 0.6 * Climate.chop
	var gust := sin(time * 0.9) * 0.6 + sin(time * 2.1 + 0.7) * 0.4
	# The wind fills the sails from port and behind. When the boat lies still it comes from ahead, now on this side, now on that.
	var full := Vector3(8.5 + gust * 1.5, 0, -3.5)
	var idle := Vector3(gust * 2.4 + 0.5, 0, 2.2)
	var air := idle.lerp(full, smoothstep(0.0, 1.0, _fill)) * rough

	# The boom swings when the boat rolls, until the mainsheet stops it.
	var sheet := lerpf(BOOM_IN, BOOM_OUT, smoothstep(0.0, 1.0, _fill))
	_angle_speed += (pull.x * 0.5 + air.x * 0.22 - _angle_speed * 0.9) * delta
	_angle += _angle_speed * delta
	if _angle > sheet:
		# Easing or hauling the sheet takes time, a jerk does not.
		_angle = maxf(sheet, _angle - 0.35 * delta if _angle > sheet + 0.03 else sheet)
		_angle_speed = minf(_angle_speed, 0.0) if _angle_speed < 0.25 else -_angle_speed * 0.25
	elif _angle < BOOM_LEAST:
		_angle = BOOM_LEAST
		_angle_speed = absf(_angle_speed) * 0.3
	# The gaff has no rope of its own, so it falls off further.
	_gaff_speed += ((_angle + 0.02 + 0.13 * _fill - _gaff_angle) * 45.0 + pull.x * 0.6 - _gaff_speed * 4.0) * delta
	_gaff_angle = clampf(_gaff_angle + _gaff_speed * delta, _angle - 0.12, _angle + 0.26)
	_pose_spars()

	var columns: int = _plan.columns
	var top: int = _plan.main.size() - columns
	for c in columns:
		_main.hold(c, _swing(_plan.main[c], _angle))
		_main.hold(top + c, _swing(_plan.main[top + c], _gaff_angle))
	_main.step(delta, carry, pull, air, time)
	_jib.step(delta, carry, pull, air, time + 3.0)

	var end := _swing(_plan.boom_end, _angle)
	_tie(sheets[0], end, _plan.main_cleat, _swing(_plan.boom_end, sheet).distance_to(_plan.main_cleat) * 1.01)
	_tie(sheets[1], _jib.points[_clew_index], _plan.jib_cleat, _plan.jib_sheet)


## The jib's corner cannot get further from the cleat than its sheet lets it, nor to the mast.
func _hold_clew(jib: Cloth) -> void:
	var cleat: Vector3 = _plan.jib_cleat
	var clew := cleat + (jib.points[_clew_index] - cleat).limit_length(_plan.jib_sheet)
	clew.x = clampf(clew.x, 0.14, 0.62)
	jib.points[_clew_index] = clew


func _tie(cord: Cord, from: Vector3, to: Vector3, length: float) -> void:
	cord.points[0] = from
	cord.points[-1] = to
	cord.set_length(maxf(length, from.distance_to(to)))


func _pose_spars() -> void:
	_boom.rotation.y = _angle
	_gaff.rotation.y = _gaff_angle


func _swing(point: Vector3, angle: float) -> Vector3:
	return _pivot + (point - _pivot).rotated(Vector3.UP, angle)


## Tied to the mast, the boom and the gaff. Only the back edge is free.
func _main_held() -> PackedInt32Array:
	var columns: int = _plan.columns
	var count: int = _plan.main.size()
	var held := _luff(columns, count)
	for c in range(1, columns):
		held.append(c)
		held.append(count - columns + c)
	return held


func _luff(columns: int, count: int) -> PackedInt32Array:
	var held := PackedInt32Array()
	for i in range(0, count, columns):
		held.append(i)
	return held
