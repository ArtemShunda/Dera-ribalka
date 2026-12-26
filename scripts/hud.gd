class_name Hud
extends CanvasLayer
## Plain white text over the game: what the player can do here, and the names of places.
## It also brings along the map, see SeaMap, the hold of the boat, see HoldPage,
## the satchel, see SatchelPage, and the window in which people talk, see DialogueWindow.

var _title_fade: Tween

var _dialogue := DialogueWindow.new()
var _hold_page := HoldPage.new()
var _satchel_page := SatchelPage.new()
## What just happened, above the prompt.
var _news := Label.new()
var _news_fade: Tween
## How the player and the boat are.
var _view := ConditionView.new()
var _talking_to: Villager
## The white dot in the middle, to aim at things with.
var _dot := Control.new()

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
	add_child(_view)
	# Under all the words.
	move_child(_view, 0)
	add_child(SeaMap.new())
	add_child(_hold_page)
	# After the hold, so that it hears of a key first.
	add_child(_satchel_page)
	_news.theme = _prompt.theme
	_news.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_news.offset_top = -160.0
	_news.offset_bottom = -115.0
	_news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for shadow: String in ["shadow_offset_x", "shadow_offset_y"]:
		_news.add_theme_constant_override(shadow, 2)
	_news.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_news.add_theme_font_size_override("font_size", 28)
	_news.modulate.a = 0.0
	add_child(_news)
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(func() -> void: _dot.draw_circle(Vector2.ZERO, 2.6, Color(1, 1, 1, 0.85), true, -1.0, true))
	_dot.hide()
	add_child(_dot)
	# After the map, so that it hears of a key first.
	add_child(_dialogue)
	_dialogue.closed.connect(func() -> void:
		_prompt.show()
		_title.show()
		if is_instance_valid(_talking_to):
			_talking_to.news.clear()
			if _talking_to.favour.is_valid():
				_talking_to.favour.call(self)
				_talking_to.favour = Callable())


func show_prompt(action: StringName, text: String) -> void:
	_prompt.text = "%s  –  %s" % [GameInput.key_name(action), text]
	_fade(_prompt, 1.0, 0.2)


## Several things to do here: pairs of an action and what it does.
func show_prompts(choices: Array) -> void:
	var words := PackedStringArray()
	for choice: Array in choices:
		words.append("%s  –  %s" % [GameInput.key_name(choice[0]), choice[1]])
	_prompt.text = "          ".join(words)
	_fade(_prompt, 1.0, 0.2)


## Tells what just happened, for a few seconds.
func tell(text: String) -> void:
	_news.text = text
	if _news_fade:
		_news_fade.kill()
	_news_fade = create_tween()
	_news_fade.tween_property(_news, "modulate:a", 1.0, 0.2)
	_news_fade.tween_interval(3.5)
	_news_fade.tween_property(_news, "modulate:a", 0.0, 0.8)


## Leaves so much of the screen free on the right, for the page with the hold or the satchel.
func make_room(width: float) -> void:
	for label: Label in [_prompt, _news]:
		label.offset_right = -width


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
	Favours.offer(who)
	_talking_to = who
	_dialogue.open(who)


## The player is not able to do anything any more.
func leave_everything() -> void:
	close_hold()
	if _satchel_page.visible:
		_satchel_page.close()
	_talking_to = null
	_dialogue.close()
	hide_prompt()


## Once somebody has said everything.
func until_silent() -> void:
	if _dialogue.is_open:
		await _dialogue.closed


func is_talking() -> bool:
	return _dialogue.is_open


func show_dot(is_shown: bool) -> void:
	_dot.visible = is_shown


func open_satchel() -> void:
	_satchel_page.try_to_open()


func close_hold() -> void:
	if _hold_page.visible:
		_hold_page.close()


## Whether the hold or the satchel is open, so that the mouse is busy.
func is_page_open() -> bool:
	return _hold_page.visible or _satchel_page.visible


func _fade(label: Label, alpha: float, time: float) -> void:
	create_tween().tween_property(label, "modulate:a", alpha, time)
