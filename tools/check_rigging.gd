extends SceneTree
## Rocks, turns and crashes every boat in a storm, and checks that nothing on it flies apart or goes
## through the hull. Run with: --headless --fixed-fps 60 --script tools/check_rigging.gd -- [boat ...] [large]

const BOATS: Array[String] = ["skiff", "cutter", "smack", "crabber", "tug", "trawler"]
const SECONDS := 36


func _initialize() -> void:
	var words := Array(OS.get_cmdline_user_args())
	var wanted := words.filter(func(word: String) -> bool: return word in BOATS)
	var failed := 0
	for title in BOATS:
		if not wanted.is_empty() and title not in wanted:
			continue
		var stage := Node3D.new()
		root.add_child(stage)
		stage.add_child((load("res://scenes/ocean.tscn") as PackedScene).instantiate())
		(stage.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
		Climate.switch_to(Climate.Weather.STORM)
		var boat: Boat = (load("res://scenes/boat.tscn") as PackedScene).instantiate()
		boat.model = load("res://boats/%s.tres" % title)
		boat.takes_chosen_model = false
		boat.size = 1.6 if "large" in words else 1.0
		stage.add_child(boat)
		await physics_frame
		var cords: Array[Node] = boat.rigging.find_children("*", "Cord", true, false)
		var cloths: Array[Node] = boat.rigging.find_children("*", "Cloth", true, false)
		var worst := { stretch = 0.0, wall = 0.0, swing = 0.0, cloth = 0.0, flap = 0.0, wild = 0.0 }
		var where := ""
		var swings := 0.0
		var count := 0
		var starts: Array[PackedVector3Array] = []
		for cloth: Cloth in cloths:
			starts.append(cloth.points.duplicate())
		for f in SECONDS * 60:
			var part := f / 60 % 12
			Input.action_release("turn_left")
			Input.action_release("turn_right")
			Input.action_press("move_forward")
			if part in [3, 4, 5]:
				Input.action_press("turn_left")
			elif part in [7, 8]:
				Input.action_press("turn_right")
			if f % 600 == 300:
				var normal := Vector3.FORWARD.rotated(Vector3.UP, f * 0.7)
				boat._crash(8.0, 8.0, normal, boat.global_position - normal, true)
			if f == 2000:
				# Put somewhere else, as at the jetty.
				boat.global_position += Vector3(80, 0, 40)
				boat.rotate_y(2.0)
			await physics_frame
			if f < 30:
				continue
			for cord: Cord in cords:
				for i in cord.points.size() - 1:
					worst.stretch = maxf(worst.stretch, cord.points[i].distance_to(cord.points[i + 1]) - cord._lengths[i])
				if cord.gap > 0.0:
					worst.wall = maxf(worst.wall, cord.gap - cord.wall.distance_to(cord.points[-1]))
				if not cord.is_tied:
					var swing := Vector3.DOWN.angle_to(cord.points[-1] - cord.points[0])
					worst.swing = maxf(worst.swing, swing)
					swings += swing
					count += 1
			for k in cloths.size():
				var cloth := cloths[k] as Cloth
				for i in cloth._ties.size():
					var tie := cloth._ties[i]
					var excess := cloth.points[tie.x].distance_to(cloth.points[tie.y]) - cloth._lengths[i]
					if excess > worst.cloth:
						worst.cloth = excess
						where = "cloth %d from %d to %d at %.1f s" % [k, tie.x, tie.y, f / 60.0]
				for i in cloth.points.size():
					worst.flap = maxf(worst.flap, cloth.points[i].distance_to(starts[k][i]))
					if not cloth.points[i].is_finite():
						worst.wild = 1.0
		var usual := swings / maxi(count, 1)
		var start := Time.get_ticks_usec()
		for f in 300:
			boat.rigging._physics_process(1.0 / 60.0)
		var cost := (Time.get_ticks_usec() - start) / 300.0
		start = Time.get_ticks_usec()
		for f in 300:
			for cloth: Cloth in cloths:
				cloth._draw()
		var draw_cost := (Time.get_ticks_usec() - start) / 300.0
		var is_fine: bool = worst.stretch < 0.06 and worst.wall < 0.02 and worst.cloth < 0.15 and worst.wild == 0.0 and worst.swing < 1.35 and (cords.size() < 3 or usual > 0.03)
		failed += 0 if is_fine else 1
		print("%s %s: ropes stretch %.1f cm, %.1f cm into the hull, swing %d degrees at most and %d usually, cloth stretches %.1f cm (%s), moves %.2f m; %d us a step, %d us a frame" % [
				"ok  " if is_fine else "FAIL", title, worst.stretch * 100.0, worst.wall * 100.0, rad_to_deg(worst.swing), rad_to_deg(usual), worst.cloth * 100.0, where, worst.flap, cost, draw_cost])
		stage.free()
	quit(failed)
