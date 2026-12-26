class_name DamageSketch
extends Control
## The boat from above on a scrap of paper, with its wounds in red. Shown for a few seconds after a blow.

const SHEET := Vector2(150, 206)
const LONGEST := 160.0
const SHOWN := 4.5
const RED := Color(0.66, 0.14, 0.09)

var _damage: HullDamage
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 26.0
	offset_right = offset_left + SHEET.x
	offset_top = -SHEET.y - 26.0
	offset_bottom = -26.0
	modulate.a = 0.0


func show_damage(damage: HullDamage) -> void:
	_damage = damage
	queue_redraw()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.tween_interval(SHOWN)
	_tween.tween_property(self, "modulate:a", 0.0, 1.2)


func _draw() -> void:
	if _damage == null:
		return
	var pen := MapPen.new(self, 21)
	pen.area([Vector2(3, 5), Vector2(60, 0), Vector2(146, 4), Vector2(150, 90), Vector2(145, 202), Vector2(70, 206), Vector2(5, 200), Vector2(0, 110)], Color("dfd3b6"))
	pen.area([Vector2(3, 5), Vector2(60, 0), Vector2(30, 120), Vector2(0, 110)], Color("d5c7a6"))
	var model := _damage.model
	var zoom := LONGEST / 7.8 * lerpf(1.0, 7.8 / model.hull_size.z, 0.7)
	var middle := SHEET * 0.5 - Vector2(0, model.hull_middle * zoom)
	var half := Vector2(model.hull_size.x, model.hull_size.z) * 0.5 * zoom
	var hull := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -1), Vector2(0.42, -0.76), Vector2(0.8, -0.42), Vector2(1, 0.05), Vector2(0.97, 0.6), Vector2(0.72, 1), Vector2(-0.72, 1), Vector2(-0.97, 0.6), Vector2(-1, 0.05), Vector2(-0.8, -0.42), Vector2(-0.42, -0.76)]:
		hull.append(middle + Vector2(0, model.hull_middle * zoom) + corner * half)
	pen.area(hull, model.hold_color.lerp(MapPen.PAPER, 0.25))
	var deck := Transform2D(0.0, Vector2.ONE * 0.8, 0.0, SHEET * 0.5 * 0.2) * hull
	pen.area(deck, Color(0.66, 0.52, 0.35))
	for x: float in [-0.35, 0.0, 0.35]:
		pen.line([SHEET * 0.5 + Vector2(x * half.x, -half.y * 0.5), SHEET * 0.5 + Vector2(x * half.x, half.y * 0.76)], 1.0, Color(MapPen.INK, 0.4))
	pen.line(deck, 1.3, Color(MapPen.INK, 0.7), 0.6, true)
	pen.line(hull, 2.4, MapPen.INK, 0.8, true)
	for wound in _damage.wounds:
		var spot: Vector2 = middle + Vector2(wound.place.x, wound.place.z) * zoom
		if not Geometry2D.is_point_in_polygon(spot, hull):
			# The real hull is fuller at the bow than the drawn one: mark its edge.
			var nearest := SHEET * 0.5
			for i in hull.size():
				var edge := Geometry2D.get_closest_point_to_segment(spot, hull[i], hull[(i + 1) % hull.size()])
				if edge.distance_to(spot) < nearest.distance_to(spot):
					nearest = edge
			spot = nearest
		pen.dot(spot, 8.0 * wound.size, Color(RED, 0.75))
		for k in 3:
			var ray: Vector2 = Vector2.from_angle(TAU * k / 3.0 + spot.x) * 13.0 * float(wound.size)
			pen.line([spot - ray, spot + ray * 0.8], 2.2, RED)
	pen.finish()
