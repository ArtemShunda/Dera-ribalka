extends Node3D
## The whole fleet side by side. Turn left or right to look at another boat, interact to sail it.

const BOAT := preload("res://scenes/boat.tscn")
const GAP := 14.0
## Knots in a metre per second.
const KNOTS := 1.944

@export var fleet: Array[BoatModel] = []

var _boats: Array[Boat] = []
var _shown := 0
var _shore_foam := 0.0

@onready var _camera: FollowCamera = $Camera3D
@onready var _hud: Hud = $Hud
@onready var _stats: Label = $Hud/Stats
@onready var _water: ShaderMaterial = ($Ocean/Water as MeshInstance3D).mesh.surface_get_material(0)


func _enter_tree() -> void:
	# The camera needs something to look at as soon as it is ready.
	for i in fleet.size():
		var boat: Boat = BOAT.instantiate()
		boat.model = fleet[i]
		boat.moored = true
		boat.takes_chosen_model = false
		boat.position = Vector3(i * GAP, 0, 0)
		add_child(boat)
		_boats.append(boat)
	$Camera3D.target = _boats[0]


func _ready() -> void:
	# The sea keeps shore foam away from one hull only, and there is no shore here.
	_shore_foam = _water.get_shader_parameter("foam_width")
	_water.set_shader_parameter("foam_width", 0.0)
	($Ocean/Weather as SkyWeather).is_frozen = true
	_camera.look_from(deg_to_rad(207.0))
	_hud.show_prompt(GameInput.INTERACT, "Sail this boat          A / D  –  Next boat")
	_show(0)


func _exit_tree() -> void:
	_water.set_shader_parameter("foam_width", _shore_foam)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("turn_left"):
		_show(_shown + 1)
	elif event.is_action_pressed("turn_right"):
		_show(_shown - 1)
	elif event.is_action_pressed(GameInput.INTERACT):
		Voyage.sail_in(self, fleet[_shown])


## Seen from the bow, the boats further along the row are on the left.
func _show(index: int) -> void:
	_shown = posmod(index, _boats.size())
	_camera.target = _boats[_shown]
	var model := fleet[_shown]
	_hud.announce(model.title)
	_stats.text = "Speed %d kn        Turning %d° a second        Hold about %d cod        Light %d m" % [
			roundi(model.max_speed * KNOTS), roundi(rad_to_deg(model.turn_speed)), model.room_for_cod(), roundi(model.light_reach[0])]
