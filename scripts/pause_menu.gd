extends CanvasLayer
## Esc menu. Pauses the game while open, and holds the settings tabs.

var _mouse_mode := Input.MOUSE_MODE_VISIBLE

@onready var _main_page: Control = $MainPage
@onready var _settings_page: Control = $SettingsPage
@onready var _resume: Button = %Resume
@onready var _settings: Button = %Settings
@onready var _back: Button = %Back


func _ready() -> void:
	hide()
	_resume.pressed.connect(close)
	_settings.pressed.connect(_show_settings)
	_back.pressed.connect(_show_main)
	%Quit.pressed.connect(func() -> void: get_tree().quit())


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not visible:
		open()
	elif _settings_page.visible:
		_show_main()
	else:
		close()


func open() -> void:
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_settings_page.hide()
	_main_page.show()
	_resume.grab_focus()


func close() -> void:
	_settings_page.hide()
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode


func _show_settings() -> void:
	_main_page.hide()
	_settings_page.show()
	_back.grab_focus()


func _show_main() -> void:
	_settings_page.hide()
	_main_page.show()
	_settings.grab_focus()
