class_name BodyPose
extends RefCounted
## Where a body's hips, hands and feet are. FolkBody bends the arms and legs to fit.
## The body faces -Z and stands on y = 0. Arrays hold the left side first, then the right.

const HIP_HEIGHT := 0.945
## How far the hips come down in a crouch.
const DUCKING := 0.4
## How many different gestures there are.
const GESTURES := 4

var hips := Vector3(0, HIP_HEIGHT, 0)
## Rotations: x leans back, y turns left, z tilts left.
var spine := Vector3.ZERO
var head := Vector3.ZERO
var hands: Array[Vector3] = [Vector3(-0.285, 0.785, -0.05), Vector3(0.285, 0.785, -0.05)]
var feet: Array[Vector3] = [Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0.02)]
## How far the toes point up.
var toes: Array[float] = [0.0, 0.0]
var pelvis := Vector3.ZERO
## How far every joint of the fingers bends, in radians: 0 is a flat hand, 1.2 a fist.
var curl: Array[float] = [0.3, 0.3]
## Where the thumbs and fingers point. Zero leaves it to the arm; shorter than 1 does so partly.
var thumbs: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var fingers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## 1 holds an elbow out to the side.
var elbows: Array[float] = [0.0, 0.0]


static func mix(a: BodyPose, b: BodyPose, amount: float) -> BodyPose:
	var pose := BodyPose.new()
	pose.hips = a.hips.lerp(b.hips, amount)
	pose.spine = a.spine.lerp(b.spine, amount)
	pose.head = a.head.lerp(b.head, amount)
	pose.pelvis = a.pelvis.lerp(b.pelvis, amount)
	for i in 2:
		pose.hands[i] = a.hands[i].lerp(b.hands[i], amount)
		pose.feet[i] = a.feet[i].lerp(b.feet[i], amount)
		pose.toes[i] = lerpf(a.toes[i], b.toes[i], amount)
		pose.curl[i] = lerpf(a.curl[i], b.curl[i], amount)
		pose.elbows[i] = lerpf(a.elbows[i], b.elbows[i], amount)
		pose.thumbs[i] = a.thumbs[i].lerp(b.thumbs[i], amount)
		# A hand that points nowhere in particular takes the direction of the other pose.
		var free_a := a.fingers[i].is_zero_approx()
		pose.fingers[i] = b.fingers[i] if free_a else a.fingers[i] if b.fingers[i].is_zero_approx() else a.fingers[i].lerp(b.fingers[i], amount)
	return pose


## Breathing, and shifting weight from one leg to the other.
static func stand(time: float) -> BodyPose:
	var pose := BodyPose.new()
	var breath := sin(time * 1.9)
	var shift := sin(time * 0.55)
	pose.hips += Vector3(shift * 0.025, breath * 0.004 - 0.012, 0)
	pose.spine = Vector3(-0.03 + breath * 0.012, sin(time * 0.31) * 0.05, -shift * 0.03)
	pose.head = Vector3(-0.02, sin(time * 0.43) * 0.3 * smoothstep(-0.2, 0.8, sin(time * 0.17)), 0)
	for i in 2:
		pose.hands[i] += Vector3(shift * 0.015, breath * 0.006, sin(time * 0.9 + i) * 0.012)
	return pose


## "steps" counts the steps taken so far; "pace" goes from a stroll (0) to a run (1).
## "way" is where the body is heading: x to the right, y ahead. Backwards and sideways have
## steps of their own, and a "way" of zero marks time, for turning on the spot.
static func walk(steps: float, pace: float, way := Vector2(0, 1)) -> BodyPose:
	var pose := BodyPose.new()
	var ahead := way.y
	var aside := way.x
	var back := maxf(-ahead, 0.0)
	var reach := Vector2(aside * lerpf(0.15, 0.2, pace), ahead * lerpf(0.26, 0.46, pace) * (1.0 - 0.3 * back))
	var strolling := maxf(back, absf(aside) * 0.7)
	var bounce := absf(sin(steps * PI))
	pose.hips.y += -0.05 - 0.065 * pace - 0.012 * strolling + bounce * lerpf(0.032, 0.06, pace) * (1.0 - 0.4 * strolling)
	# Lean into the way ahead, and sit back a little when walking backwards.
	pose.spine = Vector3(-lerpf(0.05, 0.2, pace) * ahead - 0.1 * back, 0, -aside * lerpf(0.05, 0.12, pace))
	for i in 2:
		var side := i * 2.0 - 1.0
		var cycle := fposmod(steps * 0.5 + i * 0.5, 1.0)
		var forward := 0.0
		var lift := 0.0
		var roll := 0.0
		if cycle < 0.5:
			# On the ground, left behind by the body.
			forward = lerpf(1.0, -1.0, cycle * 2.0)
			roll = -0.35 * smoothstep(0.35, 0.5, cycle) + 0.2 * (1.0 - smoothstep(0.0, 0.1, cycle))
		else:
			var swing := (cycle - 0.5) * 2.0
			forward = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, swing))
			lift = sin(swing * PI)
			roll = lerpf(-0.7, 0.2, swing)
		# Sideways, the feet stay apart: one steps out and the other closes up.
		var apart := lerpf(0.09, 0.2, absf(aside))
		pose.feet[i] = Vector3(side * apart + forward * reach.x, lift * lerpf(0.1, 0.24, pace) * (1.0 - 0.45 * strolling), -forward * reach.y)
		# Going back, the toes touch down first and the heel follows.
		pose.toes[i] = roll * maxf(ahead, 0.0) + (-0.45 * lift - 0.25 * smoothstep(0.4, 1.0, forward)) * back - 0.15 * lift * absf(aside)
		# Going back and aside, the arms are held out for balance.
		var swinging := forward * ahead * (1.0 - 0.5 * back)
		_swing_arm(pose, i, swinging * lerpf(0.42, 0.8, pace) - 0.4 * pace, lerpf(0.22, 1.45, pace) + 0.35 * strolling + maxf(swinging, 0.0) * lerpf(0.25, 0.3, pace),
				lerpf(0.09, 0.05, pace) + 0.09 * strolling + forward * aside * side * 0.04)
		pose.curl[i] = lerpf(0.35, 1.05, pace)
		pose.spine.y += side * swinging * -0.055
	# The hips turn against the shoulders, and the eyes stay on the road.
	pose.pelvis.y = -pose.spine.y * 0.9
	pose.head.y = -pose.spine.y
	return pose


## Lets an arm hang from the shoulder: how far it swings forward, how much the elbow bends, and
## how far the hand is out to the side.
static func _swing_arm(pose: BodyPose, i: int, angle: float, bend: float, out: float) -> void:
	var side := i * 2.0 - 1.0
	var shoulder := pose.hips + Basis.from_euler(pose.spine * Vector3(1, 0, 1)) * (FolkBody.SHOULDER * Vector3(side, 1, 1))
	var lower := angle + bend
	# A running arm comes in front of the chest a little.
	var inwards := maxf(sin(lower), 0.0) * 0.07 * smoothstep(0.6, 1.4, bend)
	pose.hands[i] = shoulder + Vector3(side * (out - inwards), 0, 0) \
			+ Vector3(0, -cos(angle), -sin(angle)) * FolkBody.UPPER_ARM + Vector3(0, -cos(lower), -sin(lower)) * (FolkBody.FOREARM + FolkBody.PALM)


## Points a hand: where the thumb and the fingers go, and how far these are bent.
func point(i: int, thumb: Vector3, along: Vector3, bent: float, amount := 1.0) -> void:
	thumbs[i] = thumbs[i].lerp(thumb.normalized(), amount)
	fingers[i] = along.normalized() if fingers[i].is_zero_approx() else fingers[i].lerp(along.normalized(), amount)
	curl[i] = lerpf(curl[i], bent, amount)


## Closes a hand around a stick that runs towards the thumb.
func grip(i: int, spot: Vector3, stick: Vector3, amount := 1.0, along := Vector3.ZERO) -> void:
	hands[i] = hands[i].lerp(spot, amount)
	var side := i * 2.0 - 1.0
	point(i, stick, along if along != Vector3.ZERO else Vector3(-side * 0.45, -0.35, -1), 1.25, amount)


## Something to do while waiting.
static func gesture(which: int, time: float) -> BodyPose:
	var pose := stand(time)
	match which:
		0:  # Hands on the hips.
			pose.hands = [Vector3(-0.235, 0.99, -0.03), Vector3(0.235, 0.99, -0.03)]
			for i in 2:
				pose.point(i, Vector3(0, 1, 0.35), Vector3((1 - i * 2) * 0.35, -0.25, -1), 0.35)
				pose.elbows[i] = 1.0
			pose.spine = Vector3(0.05, 0, 0)
			pose.head = Vector3(0.05, sin(time * 1.1) * 0.35, 0)
		1:  # A hand above the eyes, looking out to sea.
			pose.hands[1] = Vector3(0.075, 1.735, -0.215)
			pose.point(1, Vector3(0.1, -0.25, 1), Vector3(-1, 0.18, -0.1), 0.08)
			pose.elbows[1] = 0.9
			pose.spine = Vector3(-0.06, -0.1, 0)
			pose.head = Vector3(0.02, 0.1 + sin(time * 0.9) * 0.16, 0)
		2:  # A long stretch.
			var sway := sin(time * 1.4)
			pose.hands = [Vector3(-0.27 + sway * 0.05, 1.96, 0.03), Vector3(0.27 + sway * 0.05, 1.96, 0.03)]
			for i in 2:
				pose.point(i, Vector3(1 - i * 2, 0.1, 0), Vector3((i * 2 - 1) * 0.15, 1, 0), 1.0)
			pose.spine = Vector3(0.13, 0, -sway * 0.07)
			pose.head = Vector3(0.18, 0, 0)
		3:  # Rubbing cold hands together.
			var rub := sin(time * 11.0) * 0.03
			for i in 2:
				var way := Vector3(0, 0.55, -1).normalized()
				pose.hands[i] = Vector3((i * 2 - 1) * 0.004, 1.19, -0.3) + way * rub * (i * 2 - 1)
				pose.point(i, Vector3(0, 1, 0.55), way, 0.12)
				pose.elbows[i] = 0.35
			pose.spine = Vector3(-0.1, 0, 0)
			pose.head = Vector3(-0.12, 0, 0)
	return pose


## Puts a flat hand on something level, like a table: "side" is 0 for the left one, 1 for the right.
func lean_on(side: int, spot: Vector3, amount := 1.0) -> void:
	var right := side * 2.0 - 1.0
	hands[side] = hands[side].lerp(spot, amount)
	thumbs[side] = thumbs[side].lerp(Vector3(-right, 0, -0.25).normalized(), amount)
	fingers[side] = Vector3(-right * 0.25, 0, -1)
	curl[side] = lerpf(curl[side], 0.06, amount)


## In the air. "rise" is 1 when going up and -1 when falling.
static func jump(rise: float) -> BodyPose:
	var pose := BodyPose.new()
	pose.spine.x = -0.12
	pose.feet = [Vector3(-0.12, 0.16 + rise * 0.05, -0.14), Vector3(0.12, 0.08, 0.2 * rise + 0.06)]
	pose.toes = [-0.3, -0.5]
	pose.hands = [Vector3(-0.44, 1.06 - rise * 0.08, -0.16), Vector3(0.44, 1.06 - rise * 0.08, -0.1)]
	for i in 2:
		pose.point(i, Vector3((1 - i * 2) * 0.3, 0.2, -1), Vector3((i * 2 - 1) * 0.8, -0.35, -0.3), 0.15)
	return pose


## Bends the knees and the back, so far from 0 to 1. The hands and the look ahead come along.
func duck(amount: float) -> void:
	var drop := DUCKING * amount
	hips += Vector3(0, -drop, 0.1 * amount)
	spine.x -= 0.42 * amount
	head.x += 0.3 * amount
	for i in 2:
		var side := i * 2.0 - 1.0
		feet[i].x += side * 0.05 * amount
		hands[i] += Vector3(side * 0.02 * amount, -drop, -0.2 * amount)


## Spares the right leg: the body sinks and leans over it with every other step. "steps" as in walk().
func limp(steps: float, amount: float) -> void:
	var on_bad_leg := maxf(sin(steps * PI), 0.0) * amount
	hips.y -= 0.05 * on_bad_leg
	spine += Vector3(-0.1 * amount - 0.06 * on_bad_leg, 0, -0.13 * on_bad_leg)
	feet[1].y *= 1.0 - 0.6 * amount
	for i in 2:
		hands[i].y -= 0.05 * on_bad_leg


## The left hand is held to the ribs.
func hold_side(amount: float) -> void:
	hands[0] = hands[0].lerp(hips + Vector3(-0.13, 0.17, -0.19), amount)
	point(0, Vector3(0.2, 1, 0.1), Vector3(1, -0.1, -0.15), 0.35, amount)
	spine += Vector3(-0.12, 0, 0.09) * amount


## Both hands on an empty stomach.
func hold_belly(amount: float) -> void:
	for i in 2:
		var side := i * 2.0 - 1.0
		hands[i] = hands[i].lerp(hips + Vector3(side * 0.07, 0.13 + i * 0.05, -0.23), amount)
		point(i, Vector3(0, 1, 0), Vector3(-side, -0.1, -0.1), 0.3, amount)
	spine.x -= 0.2 * amount
	head.x -= 0.2 * amount


## Sitting with the hands on the knees.
static func sit(height: float, time: float) -> BodyPose:
	var pose := BodyPose.new()
	var breath := sin(time * 1.9)
	pose.hips = Vector3(0, height + 0.1, 0)
	pose.spine = Vector3(-0.2 + breath * 0.015, 0, 0)
	pose.head = Vector3(0.02, sin(time * 0.37) * 0.5 * smoothstep(0.0, 0.8, sin(time * 0.21)), 0)
	pose.feet = [Vector3(-0.17, 0, -0.56), Vector3(0.17, 0, -0.56)]
	for i in 2:
		# On the thighs, close to the knees.
		var side := i * 2.0 - 1.0
		var hip := pose.hips + FolkBody.HIP * Vector3(side, 1, 1)
		var knee := FolkBody._bend(hip, pose.feet[i] + Vector3(0, FolkBody.ANKLE, 0), FolkBody.THIGH, FolkBody.SHIN, Vector3(side * 0.16, 0.1, -1))[0]
		var along := (knee - hip).normalized()
		var up := (Vector3.UP - along * along.y).normalized()
		pose.hands[i] = hip.lerp(knee, 0.78) + up * 0.088
		pose.point(i, Vector3(-side, 0, -0.2), along + Vector3(-side * 0.15, 0, 0), 0.22)
	return pose
