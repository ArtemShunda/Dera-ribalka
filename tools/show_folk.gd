extends SceneTree
## Takes pictures of all the people, from a few sides. Run with: --script tools/show_folk.gd -- <folder>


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
	var row: Array[FolkBody] = []
	for i in 6:
		row.append(null)
	var camera := Camera3D.new()
	world.add_child(camera)
	var groups := [["old fisherman", "boat builder", "old miner", "widow", "washerwoman", "deckhand"], ["pedlar", "angler", "girl", "boy", "night watchman", "player"]]
	for g in groups.size():
		for i in 6:
			if row[i]:
				row[i].free()
			var who: String = groups[g][i]
			row[i] = Folk.old_fisherman() if who == "old fisherman" else FolkBody.dressed(PlayerLook.new() if who == "player" else Cast.look(who))
			row[i].can_blink = false
			row[i].position.x = (i - 2.5) * 0.85
			world.add_child(row[i])
			if who in ["girl", "boy"]:
				row[i].scale *= 0.68 if who == "girl" else 0.62
				row[i].head_size = 1.28
				row[i].apply(BodyPose.new())
		for shot: Array in [["front", PI - 0.35], ["back", 0.6]]:
			for who in row:
				who.rotation.y = shot[1]
			camera.fov = 21.0
			camera.look_at_from_position(Vector3(0, 1.3, 8.0), Vector3(0, 0.92, 0))
			for f in 6:
				await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [folder, shot[0], g])
		for half in 2:
			for i in 6:
				row[i].visible = i / 3 == half
				row[i].rotation.y = PI - 0.45
				row[i].position.x = (i % 3 - 1) * 0.5
				row[i].position.y = 1.7 - row[i].head_place().origin.y * row[i].scale.y - 0.16
			camera.fov = 11.0
			camera.look_at_from_position(Vector3(0, 1.75, 4.6), Vector3(0, 1.68, 0))
			for f in 6:
				await process_frame
			root.get_texture().get_image().save_png("%s/faces_%d.png" % [folder, g * 2 + half])
		for who in row:
			who.show()
			who.position.y = 0.0
	quit()
