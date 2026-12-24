class_name TextButton
extends Button
## Plain text button that grows slightly while the mouse is on it or it is selected by keyboard.

@export var grown_scale := 1.12
@export var grow_time := 0.12

var _tween: Tween


func _ready() -> void:
	# Hovering selects the button, so mouse and keyboard can never highlight two at once.
	mouse_entered.connect(grab_focus)
	mouse_exited.connect(release_focus)
	focus_entered.connect(_scale_to.bind(grown_scale))
	focus_exited.connect(_scale_to.bind(1.0))
	resized.connect(_update_pivot)
	_update_pivot()


## Grow away from the edge the text is aligned to, so that edge stays in line.
func _update_pivot() -> void:
	var side := 0.5
	if alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		side = 1.0
	elif alignment == HORIZONTAL_ALIGNMENT_LEFT:
		side = 0.0
	pivot_offset = size * Vector2(side, 0.5)


func _scale_to(amount: float) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * amount, grow_time)
