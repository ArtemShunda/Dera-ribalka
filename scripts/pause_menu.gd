extends CanvasLayer
## Esc menu. Pauses the game while open, and leads to the settings and the appearance page.

var _mouse_mode := Input.MOUSE_MODE_VISIBLE

@onready var _main_page: Control = $MainPage
@onready var _settings_page: Control = $SettingsPage
@onready var _appearance_page: Control = $AppearancePage
@onready var _resume: Button = %Resume
@onready var _settings: Button = %Settings
@onready var _back: Button = %Back


func _ready() -> void:
	hide()
	_resume.pressed.connect(close)
	_settings.pressed.connect(_show_page.bind(_settings_page))
	%Appearance.pressed.connect(_show_page.bind(_appearance_page))
	_back.pressed.connect(_show_main)
	%AppearanceBack.pressed.connect(_show_main)
	%Quit.pressed.connect(func() -> void: get_tree().quit())


func _input(event: InputEvent) -> void:
	if visible and _starts_navigation(event):
		# Nothing is selected until the keyboard is used, so begin at the top.
		(_resume if _main_page.visible else _back if _settings_page.visible else %AppearanceBack).grab_focus()
		get_viewport().set_input_as_handled()
		return
	if SceneChange.busy or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not visible:
		open()
	elif not _main_page.visible:
		_show_main()
	else:
		close()


func open() -> void:
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_show_main()


func close() -> void:
	_show_main()
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode


func _show_page(page: Control) -> void:
	_main_page.hide()
	page.show()


func _show_main() -> void:
	_settings_page.hide()
	_appearance_page.hide()
	_main_page.show()


func _starts_navigation(event: InputEvent) -> bool:
	if get_viewport().gui_get_focus_owner() != null:
		return false
	return event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") \
			or event.is_action_pressed("ui_focus_next")
