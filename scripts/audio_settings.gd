extends VBoxContainer
## Audio tab: one volume slider per sound group. Volumes are kept between sessions.

const SECTION := "audio"
## Audio bus -> label shown to the player.
const GROUPS := {
	&"Master": "Master",
	SoundGroups.MUSIC: "Music",
	SoundGroups.SEA: "Sea and waves",
	SoundGroups.WEATHER: "Weather",
	SoundGroups.BOAT: "Boat",
	SoundGroups.FISHING: "Fishing",
	SoundGroups.STEPS: "Footsteps",
	SoundGroups.VILLAGE: "Village",
}
const PREVIEW_TIME := 1.2

@export var settings_path := "user://settings.cfg"

var _sliders := {}
var _changed := false
var _weather_preview := AudioStreamPlayer.new()

@onready var _boat_preview: AudioStreamPlayer = $BoatPreview
@onready var _fishing_preview: AudioStreamPlayer = $FishingPreview
@onready var _steps_preview: AudioStreamPlayer = $StepsPreview
@onready var _preview_timer: Timer = $PreviewTimer


func _ready() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)  # Fails harmlessly on first launch: every volume is then 100.
	for bus: StringName in GROUPS:
		SoundGroups.ensure(bus)
		var value := clampf(float(config.get_value(SECTION, bus, 100.0)), 0.0, 100.0)
		_add_row(bus, value)
		_apply(bus, value)
	SoundGroups.assign(_boat_preview, SoundGroups.BOAT)
	SoundGroups.assign(_fishing_preview, SoundGroups.FISHING)
	SoundGroups.assign(_weather_preview, SoundGroups.WEATHER)
	_weather_preview.stream = SkyWeather.RAIN_SOUND
	_weather_preview.volume_linear = 0.12
	add_child(_weather_preview)
	SoundGroups.assign(_steps_preview, SoundGroups.STEPS)
	%Reset.pressed.connect(_reset)
	_preview_timer.timeout.connect(_boat_preview.stop)
	_preview_timer.timeout.connect(_weather_preview.stop)
	visibility_changed.connect(_on_visibility_changed)


func _exit_tree() -> void:
	_save()


func _add_row(bus: StringName, value: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = GROUPS[bus]
	title.custom_minimum_size.x = 142.0
	var slider := HSlider.new()
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x = 150.0
	var number := Label.new()
	number.text = "%d%%" % value
	number.custom_minimum_size.x = 56.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(new_value: float) -> void:
		number.text = "%d%%" % new_value
		_changed = true
		_apply(bus, new_value)
		_preview(bus))
	row.add_child(title)
	row.add_child(slider)
	row.add_child(number)
	$Rows.add_child(row)
	_sliders[bus] = slider


func _apply(bus: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	# Squared, because loudness is not heard linearly: this makes the slider feel even.
	AudioServer.set_bus_volume_linear(index, pow(value / 100.0, 2.0))
	AudioServer.set_bus_mute(index, value <= 0.0)


## The sea keeps playing in the menu; the other groups need a sample to judge by.
func _preview(bus: StringName) -> void:
	if not is_visible_in_tree():
		return
	if bus == SoundGroups.MUSIC:
		if Soundtrack.current():
			Soundtrack.current().sample()
	elif bus == &"Boat":
		if not _boat_preview.playing:
			_boat_preview.play()
		_preview_timer.start(PREVIEW_TIME)
	elif bus == SoundGroups.WEATHER:
		if not _weather_preview.playing:
			_weather_preview.play()
		_preview_timer.start(PREVIEW_TIME)
	elif bus == &"Fishing" and not _fishing_preview.playing:
		_fishing_preview.play()
	elif bus == SoundGroups.STEPS and not _steps_preview.playing:
		_steps_preview.play()


func _reset() -> void:
	for bus: StringName in _sliders:
		_sliders[bus].value = 100.0
	_boat_preview.stop()
	_weather_preview.stop()
	_fishing_preview.stop()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_boat_preview.stop()
		_weather_preview.stop()
		_save()


func _save() -> void:
	if not _changed:
		return
	var config := ConfigFile.new()
	config.load(settings_path)  # Keep whatever other settings tabs have stored.
	for bus: StringName in _sliders:
		config.set_value(SECTION, bus, _sliders[bus].value)
	if config.save(settings_path) == OK:
		_changed = false
	else:
		push_warning("Could not save settings to %s" % settings_path)
