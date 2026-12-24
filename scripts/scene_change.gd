class_name SceneChange
extends CanvasLayer
## Fades to black, swaps the level, and fades back in. The game is paused in between.

const FADE_TIME := 0.7

static var busy := false

var _cover := ColorRect.new()


static func start(tree: SceneTree, scene_path: String) -> void:
	if busy:
		return
	busy = true
	var change := SceneChange.new()
	tree.root.add_child(change)
	change._run(scene_path)


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover.color = Color(0.015, 0.03, 0.04, 0.0)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func _run(scene_path: String) -> void:
	var tree := get_tree()
	tree.paused = true
	tree.call_group("background_sound", "fade_out", FADE_TIME)
	await _fade_to(1.0)
	var error := tree.change_scene_to_file(scene_path)
	if error == OK:
		await tree.scene_changed
		# Let the new level draw once behind the cover, so its loading hitch stays hidden.
		await tree.process_frame
		await tree.process_frame
	else:
		push_error("Could not load %s" % scene_path)
	tree.paused = false
	await _fade_to(0.0)
	busy = false
	queue_free()


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cover, "color:a", alpha, FADE_TIME)
	await tween.finished
