class_name BoatModels
## Draws every boat of the fleet. The results are saved to assets/boat by tools/bake_boats.gd,
## so run that after changing anything here. The cargo is not part of them, see DeckCargo.
## What hangs, flaps or turns is saved apart from the hull and moved by BoatRigging.

const B := preload("res://scripts/boat_builder.gd")
const TEAL := Color(0.17, 0.38, 0.41)
const NAVY := Color(0.16, 0.23, 0.31)
const MUSTARD := Color(0.8, 0.58, 0.22)
const MOSS := Color(0.27, 0.36, 0.25)
const KEEL := Color(0.24, 0.13, 0.12)
const CANVAS := Color(0.74, 0.5, 0.33)
const VARNISH := Color(0.56, 0.33, 0.18)


## The boat the game starts with.
static func cutter() -> ArrayMesh:
	var made := _start(1)
	made.hull([[2.5, 0.95, 0.8, 0.85, -0.35], [1.2, 1.15, 0.78, 1.02, -0.5], [-0.3, 1.15, 0.85, 1.0, -0.5],
			[-1.6, 0.85, 1.02, 0.65, -0.45], [-2.5, 0.38, 1.22, 0.2, -0.25], [-2.95, 0.03, 1.35, 0.02, 0.1]],
			0.5, B.CREAM, B.RED, KEEL, -1.65)
	made.deckhouse(_at(0, 0.5, -0.3), Vector3(1.24, 1.42, 1.4), B.CREAM, B.DARK_WOOD, B.RED)
	made.life_ring(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.68, 0.84, 0.05)))
	made.ship_lamp(Vector3(0, 2.1, -0.85), 0.22)
	made.side_lights(0.66, 1.78, -0.86)
	# Mast with its stays, a yard and a pennant.
	made.beam(Vector3(0, 2.05, 0.14), Vector3(0, 3.5, 0.14), 0.05, B.DARK_WOOD, 0.03, 6)
	made.beam(Vector3(-0.5, 2.98, 0.14), Vector3(0.5, 2.98, 0.14), 0.03, B.DARK_WOOD)
	for foot: Vector3 in [Vector3(-0.68, 2.12, 0.5), Vector3(0.68, 2.12, 0.5), Vector3(0, 1.45, -2.9)]:
		made.beam(Vector3(0, 3.36, 0.14), foot, 0.01, B.ROPE, -1.0, 4)
	made.flag(Vector3(0, 3.46, 0.17), B.RED)
	made.column(_at(-0.42, 2.1, 0.12), 0.06, 0.06, 0.45, 6, B.IRON)
	made.column(_at(-0.42, 2.55, 0.12), 0.085, 0.085, 0.07, 6, B.IRON)
	# Working deck.
	made.rope_coil(0.0, 1.0, -1.9, 0.15)
	made.anchor(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0, 1.17, -2.05)), 0.8)
	made.handrail(-1.5, -2.8, 0.32, 5, B.IRON, true)
	made.fenders([1.35, 0.1])
	made.outboard(Vector3(0, 0.62, 2.62), B.IRON * 1.25)
	return made.build()


## A small open boat with benches and oars.
static func skiff() -> ArrayMesh:
	var made := _start(2)
	made.hull([[1.9, 0.72, 0.62, 0.62, -0.22], [0.9, 0.86, 0.6, 0.74, -0.3], [-0.3, 0.84, 0.64, 0.7, -0.3],
			[-1.3, 0.55, 0.78, 0.38, -0.22], [-2.05, 0.03, 0.98, 0.02, 0.05]], 0.34, TEAL, B.CREAM, KEEL)
	for z: float in [1.35, 0.35, -0.7]:
		var wide := made.rail_at(z)
		made.box(_at(0, 0.53, z), Vector3(wide.x * 2.0 - 0.14, 0.05, 0.3), B.PALE_WOOD)
		made.box(_at(0, 0.43, z), Vector3(0.08, 0.18, 0.2), B.WOOD)
	# Ribs inside the hull.
	for z: float in [0.85, -0.2]:
		var wide := made.rail_at(z)
		for s: float in [-1.0, 1.0]:
			made.beam(Vector3(s * (wide.x - 0.13), 0.35, z), Vector3(s * (wide.x - 0.1), wide.y, z), 0.035, B.WOOD, -1.0, 4)
	# Oarlocks. The oars themselves move, see skiff_oar().
	for s: float in [-1.0, 1.0]:
		made.beam(Vector3(s * 0.8, 0.58, -0.35), Vector3(s * 0.86, 0.68, -0.35), 0.03, B.IRON, -1.0, 4)
		for z: float in [-0.05, 0.05]:
			made.beam(Vector3(s * 0.86, 0.67, z - 0.35), Vector3(s * 0.86, 0.78, z * 1.3 - 0.35), 0.014, B.IRON, -1.0, 4)
	# A lantern on a crooked pole at the bow.
	made.beam(Vector3(0, 0.6, -1.5), Vector3(0, 1.55, -1.62), 0.035, B.DARK_WOOD, 0.028)
	made.beam(Vector3(0, 1.52, -1.61), Vector3(0, 1.62, -1.95), 0.025, B.DARK_WOOD)
	made.hanging_lamp(Vector3(0, 1.6, -1.93), 0.09, 0.15)
	made.box(_at(0.36, 0.44, 0.85), Vector3(0.42, 0.2, 0.24), MOSS)
	made.box(_at(0.36, 0.56, 0.85), Vector3(0.44, 0.05, 0.26), MOSS * 1.25)
	made.beam(Vector3(0.28, 0.62, 0.85), Vector3(0.44, 0.62, 0.85), 0.018, B.BRASS, -1.0, 4)
	made.bucket(Vector3(-0.42, 0.34, 0.88), B.RED)
	return made.build()


## An oar that points to starboard, with its oarlock at the origin.
static func skiff_oar() -> ArrayMesh:
	var made := _start(7)
	made.beam(Vector3(-0.56, 0, 0), Vector3(-0.36, 0, 0), 0.022, B.DARK_WOOD, -1.0, 6)
	made.beam(Vector3(-0.36, 0, 0), Vector3(1.62, 0, 0), 0.03, B.PALE_WOOD, 0.024, 6)
	made.beam(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.038, B.ROPE, -1.0, 6)
	made.box(_at(1.85, 0, 0), Vector3(0.52, 0.17, 0.03), B.RED)
	made.box(_at(2.07, 0, 0), Vector3(0.1, 0.174, 0.034), B.CREAM)
	return made.build()


## The engine for the skiff's stern: a future upgrade that replaces rowing.
static func skiff_engine() -> ArrayMesh:
	var made := _start(8)
	made.outboard(Vector3(0, 0.45, 2.02), B.RED)
	return made.build()


## Cabin at the front, and a long open deck for the pots.
static func crabber() -> ArrayMesh:
	var made := _start(3)
	made.hull([[3.0, 1.1, 0.72, 1.0, -0.4], [1.6, 1.28, 0.72, 1.14, -0.5], [0.0, 1.28, 0.82, 1.1, -0.55],
			[-1.5, 1.05, 1.08, 0.78, -0.5], [-2.6, 0.5, 1.36, 0.26, -0.3], [-3.2, 0.03, 1.55, 0.02, 0.1]],
			0.46, MUSTARD, MOSS, KEEL, -1.6)
	made.deckhouse(_at(0, 0.46, -0.95), Vector3(1.5, 1.6, 1.5), B.CREAM, MOSS, MOSS, 3, 2)
	# A canopy behind the cabin keeps the helmsman dry.
	made.box(_at(0, 2.1, 0.45), Vector3(1.6, 0.06, 1.1), MOSS)
	for s: float in [-1.0, 1.0]:
		made.beam(Vector3(s * 0.72, 0.46, 0.92), Vector3(s * 0.72, 2.1, 0.92), 0.035, B.DARK_WOOD)
	made.ship_lamp(Vector3(0, 2.23, -1.4), 0.22)
	made.side_lights(0.8, 1.86, -1.6)
	var aerial := B._part()
	aerial.beam(Vector3.ZERO, Vector3(0.12, 1.4, 0.2), 0.018, B.CREAM, 0.008, 4)
	aerial.beam(Vector3.ZERO, Vector3(0.012, 0.14, 0.02), 0.03, B.IRON, -1.0, 5)
	made.add_moving("rod", Vector3(0.5, 2.2, -0.7), aerial)
	made.beam(Vector3(0, 2.2, -0.6), Vector3(0, 2.7, -0.6), 0.035, B.IRON)
	made.box(_at(0, 2.74, -0.6), Vector3(0.66, 0.1, 0.12), B.CREAM)
	# Stacks of pots along the stern, out of the way of the bins. Their buoys hang on a rack beside them.
	for i in 2:
		for level in 3 - i:
			made.crab_pot(Transform3D(Basis(Vector3.UP, 0.05 * (level - i)), Vector3(-0.68 + i * 0.68, 0.46 + level * 0.345, 2.62)))
	made.buoy_rack(0.78, 1.72, 0.78, [B.FLOAT, B.RED, MUSTARD, B.FLOAT])
	# The hauler: a crooked arm with a wheel over the side.
	made.column(_at(1.02, 0.46, 1.3), 0.09, 0.07, 0.95, 6, B.IRON)
	made.beam(Vector3(1.02, 1.36, 1.3), Vector3(1.48, 1.78, 1.3), 0.05, B.IRON)
	made.ring(Transform3D(Basis(Vector3.UP, 0.0), Vector3(1.5, 1.62, 1.3)), 0.12, 0.035, [B.BRASS])
	made.hanging_block(Vector3(1.62, 1.6, 1.3), 0.42)
	made.handrail(-1.5, -3.05, 0.36, 6, B.CREAM, true)
	made.rope_coil(0.0, 1.17, -2.2, 0.16)
	made.fenders([2.2, 0.4])
	made.life_ring(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.8, 0.92, -0.55)))
	return made.build()


## A varnished sailing boat with tanned sails.
static func smack() -> ArrayMesh:
	var made := _start(4)
	made.hull([[3.0, 0.7, 0.95, 0.5, -0.2], [1.8, 1.05, 0.8, 0.88, -0.5], [0.2, 1.18, 0.78, 1.02, -0.62],
			[-1.5, 0.95, 0.95, 0.7, -0.55], [-2.7, 0.42, 1.18, 0.2, -0.3], [-3.3, 0.03, 1.36, 0.02, 0.1]],
			0.46, VARNISH, B.CREAM, KEEL, -1.5)
	# Low cabin with portholes, and a hatch.
	for i in 3:
		made.box(_at(0, 0.53 + i * 0.16, -0.55), Vector3(1.2, 0.16, 1.7), VARNISH * (0.92 if i % 2 else 1.08))
	made.box(_at(0, 0.96, -0.55), Vector3(1.36, 0.07, 1.86), B.CREAM)
	made.box(_at(0, 1.03, -0.05), Vector3(0.62, 0.09, 0.6), VARNISH * 0.8)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.05, -0.55, -0.05]:
			made.porthole(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.6, 0.72, z)), 0.1)
	made.box(_at(0, 0.7, 0.31), Vector3(0.5, 0.48, 0.05), B.DARK_WOOD)
	made.box(_at(0.15, 0.72, 0.35), Vector3(0.05, 0.05, 0.05), B.BRASS)
	# Mast, boom, gaff and bowsprit.
	var mast := Vector3(0, 0, -1.55)
	made.beam(mast + Vector3(0, 0.6, 0), mast + Vector3(0, 6.1, 0.12), 0.085, B.PALE_WOOD, 0.045, 7)
	made.beam(Vector3(0, 1.22, -2.9), Vector3(0, 1.6, -4.3), 0.06, B.PALE_WOOD, 0.035, 6)
	_smack_sails(made, mast)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.75, -1.2]:
			var foot := made.rail_at(z)
			made.beam(mast + Vector3(0, 4.7, 0.08), Vector3(s * foot.x, foot.y, z), 0.012, B.DARK_WOOD, -1.0, 4)
		for step in 5:
			var t := 0.12 + step * 0.13
			var front := made.rail_at(-1.75)
			var back := made.rail_at(-1.2)
			var top := mast + Vector3(0, 4.7, 0.08)
			made.beam(Vector3(s * front.x, front.y, -1.75).lerp(top, t), Vector3(s * back.x, back.y, -1.2).lerp(top, t), 0.01, B.ROPE, -1.0, 4)
	made.beam(mast + Vector3(0, 5.6, 0.1), Vector3(0, 1.58, -4.22), 0.01, B.DARK_WOOD, -1.0, 4)
	made.flag(mast + Vector3(0, 6.02, 0.14), B.RED)
	# Tiller and rudder, a bench around the stern.
	var rudder := B._part()
	rudder.box(_at(0, -0.62, 0.17), Vector3(0.07, 1.3, 0.3), VARNISH * 0.75)
	rudder.box(_at(0, 0.0, 0.05), Vector3(0.1, 0.12, 0.2), B.DARK_WOOD)
	rudder.beam(Vector3(0, 0.01, 0.05), Vector3(0.12, -0.01, -1.05), 0.035, B.PALE_WOOD, 0.025)
	made.add_moving("rudder", Vector3(0, 1.07, 3.05), rudder)
	made.box(_at(0, 0.66, 2.62), Vector3(1.3, 0.05, 0.4), B.PALE_WOOD)
	made.ship_lamp(Vector3(-0.38, 0.99, 0.12), 0.18)
	made.anchor(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0.0, 1.13, -2.1)), 0.9)
	return made.build()


## Tanned sails on spars of their own. Drawn straight astern, as SailPlan turns them around the mast.
static func _smack_sails(made: BoatBuilder, mast: Vector3) -> void:
	var pivot := mast + Vector3(0, 0, 0.16)
	var tack := pivot + Vector3(0, 1.68, 0.02)
	var clew := pivot + Vector3(0, 1.78, 3.5)
	var throat := pivot + Vector3(0, 4.25, 0.04)
	var peak := pivot + Vector3(0, 5.5, 2.5)
	var boom := B._part()
	boom.beam(Vector3(0, 1.62, 0), Vector3(0, 1.72, 3.75), 0.05, B.PALE_WOOD, 0.04, 6)
	# Iron at both ends, and the sail laced on.
	boom.beam(Vector3(0, 1.617, -0.03), Vector3(0, 1.623, 0.14), 0.062, B.IRON, -1.0, 6)
	boom.beam(Vector3(0, 1.712, 3.5), Vector3(0, 1.714, 3.56), 0.05, B.IRON, -1.0, 6)
	var gaff := B._part()
	var up := (peak - throat).normalized()
	var off := Vector3(0, up.z, -up.y) * 0.055
	gaff.beam(throat - pivot - up * 0.12 + off, peak - pivot + up * 0.16 + off, 0.042, B.PALE_WOOD, 0.03, 6)
	for i in 9:
		var t := (i + 0.5) / 9.0
		var on_boom := Vector3(0, lerpf(1.625, 1.715, t), lerpf(0.1, 3.5, t))
		boom.beam(on_boom - Vector3(0, 0, 0.014), on_boom + Vector3(0, 0, 0.014), 0.062, B.ROPE * 0.8, -1.0, 6)
		if i < 7:
			var on_gaff := throat - pivot + off + (peak - throat) * (i + 0.5) / 7.0
			gaff.beam(on_gaff - up * 0.014, on_gaff + up * 0.014, 0.05, B.ROPE * 0.8, -1.0, 6)
	# Hoops hold the sail to the mast.
	for i in 6:
		var y := lerpf(1.8, 4.1, i / 5.0)
		made.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), mast + Vector3(0, y, y / 5.5 * 0.12)), 0.095, 0.013, [B.DARK_WOOD], 8)
	var columns := 7
	var rows := 8
	made.moving.append({
		kind = "sails", pivot = pivot, columns = columns, boom = boom.build(), gaff = gaff.build(),
		main = B.sail_points(tack, throat, peak, clew, columns, rows),
		main_colors = B.sail_colors(CANVAS, columns, rows),
		jib = B.sail_points(Vector3(0, 1.72, -4.1), mast + Vector3(0, 5.15, 0.0), mast + Vector3(0.02, 5.13, 0.05), Vector3(0.36, 1.55, -1.85), columns, rows),
		jib_colors = B.sail_colors(CANVAS * 1.08, columns, rows),
		boom_end = pivot + Vector3(0, 1.68, 3.53), main_cleat = Vector3(0.1, 0.98, 2.85),
		jib_cleat = Vector3(0.93, made.rail_at(-0.75).y + 0.06, -0.75), jib_sheet = 1.42,
	})


## A stout harbour tug with a tall funnel.
static func tug() -> ArrayMesh:
	var made := _start(5)
	made.hull([[2.7, 0.8, 0.98, 0.6, -0.4], [2.1, 1.22, 0.86, 1.05, -0.55], [0.4, 1.42, 0.86, 1.28, -0.65],
			[-1.3, 1.25, 1.12, 1.02, -0.6], [-2.4, 0.72, 1.42, 0.5, -0.4], [-2.95, 0.05, 1.6, 0.04, 0.0]],
			0.5, NAVY, B.RED, KEEL, -1.45)
	# Engine house with the bridge on top of it.
	made.box(_at(0, 0.85, 0.1), Vector3(1.55, 0.7, 2.2), B.CREAM)
	made.box(_at(0, 1.23, 0.1), Vector3(1.7, 0.07, 2.35), B.DARK_WOOD)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.1, 0.7]:
			made.porthole(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.78, 0.9, z)), 0.12)
	made.deckhouse(_at(0, 1.26, -0.55), Vector3(1.4, 1.25, 1.15), VARNISH, B.CREAM, B.CREAM, 3, 1)
	made.ship_lamp(Vector3(0, 2.66, -0.92), 0.22)
	made.side_lights(0.75, 2.28, -0.92)
	# Funnel, bands and whistle.
	made.column(_at(0, 1.26, 0.87), 0.36, 0.31, 0.75, 9, B.RED)
	made.column(_at(0, 2.01, 0.87), 0.315, 0.3, 0.28, 9, B.CREAM)
	made.column(_at(0, 2.29, 0.87), 0.3, 0.28, 0.42, 9, B.RED)
	made.column(_at(0, 2.71, 0.87), 0.34, 0.34, 0.14, 9, B.IRON)
	made.beam(Vector3(0, 1.3, 0.49), Vector3(0, 2.62, 0.53), 0.035, B.BRASS)
	made.column(_at(0, 2.6, 0.53), 0.05, 0.06, 0.16, 6, B.BRASS)
	for s: float in [-1.0, 1.0]:
		made.beam(Vector3(s * 0.62, 1.26, 1.05), Vector3(s * 0.62, 1.55, 1.05), 0.08, B.CREAM, 0.07, 6)
		made.beam(Vector3(s * 0.62, 1.55, 1.07), Vector3(s * 0.62, 1.66, 0.89), 0.08, B.CREAM, 0.12, 6)
	made.beam(Vector3(0, 2.6, -0.3), Vector3(0, 3.7, -0.22), 0.04, B.DARK_WOOD, 0.025)
	made.flag(Vector3(0, 3.66, -0.2), MUSTARD)
	# A towing hook on the back of the engine house, which keeps the deck free. The bollard is at the bow.
	made.box(_at(0, 1.06, 1.22), Vector3(0.3, 0.18, 0.05), B.IRON)
	made.beam(Vector3(0, 1.08, 1.22), Vector3(0, 1.05, 1.4), 0.035, B.IRON * 1.2, -1.0, 6)
	made.beam(Vector3(0, 1.05, 1.39), Vector3(0, 1.14, 1.45), 0.035, B.IRON * 1.2, 0.02, 6)
	made.column(_at(0, 1.08, -1.68), 0.09, 0.09, 0.36, 7, B.IRON)
	made.beam(Vector3(-0.22, 1.34, -1.68), Vector3(0.22, 1.34, -1.68), 0.045, B.IRON)
	# A rope bow fender.
	for i in 4:
		made.boulder(_at(0, 1.42 - i * 0.24, -3.02 + i * 0.05), Vector3(0.24 - i * 0.025, 0.17, 0.17), B.ROPE * (0.9 if i % 2 else 0.78), 0.1)
	made.fenders([2.25, 1.2, 0.45, -0.35, -1.1], 0.25)
	made.handrail(-1.5, -2.7, 0.34, 5, B.CREAM)
	made.life_ring(Transform3D(Basis.IDENTITY, Vector3(0.5, 1.65, 0.07)))
	made.rope_coil(0.0, 1.22, -2.12, 0.18)
	return made.build()


## The big one: bridge at the front, gantry and net drum at the stern.
static func trawler() -> ArrayMesh:
	var made := _start(6)
	made.hull([[3.9, 1.22, 0.95, 1.08, -0.5], [2.4, 1.44, 0.92, 1.3, -0.65], [0.4, 1.46, 0.98, 1.3, -0.7],
			[-1.6, 1.3, 1.25, 1.02, -0.65], [-3.1, 0.72, 1.68, 0.4, -0.45], [-4.0, 0.03, 1.98, 0.02, 0.1]],
			0.55, TEAL, B.CREAM, KEEL, -1.7)
	made.deckhouse(_at(0, 0.55, -0.75), Vector3(1.9, 1.45, 1.9), B.CREAM, TEAL * 0.8, TEAL, 2, 2)
	made.deckhouse(_at(0, 2.18, -0.95), Vector3(1.5, 1.05, 1.2), B.CREAM, TEAL * 0.8, B.RED, 3, 1)
	# Ladder to the bridge.
	for s: float in [-1.0, 1.0]:
		made.beam(Vector3(-0.68 + s * 0.14, 0.55, 0.42), Vector3(-0.68 + s * 0.14, 2.5, 0.32), 0.022, B.IRON, -1.0, 4)
	for i in 7:
		made.beam(Vector3(-0.82, 0.8 + i * 0.25, 0.41 - i * 0.013), Vector3(-0.54, 0.8 + i * 0.25, 0.41 - i * 0.013), 0.018, B.IRON, -1.0, 4)
	made.ship_lamp(Vector3(0, 3.38, -1.4), 0.24)
	made.side_lights(0.8, 3.0, -1.4)
	# Mast with radar and stays.
	made.beam(Vector3(0, 3.3, -0.6), Vector3(0, 4.9, -0.5), 0.06, B.CREAM, 0.035, 6)
	made.box(_at(0, 4.1, -0.72), Vector3(0.12, 0.1, 0.3), B.IRON)
	var radar := B._part()
	radar.box(Transform3D.IDENTITY, Vector3(0.95, 0.12, 0.1), B.CREAM)
	radar.box(_at(0, 0, -0.055), Vector3(0.87, 0.07, 0.02), B.IRON)
	radar.column(_at(0, -0.09, 0), 0.05, 0.05, 0.04, 6, B.IRON)
	made.add_moving("spin", Vector3(0, 4.24, -0.8), radar)
	made.beam(Vector3(-0.42, 4.5, -0.52), Vector3(0.42, 4.5, -0.52), 0.025, B.CREAM)
	made.beam(Vector3(0, 4.8, -0.5), Vector3(0, 2.05, -3.95), 0.012, B.ROPE, -1.0, 4)
	made.flag(Vector3(0, 4.86, -0.48), B.RED)
	made.column(_at(0.66, 2.1, 0.02), 0.09, 0.08, 1.0, 6, B.IRON)
	made.column(_at(0.66, 3.1, 0.02), 0.12, 0.12, 0.12, 6, B.IRON)
	# Gantry over the stern with two hanging blocks.
	for s: float in [-1.0, 1.0]:
		made.beam(Vector3(s * 1.16, 0.95, 3.55), Vector3(s * 0.86, 3.1, 3.3), 0.08, B.RED, 0.065, 6)
		made.beam(Vector3(s * 1.2, 0.95, 2.6), Vector3(s * 0.9, 2.6, 3.32), 0.05, B.RED, -1.0, 5)
		made.hanging_block(Vector3(s * 0.45, 3.03, 3.3), 0.36)
		made.beam(Vector3(s * 0.86, 3.08, 3.3), Vector3(s * 0.4, 4.45, -0.5), 0.012, B.ROPE, -1.0, 4)
	made.beam(Vector3(-0.92, 3.1, 3.3), Vector3(0.92, 3.1, 3.3), 0.075, B.RED, -1.0, 6)
	made.ship_lamp(Vector3(0, 3.18, 3.3), 0.17)
	# Net drum, turning on two stands.
	for s: float in [-1.0, 1.0]:
		made.box(_at(s * 0.78, 0.8, 2.75), Vector3(0.1, 0.55, 0.4), B.IRON)
		made.column(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.68 + 0.03, 1.08, 2.75)), 0.42, 0.42, 0.06, 10, B.RED)
	made.column(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.66, 1.08, 2.75)), 0.3, 0.3, 1.32, 9, B.NET)
	for i in 5:
		made.boulder(_at(-0.5 + i * 0.25, 1.36, 2.75 + 0.07 * (i % 2)), Vector3.ONE * 0.075, B.FLOAT, 0.05)
	# Hold with its hatch, and the winch.
	made.box(_at(0, 0.68, 1.45), Vector3(1.05, 0.26, 0.95), B.WOOD)
	for i in 4:
		made.box(_at(-0.39 + i * 0.26, 0.83, 1.45), Vector3(0.23, 0.05, 1.0), B.PALE_WOOD * (0.92 if i % 2 else 1.04))
	made.box(_at(0, 1.5, -2.35), Vector3(0.55, 0.22, 0.34), B.IRON)
	made.column(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.42, 1.66, -2.35)), 0.13, 0.13, 0.84, 7, B.IRON * 1.3)
	for s: float in [-1.0, 1.0]:
		made.anchor(Transform3D(Basis(Vector3.UP, s * 1.94), Vector3(s * 0.7, 0.92, -3.0)), 1.1)
	made.handrail(-1.7, -3.85, 0.42, 7, B.CREAM, true)
	made.fenders([2.9, 1.7, 0.4], 0.27)
	made.life_ring(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.0, 1.0, -0.15)))
	return made.build()


static func _start(random_seed: int) -> BoatBuilder:
	var made := BoatBuilder.new(random_seed)
	made.shade_variation = 0.025
	return made


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
