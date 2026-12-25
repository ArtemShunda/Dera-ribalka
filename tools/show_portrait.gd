extends SceneTree
## Paints a portrait and shows it in a mock-up of the dialogue window, with the person behind it.
## Run with: --script tools/show_portrait.gd -- <folder>

const LINE := "New to fishing? Try the lake first.\nThe perch there forgive a clumsy hand."


func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	root.msaa_3d = Viewport.MSAA_4X
	var folder: String = OS.get_cmdline_user_args()[0]
	var picture := Image.new()
	picture.load_svg_from_string(FileAccess.get_file_as_string("res://assets/portraits/old_fisherman.svg"), 1.0)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var grain := NoiseTexture2D.new()
	grain.width = 512
	grain.height = 512
	grain.seamless = true
	grain.noise = noise
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/painted.gdshader")
	look.set_shader_parameter("grain", grain)
	var easel := SubViewport.new()
	easel.size = picture.get_size()
	easel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(easel)
	var canvas := TextureRect.new()
	canvas.texture = ImageTexture.create_from_image(picture)
	canvas.material = look
	easel.add_child(canvas)
	for f in 90:
		await process_frame
	var painted := easel.get_texture().get_image()
	painted.save_png(folder + "/portrait.png")

	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.2, 0.28, 0.31)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.6, 0.74, 0.85)
	sky.environment.ambient_light_energy = 0.5
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, -0.75, 0)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	world.add_child(sun)
	var who := MeshInstance3D.new()
	who.mesh = Folk.old_fisherman()
	who.rotation.y = PI - 0.15
	world.add_child(who)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.fov = 38.0
	camera.look_at_from_position(Vector3(-0.35, 1.6, 2.1), Vector3(-0.35, 1.36, 0))

	var layer := CanvasLayer.new()
	root.add_child(layer)
	# Laid out for 1600 x 900.
	layer.scale = Vector2.ONE * root.get_visible_rect().size.x / 1600.0
	var font: Font = load("res://assets/fonts/game_font.tres")
	var band := ColorRect.new()
	band.color = Color(0.05, 0.08, 0.1, 0.82)
	band.position = Vector2(0, 640)
	band.size = Vector2(1600, 210)
	layer.add_child(band)
	var frame := ColorRect.new()
	frame.color = Color(0.86, 0.8, 0.66)
	frame.position = Vector2(74, 314)
	frame.size = Vector2(432, 537)
	layer.add_child(frame)
	var portrait := TextureRect.new()
	portrait.texture = ImageTexture.create_from_image(painted)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.position = Vector2(80, 320)
	portrait.size = Vector2(420, 525)
	layer.add_child(portrait)
	for text: Array in [["Old fisherman", 44, Vector2(550, 655), Color(0.93, 0.78, 0.5)], [LINE, 38, Vector2(550, 720), Color.WHITE]]:
		var label := Label.new()
		label.text = text[0]
		label.position = text[2]
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", text[1])
		label.add_theme_color_override("font_color", text[3])
		layer.add_child(label)
	for f in 10:
		await process_frame
	root.get_texture().get_image().save_png(folder + "/dialogue.png")
	quit()
