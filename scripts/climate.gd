class_name Climate
## The time of day and the weather. They carry on when the level changes, and are plain values
## that anything can read. SkyWeather moves them on and shows them.

enum Weather { CLEAR, CLOUDY, MIST, RAIN, STORM }

const START_HOUR := 7.0
const SUNRISE := 6.0
const SUNSET := 20.0
## Seconds in which one weather turns into the next.
const CHANGE_TIME := 45.0

## What each weather is made of. Haze shortens the view, swell multiplies the waves,
## and chop adds the steep crossing waves of a storm.
const LOOKS := {
	Weather.CLEAR: { cover = 0.31, gloom = 0.0, rain = 0.0, haze = 0.0, swell = 1.0, chop = 0.0 },
	Weather.CLOUDY: { cover = 0.6, gloom = 0.4, rain = 0.0, haze = 0.1, swell = 1.1, chop = 0.0 },
	Weather.MIST: { cover = 0.45, gloom = 0.35, rain = 0.0, haze = 0.9, swell = 0.75, chop = 0.0 },
	Weather.RAIN: { cover = 0.8, gloom = 0.68, rain = 0.5, haze = 0.35, swell = 1.25, chop = 0.2 },
	Weather.STORM: { cover = 0.88, gloom = 0.95, rain = 1.0, haze = 0.5, swell = 1.5, chop = 1.0 },
}
## How likely each weather is to follow, so that a storm always builds up and dies down.
const NEXT := {
	Weather.CLEAR: { Weather.CLOUDY: 1.0 },
	Weather.CLOUDY: { Weather.CLEAR: 0.73, Weather.RAIN: 0.27 },
	Weather.MIST: { Weather.CLEAR: 0.7, Weather.CLOUDY: 0.3 },
	Weather.RAIN: { Weather.CLOUDY: 0.72, Weather.STORM: 0.28 },
	Weather.STORM: { Weather.RAIN: 1.0 },
}
## Shortest and longest time that each weather stays, in game hours.
const LASTS := {
	Weather.CLEAR: Vector2(10.0, 20.0),
	Weather.CLOUDY: Vector2(1.5, 3.0),
	Weather.MIST: Vector2(2.0, 3.5),
	Weather.RAIN: Vector2(2.0, 4.0),
	Weather.STORM: Vector2(1.5, 3.0),
}
## Mist forms on calm, clear nights, shortly before sunrise.
const MIST_HOURS := Vector2(3.5, 6.0)
const MIST_CHANCE := 0.35

## Minutes of play in a day and a night, see SkyWeather.
static var day_minutes := 16.0
static var hour := START_HOUR
static var weather := Weather.CLEAR
static var cover := 0.31
static var gloom := 0.0
static var rain := 0.0
static var haze := 0.0
static var swell := 1.0
static var chop := 0.0

## For testing: the only weather there is, or -1 to let it change.
static var fixed := -1
## For testing: how many times faster than normal time passes.
static var pace := 1.0

## Hours of the game since it was started.
static var hours_passed := 0.0

static var _hours_left := 11.0
static var _had_mist_chance := false
## Materials that ignore the lights, and what they look like in full daylight.
static var _unlit := {}


static func advance(delta: float, hours: float) -> void:
	hours *= pace
	# When time flies, so do the changes in the sky.
	delta *= maxf(pace, 1.0)
	hour = fposmod(hour + hours, 24.0)
	hours_passed += hours
	_hours_left -= hours
	var may_be_misty := weather == Weather.CLEAR and hour > MIST_HOURS.x and hour < MIST_HOURS.y
	if fixed < 0 and may_be_misty and not _had_mist_chance and randf() < MIST_CHANCE:
		_begin(Weather.MIST)
	_had_mist_chance = may_be_misty
	if fixed < 0 and _hours_left <= 0.0:
		_begin(_pick_next())
	var look: Dictionary = LOOKS[weather]
	var step := delta / CHANGE_TIME
	cover = move_toward(cover, look.cover, step * 0.7)
	gloom = move_toward(gloom, look.gloom, step)
	haze = move_toward(haze, look.haze, step)
	swell = move_toward(swell, look.swell, step * 0.9)
	chop = move_toward(chop, look.chop, step)
	# It only rains from a dark sky, and the rain stops before the sky clears.
	if look.rain > rain and gloom > 0.5 or look.rain < rain:
		rain = move_toward(rain, look.rain, step * (1.0 if look.rain > rain else 2.0))


## Lets a night or so pass at once, with all the weather that comes in it. Returns how many seconds
## of play that would have been.
static func pass_until(new_hour: float) -> float:
	var hours := fposmod(new_hour - hour, 24.0)
	var hour_length := day_minutes * 60.0 / 24.0
	var steps := ceili(hours / 0.05)
	var usual_pace := pace
	pace = 1.0
	for i in steps:
		advance(hours / steps * hour_length, hours / steps)
	pace = usual_pace
	hour = new_hour
	return hours * hour_length


## Changes the weather at once, without waiting for the sky to turn.
static func switch_to(new_weather: Weather) -> void:
	_begin(new_weather)
	var look: Dictionary = LOOKS[new_weather]
	cover = look.cover
	gloom = look.gloom
	rain = look.rain
	haze = look.haze
	swell = look.swell
	chop = look.chop


## Keeps one weather from now on, or lets it change again with -1.
static func fix_weather(new_weather: int) -> void:
	fixed = new_weather
	if fixed >= 0:
		switch_to(fixed)


static func is_day() -> bool:
	return hour > SUNRISE and hour < SUNSET


## The direction to the sun, or to the moon at night. Both rise beyond the first island.
static func light_direction() -> Vector3:
	var turn := (hour - SUNRISE) / (SUNSET - SUNRISE) if is_day() else fposmod(hour - SUNSET, 24.0) / (24.0 - SUNSET + SUNRISE)
	var rise := Vector2.from_angle(deg_to_rad(-56.9))
	var aside := rise.orthogonal() * -1.0
	var climb := deg_to_rad(58.0 if is_day() else 44.0)
	var angle := turn * PI
	var flat := rise * cos(angle) + aside * sin(angle) * cos(climb)
	return Vector3(flat.x, sin(angle) * sin(climb), flat.y).normalized()


## Makes a material that ignores lights (or a shader with a "daylight" uniform) darken at night.
static func follow_daylight(material: Material) -> void:
	var color := Color.WHITE
	if material is BaseMaterial3D:
		color = _unlit[material.get_instance_id()][1] if _unlit.has(material.get_instance_id()) else material.albedo_color
	_unlit[material.get_instance_id()] = [weakref(material), color]


static func apply_daylight(tint: Color) -> void:
	for id: int in _unlit.keys():
		var material: Material = _unlit[id][0].get_ref()
		if material == null:
			_unlit.erase(id)
		elif material is ShaderMaterial:
			material.set_shader_parameter("daylight", Vector3(tint.r, tint.g, tint.b))
		else:
			var color: Color = _unlit[id][1]
			material.albedo_color = Color(color.r * tint.r, color.g * tint.g, color.b * tint.b, color.a)


static func _begin(new_weather: Weather) -> void:
	weather = new_weather
	var lasts: Vector2 = LASTS[weather]
	_hours_left = randf_range(lasts.x, lasts.y)


static func _pick_next() -> Weather:
	var roll := randf()
	var options: Dictionary = NEXT[weather]
	for option: Weather in options:
		roll -= options[option]
		if roll <= 0.0:
			return option
	return options.keys()[0]
