extends SceneTree
## Shows what the fisherman does behind his counter, moment by moment, in one picture.
## Run with: --script tools/show_moves.gd -- <folder>

const CELL := Vector2i(480, 540)
## Time, how much he minds the player, where the player is, seconds since the last word and since he saw them.
const MOMENTS := [[2.0, 0.0, 0.0, 99.0, 99.0], [9.3, 0.0, 0.0, 99.0, 99.0], [10.4, 0.0, 0.0, 99.0, 99.0], [7.5, 0.0, 0.0, 99.0, 99.0],
		[3.0, 1.0, 0.0, 99.0, 1.4], [3.0, 1.0, 0.9, 99.0, 99.0], [3.0, 1.0, -0.5, 1.5, 99.0], [3.0, 1.0, 0.0, 99.0, 0.7]]


func _initialize() -> void:
	var view := SubViewport.new()
	view.size = CELL
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.45, 0.55, 0.57)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.8, 0.92)
	sky.environment.ambient_light_energy = 0.6
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.65, 0.75, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 15.0
	world.add_child(sun)
	var counter := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.6, 0.07, 0.6)
	counter.mesh = box
	counter.position = Vector3(0, 1.03, 0.79)
	world.add_child(counter)
	var who := Villager.fishmonger()
	who.rotation.y = PI
	world.add_child(who)
	who.set_process(false)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.fov = 34.0
	camera.look_at_from_position(Vector3(0.75, 1.75, 2.6), Vector3(0, 1.3, 0.1))
	var sheet := Image.create(CELL.x * 4, CELL.y * 2, false, Image.FORMAT_RGB8)
	for f in 5:
		await process_frame
	var worst := 0.0
	for i in MOMENTS.size():
		var moment: Array = MOMENTS[i]
		who._time = moment[0]
		who._attention = moment[1]
		who._is_noticing = moment[1] > 0.5
		who._toward = moment[2]
		who._since_word = moment[3]
		who._since_sight = moment[4]
		who._process(0.0)
		for f in 3:
			await process_frame
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 4 * CELL.x, i / 4 * CELL.y))
		# The left hand stays on the counter.
		var off: float = who._body.palm(0).distance_to(Villager.COUNTER * Vector3(-1, 1, 1))
		worst = maxf(worst, off)
	sheet.save_png(OS.get_cmdline_user_args()[0] + "/moves.png")
	print("left hand off the counter by at most ", snappedf(worst * 100.0, 0.1), " cm")
	quit()
