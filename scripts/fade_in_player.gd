extends AudioStreamPlayer
## Starts playing with a fade-in, so music and ambience don't begin abruptly.
## When the level changes it carries on from where it was.

## Volume group from SoundGroups that this player belongs to.
@export var sound_group: StringName
@export var fade_time := 4.0

## Where each sound was when the last level ended.
static var _left_at := {}

var _tween: Tween
var _full_volume := 1.0


func _ready() -> void:
	SoundGroups.assign(self, sound_group)
	_full_volume = volume_linear
	volume_linear = 0.0
	add_to_group("background_sound")
	var continues := _left_at.has(stream.resource_path)
	play(_left_at.get(stream.resource_path, 0.0))
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", _full_volume, minf(fade_time, 2.0) if continues else fade_time)


## An island that was left for a house comes back as it was, and so does its sound.
func _enter_tree() -> void:
	if is_node_ready():
		_come_back.call_deferred()


func _come_back() -> void:
	play(_left_at.get(stream.resource_path, 0.0))
	_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", _full_volume, minf(fade_time, 2.0))


func fade_out(time: float) -> void:
	_left_at[stream.resource_path] = get_playback_position()
	_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", 0.0, time)
