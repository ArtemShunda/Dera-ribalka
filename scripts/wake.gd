extends MeshInstance3D
## Foam trail behind the boat: a ribbon laid along the path of the stern, resting on the waves.

const COLUMNS := [-1.0, -0.6, -0.2, 0.2, 0.6, 1.0]

@export var material: Material
## Seconds before foam disappears.
@export var lifetime := 6.0
## Metres travelled between trail points.
@export var spacing := 0.6
@export var start_width := 0.7
## How far each side has spread after one second. Spreading slows down with age.
@export var spread := 1.5
## Distance from the boat's centre back to the stern.
@export var stern_offset := 2.4
## Speed at which the wake reaches full strength.
@export var full_speed := 7.0


class TrailPoint:
	var position: Vector3
	var right: Vector3
	var strength: float
	var travelled: float
	var age := 0.0


var _points: Array[TrailPoint] = []
var _ribbon := ImmediateMesh.new()

@onready var _boat: Boat = get_parent()
@onready var _sea: Sea = get_tree().get_first_node_in_group("sea")


func _ready() -> void:
	Climate.follow_daylight(material)
	for values: Array in [["trail_start", start_width], ["trail_spread", spread], ["trail_lifetime", lifetime]]:
		(material as ShaderMaterial).set_shader_parameter(values[0], values[1])
	mesh = _ribbon
	global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	for point in _points:
		point.age += delta
	while not _points.is_empty() and _points[0].age >= lifetime:
		_points.pop_front()

	# The newest point stays glued to the stern; it is left behind once it is far enough
	# from the one before it.
	var head := _make_head()
	if _points.is_empty():
		_points.append(head)
	else:
		var gap := head.position.distance_to(_points[-1].position)
		head.travelled = _points[-1].travelled + gap
		if gap >= spacing:
			_points.append(head)
	_rebuild(head)


func _make_head() -> TrailPoint:
	var boat_transform := _boat.get_global_transform_interpolated()
	var head := TrailPoint.new()
	head.position = boat_transform.origin + boat_transform.basis.z * stern_offset
	head.right = boat_transform.basis.x
	head.strength = clampf(_boat.speed / full_speed, 0.0, 1.0)
	return head


func _rebuild(head: TrailPoint) -> void:
	_ribbon.clear_surfaces()
	if _sea == null:
		return
	var trail := _points.duplicate()
	if trail[-1] != head:
		trail.append(head)
	if trail.size() < 2:
		return

	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var previous := _cross_section(trail[0])
	for i in range(1, trail.size()):
		var current := _cross_section(trail[i])
		for c in COLUMNS.size() - 1:
			_vertex(trail[i - 1], previous, c)
			_vertex(trail[i], current, c)
			_vertex(trail[i], current, c + 1)
			_vertex(trail[i - 1], previous, c)
			_vertex(trail[i], current, c + 1)
			_vertex(trail[i - 1], previous, c + 1)
		previous = current
	_ribbon.surface_end()


func _cross_section(point: TrailPoint) -> PackedVector3Array:
	var half_width := start_width + spread * pow(point.age, 0.75)
	# The water's mesh cuts the corners of steep waves, and must not cover the foam.
	var above := 0.03 + 0.09 * _sea.chop
	var row := PackedVector3Array()
	for column: float in COLUMNS:
		var spot := point.position + point.right * column * half_width
		spot.y = _sea.get_drawn_height(spot) + above
		row.append(spot)
	return row


func _vertex(point: TrailPoint, row: PackedVector3Array, column: int) -> void:
	_ribbon.surface_set_normal(Vector3.UP)
	_ribbon.surface_set_uv(Vector2(COLUMNS[column], point.travelled))
	_ribbon.surface_set_color(Color(point.age / lifetime, 0.0, 0.0, point.strength))
	_ribbon.surface_add_vertex(row[column])
