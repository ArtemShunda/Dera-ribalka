extends SceneTree
## Goes through hunger, wounds and a damaged boat, and says what does not work. Takes pictures if it has a window.
## The parts do not need each other: run them at the same time.
## Run with: --fixed-fps 60 --script tools/check_condition.gd -- <folder> <rules|falls|body|collapse|house|sink|food|home|settings|boat|bilge> [boat]

var PATH := "user://check_condition_%d.cfg" % OS.get_process_id()

var _level: Node
var _player: Explorer
var _hud: Hud
var _failures := 0


func _initialize() -> void:
	seed(4)
	GameInput.path = PATH
	Climate.hour = 11.0
	var part: String = OS.get_cmdline_user_args()[1]
	await call("_check_" + part)
	DirAccess.remove_absolute(PATH)
	print("%s: %d failures" % [" ".join(OS.get_cmdline_user_args().slice(1)), _failures])
	quit(1 if _failures else 0)


# ---------------------------------------------------------------- without a level

func _check_rules() -> void:
	var one := Condition.new()
	var falls := []
	one.collapsed.connect(func() -> void: falls.append(Climate.hours_passed))
	var states := {}
	while falls.is_empty() and Climate.hours_passed < 100.0:
		Climate.hours_passed += 0.05
		one.live()
		if not states.has(one.hunger_state()):
			states[one.hunger_state()] = snappedf(Climate.hours_passed, 0.1)
	print("Hunger begins at (hours): ", states, ", collapsed at ", falls)
	_check(falls.size() == 1 and absf(falls[0] - 48.0) < 0.3, "without food one collapses after 2 days")
	_check(absf(states[Condition.Hunger.HUNGRY] - 24.0) < 0.3 and absf(states[Condition.Hunger.STARVING] - 36.0) < 0.3, "hungry after 1 day, starving after 1.5")
	_check(one.is_down(), "down until somebody helps")
	one.recover()
	_check(not one.is_down() and one.health > 0.0 and one.hunger_state() == Condition.Hunger.HUNGRY, "found: alive, weak and hungry")
	# All at once must be the same as bit by bit.
	var two := _fresh()
	Climate.hours_passed += 42.0
	two.live()
	_check(absf(two.health - 0.5) < 0.02, "42 hours at once leave half of the health (%.2f)" % two.health)
	var three := _fresh()
	Climate.hours_passed += 12.0
	three.health = 0.3
	three.sleep()
	_check(three.health == 1.0 and absf(three.food - 0.875) < 0.01, "a night heals, and makes half as hungry")
	three.food = 0.1
	three.health = 0.3
	Climate.hours_passed += 12.0
	three.sleep()
	_check(three.health == 0.3 and three.food > 0.0, "not on an empty stomach")
	Condition.is_hunger_on = false
	Climate.hours_passed += 200.0
	three.live()
	_check(absf(three.food - 0.03) < 0.1 and three.health == 1.0 and three.hunger_state() == Condition.Hunger.NORMAL, "without hunger one never starves, and heals")
	Condition.is_hunger_on = true
	for speed: Array in [[5.0, 1.0], [10.0, 1.0], [13.0, 0.72], [20.0, 0.0]]:
		var four := _fresh()
		four.land(speed[0])
		_check(absf(four.health - speed[1]) < 0.02, "landing at %d m/s leaves %.2f" % [speed[0], four.health])
	for title in ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]:
		var model: BoatModel = load("res://boats/%s.tres" % title)
		var damage := HullDamage.new(model)
		var blows := 0
		while not damage.is_sunk():
			damage.hit(model.max_speed / Boat.HARDEST_CRASH, Vector3(1, 0.5, 0), Vector3.LEFT)
			blows += 1
		print("%s: sinks after %d crashes at full speed" % [title, blows])
		_check(blows > 1, "more than one blow")
	_check(HullDamage.cost(0.25) == 0.0, "a bump costs nothing")


func _fresh() -> Condition:
	var one := Condition.new()
	one._lived_until = Climate.hours_passed
	return one


# ---------------------------------------------------------------- on an island

func _check_falls() -> void:
	await _go_ashore()
	var spot := (_level as IslandLevel).landmarks()["The village square"] as Transform3D
	for fall: Array in [[1.3, true], [3.0, true], [6.0, false], [9.0, false]]:
		Voyage.condition.health = 1.0
		_player.place(spot.origin + Vector3.UP * fall[0], 0.0)
		await _wait(130)
		print("From %.1f m: health %.2f" % [fall[0], Voyage.condition.health])
		_check((Voyage.condition.health == 1.0) == fall[1] and Voyage.condition.health > 0.0, "a fall from %.1f m" % fall[0])
	# Jumping around, also downhill, never hurts.
	Voyage.condition.health = 1.0
	_player.place((_level as IslandLevel).landmarks()["The lookout"].origin, 1.0)
	Input.action_press(GameInput.FORWARD)
	Input.action_press(GameInput.RUN)
	Voyage.condition.was_hurt.connect(func(amount: float) -> void: print("  hurt by %.2f at %s" % [amount, _player.global_position]))
	for i in 14:
		Input.action_press(GameInput.JUMP)
		await _wait(3)
		Input.action_release(GameInput.JUMP)
		_player._yaw += randf_range(-0.6, 0.6)
		await _wait(45)
	Input.action_release(GameInput.FORWARD)
	Input.action_release(GameInput.RUN)
	print("After jumping down from the lookout: ", Voyage.condition.health)


func _check_body() -> void:
	await _go_ashore()
	(_level as IslandLevel).visit((_level as IslandLevel).landmarks()["The village square"])
	var condition := Voyage.condition
	for from_outside: bool in [false, true]:
		Explorer.from_outside = from_outside
		var seen := "outside" if from_outside else "eyes"
		for state: Array in [["fine", 1.0, 1.0], ["hurt", 0.55, 1.0], ["badly", 0.25, 1.0], ["starving", 0.6, 0.1]]:
			condition.health = state[1]
			condition.food = state[2]
			_player._time = 8.6
			await _wait(80)
			await _picture("body_%s_%s" % [state[0], seen])
	var veil := _hud.find_children("*", "ConditionView", false, false)[0].get("_veil") as ColorRect
	condition.health = 0.25
	await _wait(60)
	_check(veil.visible and veil.size.x >= root.get_visible_rect().size.x, "the darkness covers the whole picture")
	# From in front and walking: how the body looks to others.
	condition.food = 1.0
	condition.health = 0.25
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_level.add_child(camera)
	camera.make_current()
	Input.action_press(GameInput.FORWARD)
	var from := _player.global_position
	for i in 3:
		await _wait(23)
		camera.look_at_from_position(_player.global_position + _player.view() * 2.6 + Vector3(1.0, 1.4, 0.6), _player.global_position + Vector3.UP * 0.9)
		await _picture("limp_%d" % i)
	Input.action_release(GameInput.FORWARD)
	_check(from.distance_to(_player.global_position) / (69.0 / 60.0) < 4.0, "badly hurt, one is slow")
	Input.action_press(GameInput.FORWARD)
	Input.action_press(GameInput.RUN)
	condition.health = 1.0
	condition.food = 0.1
	await _wait(60)
	var fast := Vector2(_player.velocity.x, _player.velocity.z).length()
	await _wait(400)
	_check(condition.breath < 0.6, "starving, one is soon out of breath")
	print("Running at %.1f, later %.1f" % [fast, Vector2(_player.velocity.x, _player.velocity.z).length()])
	Input.action_release(GameInput.FORWARD)
	Input.action_release(GameInput.RUN)


## From the village square to the herb woman, and out of her house.
func _check_collapse() -> void:
	await _go_ashore()
	var island := _level
	(_level as IslandLevel).visit((_level as IslandLevel).landmarks()["The village square"])
	for kind: String in ["Shell", "Coin", "Glass", "Letter"]:
		Voyage.satchel.add(SmallThing.new(kind))
	_player.take(Burden.new(CargoLoad.single(Cargo.new("Cod"))))
	await _wait(20)
	await _collapse()
	_check(_level is HomeLevel and (_level as HomeLevel).home.kind == "herb woman", "wakes up at the herb woman's")
	_check(Voyage.outside == island, "the island is kept")
	await _wake_at_herb_woman()
	_check(Voyage.satchel.count("Letter") == 1 and Voyage.satchel.count("Lantern") == 1, "important things are not lost")
	_check(Voyage.satchel.things.size() == 3, "half of the small things are (%d left)" % Voyage.satchel.things.size())
	await _leave_house()
	_check(_level == island and not (_level as IslandLevel).explorer().has_collapsed() and _player.burden == null, "back on the island, on their feet, with empty arms")
	await _wait(60)
	_check(Voyage.loads_on((_level as IslandLevel).island).is_empty(), "the fish is gone")
	var before := _player.global_position
	Input.action_press(GameInput.FORWARD)
	await _wait(60)
	Input.action_release(GameInput.FORWARD)
	_check(before.distance_to(_player.global_position) > 1.0, "the player can walk")


## Collapsing in one's own house, and once more in the herb woman's.
func _check_house() -> void:
	await _go_ashore()
	Voyage.go_inside(_level, (_level as IslandLevel).home_of("player"))
	await _until_there()
	await _collapse()
	_check(_level is HomeLevel and (_level as HomeLevel).home.kind == "herb woman" and is_instance_valid(Voyage.outside), "from the own house to hers")
	await _wake_at_herb_woman()
	await _collapse()
	_check((_level as HomeLevel).home.kind == "herb woman", "and again")
	await _wake_at_herb_woman()
	await _leave_house()
	_check(_level is IslandLevel, "out again")


func _collapse() -> void:
	Voyage.condition.hurt(2.0)
	await _wait(70)
	await _picture("collapse")
	await _wait(45)
	await _picture("collapse_later")
	await _until_there()


func _wake_at_herb_woman() -> void:
	var room := _level as HomeLevel
	await _wait(100)
	await _picture("wake_blink")
	for i in 900:
		if _hud.is_talking():
			break
		await physics_frame
	_check(_hud.is_talking(), "the herb woman talks")
	await _wait(120)
	await _picture("wake_talk")
	for i in 14:
		if _hud.is_talking():
			_hud._dialogue.go_on()
			await _wait(6)
	_check(not _hud.is_talking(), "she finishes")
	await _wait(200)
	_check(_player.lying() <= 0.0, "the player gets up")
	await _picture("wake_up")
	var before := _player.global_position
	Input.action_press(GameInput.FORWARD)
	await _wait(40)
	Input.action_release(GameInput.FORWARD)
	_check(before.distance_to(_player.global_position) > 0.4, "and is not stuck (%.2f m)" % before.distance_to(_player.global_position))
	_check(room.tenants[0].is_present(), "she is there")
	print("Hour %.1f, health %.2f, food %.2f" % [Climate.hour, Voyage.condition.health, Voyage.condition.food])


# ---------------------------------------------------------------- at sea

func _check_sink() -> void:
	await _set_sail("skiff")
	var boat := get_first_node_in_group("boat") as Boat
	var start := boat.global_transform
	for i in 5:
		boat.cargo.hold.add(Cargo.new("Cod"))
	var ring := Cargo.new("Rope")
	ring.is_important = true
	boat.cargo.hold.add(ring)
	# A wall in open water to run into.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(30, 8, 2)
	wall.add_child(shape)
	_level.add_child(wall)
	wall.global_position = boat.global_position - boat.global_basis.z * 14.0
	var crashes := 0
	Input.action_press(GameInput.FORWARD)
	for i in 5400:
		await physics_frame
		if boat.damage.wounds.size() > crashes:
			crashes = boat.damage.wounds.size()
			print("Crash %d: %.2f hits, speed %.0f%%" % [crashes, boat.damage.amount, boat.damage.pace() * 100.0])
			await _wait(25)
			await _picture("crash_%d" % crashes)
			if boat.is_sinking():
				break
			boat.global_transform = start
	Input.action_release(GameInput.FORWARD)
	_check(boat.is_sinking(), "the boat sinks")
	for i in 3:
		await _wait(55)
		await _picture("sinking_%d" % i)
	await _until_there()
	_check(_level is HomeLevel and (_level as HomeLevel).home.kind == "player", "wakes up at home")
	_check(Voyage.outside.island.title == "Lantern Rock", "on Lantern Rock")
	var hold := Voyage.hold_of(boat_model("skiff"))
	# A crash before may have thrown it into the sea, where it floats until somebody comes for it.
	print("In the hold: %d, adrift: %d" % [hold.things.size(), Voyage.adrift.size()])
	_check(hold.things.size() + Voyage.adrift.size() == 1 and hold.things.all(func(thing: Cargo) -> bool: return thing.is_important), "only the important thing is left")
	var began := Climate.hours_passed
	for i in 900:
		if _player.lying() <= 0.0:
			break
		await physics_frame
	print("Out of bed after %.1f s" % ((Climate.hours_passed - began) / 24.0 * 960.0))
	await _picture("home_again")
	_check(_player.lying() <= 0.0, "the player gets up")
	await _leave_house()
	await _wait(30)
	_check(Voyage.damage_of(boat_model("skiff")).share() > 0.6, "the boat is still damaged")
	# To sea again: the boat must lie at the jetty of Lantern Rock.
	Voyage.set_sail(_level)
	await _until_there()
	boat = get_first_node_in_group("boat") as Boat
	_check(boat.global_position.distance_to(Voyage.home_berth.origin) < 3.0 and not boat.is_sinking(), "the boat lies at its jetty")


## How each boat looks with wounds, and its hold with water in it.
func _check_boat() -> void:
	var title: String = OS.get_cmdline_user_args()[2]
	await _set_sail(title)
	var boat := get_first_node_in_group("boat") as Boat
	var size := boat.model.hull_size
	for i in 7:
		boat.cargo.hold.add(Cargo.new(["Cod", "Herring", "Rope", "Mackerel", "Ice", "Redfish", "Cod"][i]))
		boat.cargo.hold.things[-1].is_stowed = true
		boat.cargo.hold.things[-1].place = Vector2((i % 3 - 1) * 75.0, boat.model.hold_size.y * (0.25 + 0.25 * (i / 3)))
	for spot: Vector3 in [Vector3(1, 0.5, -0.12), Vector3(1, 0.5, 0.2), Vector3(-1, 0.5, 0.05), Vector3(0.1, 0.5, -0.5)]:
		var place := Vector3(spot.x * size.x * 0.5, spot.y, spot.z * size.z)
		boat.damage.hit(0.62, place, Vector3(0, 0, 1) if absf(spot.x) < 0.5 else Vector3(-spot.x, 0, 0))
	boat.damage.amount = boat.model.toughness * 0.7
	boat.damage.changed.emit()
	var trouble: HullTrouble = boat.get_node("Hull").find_children("*", "HullTrouble", false, false)[0]
	var faces := trouble._broken.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_check(faces.size() > 4 * 3 * 12, "every wound is on the hull (%d corners)" % faces.size())
	Input.action_press(GameInput.FORWARD)
	await _wait(240)
	await _picture("boat_%s_view" % title)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_level.add_child(camera)
	camera.make_current()
	for view: Array in [["right", Vector3(4.6, 1.5, -1.6)], ["bow", Vector3(1.6, 1.4, -6.4)], ["above", Vector3(-2.2, 4.6, 3.6)], ["astern", Vector3(4.4, 2.2, 6.0)]]:
		await _wait(20)
		var place := boat.global_transform
		camera.look_at_from_position(place * ((view[1] as Vector3) * size.z / 5.0), place * Vector3(0, 0.5, 0))
		await _picture("boat_%s_%s" % [title, view[0]])
	Input.action_release(GameInput.FORWARD)
	_hud._hold_page.open(boat)
	await _wait(200)
	await _picture("hold_%s" % title)
	var page := _hud._hold_page
	var floating := page._items.filter(func(one: HoldPage.Item) -> bool: return one.slot < 0 and one.cargo.is_fish() and one.position.y < boat.model.hold_size.y * 0.8)
	_check(page._items.size() >= 7 and floating.size() >= 3, "fish float in the hold (%d)" % floating.size())
	_check(page._items.all(func(one: HoldPage.Item) -> bool: return one.slot >= 0 or Geometry2D.is_point_in_polygon(one.position, page.hold.outside())), "nothing floats out of it")
	page.close()


## The water and the wounds in the open skiff at the jetty, from where the player stands and from close by.
func _check_bilge() -> void:
	await _go_ashore()
	var boat := _level.get_node("Boat") as Boat
	for kind: String in ["Ice", "Redfish", "Herring", "Mackerel"]:
		boat.cargo.hold.add(Cargo.new(kind))
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_level.add_child(camera)
	camera.make_current()
	_hud.hide()
	for spot: Vector3 in [Vector3(1, 0.5, -0.12), Vector3(-1, 0.5, -0.05), Vector3(0.5, 0.5, -0.4)]:
		boat.damage.hit(0.62, Vector3(spot.x * 0.85, spot.y, spot.z * 3.9), Vector3(-signf(spot.x), 0, 0))
	for share: float in [0.12, 0.4, 0.72, 1.0]:
		boat.damage.amount = boat.model.toughness * share
		boat.damage.changed.emit()
		await _wait(60)
		for view: Array in [["top", Vector3(-0.35, 2.35, 1.9), Vector3(0, 0.3, 0.1)], ["side", Vector3(-2.2, 1.5, -1.2), Vector3(0, 0.4, -0.3)], ["low", Vector3(0.1, 1.15, 1.7), Vector3(-0.1, 0.3, -0.6)]]:
			if view[0] != "top" and share != 0.72:
				continue
			var place := (boat.get_node("Hull") as Node3D).global_transform
			camera.look_at_from_position(place * (view[1] as Vector3), place * (view[2] as Vector3))
			await _picture("bilge_%s_%d" % [view[0], share * 100.0])
	Climate.hour = 23.5
	await _wait(90)
	var hull := (boat.get_node("Hull") as Node3D).global_transform
	camera.look_at_from_position(hull * Vector3(-0.35, 2.35, 1.9), hull * Vector3(0, 0.3, 0.1))
	await _picture("bilge_night")


# ---------------------------------------------------------------- eating

func _check_food() -> void:
	await _go_ashore("tug")
	var satchel := Voyage.satchel
	var condition := Voyage.condition
	var boat := _level.get_node("Boat") as Boat
	await _wait(40)
	for kind: String in ["Halibut", "Ice", "Cod"]:
		boat.cargo.hold.add(Cargo.new(kind))
	await _wait(30)
	var page := _hud._hold_page
	page.open(boat)
	await _wait(40)
	for i in 3:
		var kind: String = ["Cod", "Ice", "Halibut"][i]
		var found := page._items.filter(func(one: HoldPage.Item) -> bool: return one.cargo.kind == kind)
		page._mouse = page._place_of(found[0]).origin
		page._grab(found[0])
		page._mouse = HoldPage.STOVE.get_center()
		await _wait(10)
		page._let_go()
		await _wait(5)
		if i == 0:
			await _picture("stove")
	_check(satchel.count("Fish") == 4, "one meal from a cod, three from a halibut (%d)" % satchel.count("Fish"))
	_check(boat.cargo.hold.things.size() == 1 and boat.cargo.hold.things[0].kind == "Ice", "the ice stays")
	page.close()
	satchel.add(SmallThing.new("Bread"))
	satchel.add(SmallThing.new("Herbs"))
	var bad := Cargo.new("Cod")
	bad.freshness = 0.1
	satchel.add(SmallThing.fried(bad))
	var bag := _hud._satchel_page
	bag.try_to_open()
	await _wait(190)
	await _picture("satchel_full")
	condition.food = 1.0
	await _click_on(bag, "Bread")
	_check(satchel.count("Bread") == 1, "nobody eats without hunger")
	condition.food = 0.2
	condition.health = 0.3
	await _wait(20)
	await _picture("satchel_worst")
	condition.food = 0.3
	condition.health = 0.5
	await _wait(20)
	await _picture("satchel_hungry")
	await _click_on(bag, "Bread")
	_check(satchel.count("Bread") == 0 and absf(condition.food - 0.65) < 0.02, "a click eats the bread (%.2f)" % condition.food)
	await _click_on(bag, "Herbs")
	_check(satchel.count("Herbs") == 0 and absf(condition.health - 0.85) < 0.02, "herbs heal (%.2f)" % condition.health)
	_check(condition.hunger_state() == Condition.Hunger.FED, "well fed after a meal")
	bag.close()
	# At sea.
	condition.food = 0.4
	Voyage.boat = boat_model("tug")
	Voyage.set_sail(_level)
	await _until_there()
	bag = _hud._satchel_page
	bag.try_to_open()
	_check(bag.visible, "the satchel opens at sea")
	await _wait(150)
	await _picture("satchel_at_sea")
	var count := satchel.count("Fish")
	await _click_on(bag, "Fish")
	_check(satchel.count("Fish") == count - 1, "one can eat at sea")
	await _click_on(bag, "Lantern")
	_check(satchel.in_hand == null, "but not hold the lantern")
	bag.close()


func _click_on(bag: SatchelPage, kind: String) -> void:
	var item: SatchelPage.Item = bag._items.filter(func(one: SatchelPage.Item) -> bool: return one.thing.kind == kind)[0]
	bag._mouse = bag._bag_at(1.0) * item.position
	bag._grab(item)
	bag._let_go()
	await _wait(5)


## Supper at home, soup in the meeting house, gifts and the mended boat.
func _check_home() -> void:
	await _go_ashore()
	var island := _level as IslandLevel
	Voyage.condition.food = 0.4
	_player.take(Burden.new(CargoLoad.single(Cargo.new("Redfish"))))
	island._door = island.home_of("player")
	var key := InputEventAction.new()
	key.action = GameInput.INTERACT
	key.pressed = true
	island._unhandled_input(key)
	await _until_there()
	_check(_level is HomeLevel and _player.burden != null, "a small fish may come home")
	var room := _level as HomeLevel
	var fire: Vector3 = (room._rooms.fire as Transform3D).origin
	_player.place(Vector3(fire.x - 1.2, 0.05, fire.z), -PI / 2)
	await _wait(20)
	await _picture("fry_at_home")
	_check(room._at_meal == HomeLevel.Meal.FISH, "the fire offers to fry it")
	room._unhandled_input(key)
	await _wait(20)
	_check(Voyage.satchel.count("Fish") == 1 and _player.burden == null, "it is in the satchel")
	await _leave_house()
	_check(_player.burden == null, "and no longer in the arms outside")
	Voyage.go_inside(_level, (_level as IslandLevel).home_of("hall"))
	await _until_there()
	room = _level as HomeLevel
	var pot: Vector3 = room._rooms.soup
	_player.place(Vector3(pot.x, 0.05, pot.z + 1.15), 0.0)
	_player._pitch = -0.5
	await _wait(30)
	await _picture("soup")
	_check(room._at_meal == HomeLevel.Meal.SOUP, "there is soup")
	room._unhandled_input(key)
	await _wait(20)
	_check(Voyage.condition.food > 0.85 and room._at_meal == HomeLevel.Meal.NONE, "one bowl a day")
	await _leave_house()
	# The baker gives a loaf, but only one a day. The builder mends the boat.
	var people := (_level as IslandLevel)._scenery.villagers
	var baker: Villager = people.filter(func(who: Villager) -> bool: return who.title == "baker")[0]
	for i in 2:
		_hud.talk_to(baker)
		await _wait(5)
		_hud._dialogue.close()
		await _wait(20)
	_check(Voyage.satchel.count("Bread") == 1, "one loaf a day (%d)" % Voyage.satchel.count("Bread"))
	var damage := (_level.get_node("Boat") as Boat).damage
	damage.hit(0.6, Vector3(0.8, 0.5, 0.2), Vector3.LEFT)
	var builder: Villager = people.filter(func(who: Villager) -> bool: return who.title == "boat builder")[0]
	_hud.talk_to(builder)
	_check(damage.amount > 0.0, "not before the talk is over")
	await _wait(5)
	_hud._dialogue.close()
	_check(damage.amount == 0.0 and damage.wounds.is_empty(), "the builder mends the boat")


func _check_settings() -> void:
	await _go_ashore()
	var menu: Node = _level.find_children("PauseMenu", "", true, false)[0]
	menu.open()
	menu._show_page(menu.get_node("SettingsPage"))
	var book := menu.get_node("SettingsPage/Book")
	for title: String in ["Game", "Testing"]:
		book.open_page(menu.get_node("SettingsPage/Book/Pages/" + title))
		await _wait(30)
		await _picture("settings_" + title.to_lower())
	menu.get_node("SettingsPage/Book/Pages/Game")._hunger.pressed.emit()
	_check(not Condition.is_hunger_on, "hunger can be switched off")
	Condition._is_loaded = false
	Condition.is_hunger_on = true
	Condition.load_choices()
	_check(not Condition.is_hunger_on, "and stays off")
	menu.close()


# ---------------------------------------------------------------- helpers

func boat_model(title: String) -> BoatModel:
	return load("res://boats/%s.tres" % title)


func _go_ashore(title := "skiff") -> void:
	Voyage.boat = boat_model(title)
	await _enter(Voyage.ISLAND_SCENE)


func _set_sail(title: String) -> void:
	Voyage.boat = boat_model(title)
	await _enter(Voyage.SEA_SCENE)


func _enter(path: String) -> void:
	_level = (load(path) as PackedScene).instantiate()
	(_level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	root.add_child(_level)
	current_scene = _level
	_look_around()
	await _wait(30)


## The nodes of the level that the player is in now.
func _look_around() -> void:
	_level = current_scene
	_hud = _level.get_node("Hud")
	_player = _level.get_node_or_null("Explorer")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _until_there() -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 20000:
		await process_frame
		if SceneChange.busy:
			break
	while Time.get_ticks_msec() - start < 60000:
		await process_frame
		if not SceneChange.busy:
			break
	_check(not SceneChange.busy, "the way there ends")
	_look_around()


func _leave_house() -> void:
	Voyage.go_outside(_level)
	await _until_there()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], title])


func _check(is_fine: bool, what: String) -> void:
	if not is_fine:
		_failures += 1
	print("%s  %s" % ["ok  " if is_fine else "FAIL", what])
