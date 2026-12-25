extends SceneTree
## Takes pictures of the animals. Run with: --script tools/show_animals.gd -- <folder>

const CELL := Vector2i(480, 400)


func _initialize() -> void:
	var view := SubViewport.new()
	view.size = CELL
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.5, 0.6, 0.5)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.8, 0.92)
	sky.environment.ambient_light_energy = 0.6
	view.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.75, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 10.0
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24.0
	view.add_child(camera)
	var level := func(_x: float, _z: float) -> float: return 0.0
	var lines: Array[String] = ["..."]
	var master := Resident.new("deckhand", lines)
	master._mark_trail(Vector3(0, 0, 8))
	master._mark_trail(Vector3.ZERO)
	var dog := Pets.Dog.new(master, level)
	var cat := Pets.Cat.new()
	var hens := Hens.new(Transform3D(Basis.IDENTITY, Vector3(9, 0, 9)), PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 0)]), level, 3)
	var gulls := Gulls.new(Vector3.ZERO, 1.0, 0, PackedVector3Array([Vector3.ZERO]))
	var sheet := Image.create(CELL.x * 4, CELL.y * 4, false, Image.FORMAT_RGB8)
	var count := 0
	# Who, what it does, how large the picture is, and from which side.
	for shot: Array in [[dog, "stand", 0.62, 0.6], [dog, "trot", 0.62, 1.45], [dog, "sit", 0.62, 0.6], [dog, "stand", 0.24, 0.45],
			[cat, "", 0.36, 0.6], [cat, "", 0.36, 1.9], [cat, "", 0.16, 0.35], [dog, "sit", 0.62, 1.5],
			[hens, "0", 0.36, 0.8], [hens, "1", 0.36, 1.5], [hens, "2", 0.36, 0.8], [hens, "0", 0.14, 0.7],
			[gulls, "sit", 0.42, 0.8], [gulls, "up", 0.95, 0.6], [gulls, "down", 0.95, 0.3], [gulls, "sit", 0.14, 0.7]]:
		var who: Node3D = shot[0]
		if who.get_parent() == null:
			view.add_child(who)
		who.set_process(false)
		who.show()
		who.position = Vector3.ZERO
		var middle := Vector3(0, shot[2] * 0.55, 0)
		if who == dog:
			master.trail[-1] = Vector3(0, 0, -20) if shot[1] == "trot" else Vector3(0, 0, -1.9)
			dog._still = 9.0 if shot[1] == "sit" else 0.0
			dog._sitting = 1.0 if shot[1] == "sit" else 0.0
			dog._speed = 0.0
			dog._time = 0.6
			dog.rotation = Vector3.ZERO
			if shot[1] == "trot":
				dog._speed = 2.0
				dog._walked = 0.0
			dog._process(0.02)
			dog.position = Vector3.ZERO
			dog.rotation = Vector3.ZERO
			if shot[2] < 0.3:
				middle = Vector3(0, 0.68, -0.3)
		elif who == cat:
			cat._time = 1.0
			cat._process(0.0)
			if shot[2] < 0.3:
				middle = Vector3(0, 0.33, -0.05)
		elif who == hens:
			for i in 3:
				var hen: Hens.Hen = hens._hens[i]
				hen.node.visible = str(i) == shot[1]
				hen.node.position = Vector3.ZERO
				hen.node.rotation = Vector3.ZERO
			if shot[2] < 0.3:
				middle = Vector3(0, 0.39, -0.16)
		else:
			var gull: Gulls.Gull = gulls._gulls[0]
			gull.is_flying = shot[1] != "sit"
			gull.rest = 9.0
			gull.aloft = 0.0 if shot[1] == "sit" else 0.5
			gull.time = 0.1 if shot[1] == "up" else 0.35
			gull.effort = 1.0
			gull.gaze = 0.0
			gulls._fly(gull, 0.0)
			gull.node.position = Vector3.ZERO
			gull.node.rotation = Vector3.ZERO
			if shot[2] < 0.3:
				middle = Vector3(0, 0.17, -0.2)
			elif shot[1] != "sit":
				middle = Vector3(0, 0.1, 0)
		var far: float = shot[2] * 3.3
		camera.look_at_from_position(middle + Vector3(sin(shot[3]) * far, far * (0.16 if shot[2] < 0.3 else 0.3), -cos(shot[3]) * far), middle)
		for f in 3:
			await process_frame
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(count % 4, count / 4) * CELL)
		count += 1
		who.hide()
	sheet.save_png(OS.get_cmdline_user_args()[0] + "/animals.png")
	quit()
