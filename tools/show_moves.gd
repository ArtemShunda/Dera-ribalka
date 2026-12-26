extends SceneTree
## Shows what people do, moment by moment, in one picture for each kind of work.
## Run with: --script tools/show_moves.gd -- <folder> [shop] [walk] [work] [gestures] [crouch]

const CELL := Vector2i(320, 420)
## Time, how much he minds the player, where the player is, seconds since the last word and since he saw them.
const MOMENTS := [[2.0, 0.0, 0.0, 99.0, 99.0], [9.3, 0.0, 0.0, 99.0, 99.0], [10.4, 0.0, 0.0, 99.0, 99.0], [7.5, 0.0, 0.0, 99.0, 99.0],
		[3.0, 1.0, 0.0, 99.0, 1.4], [3.0, 1.0, 0.9, 99.0, 99.0], [3.0, 1.0, -0.5, 1.5, 99.0], [3.0, 1.0, 0.0, 99.0, 0.7]]

var _view := SubViewport.new()
var _world := Node3D.new()
var _camera := Camera3D.new()
var _sheet: Image
var _count := 0


func _initialize() -> void:
	_view.size = CELL
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_view.add_child(_world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.45, 0.55, 0.57)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.8, 0.92)
	sky.environment.ambient_light_energy = 0.6
	_world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.65, 0.75, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 15.0
	_world.add_child(sun)
	_world.add_child(_camera)
	_camera.fov = 26.0
	var wanted := OS.get_cmdline_user_args().slice(1)
	for f in 5:
		await process_frame
	for kind: String in ["shop", "walk", "work", "gestures", "crouch"]:
		if wanted.is_empty() or kind in wanted:
			_sheet = Image.create(CELL.x * 6, CELL.y * 2, false, Image.FORMAT_RGB8)
			_count = 0
			await call("_" + kind)
			_sheet.save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], kind])
	quit()


func _snap() -> void:
	for f in 3:
		await process_frame
	var shot := _view.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	_sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(_count % 6 * CELL.x, _count / 6 * CELL.y))
	_count += 1


func _look(from: Vector3, height := 0.95) -> void:
	_camera.look_at_from_position(from, Vector3(0, height, 0))


## Strolling, running, backwards and sideways, from the side and from the front.
func _walk() -> void:
	for who: String in ["", "widow"]:
		var body := FolkBody.dressed(PlayerLook.new() if who.is_empty() else Cast.look(who))
		_world.add_child(body)
		for shot: Array in [[0.05, 0.1, Vector2(0, 1)], [0.55, 0.1, Vector2(0, 1)], [0.1, 1.0, Vector2(0, 1)], [0.6, 1.0, Vector2(0, 1)], [0.3, 0.1, Vector2(0, -1)], [0.3, 0.1, Vector2(1, 0)]]:
			if not who.is_empty() and shot[1] > 0.5:
				continue
			body.rotation.y = PI / 2 if shot[2].x == 0.0 else PI
			_look(Vector3(0.6, 1.3, 4.6) if shot[2].x == 0.0 else Vector3(0, 1.3, 4.6))
			body.apply(BodyPose.walk(shot[0], shot[1], shot[2]))
			await _snap()
			if _count == 12:
				break
		if who.is_empty():
			_look(Vector3(0, 1.3, 4.6))
			body.rotation.y = PI
			for shot: Array in [[0.05, 0.1], [0.1, 1.0]]:
				body.apply(BodyPose.walk(shot[0], shot[1]))
				await _snap()
		body.free()


## Going down, creeping ahead, back and aside, from the side and from the front.
func _crouch() -> void:
	var body := FolkBody.dressed(PlayerLook.new())
	_world.add_child(body)
	for is_side: bool in [true, false]:
		body.rotation.y = PI / 2 if is_side else PI
		_look(Vector3(0.6, 1.3, 4.6) if is_side else Vector3(0, 1.3, 4.6))
		for shot: Array in [[0.5, 0.0, Vector2.ZERO], [1.0, 0.0, Vector2.ZERO], [1.0, 0.05, Vector2(0, 1)], [1.0, 0.55, Vector2(0, 1)], [1.0, 0.3, Vector2(0, -1)], [1.0, 0.3, Vector2(1, 0)]]:
			var pose := BodyPose.stand(1.0) if shot[2] == Vector2.ZERO else BodyPose.mix(BodyPose.stand(1.0), BodyPose.walk(shot[1], 0.45, shot[2]), 0.62)
			pose.duck(shot[0])
			body.apply(pose)
			await _snap()
	body.free()


func _gestures() -> void:
	_look(Vector3(1.6, 1.4, 4.3))
	for who: String in ["", "washerwoman"]:
		var body := FolkBody.dressed(PlayerLook.new() if who.is_empty() else Cast.look(who))
		_world.add_child(body)
		body.rotation.y = PI
		for i in 6:
			body.apply(BodyPose.gesture(i, 1.2) if i < 4 else BodyPose.jump(0.6) if i == 4 else BodyPose.sit(0.5, 1.0))
			await _snap()
		body.free()


## Everybody at their work: builder, sweeping, water, washing, angling, talking, the lantern.
func _work() -> void:
	_look(Vector3(1.9, 1.5, 4.2))
	var builder := Villager.builder()
	builder.rotation.y = PI
	_world.add_child(builder)
	builder.set_process(false)
	for time: float in [0.02, 0.4]:
		builder._time = time - 1.0
		builder._process(1.0)
		await _snap()
	builder.free()
	for job: Array in [["widow", "broom", Resident.Act.SWEEP, 0.4], ["washerwoman", "", Resident.Act.DRAW_WATER, 0.3], ["washerwoman", "", Resident.Act.HANG_WASHING, 1.7], ["angler", "rod", Resident.Act.ANGLE, 0.5],
			["night watchman", "lantern", Resident.Act.STAND, 0.5], ["washerwoman", "bucket", Resident.Act.STAND, 0.5], ["old miner", "", Resident.Act.SIT, 0.5], ["pedlar", "", Resident.Act.SELL, 6.0], ["deckhand", "", Resident.Act.CHAT, 1.0], ["girl", "", Resident.Act.STAND, 1.0]]:
		var lines: Array[String] = ["..."]
		var who := Resident.new(job[0], lines, 0.68 if job[0] == "girl" else 1.0)
		if job[1]:
			who.give(job[1])
		who.rotation.y = PI
		_world.add_child(who)
		who.set_process(false)
		who._stop = Resident.Stop.new(Vector3.ZERO, PI, job[2], 0.5)
		who._time = job[3]
		who._seated = 1.0 if job[2] == Resident.Act.SIT else 0.0
		if job[1] == "bucket" or job[0] == "girl":
			who._stride = 1.0
			who._speed = 2.3 if job[0] == "girl" else 1.2
			who._steps = 0.1
		if job[2] == Resident.Act.CHAT:
			# As in a conversation with the player.
			who._since_word = 1.4
			who._stop.partner = Resident.Stop.new(Vector3.ZERO, 0.0, job[2])
		who._move_body(1.0)
		await _snap()
		who.free()


## The fisherman behind his counter.
func _shop() -> void:
	var counter := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.6, 0.07, 0.6)
	counter.mesh = box
	counter.position = Vector3(0, 1.03, 0.79)
	_world.add_child(counter)
	var who := Villager.fishmonger()
	who.rotation.y = PI
	_world.add_child(who)
	who.set_process(false)
	_look(Vector3(0.95, 1.85, 3.2), 1.3)
	var worst := 0.0
	for moment: Array in MOMENTS:
		who._time = moment[0] - 1.0
		who._attention = moment[1]
		who._is_noticing = moment[1] > 0.5
		who._toward = moment[2]
		who._since_word = moment[3] - 1.0
		who._since_sight = moment[4] - 1.0
		who._process(1.0)
		await _snap()
		# The left hand stays on the counter.
		worst = maxf(worst, who._body.palm(0).distance_to(Villager.COUNTER * Vector3(-1, 1, 1)))
	print("left hand off the counter by at most ", snappedf(worst * 100.0, 0.1), " cm")
	counter.free()
	who.free()
