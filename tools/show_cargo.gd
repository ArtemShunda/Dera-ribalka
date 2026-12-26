extends SceneTree
## Takes pictures of the loaded boats, from behind and from above. Run with: --script tools/show_cargo.gd -- <folder> [closed] [boat ...]

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const CELL := Vector2i(800, 500)


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args().slice(1)
	var is_closed := "closed" in wanted
	wanted = wanted.slice(1) if is_closed else wanted
	for title in BOATS:
		if not wanted.is_empty() and title not in wanted:
			continue
		var stage := Node3D.new()
		root.add_child(stage)
		stage.add_child((load("res://scenes/ocean.tscn") as PackedScene).instantiate())
		(stage.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
		Climate.hour = 10.0
		var boat: Boat = (load("res://scenes/boat.tscn") as PackedScene).instantiate()
		boat.model = load("res://boats/%s.tres" % title)
		boat.moored = true
		boat.takes_chosen_model = false
		var hold := Voyage.hold_of(boat.model)
		for i in 5:
			var thing := Cargo.new("Herring")
			hold.add(thing)
			hold.pack(thing)
		for i in 14:
			hold.add(Cargo.new(["Cod", "Herring", "Redfish", "Mackerel", "Ice"][i % 5]))
			hold.things[-1].is_stowed = is_closed
		if not is_closed:
			hold.add(Cargo.new("Halibut"))
		hold.is_covered = is_closed
		hold.update()
		stage.add_child(boat)
		var camera := Camera3D.new()
		camera.fov = 38.0
		stage.add_child(camera)
		camera.make_current()
		for f in 90:
			await process_frame
		var sheet := Image.create(CELL.x * 2, CELL.y, false, Image.FORMAT_RGB8)
		var far := boat.model.hull_size.z / 5.4
		for i in 2:
			var focus := Vector3(0, 0.6, boat.model.stern * 0.55)
			camera.look_at_from_position(focus + [Vector3(2.6, 3.0, 4.2), Vector3(0.01, 5.6, 0.6)][i] * far, focus)
			for f in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(CELL.x, CELL.y)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
		sheet.save_png("%s/cargo_%s%s.png" % [OS.get_cmdline_user_args()[0], title, "_closed" if is_closed else ""])
		stage.free()
	quit()
