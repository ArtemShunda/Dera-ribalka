extends SceneTree
## Checks that the player's own hands and arms stay out of the middle of the view in first person, whatever way they
## look, and takes a sheet of pictures for each thing if it has a window.
## Run with: --fixed-fps 60 --script tools/check_hands.gd -- <folder> <Button,Letter,LanternCrouched,gesture1,...>
## One process for every few things, each well under a minute.

const PITCHES: Array[float] = [-85.0, -65.0, -45.0, -25.0, 0.0, 30.0, 70.0]
const CELL := Vector2i(480, 270)
## The middle of the view that must stay free, from its centre, as a share of half the picture.
const MIDDLE := Vector2(0.24, 0.4)

var _level: IslandLevel
var _player: Explorer
var _failures := 0


func _initialize() -> void:
	seed(3)
	Climate.hour = 11.0
	_level = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(_level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	_player = _level.get_node("Explorer")
	_player.capture_on_start = false
	root.add_child(_level)
	current_scene = _level
	Explorer.from_outside = false
	await _wait(30)
	_level.visit(_level.landmarks()["The village square"])
	await _wait(40)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for part in OS.get_cmdline_user_args()[1].split(","):
		if part.begins_with("gesture"):
			_player.satchel.in_hand = null
			await _look_around(part, [-65.0, -30.0, 0.0, 30.0], int(part))
		else:
			_player.satchel.in_hand = SmallThing.new(part.trim_suffix("Crouched"))
			GameInput.is_crouch_switched = true
			_player._wants_crouch = part.ends_with("Crouched")
			await _look_around(part, PITCHES)
	print("%d failures" % _failures)
	quit(1 if _failures else 0)


## Straight on, and with the head turned as far to both sides as it goes before the feet follow.
func _look_around(title: String, pitches: Array, gesture := -1) -> void:
	var sheet := Image.create(CELL.x * pitches.size(), CELL.y * 3, false, Image.FORMAT_RGB8)
	var yaw := _player._yaw
	for row in 3:
		for column in pitches.size():
			_player._yaw = yaw + [0.0, 0.75, -0.75][row]
			_player._body_yaw = yaw
			_player._turning = 0.0
			_player._pitch = deg_to_rad(pitches[column])
			for f in (40 if column == 0 else 12):
				if gesture >= 0:
					_player._idle_time = gesture * 12.0 + 9.0
				await process_frame
			var there := _in_middle()
			if there:
				_failures += 1
				print("  WRONG  %s, looking %d up, head turned %.2f: %s in the middle" % [title, pitches[column], [0.0, 0.75, -0.75][row], there])
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var picture := root.get_texture().get_image()
				picture.convert(Image.FORMAT_RGB8)
				picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
				sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(column, row) * CELL)
	_player._yaw = yaw
	if DisplayServer.get_name() != "headless":
		sheet.save_png("%s/hands_%s.png" % [OS.get_cmdline_user_args()[0], title])


## Which part of an arm is in the middle of the view, if any.
func _in_middle() -> String:
	var camera := root.get_camera_3d()
	var size := root.get_visible_rect().size
	var bones := _player._body._skeleton
	for side in 2:
		# Looking straight down at oneself, the empty arm hangs there, as it should.
		if side == 0 and _player._pitch < deg_to_rad(-80.0) and _player.satchel.in_hand:
			continue
		var elbow := bones.global_transform * bones.get_bone_global_pose(FolkBody.bone(FolkBody.Limb.FOREARM, side)).origin
		var wrist := bones.global_transform * bones.get_bone_global_pose(FolkBody.bone(FolkBody.Limb.HAND, side)).origin
		var palm := _player._body.global_transform * _player._body.palm(side)
		for i in 11:
			for spot: Vector3 in [elbow.lerp(wrist, i / 10.0), wrist.lerp(palm, i / 10.0)]:
				if -(camera.global_transform.affine_inverse() * spot).z < 0.05:
					continue
				var at := ((camera.unproject_position(spot) / size) * 2.0 - Vector2.ONE).abs()
				if at.x < MIDDLE.x and at.y < MIDDLE.y:
					return "the %s arm" % ["left", "right"][side]
	return ""


func _wait(frames: int) -> void:
	for f in frames:
		await physics_frame
