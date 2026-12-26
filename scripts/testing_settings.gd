extends VBoxContainer
## Testing tab: sets the time and the weather. Nothing here is saved, and the tab is only there
## in the editor and in debug builds.

const ONLY_FOR_TESTING := true
const TEXT_BUTTON := preload("res://scripts/text_button.gd")
const LABEL_WIDTH := 104.0
## There is no fishing yet, so things for the hold come from here, in this order.
const CATCHES: Array[String] = ["Cod", "Herring", "Ice", "Mackerel", "Redfish", "Halibut", "Herring", "Rope", "Mackerel", "Cod"]
## Things for the satchel, in this order.
const SMALL_THINGS: Array[String] = ["Shell", "Button", "Letter", "Coin", "Glass"]
## Name shown to the player -> how many times faster than normal time passes.
const PACES := { "Stopped": 0.0, "Normal": 1.0, "10 x faster": 10.0, "50 x faster": 50.0 }
## In the order of Climate.Weather, after the first one.
const WEATHERS: Array[String] = ["Changing", "Clear", "Cloudy", "Mist", "Rain", "Storm"]

var _hour := HSlider.new()
var _clock := Label.new()
var _weather: Label
var _pace: Label
var _light: Label
var _place: Label
var _music: Label
var _visited := 0
var _cargo: Label
var _satchel: Label
## What the next catch is: a place in CATCHES.
var _catch := 0


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	var row := _add_row("Time")
	_hour.max_value = 23.75
	_hour.step = 0.25
	_hour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hour.value_changed.connect(func(hour: float) -> void:
		Climate.hour = hour
		_refresh())
	_clock.custom_minimum_size.x = 64.0
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_hour)
	row.add_child(_clock)
	_weather = _add_choice("Weather", func(step: int) -> void:
		Climate.fix_weather(posmod(Climate.fixed + 1 + step, WEATHERS.size()) - 1))
	_pace = _add_choice("Time runs", func(step: int) -> void:
		var paces := PACES.values()
		Climate.pace = paces[posmod(paces.find(Climate.pace) + step, paces.size())])
	_light = _add_choice("Boat light", func(step: int) -> void:
		var boat := _boat()
		if boat:
			boat.set_light_level(posmod(boat.light_level() + step, boat.model.light_reach.size())))
	_place = _add_choice("Go to", func(step: int) -> void:
		var level := get_tree().current_scene as IslandLevel
		if level:
			var places := level.landmarks()
			_visited = posmod(_visited + step, places.size())
			level.visit(places.values()[_visited]))
	_music = _add_choice("Music", func(step: int) -> void:
		var player := Soundtrack.current()
		if player:
			var pieces: Array = [""] + Soundtrack.PIECES.keys()
			player.choose(pieces[posmod(pieces.find(player.piece) + step, pieces.size())]))
	# Forward drops something new on the deck, back takes everything off the boat.
	_cargo = _add_choice("Cargo", func(step: int) -> void:
		var boat := _boat()
		if boat == null:
			return
		if step > 0:
			boat.cargo.hold.add(Cargo.new(CATCHES[_catch % CATCHES.size()]))
			_catch += 1
		else:
			boat.cargo.hold.remove(boat.cargo.hold.things.duplicate()))
	# Forward puts something new in the satchel, back takes out everything but the lantern.
	_satchel = _add_choice("Satchel", func(step: int) -> void:
		var satchel := Voyage.satchel
		if step > 0:
			var thing := SmallThing.new(SMALL_THINGS[satchel.things.size() % SMALL_THINGS.size()])
			if satchel.has_room_for(thing):
				satchel.add(thing)
		else:
			for thing: SmallThing in satchel.things.duplicate():
				if thing.kind != "Lantern":
					satchel.remove(thing))
	visibility_changed.connect(_refresh)
	_refresh()


func _add_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 36.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	add_child(row)
	return row


## A row with an arrow on both sides of the value. "change" gets -1 or 1.
func _add_choice(title: String, change: Callable) -> Label:
	var row := _add_row(title)
	var value := Label.new()
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for step: int in [-1, 1]:
		var arrow := Button.new()
		arrow.set_script(TEXT_BUTTON)
		arrow.text = "‹" if step < 0 else "›"
		arrow.custom_minimum_size.x = 40.0
		arrow.alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.add_theme_font_size_override("font_size", 34)
		arrow.pressed.connect(func() -> void:
			change.call(step)
			_refresh())
		row.add_child(arrow)
		if step < 0:
			row.add_child(value)
	return value


func _boat() -> Boat:
	return get_tree().get_first_node_in_group("boat") as Boat


## Shows the values, and lets the paused game behind the book show them too.
func _refresh() -> void:
	if not is_visible_in_tree():
		return
	_hour.set_value_no_signal(Climate.hour)
	_clock.text = "%d:%02d" % [int(Climate.hour), int(fmod(Climate.hour, 1.0) * 60.0)]
	_weather.text = WEATHERS[Climate.fixed + 1]
	_pace.text = PACES.find_key(Climate.pace)
	var boat := _boat()
	_light.text = "%d of %d" % [boat.light_level() + 1, boat.model.light_reach.size()] if boat else "No boat"
	var hold := boat.cargo.hold if boat else null
	_cargo.text = "%d on deck, %d stowed" % [hold.loose().size(), hold.things.size() - hold.loose().size()] if hold else "No boat"
	_satchel.text = "%d things" % Voyage.satchel.things.size()
	var level := get_tree().current_scene as IslandLevel
	_place.text = level.landmarks().keys()[_visited % level.landmarks().size()] if level else "Only ashore"
	var player := Soundtrack.current()
	_music.text = player.piece if player and player.piece else "Quiet"
	get_tree().call_group("sky_weather", "refresh")
