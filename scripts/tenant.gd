class_name Tenant
extends Resident
## A villager in their own house: the same person as on the island, who is here whenever that one is
## not out. Being "inside" means out of sight for a Resident, so here it means out of the house.

## How near the player has to be for them to look up from what they do.
const MINDING_DISTANCE := 2.1
## They look at whoever comes in for this long, in seconds.
const GREETING := 4.5
## The latest they get up before they go out, in hours.
const MORNING := 0.6
const BEDTIME := 21.8
const LINES := {
	"old miner": ["Mind your head. I built it for people who are used to it.", "Those stones? One from every gallery. The last one is from the day we closed.", "Sit by the fire, if you like. I don't get many who listen."],
	"widow": ["Wipe your feet, please.", "That chair is his. Take the other one.", "I fill the lamp every evening. It's no trouble."],
	"washerwoman": ["Duck! Those are still dripping.", "In here they dry in two days. Outside they never do.", "Half the village hangs over my bed. I sleep under other people's trousers."],
	"deckhand": ["Come aboard.", "I tie everything down at home, too. You never know.", "He has a bed here, the dog. He prefers mine."],
	"pedlar": ["Touch what you like. If it breaks, it's yours.", "Everything here is for sale. Except the bed. Well, make me an offer.", "I had a customer once, from Graymoor. Nice boots."],
	"angler": ["Careful, there are hooks everywhere.", "That one on the wall took two hours. My arm took two weeks.", "On rainy days I tie flies. On dry days I lose them."],
	"girl": ["This is our house. We made the rules.", "He drew the boat. I drew the good boat.", "Don't step on the harbour!"],
	"boy": ["She says I snore. I don't.", "Do you want to see my boat? You already are.", "We're allowed to stay up. Nobody said we weren't."],
	"night watchman": ["Hm? Is it dark yet?", "I sleep when you work. It evens out.", "The third lantern from the left is for the chapel path. Nobody asked me to light it."],
	"baker": ["Close the door, you're letting the warm out!", "The oven came with my grandmother. So did the recipe.", "Take the small loaf. The big one is spoken for."],
	"net mender": ["Watch the twine.", "I tried mending with a lamp once. Now I have a lamp and a hole.", "This one goes back on the water tomorrow, if it's the last thing I do."],
	"herb woman": ["Breathe in. That's half the cure.", "Don't touch the bundle by the window. Really, don't.", "It takes a whole summer to fill this ceiling, and one winter to empty it."],
	"bell ringer": ["Quiet in here, isn't it? I need that.", "Each of those bells comes from a ship. I ring them on their days.", "I read about faraway places. They have bells there too."],
	"old fisherman": ["The shop is closed. But sit down, sit down.", "Every one of these has a story, and most of them are true.", "I still wake at four. The sea doesn't let you go."],
	"boat builder": ["No shop talk after supper. Well, a little.", "I dream in planks. Then I draw them, before the coffee.", "That one on the wall is the next boat. Or the one after."],
}

## The same person on the island, or null.
var other: Villager
## Their bed: see Rooms.beds.
var bed := {}
var sleeps := Vector2(BEDTIME, 5.5)
## Seconds since they went out of the door.
var since_left := 0.0
var _lying := 0.0
var _quilts: Array[MeshInstance3D] = []
## Seconds that the player has been here while they were awake.
var _since_visit := 0.0
var _is_undressed := false
## They look after the player, who lies in their bed: they stay up, in the room and beside it.
var bedside: Stop
var is_bed_lent := false


static func of(who: String, on_island: Villager) -> Tenant:
	var size := 0.68 if who == "girl" else 0.62 if who == "boy" else 1.0
	var lines: Array[String] = []
	lines.assign(LINES[who])
	var made := Tenant.new(who, lines, size)
	made.other = on_island
	made.minds_rain = false
	made.stopping_distance = 1.3
	made.pace = 0.95
	made.stay = Vector2(16.0, 40.0)
	made._step_sound.stream = preload("res://assets/audio/step_wood.ogg")
	if on_island is Resident:
		var there := on_island as Resident
		if there._props.has("broom"):
			made.give("broom")
		made.hours = there.leader.hours if there.leader else there.hours
	elif on_island:
		made.hours = on_island.hours
	if made.hours.x > made.hours.y:
		# Whoever works at night sleeps by day.
		made.sleeps = Vector2(made.hours.y + 0.7, 15.5)
	else:
		made.sleeps = Vector2(maxf(made.hours.y + 0.5, BEDTIME if size == 1.0 else 20.2), made.hours.x - MORNING)
	return made


## Sleepers lie without their hats, under a quilt that others see too.
func sleep_in(place: Dictionary) -> void:
	bed = place
	for is_in_use: bool in [false, true]:
		var made := LowPoly.new(310)
		Furniture.quilt(made, bed.cloth, is_in_use, bed.size)
		var quilt := MeshInstance3D.new()
		quilt.mesh = made.build()
		quilt.transform = bed.quilt
		quilt.visible = not is_in_use
		_quilts.append(quilt)


## The quilts belong to the room, as they do not move with their owner.
func quilts() -> Array[MeshInstance3D]:
	return _quilts


## Puts them in the room, or outside, from where they come in after so many seconds.
func begin(floor_plan: VillageRoads, door: Vector3, is_here: bool, seconds: float) -> void:
	_roads = floor_plan
	_home = door
	if is_here:
		_choose_stop()
		_put(_stop.front)
		rotation.y = _stop.yaw
		_mark_trail(position)
		_wait = randf_range(0.3, 1.0) * stay.y
		_be_seated()
		_lying = 1.0 if _stop.act == Act.SLEEP else 0.0
		_dress_for_bed(_lying > 0.0)
	else:
		_mark_trail(door)
		_enter()
		_wait = seconds


## Whether they are in the room, and not on their way out through the door.
func is_present() -> bool:
	return not is_inside and not _is_going_home


func is_awake() -> bool:
	return not is_inside and _lying <= 0.0


func is_bedtime() -> bool:
	if bed.is_empty() or bedside:
		return false
	if sleeps.x < sleeps.y:
		return Climate.hour > sleeps.x and Climate.hour < sleeps.y
	return Climate.hour > sleeps.x or Climate.hour < sleeps.y


## Seen from here, they are "out" while they are at home.
func should_be_out() -> bool:
	if bedside:
		return true
	if other is Resident:
		var there := other as Resident
		return not (there.leader if there.leader else there).should_be_out()
	return not other.should_be_out() if other else true


func can_talk() -> bool:
	return super() and is_awake()


func notice(player: Vector3) -> void:
	if is_inside:
		_player_distance = INF
		_is_noticing = false
		return
	var way := to_local(player)
	_player_distance = way.length()
	_toward = atan2(-way.x, -way.z)
	_is_noticing = is_awake() and (_player_distance < MINDING_DISTANCE or _since_visit < GREETING or is_in_conversation)


func _ready() -> void:
	super()
	var path := Cast.portrait_path(title)
	if path:
		_is_fetching = ResourceLoader.load_threaded_request(path) == OK


func _exit_tree() -> void:
	if _is_fetching:
		# Fetched, but they never talked: collect it, so that it can go.
		ResourceLoader.load_threaded_get(Cast.portrait_path(title))
		_is_fetching = false


func _process(delta: float) -> void:
	since_left = since_left + delta if is_inside else 0.0
	if is_awake():
		_since_visit += delta
	super(delta)
	if is_inside:
		_show_quilt(false)


func _choose_stop() -> void:
	if bedside:
		_free_stop()
		_stop = bedside
		_stop.user = self
		return
	if is_bedtime():
		_free_stop()
		_stop = bed.stop
		_stop.user = self
		return
	super()
	if _stop.act == Act.SWEEP and not _props.has("broom"):
		super()


func _enter() -> void:
	super()
	_wait = randf_range(3.0, 9.0)


func _move_body(delta: float) -> void:
	super(delta)
	var is_in_bed := _stop != null and _stop.act == Act.SLEEP and not _is_walking
	_lying = move_toward(_lying, 1.0 if is_in_bed else 0.0, delta * 0.7)
	_body.is_asleep = _lying > 0.75
	_post_shape.disabled = _lying > 0.0 or is_inside
	_show_quilt(_lying > 0.85 or is_bed_lent)
	if _lying <= 0.0:
		_body.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _size), Vector3.ZERO)
		if _is_undressed:
			_dress_for_bed(false)
		return
	if _lying > 0.85 and not _is_undressed:
		_dress_for_bed(true)
	var pose := BodyPose.new()
	var breath := sin(_time * 1.1)
	pose.spine.x = 0.012 * breath
	pose.hands = [Vector3(-0.27, 0.8, -0.04), Vector3(0.27, 0.8, -0.04)]
	pose.head = Vector3(-0.12, 0.35, 0)
	_body.gaze = Vector2.ZERO
	_body.apply(pose, delta)
	# The head stays on the pillow, however tall they are.
	var lie: Transform3D = bed.lie
	lie.origin -= lie.basis.y * 1.6 * _size
	var there := global_transform.affine_inverse() * lie
	var up := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var now := up.interpolate_with(there, smoothstep(0.0, 1.0, _lying))
	now.origin.y += sin(_lying * PI) * 0.25
	_body.transform = now.scaled_local(Vector3.ONE * _size)


func _show_quilt(is_in_use: bool) -> void:
	if _quilts.is_empty():
		return
	_quilts[0].visible = not is_in_use
	_quilts[1].visible = is_in_use


## Hats come off in bed.
func _dress_for_bed(is_in_bed: bool) -> void:
	_is_undressed = is_in_bed
	if not Cast.PEOPLE.has(title):
		_body.put_on(Folk.fisherman_parts(not is_in_bed))
		return
	var look := Cast.look(title)
	if look.choices.hat == 0:
		return
	if is_in_bed:
		look.choose("hat", 0)
	_body.wear(look)
