extends SceneTree
## Takes pictures of the rooms behind the doors. Run with:
## --script tools/show_rooms.gd -- <folder> [hour] [who ...]

const PEOPLE: Array[String] = ["old miner", "widow", "washerwoman", "deckhand", "pedlar", "angler", "children", "night watchman",
		"baker", "net mender", "herb woman", "bell ringer", "old fisherman", "boat builder", "player", "hall"]


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var arguments := OS.get_cmdline_user_args()
	var hour := float(arguments[1]) if arguments.size() > 1 else 11.0
	var who: Array[String] = []
	who.assign(Array(arguments.slice(2)) if arguments.size() > 2 else PEOPLE)
	Climate.day_minutes = 1.0e9
	await process_frame
	for kind in who:
		Climate.hour = hour
		var variant := PEOPLE.find(kind) + 1
		var plan := Houses.meeting_plan() if kind == "hall" else Houses.home_plan(true) if kind == "player" else Houses.village_plan(variant, true)
		Voyage.home = Home.new(kind, plan, Transform3D(Basis(Vector3.UP, variant * 1.3), Vector3.ZERO))
		var people: Array[Villager] = []
		if kind == "children":
			for child: String in ["girl", "boy"]:
				var one := Resident.new(child, [""] as Array[String])
				one.is_inside = true
				people.append(one)
		Voyage.home.tenants = people
		var level: HomeLevel = load("res://scenes/home_level.tscn").instantiate()
		level.get_node("Explorer").capture_on_start = false
		root.add_child(level)
		current_scene = level
		var camera := Camera3D.new()
		level.add_child(camera)
		camera.fov = 80.0
		var half := level._rooms.size * 0.5
		var sheet := Image.create(1920, 540, false, Image.FORMAT_RGB8)
		level.get_node("Hud").hide()
		level.get_node("Explorer").process_mode = Node.PROCESS_MODE_DISABLED
		level.get_node("Explorer").hide()
		level._explorer._body.hide()
		for view in 2:
			camera.make_current()
			if view == 0:
				camera.look_at_from_position(Vector3(0.3, 1.75, half.z - 0.25), Vector3(-0.1, 0.95, -half.z))
			else:
				camera.look_at_from_position(Vector3(-half.x * 0.25, 1.9, -half.z + 0.3), Vector3(0.1, 0.8, half.z))
			for f in 8:
				await process_frame
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(960, 540)
			sheet.blit_rect(shot, Rect2i(0, 0, 960, 540), Vector2i(view * 960, 0))
		sheet.save_png("%s/room_%s_%d.png" % [arguments[0], kind.replace(" ", "_"), int(hour)])
		level.queue_free()
		await process_frame
		for one in people:
			one.free()
	quit()
