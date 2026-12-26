extends SceneTree
## Takes pictures of the boats while they sail, to judge what swings and flaps on them.
## Run with: --script tools/show_boats.gd -- <folder> [storm] [night] [boat ...]

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const CELL := Vector2i(800, 500)
## What each picture shows.
const ORDER: Array[int] = [0, 2, 4, 1, 0, 4, 3, 2]
## Where the camera is, and what it looks at, for a boat as long as the cutter.
const VIEWS: Array = [
	[Vector3(-5.2, 2.4, 3.6), Vector3(0, 1.0, 0)], [Vector3(5.2, 2.6, -3.8), Vector3(0, 1.0, 0)],
	[Vector3(-2.9, 1.5, 2.2), Vector3(-0.9, 0.7, 0.8)], [Vector3(2.9, 1.4, 2.4), Vector3(0.9, 0.7, 0.8)],
	[Vector3(-4.0, 4.4, 2.8), Vector3(0, 3.0, -0.4)],
]


func _initialize() -> void:
	var wanted := Array(OS.get_cmdline_user_args().slice(1))
	var is_storm := "storm" in wanted
	var is_night := "night" in wanted
	wanted = wanted.filter(func(word: String) -> bool: return word in BOATS)
	for title in BOATS:
		if not wanted.is_empty() and title not in wanted:
			continue
		var stage := Node3D.new()
		root.add_child(stage)
		stage.add_child((load("res://scenes/ocean.tscn") as PackedScene).instantiate())
		(stage.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
		var boat: Boat = (load("res://scenes/boat.tscn") as PackedScene).instantiate()
		boat.model = load("res://boats/%s.tres" % title)
		boat.takes_chosen_model = false
		stage.add_child(boat)
		var camera := Camera3D.new()
		camera.fov = 42.0
		stage.add_child(camera)
		camera.make_current()
		# The weather sets its own hour when it begins.
		await physics_frame
		Climate.hour = 23.0 if is_night else 10.0
		Climate.switch_to(Climate.Weather.STORM if is_storm else Climate.Weather.CLEAR)
		var sheet := Image.create(CELL.x * 2, CELL.y * 4, false, Image.FORMAT_RGB8)
		var far := boat.model.hull_size.z / 5.4 * (1.45 if title == "smack" else 1.0)
		for i in ORDER.size():
			# First tied up, then sailing in curves.
			Input.action_release("move_forward")
			Input.action_release("turn_left")
			if i > 2:
				Input.action_press("move_forward")
			if i > 5:
				Input.action_press("turn_left")
			var view: Array = VIEWS[ORDER[i]]
			for f in 130:
				await physics_frame
			for f in 3:
				await process_frame
				var hull := boat.get_node("Hull") as Node3D
				var place := Transform3D(Basis(Vector3.UP, boat.global_rotation.y), hull.get_global_transform_interpolated().origin)
				var near: float = far if ORDER[i] < 2 else maxf(far * 0.9, 1.0)
				camera.look_at_from_position(place * ((view[0] as Vector3) * near), place * ((view[1] as Vector3) * near))
				camera.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(CELL.x, CELL.y)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 2 * CELL.x, i / 2 * CELL.y))
		sheet.save_png("%s/boat_%s%s%s.png" % [OS.get_cmdline_user_args()[0], title, "_storm" if is_storm else "", "_night" if is_night else ""])
		stage.free()
	quit()
