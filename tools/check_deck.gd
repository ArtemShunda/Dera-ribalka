extends SceneTree
## Walks from the jetty onto every moored boat and wanders and jumps about at random, in fair weather and in a
## storm, and with "crouch" goes down and up on the way. Says whether the player gets on board, reaches every container and crate, and ever gets stuck.
## Run with: --headless --fixed-fps 60 --script tools/check_deck.gd -- [crouch] [boat ...], best one process per boat.

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const SECONDS := 60
const WAYS: Array[StringName] = [&"move_forward", &"move_back", &"turn_left", &"turn_right"]


var _with_crouch := false


func _initialize() -> void:
	var wanted := Array(OS.get_cmdline_user_args())
	_with_crouch = "crouch" in wanted
	wanted.erase("crouch")
	for title in BOATS:
		if not wanted.is_empty() and title not in wanted:
			continue
		for weather: Climate.Weather in [Climate.Weather.CLEAR, Climate.Weather.STORM]:
			await _check(title, weather)
	quit()


func _check(title: String, weather: Climate.Weather) -> void:
	seed(5)
	Climate.hour = 11.0
	Climate.switch_to(weather)
	Voyage.boat = load("res://boats/%s.tres" % title)
	var level: IslandLevel = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	var player: Explorer = level.get_node("Explorer")
	player.capture_on_start = false
	root.add_child(level)
	current_scene = level
	for f in 30:
		await physics_frame
	var boat: Boat = level.get_node("Boat")
	var deck := level.cargo.deck
	var model := boat.model

	# Over the gangplank, straight in from the jetty.
	var berth := boat.global_transform.orthonormalized()
	var start := berth * (Vector3(model.jetty_distance() + 0.9, 0, model.boarding) * boat.size)
	start.y = Island.DECK_HEIGHT * boat.size + 0.15
	var inward := -berth.basis.x
	player.place(start, atan2(-inward.x, -inward.z))
	Input.action_press(&"move_forward")
	var boarded := -1.0
	for f in 240:
		await physics_frame
		if boarded < 0.0 and deck.is_aboard(player.global_position) and deck.local(player.global_position).x < model.hull_size.x * 0.5 - 0.35 and player.is_on_floor():
			boarded = f / 60.0
	Input.action_release(&"move_forward")

	# What the player wants to reach, and how close they got.
	var goals := {}
	for i in deck.storages.size():
		goals["container %d" % (i + 1)] = deck.storages[i].stand().origin
	goals["crates"] = DeckStorage.crates(model)[0].origin
	var nearest := {}
	var rescued := 0
	var stuck := 0
	var anchor := player.global_position
	var lowest := INF
	var strayed := 0.0
	for f in SECONDS * 60:
		if f % 30 == 0:
			for way in WAYS:
				Input.action_release(way)
			Input.action_press(WAYS[randi() % 2])
			if randf() < 0.6:
				Input.action_press(WAYS[2 + randi() % 2])
		if _with_crouch and f % 110 == 0:
			if f % 220 == 0:
				Input.action_press(GameInput.CROUCH)
			else:
				Input.action_release(GameInput.CROUCH)
		if f % 47 == 0:
			Input.action_press(GameInput.JUMP)
		elif f % 47 == 3:
			Input.action_release(GameInput.JUMP)
		if deck.hatch and f % 170 == 169:
			level.cargo._use_hatch()
		var before := player.global_position
		await physics_frame
		if player.global_position.distance_to(before) > 0.5:
			rescued += 1
		if f % 300 == 299:
			# Five seconds of trying in all directions.
			if strayed < 0.25:
				stuck += 1
				print("  stuck at ", deck.local(player.global_position))
			anchor = player.global_position
			strayed = 0.0
		strayed = maxf(strayed, anchor.distance_to(player.global_position))
		var spot := deck.local(player.global_position)
		lowest = minf(lowest, player.global_position.y)
		for goal: String in goals:
			var away := Vector2(spot.x - goals[goal].x, spot.z - goals[goal].z).length() * boat.size
			nearest[goal] = minf(nearest.get(goal, INF), away)
		if not deck.is_aboard(player.global_position) and f % 240 == 239:
			# Back on board for more.
			player.place(start, atan2(-inward.x, -inward.z))
			for way in WAYS:
				Input.action_release(way)
			Input.action_press(&"move_forward")
			for k in 100:
				await physics_frame
			anchor = player.global_position
			strayed = 1.0
	for way in WAYS + [GameInput.CROUCH]:
		Input.action_release(way)
	var reached := ""
	for goal: String in nearest:
		reached += ", %s %.1f m" % [goal, nearest[goal]]
	print("%s %s: aboard after %.1f s, stuck %d times, put back %d times, lowest %.1f%s" % [title, "storm" if weather == Climate.Weather.STORM else "fair", boarded, stuck, rescued, lowest, reached])
	level.free()
