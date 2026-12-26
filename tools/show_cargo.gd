extends SceneTree
## Takes pictures of the loaded boats, from behind and from above. Run with: --script tools/show_cargo.gd -- <folder> [boat ...]

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const CELL := Vector2i(800, 500)


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args().slice(1)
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
		for i in boat.model.crates.size() * CargoHold.PER_CRATE:
			var thing := Cargo.new(["Cod", "Herring", "Redfish", "Mackerel", "Ice"][i % 5])
			hold.add(thing)
			thing.is_stowed = true
			thing.place = Vector2(-60 if i % 2 else 60, 60)
		for i in 2:
			var big := Cargo.new("Halibut")
			hold.add(big)
			big.is_stowed = true
		hold.is_covered = true
		hold.update()
		for kind: String in ["Cod", "Herring", "Rope"]:
			hold.add(Cargo.new(kind))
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
		sheet.save_png("%s/cargo_%s.png" % [OS.get_cmdline_user_args()[0], title])
		stage.free()
	quit()
