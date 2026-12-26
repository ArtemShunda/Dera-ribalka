class_name BodyMesh
extends LowPoly
## A mesh whose points follow the bones of a FolkBody. Rigid parts follow "bone"; tubes can
## run across several bones, so that sleeves and trousers bend without a gap.

const SIDES := 9

## What is added next belongs to this bone.
var bone := 0
## Given a point, tells the two bones it hangs between, and the share of the second.
## While this is set it takes the place of "bone".
var weigh := Callable()

var _bones := PackedInt32Array()
var _seconds := PackedInt32Array()
var _shares := PackedFloat32Array()


func _init(random_seed := 1, on_ground := Callable()) -> void:
	super(random_seed, on_ground)
	# Every triangle has to go through triangle(), which gives it its bones.
	has_even_faces = false


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3, glow := false) -> void:
	super(a, b, c, color, outward, glow)
	while _bones.size() < _solid[0].size():
		var weight: Array = weigh.call(_solid[0][_bones.size()]) if weigh.is_valid() else [bone, bone, 0.0]
		_bones.append(weight[0])
		_seconds.append(weight[1])
		_shares.append(weight[2])


## Slices from one end to the other: middle, half width, half depth, colour up to the next slice, bone.
func tube(slices: Array, sides := SIDES) -> void:
	var rings := []
	for slice: Array in slices:
		var ring := PackedVector3Array()
		for i in sides:
			var spoke := Vector2.from_angle(TAU * (i + 0.5) / sides + PI * 0.5)
			ring.append(slice[0] + Vector3(spoke.x * slice[1], 0, spoke.y * slice[2]))
		rings.append(ring)
	for r in rings.size() - 1:
		var low: PackedVector3Array = rings[r]
		var high: PackedVector3Array = rings[r + 1]
		var middle: Vector3 = (slices[r][0] + slices[r + 1][0]) * 0.5
		var color: Color = slices[r][3]
		for i in sides:
			var j := (i + 1) % sides
			var out := (low[i] + low[j] + high[i] + high[j]) * 0.25 - middle
			_stretch(low[i], low[j], high[j], [slices[r][4], slices[r][4], slices[r + 1][4]], color, out)
			_stretch(low[i], high[j], high[i], [slices[r][4], slices[r + 1][4], slices[r + 1][4]], color, out)
	for end: Array in [[0, 1, 0], [-1, -2, -2]]:
		var ring: PackedVector3Array = rings[end[0]]
		bone = slices[end[0]][4]
		for i in range(1, sides - 1):
			triangle(ring[0], ring[i], ring[i + 1], slices[end[2]][3], slices[end[0]][0] - slices[end[1]][0])


## The mesh with its bones.
func build_skinned() -> ArrayMesh:
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(_bones.size() * 4)
	weights.resize(_bones.size() * 4)
	for i in _bones.size():
		bones[i * 4] = _bones[i]
		weights[i * 4] = 1.0 - _shares[i]
		bones[i * 4 + 1] = _seconds[i]
		weights[i * 4 + 1] = _shares[i]
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _solid[0]
	surface[Mesh.ARRAY_NORMAL] = _solid[1]
	surface[Mesh.ARRAY_COLOR] = _solid[2]
	surface[Mesh.ARRAY_BONES] = bones
	surface[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	mesh.surface_set_material(0, SOLID)
	return mesh


## A triangle whose corners follow different bones.
func _stretch(a: Vector3, b: Vector3, c: Vector3, bones: Array, color: Color, outward: Vector3) -> void:
	var first := _solid[0].size() as int
	triangle(a, b, c, color, outward)
	if _solid[0].size() == first:
		return
	# The corners may have been swapped to face outwards.
	var is_swapped := not (base * b).is_equal_approx(_solid[0][first + 1])
	_bones[first] = bones[0]
	_bones[first + 1] = bones[2] if is_swapped else bones[1]
	_bones[first + 2] = bones[1] if is_swapped else bones[2]
