class_name HomeLevel
extends Node3D
## The inside of a house: a level of one room. Its owner is there when they are not out, and comes
## and goes while the player is there. The island waits outside meanwhile, see Voyage.outside.

## Whose house to show when this scene is started on its own from the editor.
@export var default_owner := "old miner"

const RAIN_VOLUME := 0.045
const TALKING_DISTANCE := 2.7
## The player can go to bed from this hour until sunrise, and gets up at the other one.
const BEDTIME := 19.0
const WAKING_HOUR := 7.0
const EYES_TIME := 1.6
## What the player can do at the bed.
enum Bed { AWAY, TOO_EARLY, SLEEP }
## What there is to eat within reach: the fish in the player's arms at their own fire, or the soup in the meeting house.
enum Meal { NONE, FISH, SOUP }
const MEAL_DISTANCE := 1.55
## One bowl fills this much of the stomach, and there is one a day for everybody.
const BOWL := 0.5
const SOUP_REST := 14.0
const NIGHT_SKY := Color(0.035, 0.06, 0.1)
## How strong the colours are, as in SkyWeather: the room should not be more colourful than the island.
const COLOR_STRENGTH := 0.8

var home: Home
var tenants: Array[Tenant] = []
var _rooms: Rooms
var _solid: ArrayMesh
var _soft: ArrayMesh
var _faces: Shape3D
var _neighbour: Villager
var _is_at_door := false
var _at_bed := Bed.AWAY
var _at_meal := Meal.NONE
var _sizzle := AudioStreamPlayer.new()
## When the player last ate from the pot, in Climate.hours_passed.
static var _last_soup := -INF
## Who looks after the player.
var _nurse: Tenant
var _is_sleeping := false
## The player's quilt, flat and over somebody.
var _quilts: Array[MeshInstance3D] = []
var _eyelids := ColorRect.new()
var _door := MeshInstance3D.new()
var _environment := Environment.new()
var _sun := DirectionalLight3D.new()
var _lamp_light := OmniLight3D.new()
var _lamp_glass: Array[MeshInstance3D] = []
var _fire_light := OmniLight3D.new()
var _flames := MeshInstance3D.new()
var _candles: Array[OmniLight3D] = []
var _window_lights: Array[SpotLight3D] = []
var _rain := AudioStreamPlayer.new()
var _time := 0.0
## 0 to 1: how much the lamp and the fire burn.
var _lamp_share := 0.0
var _fire_share := 0.0

@onready var _explorer: Explorer = $Explorer
@onready var _hud: Hud = $Hud


## The slow part, which happens in a thread while the screen is dark.
func steps() -> Array[Callable]:
	home = Voyage.home
	if home == null:
		home = Home.new(default_owner, Houses.village_plan(2, true), Transform3D.IDENTITY)
	return [_build]


func _build() -> void:
	_rooms = Rooms.new(home)
	_solid = _rooms.solid.build()
	_soft = _rooms.soft.build()
	_faces = _solid.create_trimesh_shape()


func _ready() -> void:
	if _rooms == null:
		for step in steps():
			step.call()
	for mesh: Mesh in [_solid, _soft]:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		add_child(node)
	var body := StaticBody3D.new()
	var walls := CollisionShape3D.new()
	walls.shape = _faces
	body.add_child(walls)
	# The door opens for its owners only. The player goes through it with a key.
	var threshold := CollisionShape3D.new()
	threshold.shape = BoxShape3D.new()
	threshold.shape.size = Vector3(1.4, 2.4, 0.3)
	threshold.position = _rooms.hinge() + Vector3(Rooms.DOOR.x * 0.5, 1.2, 0.1)
	body.add_child(threshold)
	add_child(body)
	_door.mesh = _rooms.door_leaf()
	_door.position = _rooms.hinge()
	add_child(_door)
	_add_lights()
	_add_tenants()
	_rain.stream = SkyWeather.RAIN_SOUND
	SoundGroups.assign(_rain, SoundGroups.WEATHER)
	_rain.volume_linear = 0.0
	add_child(_rain)
	home.visit_time = 0.0
	var eyes := CanvasLayer.new()
	# Over the prompts, under the menu.
	eyes.layer = 7
	_eyelids.color = Color(0.0, 0.0, 0.0, 0.0)
	_eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelids.set_anchors_preset(Control.PRESET_FULL_RECT)
	eyes.add_child(_eyelids)
	add_child(eyes)
	_explorer.level = self
	_explorer.place(Vector3(0, 0.05, _rooms.size.z * 0.5 - 0.55), 0.0)
	_burn(INF)
	_shine()
	_sizzle.stream = preload("res://assets/audio/fry.ogg")
	_sizzle.volume_linear = 0.35
	SoundGroups.assign(_sizzle, SoundGroups.STEPS)
	add_child(_sizzle)
	if Voyage.waking != Voyage.Waking.NONE:
		_wake_up()
		return
	_hud.announce(home.title())
	# A fish that the player brought for supper.
	var supper := Voyage.outside.explorer().burden if is_instance_valid(Voyage.outside) else null
	if supper:
		_explorer.take(Burden.new(supper.bundle))


func _exit_tree() -> void:
	# The game ends in here: nobody will come back for the island.
	if is_instance_valid(Voyage.outside) and not SceneChange.busy:
		Voyage.outside.free()
		Voyage.outside = null


func _add_tenants() -> void:
	var floor_plan := VillageRoads.new(func(_x: float, _z: float) -> float: return 0.0)
	floor_plan.aside = 0.0
	for street in _rooms.streets:
		# The first one is the way in, and all others leave it where they are nearest.
		if floor_plan.stretches().is_empty():
			floor_plan.add_street(street)
			continue
		floor_plan.add_branch(street[0])
		floor_plan.add_street(street)
	var people: Array[Villager] = home.tenants.duplicate()
	var names: Array[String] = []
	for who in people:
		names.append(who.title)
	if people.is_empty() and Tenant.LINES.has(home.kind):
		names.append(home.kind)
		people.append(null)
	for i in names.size():
		var who := Tenant.of(names[i], people[i])
		who.stops.assign(_rooms.stops)
		if Voyage.waking == Voyage.Waking.FOUND and i == 0:
			_nurse = who
			var place: Vector3 = (_rooms.beds[0].stop as Resident.Stop).place
			var pillow: Vector3 = _rooms.beds[0].lie.origin
			who.bedside = Resident.Stop.new(place, atan2(place.x - pillow.x, place.z - pillow.z), Resident.Act.STAND)
		if i < _rooms.beds.size():
			who.sleep_in(_rooms.beds[i])
			for quilt in who.quilts():
				add_child(quilt)
		# Whoever is still on the way home takes as long as it is far.
		var is_here := people[i] == null or people[i].is_at_home() or who == _nurse
		var way := 0.0 if is_here else people[i].position.distance_to(home.at.origin) * 1.3 / 1.6
		who.begin(floor_plan, _rooms.door_place(), is_here, maxf(way, 6.0))
		add_child(who)
		tenants.append(who)
	var everybody: Array[Node3D] = []
	everybody.assign(tenants)
	for who in tenants:
		who.meet(everybody)
	# Nobody else sleeps in a bed that is made, except for the player in their own.
	for i in range(names.size(), _rooms.beds.size()):
		for is_in_use: bool in [false, true] if home.kind == "player" else [false]:
			var made := LowPoly.new(311)
			Furniture.quilt(made, _rooms.beds[i].cloth, is_in_use, _rooms.beds[i].size)
			var quilt := MeshInstance3D.new()
			quilt.mesh = made.build()
			quilt.transform = _rooms.beds[i].quilt
			quilt.visible = not is_in_use
			add_child(quilt)
			_quilts.append(quilt)


func _add_lights() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.adjustment_enabled = true
	_environment.adjustment_saturation = COLOR_STRENGTH
	_environment.ssao_enabled = true
	_environment.ssao_radius = 0.6
	_environment.ssao_intensity = 1.4
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 14.0
	_sun.light_specular = 0.0
	add_child(_sun)
	for window in _rooms.windows:
		var light := SpotLight3D.new()
		# A little outside, so that it spreads over the room like the light of the sky.
		light.transform = window * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.25, -0.35))
		light.spot_range = 5.5
		light.spot_angle = 58.0
		light.spot_attenuation = 1.1
		light.light_specular = 0.0
		light.shadow_enabled = true
		add_child(light)
		_window_lights.append(light)
	_lamp_light.position = _rooms.lamp - Vector3(0, 0.1, 0)
	_lamp_light.omni_range = 6.5
	_lamp_light.light_color = IslandProps.LAMP
	_lamp_light.shadow_enabled = true
	_lamp_light.light_specular = 0.0
	_lamp_light.light_size = 0.12
	add_child(_lamp_light)
	for is_lit: bool in [false, true]:
		var made := LowPoly.new(303)
		made.column(Transform3D(Basis.IDENTITY, _rooms.lamp - Vector3(0, 0.12, 0)), 0.07, 0.1, 0.19, 7, IslandProps.LAMP if is_lit else Color(0.36, 0.38, 0.36), is_lit)
		var glass := MeshInstance3D.new()
		glass.mesh = made.build()
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)
		_lamp_glass.append(glass)
	for spot in _rooms.candles:
		var light := OmniLight3D.new()
		light.position = Vector3(spot.x, spot.y, spot.z)
		light.omni_range = spot.w
		light.light_color = Color(1.0, 0.68, 0.36)
		light.light_specular = 0.0
		add_child(light)
		_candles.append(light)
	if _rooms.fire != null:
		var place: Transform3D = _rooms.fire
		var made := LowPoly.new(304)
		Furniture.flames(made)
		_flames.mesh = made.build()
		_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.transform = place
		add_child(_flames)
		_fire_light.position = place * Vector3(0, 0.28, 0.32)
		_fire_light.omni_range = 5.5
		_fire_light.light_color = Color(1.0, 0.55, 0.25)
		_fire_light.light_specular = 0.0
		_fire_light.shadow_enabled = true
		add_child(_fire_light)


func _process(delta: float) -> void:
	_time += delta
	Climate.advance(delta, delta * 24.0 / (Climate.day_minutes * 60.0))
	_burn(delta)
	_shine()
	_swing_door(delta)
	if home.kind == "player":
		_quilts[0].visible = _explorer.lying() < 0.85
		_quilts[1].visible = not _quilts[0].visible
	if _nurse:
		_nurse.is_bed_lent = _explorer.lying() > 0.85
	_rain.volume_linear = move_toward(_rain.volume_linear, sqrt(Climate.rain) * RAIN_VOLUME, delta * 0.05)
	if Climate.rain > 0.0 and not _rain.playing:
		_rain.play()
	elif Climate.rain <= 0.0 and _rain.volume_linear <= 0.0:
		_rain.stop()


func _physics_process(delta: float) -> void:
	home.visit_time += delta
	home.is_present.clear()
	home.since_left.clear()
	_explorer.listening_to = _neighbour if _hud.is_talking() else null
	var player := _explorer.global_position
	for who in tenants:
		who.notice(_rooms.beds[0].lie.origin if _explorer.lying() > 0.5 else player)
		home.is_present.append(who.is_present())
		home.since_left.append(who.since_left)
	var neighbour := _explorer.person_in_view(tenants, TALKING_DISTANCE)
	var is_at_door := absf(player.x) < 0.9 and player.z > _rooms.size.z * 0.5 - 1.3 and _explorer.view().z > 0.45
	var at_bed := _look_at_bed()
	var at_meal := _look_at_meal()
	if _hud.is_talking() or _is_sleeping or _explorer.has_collapsed() \
			or is_at_door == _is_at_door and neighbour == _neighbour and at_bed == _at_bed and at_meal == _at_meal:
		return
	_at_meal = at_meal
	_at_bed = at_bed
	_is_at_door = is_at_door
	_neighbour = neighbour
	if _is_at_door:
		_hud.show_prompt(GameInput.INTERACT, "Go outside")
	elif _neighbour:
		_hud.show_prompt(GameInput.INTERACT, "Talk to the " + _neighbour.title)
	elif _at_meal == Meal.FISH:
		_hud.show_prompt(GameInput.INTERACT, "Fry " + _explorer.burden.bundle.title())
	elif _at_meal == Meal.SOUP:
		_hud.show_prompt(GameInput.INTERACT, "Eat a bowl of soup")
	elif _at_bed == Bed.SLEEP:
		_hud.show_prompt(GameInput.INTERACT, "Sleep until morning")
	elif _at_bed == Bed.TOO_EARLY:
		_hud.show_note("It is too early to sleep")
	else:
		_hud.hide_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _is_sleeping or _explorer.has_collapsed() or not event.is_action_pressed(GameInput.INTERACT):
		return
	if _is_at_door:
		get_viewport().set_input_as_handled()
		Voyage.go_outside(self)
	elif _neighbour:
		get_viewport().set_input_as_handled()
		_hud.talk_to(_neighbour)
	elif _at_meal != Meal.NONE:
		get_viewport().set_input_as_handled()
		if _at_meal == Meal.FISH:
			_fry()
		else:
			_eat_soup()
	elif _at_bed == Bed.SLEEP:
		get_viewport().set_input_as_handled()
		sleep()


## Whether the player stands at their own bed and looks at it, and whether it is late enough.
func _look_at_bed() -> Bed:
	if home.kind != "player" or _explorer.lying() > 0.0:
		return Bed.AWAY
	var bed: Transform3D = _rooms.beds[0].quilt
	var spot := bed.affine_inverse() * _explorer.global_position
	var half := Furniture.BED * 0.5
	var away := Vector2(maxf(absf(spot.x) - half.x, 0.0), maxf(absf(spot.z - half.y) - half.y, 0.0))
	var way := (bed * Vector3(0, 0, half.y) - _explorer.global_position) * Vector3(1, 0, 1)
	if away.length() > 0.9 or _explorer.view().dot(way.normalized()) < 0.5:
		return Bed.AWAY
	return Bed.SLEEP if Climate.hour >= BEDTIME or Climate.hour < Climate.SUNRISE else Bed.TOO_EARLY


## The player lies down, the night passes behind closed eyes, and they get up in the morning.
func sleep() -> void:
	if _is_sleeping:
		return
	_is_sleeping = true
	_hud.hide_prompt()
	_explorer.lie_down(_rooms.beds[0].lie)
	var evening := create_tween()
	evening.tween_interval(Explorer.LYING_TIME + 0.7)
	evening.tween_property(_eyelids, "color:a", 1.0, EYES_TIME)
	evening.tween_interval(0.4)
	await evening.finished
	# The island hears of these seconds when the player goes outside, see IslandLevel.come_back.
	Voyage.condition.live()
	home.visit_time += Climate.pass_until(WAKING_HOUR)
	Voyage.condition.sleep()
	_rain.volume_linear = sqrt(Climate.rain) * RAIN_VOLUME
	_burn(INF)
	var morning := create_tween()
	morning.tween_interval(0.9)
	morning.tween_property(_eyelids, "color:a", 0.0, EYES_TIME)
	morning.tween_interval(0.5)
	await morning.finished
	_explorer.get_up()
	_is_sleeping = false
	_at_bed = Bed.AWAY
	_hud.announce("Morning")


func _look_at_meal() -> Meal:
	var spot := Vector3.INF
	var what := Meal.NONE
	if home.kind == "player" and _rooms.fire != null and _explorer.burden:
		spot = (_rooms.fire as Transform3D).origin
		what = Meal.FISH
	elif _rooms.soup != null and Climate.hours_passed - _last_soup > SOUP_REST and Voyage.condition.can_use(BOWL, 0.0):
		spot = _rooms.soup
		what = Meal.SOUP
	if what == Meal.NONE:
		return what
	var way := (spot - _explorer.global_position) * Vector3(1, 0, 1)
	return what if way.length() < MEAL_DISTANCE and _explorer.view().dot(way.normalized()) > 0.6 else Meal.NONE


## The fish goes into the pan and then into the satchel.
func _fry() -> void:
	var fish: Cargo = _explorer.burden.bundle.things[0]
	var meal := SmallThing.fried(fish)
	if fish.is_important:
		_hud.tell("Not this one")
		return
	if not Voyage.satchel.has_room_for(meal):
		_hud.tell("The satchel is full")
		return
	_explorer.let_go()
	# The one outside had it in the arms as well.
	if is_instance_valid(Voyage.outside) and Voyage.outside.explorer().burden:
		var bundle := Voyage.outside.explorer().let_go().bundle
		Voyage.loads_on(Voyage.outside.island).erase(bundle)
	Voyage.satchel.add(meal)
	_sizzle.play()
	_hud.tell("%s  –  Fried %s in the satchel" % [GameInput.key_name(GameInput.SATCHEL), fish.kind.to_lower()])


func _eat_soup() -> void:
	_last_soup = Climate.hours_passed
	Voyage.condition.eat(BOWL)
	_hud.tell("Hot, and mostly potatoes")


## The player comes to in a bed: with the herb woman after they collapsed, or in their own after the boat sank.
func _wake_up() -> void:
	var how := Voyage.waking
	Voyage.waking = Voyage.Waking.NONE
	_is_sleeping = true
	_eyelids.color.a = 1.0
	if how == Voyage.Waking.FOUND:
		Voyage.condition.recover()
		# Not where the herb woman stands.
		_explorer.place(_rooms.beds[0].quilt * Vector3(0.92, 0.05, 2.15), 0.0)
	else:
		Voyage.condition.wake()
		_explorer.place((_rooms.beds[0].stop as Resident.Stop).place + Vector3.UP * 0.05, 0.0)
	_explorer.wake_in(_rooms.beds[0].lie)
	var morning := create_tween()
	morning.tween_interval(1.6)
	# Open for a moment, and heavy again.
	morning.tween_property(_eyelids, "color:a", 0.45, 1.3)
	morning.tween_property(_eyelids, "color:a", 1.0, 0.7)
	morning.tween_interval(0.4)
	morning.tween_property(_eyelids, "color:a", 0.0, EYES_TIME)
	await morning.finished
	if _nurse:
		_nurse.news.assign(["Easy now. Slowly. You are in my house, and you are staying in that bed until I say so.",
				"A stranger found you and carried you here. Set you down at my door, knocked twice, and was gone before I could ask a name.",
				"I got some soup into you. Eat something proper soon, or the next one may just walk past."])
		if Voyage.lost:
			_nurse.news.insert(2, "Not everything you had came with you. If the stranger took it, it was cheap for a life.")
		_neighbour = _nurse
		_hud.talk_to(_nurse)
		await _hud.until_silent()
		_neighbour = null
	_explorer.get_up()
	_is_sleeping = false
	_at_bed = Bed.AWAY
	if how == Voyage.Waking.SUNK:
		_hud.tell("The boat went down. It has been raised, but it needs the boat builder." + (" Lost: %s" % Voyage.lost if Voyage.lost else ""))
	elif Voyage.lost:
		_hud.tell("Lost: " + Voyage.lost)
	Voyage.lost = ""


func is_ashore(_point: Vector3) -> bool:
	return true


func is_walkable(_point: Vector3) -> bool:
	return true


## There is no water to keep the view out of.
func water_height(_point: Vector3) -> float:
	return -INF


func is_on_wood(_point: Vector3) -> bool:
	return true


## People light the lamp when it is dark and they are up, and keep the fire while they are at home.
func _burn(delta: float) -> void:
	var is_awake := home.kind == "hall" or home.kind == "player" and not _is_sleeping
	var is_home := home.kind == "player"
	for who in tenants:
		is_awake = is_awake or who.is_awake()
		is_home = is_home or not who.is_inside
	var dark := 1.0 - _daylight()
	_lamp_share = move_toward(_lamp_share, smoothstep(0.25, 0.6, dark) if is_awake else 0.0, delta * 0.8)
	_fire_share = move_toward(_fire_share, (1.0 if is_awake else 0.3) if is_home else 0.0, delta * 0.25)
	var flicker := 1.0 + 0.08 * sin(_time * 7.3) + 0.06 * sin(_time * 11.9 + 1.0) + 0.05 * sin(_time * 3.1)
	_lamp_light.light_energy = 1.5 * _lamp_share
	# The lantern in the player's hand.
	get_tree().call_group("lamps", "adjust", 1.0, smoothstep(0.25, 0.6, dark))
	_lamp_light.visible = _lamp_share > 0.01
	_lamp_glass[0].visible = _lamp_share < 0.3
	_lamp_glass[1].visible = _lamp_share >= 0.3
	# Embers glow even when nobody looks after them.
	_fire_light.light_energy = lerpf(0.3, 1.7, _fire_share) * flicker * lerpf(0.45, 1.0, dark)
	_flames.visible = _fire_share > 0.08
	_flames.scale = Vector3.ONE * lerpf(0.35, 1.0, _fire_share) * Vector3(1, 1.0 + (flicker - 1.0) * 1.6, 1)
	for light in _candles:
		light.light_energy = 0.8 * lerpf(1.0, flicker, 0.4) * lerpf(0.5, 1.0, dark)


## 1 on a bright day and 0 at night.
func _daylight() -> float:
	var colors := SkyWeather.colors_at(Climate.hour)
	return (1.0 - colors.murk) * smoothstep(0.25, 1.3, colors.energy) * lerpf(1.0, 0.45, Climate.gloom)


## The light of the hour and the weather. The windows look into a sky without shapes.
func _shine() -> void:
	var colors := SkyWeather.colors_at(Climate.hour)
	var day := _daylight()
	var gloom := Climate.gloom
	var sky := (colors.middle as Color).lerp(colors.horizon, 0.6).lerp(Color(0.36, 0.41, 0.45) * (colors.tint as Color), gloom * 0.8)
	sky = sky.lerp(NIGHT_SKY, colors.murk)
	_environment.background_color = sky
	_environment.ambient_light_color = Color(0.45, 0.55, 0.75).lerp(sky.lerp(Color(1.0, 0.94, 0.85), 0.55), day)
	_environment.ambient_light_energy = lerpf(0.16, 0.62, day)
	for light in _window_lights:
		light.light_color = sky.lerp(Color.WHITE, 0.4) if day > 0.02 else Color(0.5, 0.62, 0.9)
		light.light_energy = lerpf(0.12, 2.4, day)
	var to_light := Climate.light_direction()
	# The room does not turn with the house, so the sun does.
	_sun.global_basis = Basis.looking_at(home.at.basis.orthonormalized().inverse() * -to_light)
	_sun.light_color = colors.light
	_sun.light_energy = colors.energy * smoothstep(0.0, 0.12, to_light.y) * lerpf(1.5, 0.0, gloom)
	_sun.visible = _sun.light_energy > 0.01
	LowPoly.GLOW.set_shader_parameter("brightness", 0.8)
	LowPoly.GLOW.set_shader_parameter("fog_begin", 60.0)
	LowPoly.GLOW.set_shader_parameter("fog_end", 200.0)


## Opens outwards while somebody goes through.
func _swing_door(delta: float) -> void:
	var is_open := false
	for who in tenants:
		var way := (who.position - _rooms.door_place()) * Vector3(1, 0, 1)
		is_open = is_open or not who.is_inside and way.length() < 1.75 and who._is_walking
	_door.rotation.y = lerp_angle(_door.rotation.y, 1.75 if is_open else 0.0, 1.0 - exp(-6.0 * delta))


## Every stretch that people walk here, to check that nothing stands in the way.
func stretches() -> Array[PackedVector3Array]:
	return tenants[0]._roads.stretches() if not tenants.is_empty() else ([] as Array[PackedVector3Array])
