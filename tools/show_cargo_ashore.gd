extends SceneTree
## Takes pictures of the loaded boats at a jetty, where the catch is made of bodies, and says how it lies.
## Run with: --script tools/show_cargo_ashore.gd -- <folder> <small ones>x<big ones>[,...] [boat ...]
## With --headless --fixed-fps 60 it only counts, which is quick.

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const CELL := Vector2i(800, 600)
const SMALL: Array[String] = ["Cod", "Herring", "Redfish", "Mackerel", "Ice", "Herring"]


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	for title in BOATS:
		if words.size() > 2 and title not in words.slice(2):
			continue
		for load_size in words[1].split(","):
			await _show(title, words[0], int(load_size.get_slice("x", 0)), int(load_size.get_slice("x", 1)))
	quit()


func _show(title: String, folder: String, small: int, big: int) -> void:
	Voyage.boat = load("res://boats/%s.tres" % title)
	var hold := Voyage.hold_of(Voyage.boat)
	hold.things.clear()
	for n in small:
		hold.add(Cargo.new(SMALL[n % SMALL.size()]))
	for n in big:
		hold.add(Cargo.new("Halibut"))
	Climate.hour = 11.0
	var level: IslandLevel = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	(level.get_node("Explorer") as Explorer).capture_on_start = false
	for step in level.steps():
		step.call()
	SceneChange.busy = true
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	await level.cargo.settle()
	SceneChange.busy = false
	for f in 90:
		await physics_frame
	var boat: Boat = level.get_node("Boat")
	var model := boat.model
	var spilled := 0
	var highest := 0.0
	for body: LooseThing in level.cargo.get_children().filter(func(node: Node) -> bool: return node is LooseThing):
		var spot := level.cargo.deck.local(body.global_position)
		highest = maxf(highest, spot.y)
		var is_in: bool = level.cargo.deck.is_in_storage(body.global_position) or level.cargo._crates.any(func(crate: CrateBody) -> bool: return crate.holds(body.global_position))
		if not is_in:
			spilled += 1
			print("  outside: %s at %s" % [body.thing.kind, spot])
	print("%s: %d aboard, %d outside the containers, the highest at %.2f" % [title, hold.things.size(), spilled, highest])
	if DisplayServer.get_name() == "headless":
		level.free()
		return
	(level.get_node("Hud") as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 55.0
	level.add_child(camera)
	camera.make_current()
	var sheet := Image.create(CELL.x * 3, CELL.y, false, Image.FORMAT_RGB8)
	# From behind on starboard, from above, and as the player sees it on deck.
	var middle := model.storage_place.z
	var from: Array[Vector3] = [Vector3(1.7, 3.0, model.stern + 0.9), Vector3(0.01, 4.4, middle + 0.2), Vector3(0.5, 1.45, model.boarding + 0.1)]
	var to: Array[Vector3] = [Vector3(0, 0.6, middle - 0.1), Vector3(0, 0.5, middle), Vector3(model.storage_place.x, model.storage_place.y + 0.2, middle)]
	var i := 0
	while i < 3:
		var hull := level.cargo.deck.place()
		camera.look_at_from_position(hull * (from[i] * boat.size), hull * (to[i] * boat.size))
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		var wide := mini(shot.get_width(), shot.get_height() * CELL.x / CELL.y)
		shot = shot.get_region(Rect2i((shot.get_width() - wide) / 2, 0, wide, shot.get_height()))
		shot.resize(CELL.x, CELL.y)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
		if i == 2 and level.cargo.deck.hatch and not boat.cargo.is_hatch_open:
			# Once more with the hatch open.
			sheet.save_png("%s/ashore_%s_%dx%d_shut.png" % [folder, title, small, big])
			level.cargo._use_hatch()
			for f in 60:
				await process_frame
			i = -1
		i += 1
	sheet.save_png("%s/ashore_%s_%dx%d.png" % [folder, title, small, big])
	level.free()
