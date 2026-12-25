extends SceneTree
## Takes pictures of the new people. Run with: --script tools/show_folk.gd -- <folder>


func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	root.msaa_3d = Viewport.MSAA_4X
	var folder: String = OS.get_cmdline_user_args()[0]
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.55, 0.66, 0.68)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.8, 0.92)
	sky.environment.ambient_light_energy = 0.6
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.65, 0.75, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	world.add_child(sun)
	var mesh := Folk.old_fisherman()
	for i in 4:
		var who := MeshInstance3D.new()
		who.mesh = mesh
		who.position.x = (i - 1.5) * 1.0
		who.rotation.y = PI + [0.0, -0.6, -PI / 2, PI][i]
		world.add_child(who)
	var camera := Camera3D.new()
	world.add_child(camera)
	for shot: Array in [["bodies", 24.0, Vector3(0, 1.05, 5.6), Vector3(0, 0.9, 0)], ["face", 14.0, Vector3(-1.0, 1.66, 2.8), Vector3(-1.0, 1.58, 0)]]:
		camera.fov = shot[1]
		camera.look_at_from_position(shot[2], shot[3])
		for f in 8:
			await process_frame
		root.get_texture().get_image().save_png(folder + "/" + shot[0] + ".png")
	quit()
