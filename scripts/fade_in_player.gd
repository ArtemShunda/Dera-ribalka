extends AudioStreamPlayer
## Starts playing with a fade-in, so music and ambience don't begin abruptly.

@export var fade_time := 4.0


func _ready() -> void:
	var full_volume := volume_linear
	volume_linear = 0.0
	play()
	create_tween().tween_property(self, "volume_linear", full_volume, fade_time)
