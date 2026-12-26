extends VBoxContainer
## Game tab: how hard the game is to the player. The choices are kept in Condition.

const TEXT_BUTTON := preload("res://scripts/text_button.gd")

var _hunger := Button.new()
var _about := Label.new()


func _ready() -> void:
	Condition.load_choices()
	add_theme_constant_override("separation", 10)
	var row := HBoxContainer.new()
	var title := Label.new()
	title.text = "Hunger"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_hunger.set_script(TEXT_BUTTON)
	_hunger.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hunger.pressed.connect(func() -> void:
		Condition.is_hunger_on = not Condition.is_hunger_on
		Condition.save_choices()
		_refresh())
	row.add_child(_hunger)
	add_child(row)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.add_theme_font_size_override("font_size", 21)
	_about.modulate.a = 0.75
	add_child(_about)
	visibility_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_hunger.text = "On" if Condition.is_hunger_on else "Off"
	_about.text = "A full stomach lasts two days. After that you collapse." if Condition.is_hunger_on else "You never have to eat. Wounds heal by themselves."
