extends SceneTree
## Takes pictures of what stands on the islands, every model from two sides, six on a sheet. Run with:
## --script tools/show_props.gd -- <folder> [name ...]
## Without names it shows everything. The names are printed in the order of the pictures.

const CELL := Vector2i(480, 400)

var _view: SubViewport
var _camera: Camera3D
var _model: MeshInstance3D


func _initialize() -> void:
	_set_up()
	var arguments := OS.get_cmdline_user_args()
	var all := _models()
	var names: Array = arguments.slice(1) if arguments.size() > 1 else all.keys()
	await process_frame
	for page in ceili(names.size() / 6.0):
		var sheet := Image.create(CELL.x * 4, CELL.y * 3, false, Image.FORMAT_RGB8)
		var here := names.slice(page * 6, page * 6 + 6)
		for i in here.size():
			_model.mesh = all[here[i]].call()
			var box := _model.mesh.get_aabb()
			# Most models go on below the ground.
			var low := maxf(box.position.y, -0.4)
			var middle := Vector3(box.get_center().x, (low + box.end.y) * 0.5, box.get_center().z)
			var reach := Vector3(box.size.x, box.end.y - low, box.size.z).length() * 0.5
			for side in 2:
				var out: Vector3 = [Vector3(0.65, 0.45, 1.0), Vector3(-0.8, 0.7, -0.75)][side]
				_camera.look_at_from_position(middle + out.normalized() * reach / sin(deg_to_rad(_camera.fov * 0.5)) * 0.8, middle)
				for frame in 3:
					await process_frame
				var shot := _view.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % 2 * 2 + side) * CELL.x, i / 2 * CELL.y))
		sheet.save_png("%s/props_%d.png" % [arguments[0], page])
		print("props_%d: " % page, here)
	quit()


func _models() -> Dictionary[String, Callable]:
	var level := func(_x: float, _z: float) -> float: return 0.0
	var green := Color(0.3, 0.4, 0.2)
	var rock := Color(0.42, 0.38, 0.37)
	var all: Dictionary[String, Callable] = {
		"rowboat": IslandProps.rowboat.bind(level), "rowboat_blue": IslandProps.rowboat.bind(level, 1), "crate": _alone.bind(Houses._crate.bind(0.0, 0.0, 0.3)), "barrel": _alone.bind(IslandProps.barrel.bind(0.0, 0.0)),
		"shed": IslandProps.shed.bind(level, true), "shed_rich": IslandProps.shed.bind(level, false),
		"well": IslandProps.well.bind(level, true), "well_rich": IslandProps.well.bind(level, false),
		"stall": IslandProps.market_stall.bind(level, 0, true), "stall_rich": IslandProps.market_stall.bind(level, 1, false),
		"rack": IslandProps.drying_rack.bind(level), "lantern": IslandProps.lantern_post.bind(level), "jetty": IslandProps.jetty.bind(9.0, 2.4, 3.0),
		"lighthouse": IslandProps.lighthouse.bind(level), "cabin": IslandProps.cabin.bind(level), "circle": IslandProps.stone_circle.bind(level),
		"wreck": IslandProps.wreck.bind(level), "camp": IslandProps.camp.bind(level),
		"mine": Ruins.mine.bind(level), "chapel": Ruins.chapel.bind(level), "lookout": Ruins.lookout.bind(level),
		"bridge": Ruins.bridge.bind(level, 7.0), "signpost": Ruins.signpost.bind(level, PackedFloat32Array([0.3, 2.0, 4.0])),
		"home": Houses.home.bind(level, true), "hall": Houses.hall.bind(level, true), "hall_rich": Houses.hall.bind(level, false),
		"shop": Houses.fish_shop.bind(level, true), "shipyard": Houses.shipyard.bind(level, true), "bench": Houses.bench.bind(level),
		"coop": Animals.coop.bind(level), "washing": WashingLine.posts.bind(level),
		"log": IslandProps.fallen_log.bind(0), "stump": IslandProps.stump, "driftwood": IslandProps.driftwood.bind(1),
		"dead_tree": IslandProps.dead_tree.bind(0), "pine": IslandProps.pine.bind(green, 0), "bush": IslandProps.bush.bind(green, 0),
		"rock": IslandProps.rock.bind(rock, 0), "stack": IslandProps.sea_stack.bind(rock, 0), "reeds": IslandProps.reeds.bind(green, 0),
		"lilies": IslandProps.water_lilies.bind(0), "flower": IslandProps.flower.bind(Color(0.68, 0.45, 0.55)), "pebbles": IslandProps.pebbles.bind(rock, 0),
	}
	for i in range(1, 7):
		all["house_%d" % i] = Houses.village_house.bind(level, i, true)
		all["house_rich_%d" % i] = Houses.village_house.bind(level, i, false)
	return all


## A thing that is always part of something larger.
func _alone(add: Callable) -> ArrayMesh:
	var made := LowPoly.new(1)
	add.call(made)
	return made.build()


func _set_up() -> void:
	_view = SubViewport.new()
	_view.size = CELL
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.5, 0.6, 0.6)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.8, 0.92)
	sky.environment.ambient_light_energy = 0.55
	_view.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.8, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	_view.add_child(sun)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.4, 0.42, 0.28)
	plane.material = paint
	floor.mesh = plane
	_view.add_child(floor)
	_model = MeshInstance3D.new()
	_view.add_child(_model)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_camera)
