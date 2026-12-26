class_name SceneChange
extends CanvasLayer
## Leads from one level to the next: fades to black, shows the loading page while the next level is
## built in a thread, and fades back in. The game is paused in between.

const FADE_TIME := 0.7
const PAGE_FADE_TIME := 0.25
## Going through the door of a house.
const DOOR_TIME := 0.35
## Losing consciousness.
const BLACKOUT_TIME := 1.4
## The page stays at least this long, in seconds, or it would only flash.
const LEAST_TIME := 1.2

static var busy := false

var _cover := ColorRect.new()
var _page: LoadingPage
var _done := 0
var _steps: Array[Callable] = []


## "from_black" is for the start of the game, when there is nothing to fade out.
static func start(tree: SceneTree, scene_path: String, title := "", subtitle := "", from_black := false) -> void:
	if busy:
		return
	busy = true
	var change := SceneChange.new()
	change._page = LoadingPage.new(title, subtitle)
	tree.root.add_child.call_deferred(change)
	change._run.call_deferred(scene_path, from_black)


## Into a house, which is a small level that needs no loading page, or back out of it when there
## is no path. The island waits outside the tree meanwhile.
static func through_door(tree: SceneTree, scene_path: String) -> void:
	if busy:
		return
	busy = true
	var change := SceneChange.new()
	tree.root.add_child.call_deferred(change)
	change._step_through.call_deferred(scene_path)


## The player lost consciousness, or the boat, and wakes up in somebody's bed on the home island. If they are
## there already, that island is kept as it is.
static func wake_up(tree: SceneTree, whose: String, title: String, subtitle: String) -> void:
	if busy:
		return
	busy = true
	var change := SceneChange.new()
	change._page = LoadingPage.new(title, subtitle)
	tree.root.add_child.call_deferred(change)
	change._carry_home.call_deferred(whose)


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover.color = Color(0.015, 0.03, 0.04, 0.0)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func _run(scene_path: String, from_black: bool) -> void:
	var tree := get_tree()
	tree.paused = true
	tree.call_group("background_sound", "fade_out", FADE_TIME)
	if from_black:
		_cover.color.a = 1.0
	else:
		await _fade(_cover, "color:a", 1.0, FADE_TIME)
	_page.modulate.a = 0.0
	add_child(_page)
	# The old level is not needed any more, and would only be drawn behind the page.
	if tree.current_scene:
		tree.current_scene.queue_free()
	var began := Time.get_ticks_msec()
	await _fade(_page, "modulate:a", 1.0, PAGE_FADE_TIME)

	var level := await _load(scene_path)
	if level:
		tree.root.add_child(level)
		tree.current_scene = level
		# Let the new level draw once behind the cover, so its loading hitch stays hidden.
		await tree.process_frame
		await tree.process_frame
		if level is IslandLevel:
			await (level as IslandLevel).cargo.settle()
	else:
		push_error("Could not load %s" % scene_path)
	_page.progress = 1.0
	var left := LEAST_TIME - (Time.get_ticks_msec() - began) / 1000.0
	await tree.create_timer(maxf(left, 0.3)).timeout
	await _fade(_page, "modulate:a", 0.0, PAGE_FADE_TIME)
	tree.paused = false
	await _fade(_cover, "color:a", 0.0, FADE_TIME)
	busy = false
	queue_free()


func _carry_home(whose: String) -> void:
	var tree := get_tree()
	tree.paused = true
	tree.call_group("background_sound", "fade_out", BLACKOUT_TIME)
	await _fade(_cover, "color:a", 1.0, BLACKOUT_TIME)
	var old := tree.current_scene
	var place := old as IslandLevel
	if place == null and is_instance_valid(Voyage.outside):
		place = Voyage.outside
		Voyage.outside = null
	if place and place.home_of(whose) == null:
		if place != old:
			place.free()
		place = null
	if place != old:
		old.queue_free()
	var began := Time.get_ticks_msec()
	if place == null:
		Voyage.bring_boat_home()
		_page.modulate.a = 0.0
		add_child(_page)
		await _fade(_page, "modulate:a", 1.0, PAGE_FADE_TIME)
		place = await _load(Voyage.ISLAND_SCENE) as IslandLevel
		tree.root.add_child(place)
		tree.current_scene = place
		await tree.process_frame
		await tree.process_frame
		await place.cargo.settle()
	else:
		await tree.process_frame
	Voyage.home = place.home_of(whose)
	var away := Climate.pass_until(Voyage.COMING_ROUND)
	var room := await _load(Voyage.HOME_SCENE)
	if place.is_inside_tree():
		tree.root.remove_child(place)
	Voyage.outside = place
	tree.root.add_child(room)
	tree.current_scene = room
	Voyage.home.visit_time += away
	for frame in 3:
		await tree.process_frame
	if _page.get_parent():
		_page.progress = 1.0
		await tree.create_timer(maxf(LEAST_TIME - (Time.get_ticks_msec() - began) / 1000.0, 0.3)).timeout
		await _fade(_page, "modulate:a", 0.0, PAGE_FADE_TIME)
	else:
		_page.free()
		_page = null
	tree.paused = false
	await _fade(_cover, "color:a", 0.0, FADE_TIME)
	busy = false
	queue_free()


func _step_through(scene_path: String) -> void:
	var tree := get_tree()
	tree.paused = true
	tree.call_group("background_sound", "fade_out", DOOR_TIME)
	await _fade(_cover, "color:a", 1.0, DOOR_TIME)
	var old := tree.current_scene
	var next: Node
	if scene_path:
		next = await _load(scene_path)
		if next:
			tree.root.remove_child(old)
			Voyage.outside = old as IslandLevel
	else:
		next = Voyage.outside
		Voyage.outside = null
		old.queue_free()
		await tree.process_frame
	if next:
		tree.root.add_child(next)
		tree.current_scene = next
		if scene_path == "":
			(next as IslandLevel).come_back(Voyage.home)
		for frame in 3:
			await tree.process_frame
	else:
		push_error("Could not load %s" % scene_path)
	tree.paused = false
	await _fade(_cover, "color:a", 0.0, DOOR_TIME)
	busy = false
	queue_free()


## Loads a level and lets it do its slow work in a thread, while the page stays alive.
func _load(scene_path: String) -> Node:
	var tree := get_tree()
	ResourceLoader.load_threaded_request(scene_path)
	while ResourceLoader.load_threaded_get_status(scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
	if packed == null:
		return null
	var level := packed.instantiate()
	_steps = _work_for(level)
	var thread := Thread.new()
	thread.start(_work)
	while thread.is_alive():
		if _page:
			_page.progress = 0.05 + 0.85 * _done / maxi(_steps.size(), 1)
		await tree.process_frame
	thread.wait_to_finish()
	return level


## What the level has to do before it joins the tree.
func _work_for(level: Node) -> Array[Callable]:
	var steps: Array[Callable] = []
	if level is IslandLevel or level is HomeLevel:
		steps.append_array(level.call("steps"))
		return steps
	var islands := level.find_children("*", "SeaIsland", true, false)
	for island: SeaIsland in islands:
		steps.append(island.prepare)
	for obstacles: SeaObstacles in level.find_children("*", "SeaObstacles", true, false):
		steps.append(obstacles.prepare.bind(islands))
	return steps


func _work() -> void:
	for step in _steps:
		step.call()
		_done += 1


func _fade(what: Node, property: NodePath, alpha: float, time: float) -> void:
	var tween := create_tween()
	tween.tween_property(what, property, alpha, time)
	await tween.finished
