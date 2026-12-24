extends AudioStreamPlayer
## Starts playing with a fade-in, so music and ambience don't begin abruptly.
## When the level changes it carries on from where it was.

## Volume group from SoundGroups that this player belongs to.
@export var sound_group: StringName
@export var fade_time := 4.0

## Where each sound was when the last level ended.
static var _left_at := {}

var _tween: Tween


func _ready() -> void:
	SoundGroups.assign(self, sound_group)
	var full_volume := volume_linear
	volume_linear = 0.0
	add_to_group("background_sound")
	var continues := _left_at.has(stream.resource_path)
	play(_left_at.get(stream.resource_path, 0.0))
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", full_volume, minf(fade_time, 2.0) if continues else fade_time)


func fade_out(time: float) -> void:
	_left_at[stream.resource_path] = get_playback_position()
	_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", 0.0, time)
