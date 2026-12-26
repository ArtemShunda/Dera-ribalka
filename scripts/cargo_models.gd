class_name CargoModels
## The things from the hold as they are seen on deck, in the water and in the player's hands.
## Sizes are metres at sea, where people are smaller than ashore. Fish swim to -Z.

const CRATE := Vector3(0.44, 0.21, 0.34)

static var _made := {}


static func crate() -> Mesh:
	if not _made.has("crate"):
		var made := LowPoly.new(3)
		made.shade_variation = 0.04
		var wood := BoatBuilder.PALE_WOOD * 0.9
		var h := CRATE * 0.5
		made.box(_at(0, 0.012, 0), Vector3(CRATE.x, 0.024, CRATE.z), BoatBuilder.DARK_WOOD)
		for level: float in [0.24, 0.78]:
			for s: float in [-1.0, 1.0]:
				made.box(_at(0, CRATE.y * level, s * h.z), Vector3(CRATE.x + 0.02, CRATE.y * 0.4, 0.02), wood)
				made.box(_at(s * h.x, CRATE.y * level, 0), Vector3(0.02, CRATE.y * 0.4, CRATE.z), wood * 0.92)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				made.box(_at(x * (h.x - 0.025), h.y, z * (h.z - 0.025)), Vector3(0.04, CRATE.y, 0.04), BoatBuilder.DARK_WOOD * 1.2)
		_made["crate"] = made.build()
	return _made["crate"]


static func mesh_of(thing: Cargo) -> Mesh:
	var key := "%s %d" % [thing.kind, thing.shade()]
	if not _made.has(key):
		_made[key] = _build(thing)
	return _made[key]


## A thing that lies flat, with its middle a little above the ground.
static func lying(thing: Cargo) -> Node3D:
	var node := Node3D.new()
	var shown := _show(node, mesh_of(thing))
	if thing.is_fish():
		shown.basis = Basis(Vector3.BACK, PI / 2)
	return node


## A crate with these things in it.
static func filled_crate(things: Array[Cargo]) -> Node3D:
	var node := Node3D.new()
	_show(node, crate())
	for i in things.size():
		var layer := i / 5
		var spot := i % 5
		var shown := lying(things[i])
		shown.rotation.y = PI / 2 + [0.1, -0.12, 0.2 + PI, -0.3, 0.35][spot]
		shown.position = Vector3([0.0, 0.0, 0.02, -0.03, 0.01][spot], [0.065, 0.065, 0.12, 0.165, 0.2][spot] + layer * 0.06, [-0.08, 0.08, 0.0, -0.06, 0.06][spot])
		if not things[i].is_fish():
			# Blocks and coils sit in a corner, half under the fish.
			shown.position = Vector3(0.11 if i % 2 else -0.11, 0.09 + layer * 0.06 + 0.02 * spot, 0.05)
		node.add_child(shown)
	return node


## Things that lie on the deck in no crate.
static func pile(things: Array[Cargo]) -> Node3D:
	var node := Node3D.new()
	# The rest is somewhere below.
	for i in mini(things.size(), 9):
		var shown := lying(things[i])
		var out := Vector2.from_angle(i * 2.4) * (0.05 + 0.03 * minf(i, 4.0))
		shown.position = Vector3(out.x, 0.045 + i * 0.03, out.y)
		shown.rotation.y = i * 1.9 + 0.4
		node.add_child(shown)
	return node


static func _show(on: Node3D, mesh: Mesh) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	on.add_child(shown)
	return shown


static func _build(thing: Cargo) -> Mesh:
	var made := BoatBuilder.new(5)
	made.shade_variation = 0.03
	if thing.kind == "Ice":
		made.box(_at(0, 0, 0), Vector3(0.18, 0.13, 0.15), Color(0.56, 0.7, 0.74), 0.9)
	elif thing.kind == "Rope":
		made.rope_coil(0, -0.05, 0, 0.1)
	else:
		var tint := Color.WHITE.lerp(Cargo.STALE, float(thing.shade()) / Cargo.SHADES) * 0.82
		_add_fish(made, thing.look().back * tint, thing.look().belly * tint, thing.look().model)
	return made.build()


static func _add_fish(made: LowPoly, back: Color, belly: Color, size: Vector2) -> void:
	var long := size.x
	var tall := size.y
	# Along the body, half height, half width.
	var rings := [[-0.5, 0.05, 0.05], [-0.36, 0.33, 0.2], [-0.16, 0.5, 0.28], [0.1, 0.4, 0.21], [0.33, 0.11, 0.06]]
	for i in rings.size() - 1:
		var a := _ring(rings[i], long, tall)
		var b := _ring(rings[i + 1], long, tall)
		for k in 6:
			var n := (k + 1) % 6
			var color: Color = [back, back * 1.25, belly, belly, back * 1.25, back][k]
			var middle := (a[k] + a[n] + b[k] + b[n]) / 4.0
			made.quad(a[k], a[n], b[n], b[k], color, middle * Vector3(1, 1, 0) + Vector3(0, 0, -0.01))
	var fin := back * 0.8
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var root := Vector3(0, 0, long * 0.3)
		for up: float in [-1.0, 1.0]:
			made.triangle(root, Vector3(0, 0, long * 0.42), Vector3(0, up * tall * 0.48, long * 0.5), fin, out)
		made.triangle(Vector3(0, tall * 0.46, -long * 0.14), Vector3(0, tall * 0.72, long * 0.02), Vector3(0, tall * 0.36, long * 0.14), fin, out)
		var cheek := Vector3(s * tall * 0.2, tall * 0.08, -long * 0.37)
		made.box(Transform3D(Basis.IDENTITY, cheek), Vector3(0.012, tall * 0.13, tall * 0.13), Color(0.6, 0.54, 0.38))
		made.box(Transform3D(Basis.IDENTITY, cheek + out * 0.004), Vector3(0.012, tall * 0.08, tall * 0.08), Color(0.05, 0.05, 0.05))
		made.triangle(Vector3(s * tall * 0.25, -tall * 0.06, -long * 0.22), Vector3(s * tall * 0.36, -tall * 0.2, -long * 0.06), Vector3(s * tall * 0.24, -tall * 0.24, -long * 0.16), fin, out)


static func _ring(ring: Array, long: float, tall: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner: Vector2 in [Vector2(0, 1), Vector2(0.8, 0.45), Vector2(1, -0.1), Vector2(0, -1), Vector2(-1, -0.1), Vector2(-0.8, 0.45)]:
		points.append(Vector3(corner.x * ring[2] * tall, corner.y * ring[1] * tall, ring[0] * long))
	return points


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
