class_name ConditionView
extends Control
## Lets the player see and hear how they are (Condition) and what a crash did to the boat (HullDamage), and leads
## them to a bed when either was too much. Added by Hud, under its words.

const GROWLS: Array[AudioStream] = [preload("res://assets/audio/growl_1.ogg"), preload("res://assets/audio/growl_2.ogg")]
## Seconds between two growls of the stomach, when hungry and when starving.
const GROWLING := Vector2(55.0, 24.0)
const BREATH_VOLUME := 0.22
## How dark it gets when hurt, badly hurt, and close to the end.
const GLOOM := Vector3(0.38, 0.68, 0.95)
## Seconds from the fall until everything is black.
const FALLING := 2.4

var condition := Voyage.condition
var _veil := ColorRect.new()
var _sketch := DamageSketch.new()
var _growl := AudioStreamPlayer.new()
var _breath := AudioStreamPlayer.new()
var _sound := AudioStreamPlayer.new()
var _until_growl := 4.0
var _gloom := 0.0
var _time := 0.0
var _hunger := Condition.Hunger.NORMAL
var _is_ending := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.material = ShaderMaterial.new()
	_veil.material.shader = preload("res://shaders/condition.gdshader")
	_veil.hide()
	add_child(_veil)
	add_child(_sketch)
	_breath.stream = preload("res://assets/audio/breath.ogg").duplicate()
	(_breath.stream as AudioStreamOggVorbis).loop = true
	_breath.volume_linear = 0.0
	for player: AudioStreamPlayer in [_growl, _breath, _sound]:
		SoundGroups.assign(player, SoundGroups.STEPS)
		add_child(player)
	_hunger = condition.hunger_state()
	_gloom = _wanted_gloom()
	condition.was_hurt.connect(_on_hurt)
	condition.collapsed.connect(_on_collapsed)
	condition.has_eaten.connect(_on_eaten)
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	if boat and not boat.moored:
		var damage := Voyage.damage_of(boat.model)
		damage.was_hit.connect(func() -> void: _sketch.show_damage(damage))
		boat.has_sunk.connect(_on_sunk)


## An island waits outside the tree while the player is in a house, and comes back when they go out.
func _enter_tree() -> void:
	_is_ending = false


func _hud() -> Hud:
	return get_parent() as Hud


func _process(delta: float) -> void:
	_time += delta
	if not SceneChange.busy and not _is_ending and not _is_asleep():
		condition.live()
	_notice_hunger()
	var goal := _wanted_gloom()
	_gloom = move_toward(_gloom, goal, delta * 0.5)
	var beat := 0.05 * sin(_time * 5.0) * smoothstep(0.5, 0.9, _gloom)
	_veil.visible = _gloom > 0.01
	(_veil.material as ShaderMaterial).set_shader_parameter("gloom", clampf(_gloom + beat, 0.0, 1.0))
	_growl_now_and_then(delta)
	var is_panting := condition.breath < 0.5
	var loud := 1.0 if condition.health_state() == Condition.Health.BADLY_HURT else 1.0 - condition.breath * 1.4 if is_panting else 0.0
	_breath.volume_linear = move_toward(_breath.volume_linear, loud * BREATH_VOLUME, delta * 0.12)
	if _breath.volume_linear > 0.002 and not _breath.playing:
		_breath.play()
	elif _breath.volume_linear <= 0.0 and _breath.playing:
		_breath.stop()


func _is_asleep() -> bool:
	var explorer := get_tree().get_first_node_in_group("explorer") as Explorer
	return explorer != null and explorer.lying() > 0.0


func _wanted_gloom() -> float:
	if condition.health >= Condition.HURT:
		return 0.0
	if condition.health >= Condition.BADLY_HURT:
		return remap(condition.health, Condition.HURT, Condition.BADLY_HURT, GLOOM.x * 0.7, GLOOM.x * 1.2)
	return remap(condition.health, Condition.BADLY_HURT, 0.0, GLOOM.y, GLOOM.z)


## Says it once in words when it gets worse. After that the stomach speaks.
func _notice_hunger() -> void:
	var now := condition.hunger_state()
	if now == _hunger:
		return
	var is_worse := now > _hunger
	_hunger = now
	if is_worse and now == Condition.Hunger.HUNGRY:
		_hud().tell("I should eat something.")
		_until_growl = 0.0
	elif is_worse and now == Condition.Hunger.STARVING:
		_hud().tell("I am starving. I need food soon.")
		_until_growl = 0.0


func _growl_now_and_then(delta: float) -> void:
	if _hunger < Condition.Hunger.HUNGRY or _is_ending:
		return
	_until_growl -= delta
	if _until_growl > 0.0:
		return
	_until_growl = (GROWLING.y if _hunger == Condition.Hunger.STARVING else GROWLING.x) * randf_range(0.7, 1.3)
	_growl.stream = GROWLS.pick_random()
	_growl.pitch_scale = randf_range(0.85, 1.05)
	_growl.volume_linear = 0.32 if _hunger == Condition.Hunger.STARVING else 0.2
	_growl.play()


func _play(stream: AudioStream, volume: float) -> void:
	_sound.stream = stream
	_sound.volume_linear = volume
	_sound.pitch_scale = randf_range(0.94, 1.06)
	_sound.play()


func _on_eaten() -> void:
	if not is_inside_tree():
		return
	_play(preload("res://assets/audio/eat.ogg"), 0.35)


func _on_hurt(amount: float) -> void:
	if not is_inside_tree():
		return
	_play(preload("res://assets/audio/fall.ogg"), clampf(0.3 + amount, 0.3, 0.8))
	# A dark flash, which then settles where the health is.
	_gloom = minf(maxf(_gloom, 0.45) + amount * 0.6, 1.0)


func _on_collapsed() -> void:
	if not is_inside_tree() or _is_ending or SceneChange.busy:
		return
	_is_ending = true
	_hud().leave_everything()
	var explorer := get_tree().get_first_node_in_group("explorer") as Explorer
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	if explorer:
		explorer.collapse()
	elif boat:
		boat.lose_captain()
	_play(preload("res://assets/audio/fall.ogg"), 0.4)
	await get_tree().create_timer(FALLING, false).timeout
	Voyage.be_found(self)


func _on_sunk() -> void:
	if _is_ending or SceneChange.busy:
		return
	_is_ending = true
	_hud().leave_everything()
	Voyage.lose_boat(self)
