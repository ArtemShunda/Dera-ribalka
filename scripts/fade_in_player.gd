extends AudioStreamPlayer
## Starts playing with a fade-in, so music and ambience don't begin abruptly.

## Volume group from SoundGroups that this player belongs to.
@export var sound_group: StringName
@export var fade_time := 4.0


func _ready() -> void:
	SoundGroups.assign(self, sound_group)
	var full_volume := volume_linear
	volume_linear = 0.0
	play()
	create_tween().tween_property(self, "volume_linear", full_volume, fade_time)
