class_name Hud
extends CanvasLayer
## Plain white text over the game: what the player can do here, and the names of places.
## It also brings the map along, see SeaMap.

var _title_fade: Tween
var _speech_fade: Tween

@onready var _prompt: Label = $Prompt
@onready var _title: Label = $Title
@onready var _speech: Label = $Speech


func _ready() -> void:
	add_to_group("hud")
	GameInput.ensure()
	_prompt.modulate.a = 0.0
	_title.modulate.a = 0.0
	_speech.modulate.a = 0.0
	add_child(SeaMap.new())


func show_prompt(action: StringName, text: String) -> void:
	_prompt.text = "%s  –  %s" % [GameInput.key_name(action), text]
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


## Shows what somebody says to the player, until it has been read.
func say(text: String) -> void:
	_speech.text = text
	if _speech_fade:
		_speech_fade.kill()
	_speech_fade = create_tween()
	_speech_fade.tween_property(_speech, "modulate:a", 1.0, 0.25)
	_speech_fade.tween_interval(1.6 + text.length() * 0.055)
	_speech_fade.tween_property(_speech, "modulate:a", 0.0, 0.5)


## The other one is no longer near enough to be heard.
func hush() -> void:
	if _speech_fade:
		_speech_fade.kill()
	_speech_fade = create_tween()
	_speech_fade.tween_property(_speech, "modulate:a", 0.0, 0.3)


func _fade(label: Label, alpha: float, time: float) -> void:
	create_tween().tween_property(label, "modulate:a", alpha, time)
