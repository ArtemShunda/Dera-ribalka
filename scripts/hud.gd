class_name Hud
extends CanvasLayer
## Plain white text over the game: what the player can do here, and the names of places.
## It also brings along the map, see SeaMap, and the window in which people talk, see DialogueWindow.

var _title_fade: Tween

var _dialogue := DialogueWindow.new()

@onready var _prompt: Label = $Prompt
@onready var _title: Label = $Title


func _ready() -> void:
	add_to_group("hud")
	GameInput.ensure()
	Soundtrack.start(get_tree())
	_prompt.modulate.a = 0.0
	_title.modulate.a = 0.0
	# Speech has a window of its own now.
	$Speech.hide()
	add_child(SeaMap.new())
	# After the map, so that it hears of a key first.
	add_child(_dialogue)
	_dialogue.closed.connect(func() -> void:
		_prompt.show()
		_title.show())


func show_prompt(action: StringName, text: String) -> void:
	_prompt.text = "%s  –  %s" % [GameInput.key_name(action), text]
	_fade(_prompt, 1.0, 0.2)


## Something to know, without anything to press.
func show_note(text: String) -> void:
	_prompt.text = text
	_fade(_prompt, 1.0, 0.2)


func hide_prompt() -> void:
	_fade(_prompt, 0.0, 0.2)


## Shows the name of a place for a moment.
func announce(text: String) -> void:
	_title.text = text
	if _title_fade:
		_title_fade.kill()
	_title_fade = create_tween()
	var tween := _title_fade
	tween.tween_interval(0.5)
	tween.tween_property(_title, "modulate:a", 1.0, 1.0)
	tween.tween_interval(2.5)
	tween.tween_property(_title, "modulate:a", 0.0, 1.5)


## Lets somebody talk to the player.
func talk_to(who: Villager) -> void:
	_prompt.hide()
	_title.hide()
	_dialogue.open(who)


func is_talking() -> bool:
	return _dialogue.is_open


func _fade(label: Label, alpha: float, time: float) -> void:
	create_tween().tween_property(label, "modulate:a", alpha, time)
