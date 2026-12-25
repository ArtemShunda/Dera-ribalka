class_name BodyPose
extends RefCounted
## Where a body's hips, hands and feet are. PlayerBody bends the arms and legs to fit.
## The body faces -Z and stands on y = 0. Arrays hold the left side first, then the right.

const HIP_HEIGHT := 0.945

var hips := Vector3(0, HIP_HEIGHT, 0)
## Rotations: x leans back, y turns left, z tilts left.
var spine := Vector3.ZERO
var head := Vector3.ZERO
var hands: Array[Vector3] = [Vector3(-0.27, 0.8, -0.06), Vector3(0.27, 0.8, -0.06)]
var feet: Array[Vector3] = [Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0.02)]
## How far the toes point up.
var toes: Array[float] = [0.0, 0.0]


static func mix(a: BodyPose, b: BodyPose, amount: float) -> BodyPose:
	var pose := BodyPose.new()
	pose.hips = a.hips.lerp(b.hips, amount)
	pose.spine = a.spine.lerp(b.spine, amount)
	pose.head = a.head.lerp(b.head, amount)
	for i in 2:
		pose.hands[i] = a.hands[i].lerp(b.hands[i], amount)
		pose.feet[i] = a.feet[i].lerp(b.feet[i], amount)
		pose.toes[i] = lerpf(a.toes[i], b.toes[i], amount)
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
static func walk(steps: float, pace: float) -> BodyPose:
	var pose := BodyPose.new()
	var reach := lerpf(0.26, 0.46, pace)
	var bounce := absf(sin(steps * PI))
	pose.hips.y += -0.085 - 0.03 * pace + bounce * lerpf(0.025, 0.06, pace)
	pose.spine = Vector3(lerpf(-0.05, -0.2, pace), 0, 0)
	for i in 2:
		var side := i * 2.0 - 1.0
		var cycle := fposmod(steps * 0.5 + i * 0.5, 1.0)
		var forward := 0.0
		if cycle < 0.5:
			# On the ground, carried backwards.
			forward = lerpf(1.0, -1.0, cycle * 2.0)
			pose.toes[i] = -0.35 * smoothstep(0.35, 0.5, cycle) + 0.2 * (1.0 - smoothstep(0.0, 0.1, cycle))
		else:
			var swing := (cycle - 0.5) * 2.0
			forward = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, swing))
			pose.feet[i].y = sin(swing * PI) * lerpf(0.1, 0.24, pace)
			pose.toes[i] = lerpf(-0.7, 0.2, swing)
		pose.feet[i] = Vector3(side * 0.09, pose.feet[i].y, -forward * reach)
		# Arms swing against the legs, and bend more in a run.
		var lift := lerpf(0.02, 0.26, pace)
		pose.hands[i] = Vector3(side * lerpf(0.27, 0.23, pace), 0.8 + lift + maxf(-forward, 0.0) * lerpf(0.06, 0.16, pace),
				-0.06 - lift * 0.5 + forward * lerpf(0.2, 0.3, pace))
		pose.spine.y += side * forward * -0.06
	return pose


## In the air. "rise" is 1 when going up and -1 when falling.
static func jump(rise: float) -> BodyPose:
	var pose := BodyPose.new()
	pose.spine.x = -0.12
	pose.feet = [Vector3(-0.12, 0.16 + rise * 0.05, -0.14), Vector3(0.12, 0.08, 0.2 * rise + 0.06)]
	pose.toes = [-0.3, -0.5]
	pose.hands = [Vector3(-0.42, 1.08 - rise * 0.08, -0.16), Vector3(0.42, 1.08 - rise * 0.08, -0.1)]
	return pose


## Sitting with the hands on the knees.
static func sit(height: float, time: float) -> BodyPose:
	var pose := BodyPose.new()
	var breath := sin(time * 1.9)
	pose.hips = Vector3(0, height + 0.1, 0)
	pose.spine = Vector3(-0.2 + breath * 0.015, 0, 0)
	pose.head = Vector3(0.02, sin(time * 0.37) * 0.5 * smoothstep(0.0, 0.8, sin(time * 0.21)), 0)
	pose.feet = [Vector3(-0.17, 0, -0.56), Vector3(0.17, 0, -0.56)]
	pose.hands = [Vector3(-0.17, height + 0.27, -0.36), Vector3(0.17, height + 0.27, -0.36)]
	return pose
