extends Node
## The first scene of the game: goes straight to the loading page, and then out to sea.


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.015, 0.03, 0.04))
	SceneChange.start(get_tree(), Voyage.SEA_SCENE, "Dera Ribalka", "The boat is being made ready", true)
