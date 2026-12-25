class_name SoundGroups
## The volume groups of the game. Each one is an audio bus with a slider in the audio settings.
##
## Players are assigned from code on purpose: an open editor that doesn't know a bus yet
## silently drops the "bus" property when it saves a scene, which disconnects the slider.

const MUSIC := &"Music"
const SEA := &"Sea"
const BOAT := &"Boat"
const FISHING := &"Fishing"
const STEPS := &"Steps"
const WEATHER := &"Weather"
const VILLAGE := &"Village"


## Puts an AudioStreamPlayer (plain, 2D or 3D) into a group.
static func assign(player: Node, group: StringName) -> void:
	ensure(group)
	player.set(&"bus", group)


## Creates the group's bus if the bus layout doesn't have it.
static func ensure(group: StringName) -> void:
	if AudioServer.get_bus_index(group) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, group)
