class_name DialogueWindow
extends CanvasLayer
## What somebody says to the player: a dark band with their name and words, and their painted
## portrait if there is one. The words appear letter by letter; the interact key, space, enter or
## a click shows the rest, and then the next line. Esc leaves. The game goes on meanwhile.

signal closed

const BAND_HEIGHT := 178.0
## From the lower edge of the screen to the band.
const BAND_BOTTOM := 34.0
const PORTRAIT := Vector2(352.0, 440.0)
const FRAME := 5.0
const MARGIN := 58.0
const GAP := 36.0
const BAND := Color(0.05, 0.08, 0.1, 0.86)
const PAPER := Color(0.86, 0.8, 0.66)
const NAME := Color(0.93, 0.78, 0.5)
const LETTERS_PER_SECOND := 48.0
## Rests after a full stop or a comma, in letters.
const LONG_REST := 14.0
const SHORT_REST := 6.0
const OPEN_TIME := 0.22

var is_open := false

var _who: Villager
var _lines_left := 0
var _shown := 0.0
var _rest := 0.0
var _page := Control.new()
var _picture := Control.new()
var _portrait := TextureRect.new()
var _name := Label.new()
var _words := Label.new()
var _hint := Label.new()
var _tween: Tween


func _ready() -> void:
	layer = 8
	hide()
	_page.theme = preload("res://assets/ui/menu_theme.tres")
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	var band := ColorRect.new()
	band.color = BAND
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -BAND_BOTTOM - BAND_HEIGHT
	band.offset_bottom = -BAND_BOTTOM
	_page.add_child(band)

	_picture.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_picture.offset_left = MARGIN
	_picture.offset_right = MARGIN + PORTRAIT.x
	_picture.offset_top = -BAND_BOTTOM - PORTRAIT.y
	_picture.offset_bottom = -BAND_BOTTOM
	_page.add_child(_picture)
	var frame := ColorRect.new()
	frame.color = PAPER
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.add_child(frame)
	_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = FRAME
	_portrait.offset_top = FRAME
	_portrait.offset_right = -FRAME
	_portrait.offset_bottom = -FRAME
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.add_child(_portrait)

	_name.add_theme_font_size_override("font_size", 36)
	_name.add_theme_color_override("font_color", NAME)
	_words.add_theme_font_size_override("font_size", 28)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Words are laid out as a whole, so that none jumps to the next row while it is being said.
	_words.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_hint.add_theme_font_size_override("font_size", 21)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for row: Array in [[_name, 10.0, 54.0], [_words, 56.0, 142.0], [_hint, 144.0, 172.0]]:
		var label: Label = row[0]
		label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -BAND_BOTTOM - BAND_HEIGHT + row[1]
		label.offset_bottom = -BAND_BOTTOM - BAND_HEIGHT + row[2]
		label.offset_right = -MARGIN
		_page.add_child(label)


## Everything this person has to say, one line after the other. If the player left halfway the
## last time, they go on from there.
func open(who: Villager) -> void:
	if is_open:
		return
	is_open = true
	_who = who
	_who.is_in_conversation = true
	_lines_left = who.lines_left()
	_name.text = who.title.capitalize()
	_portrait.texture = who.portrait
	_picture.visible = who.portrait != null
	for label: Label in [_name, _words, _hint]:
		label.offset_left = MARGIN + (PORTRAIT.x + GAP if who.portrait else 0.0)
	_say_next()
	show()
	_glide(1.0, 0.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	if is_instance_valid(_who):
		_who.is_in_conversation = false
	_who = null
	_glide(0.0, 24.0)
	_tween.tween_callback(hide)
	closed.emit()


## Shows the rest of the line, or goes on to the next one.
func go_on() -> void:
	if not _is_said():
		_shown = _words.text.length()
		_words.visible_characters = -1
	elif _lines_left > 0:
		_say_next()
	else:
		close()


func _exit_tree() -> void:
	if is_instance_valid(_who):
		_who.is_in_conversation = false


func _input(event: InputEvent) -> void:
	if not is_open or SceneChange.busy or get_tree().paused:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed(GameInput.INTERACT) or event.is_action_pressed(GameInput.JUMP) or event.is_action_pressed("ui_accept") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if not event.is_echo():
			go_on()
	elif not event.is_action_pressed(GameInput.MAP):
		# The map stays closed while somebody is talking. Everything else is none of our business.
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return
	if not is_instance_valid(_who):
		close()
		return
	if not _is_said():
		if _rest > 0.0:
			_rest -= delta * LETTERS_PER_SECOND
		else:
			var before := int(_shown)
			_shown = minf(_shown + delta * LETTERS_PER_SECOND, _words.text.length())
			for i in range(before, int(_shown)):
				# Not at the very end, where nothing follows.
				if i < _words.text.length() - 1:
					_rest = LONG_REST if _words.text[i] in ".!?" else SHORT_REST if _words.text[i] in ",:" else _rest
			_words.visible_characters = int(_shown)
	_hint.modulate.a = move_toward(_hint.modulate.a, 0.75 if _is_said() else 0.0, delta * 5.0)


func _say_next() -> void:
	_lines_left -= 1
	_words.text = _who.next_line()
	_words.visible_characters = 0
	_shown = 0.0
	_rest = 0.0
	_hint.modulate.a = 0.0
	_hint.text = "%s  –  %s" % [GameInput.key_name(GameInput.INTERACT), "Next" if _lines_left > 0 else "Goodbye"]


func _is_said() -> bool:
	return int(_shown) >= _words.text.length()


## Fades the window, and lets it rise a little when it opens.
func _glide(opacity: float, lower: float) -> void:
	if _tween:
		_tween.kill()
	elif opacity > 0.0:
		_page.modulate.a = 0.0
		_page.position.y = 24.0
	_tween = create_tween()
	_tween.set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_page, "modulate:a", opacity, OPEN_TIME)
	_tween.tween_property(_page, "position:y", lower, OPEN_TIME)
	_tween.set_parallel(false)
