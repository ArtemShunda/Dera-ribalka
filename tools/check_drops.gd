extends SceneTree
## Drops and throws small things, fish and crates all over an island and says what went into the ground.
## Run with: --headless --fixed-fps 60 --script tools/check_drops.gd -- <island, as its file is called> [how many]

const KINDS: Array[String] = ["Shell", "Glass", "Button", "Letter", "Coin", "Lantern"]
const CARGO: Array[String] = ["Herring", "Mackerel", "Cod", "Redfish", "Halibut", "Ice", "Rope"]
## Things may sink in this far (metres): nobody sees it.
const DEEPEST := 0.06
const AT_ONCE := 150


func _initialize() -> void:
	seed(5)
	var arguments := OS.get_cmdline_user_args()
	Climate.hour = 11.0
	Voyage.island = load("res://islands/%s.tres" % arguments[0])
	var level: IslandLevel = (load("res://scenes/island_level.tscn") as PackedScene).instantiate()
	(level.get_node("Ocean/Weather") as SkyWeather).is_frozen = true
	(level.get_node("Explorer") as Explorer).capture_on_start = false
	root.add_child(level)
	current_scene = level
	for i in 20:
		await physics_frame
	var wanted := int(arguments[1]) if arguments.size() > 1 else 900
	var fallen := {}
	var dropped := {}
	var spots := _spots(level, wanted)
	for first in range(0, spots.size(), AT_ONCE):
		var bodies := {}
		for i in range(first, mini(first + AT_ONCE, spots.size())):
			var turn := Basis(Vector3.UP, randf() * TAU)
			var kind := ""
			var body: RigidBody3D
			if i % 8 == 7:
				kind = "Crate"
				body = level.cargo._add_crate(Transform3D(turn, spots[i]))
			elif i % 2:
				kind = CARGO[randi() % CARGO.size()]
				body = level.cargo._add_thing(Cargo.new(kind), Transform3D(turn, spots[i]))
			else:
				kind = KINDS[randi() % KINDS.size()]
				body = level.finds._add(SmallThing.new(kind), Transform3D(turn, spots[i]))
				body.freeze = false
			if i % 3 == 0:
				# As thrown by the player, which only fish and crates can be.
				kind += " (thrown)"
				if body is not SmallThingBody:
					body.continuous_cd = true
				body.linear_velocity = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.2), randf_range(-1, 1)).normalized() * 9.0
				body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)) * 2.0
			bodies[body] = [kind, spots[i], INF]
			dropped[kind] = dropped.get(kind, 0) + 1
		for step in 240:
			await physics_frame
			for body: Variant in bodies:
				if is_instance_valid(body) and bodies[body][2] == INF:
					var at: Vector3 = body.global_position
					var into := level._terrain.surface_height(at.x, at.z) - at.y if step % 20 == 19 else 0.0
					if into > DEEPEST:
						bodies[body][2] = into
		for body: Variant in bodies:
			var entry: Array = bodies[body]
			if entry[2] != INF:
				fallen[entry[0]] = fallen.get(entry[0], 0) + 1
				if fallen[entry[0]] < 3:
					print("  %s went %.2f m into the ground, dropped at %.1v" % [entry[0], entry[2], entry[1]])
			if is_instance_valid(body):
				if body is SmallThingBody:
					level.finds._bodies.erase(body)
				elif body is CrateBody:
					level.cargo._crates.erase(body)
					level.cargo._set_in_way(body, false)
				else:
					level.cargo._things.erase(body)
				body.free()
	var count := 0
	for kind: String in dropped:
		count += fallen.get(kind, 0)
		print("%s: %d of %d" % [kind, fallen.get(kind, 0), dropped[kind]])
	print("%s: %d of %d went into the ground" % [arguments[0], count, spots.size()])
	level.free()
	quit(1 if count else 0)


## Places a metre above dry, open ground, all over the island, half of them near its trails.
func _spots(level: IslandLevel, wanted: int) -> PackedVector3Array:
	var island := level.island
	var paths := island.paths()
	var half := island.radius * 1.3 * Island.ACROSS
	var spots := PackedVector3Array()
	while spots.size() < wanted:
		var x := randf_range(-half, half)
		var z := randf_range(-half, half)
		if spots.size() % 2:
			var path := paths[randi() % paths.size()]
			var point := path[randi() % path.size()]
			x = point.x * Island.ACROSS + randf_range(-4, 4)
			z = point.z * Island.ACROSS + randf_range(-4, 4)
		var ground := level._terrain.surface_height(x, z)
		if ground < 1.2 or island.has_lake() and island.lake_shore_distance(Vector2(x, z) / Island.ACROSS) < 1.0:
			continue
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 6.0, z), Vector3(x, ground - 0.5, z), 1)
		var hit := level.get_world_3d().direct_space_state.intersect_ray(query)
		if hit and hit.position.y < ground + 0.05:
			spots.append(hit.position + Vector3.UP)
	return spots
