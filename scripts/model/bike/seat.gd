extends RefCounted

# The rider's seat, pillion and tail. Seat heights are published figures where one was found (docs/frame_references.md);
# every profile and width is ESTIMATE from photographs. 1 unit = 100 mm.

const Materials := preload("res://scripts/model/bike/parts/materials.gd")
const RearSuspension := preload("res://scripts/model/bike/rear_suspension.gd")

# preset: [style, seat height mm]. "?" rows have no published figure behind them.
const BIKES := {
	"kawasaki_zx25r": ["sport", 785], "kawasaki_zx25r_se": ["sport", 785], "honda_cbr1000rrr_sp": ["sport", 831],
	"yamaha_yzf_r6": ["sport", 850], "yamaha_yzf_r1m": ["sport", 860], # ?
	"kawasaki_h2r": ["sport", 830], "ducati_panigale_v4": ["sport", 830], "honda_v3r900": ["sport", 830], # ?
	"honda_cbr250rr": ["sport", 790], "honda_cbr250rr_2020": ["sport", 790], "honda_cbr250rr_sp_qs": ["sport", 790],
	"honda_cbr250rr_mc14": ["sport", 735], "honda_cbr150r": ["sport", 787], "honda_cbr150r_k45r": ["sport", 787], # ? (CBR150R)
	"kawasaki_ninja_300": ["sport", 785], "kawasaki_ninja_150rr": ["classic", 780], # ?
	"yamaha_mt07": ["naked", 805], "yamaha_rd350": ["classic", 800], "harley_sportster_883": ["cruiser", 710], # the dip, off a side photo scaled by the wheelbase; Harley gives 759 unladen
	"honda_trx520": ["utility", 880], # ?
}

# Rows are [along, top, bottom, half width]: `along` from the tank (0) to the tail tip (1), heights from the rider's seat.
# "tip": where the tail ends, forward of the rear axle.
const STYLES := {
	"sport": {"tip": -0.3,
		"rider": [[0.0, 0.2, -0.15, 0.45], [0.12, 0.0, -0.25, 0.7], [0.34, 0.0, -0.25, 0.8], [0.46, 0.22, -0.1, 0.7]],
		"pillion": [[0.56, 0.68, 0.42, 0.45], [0.66, 0.75, 0.48, 0.55], [0.82, 0.86, 0.62, 0.4]],
		"cowl": [[0.18, -0.2, -0.6, 0.72], [0.46, 0.14, -0.5, 0.82], [0.56, 0.52, -0.22, 0.75], [0.8, 0.7, 0.22, 0.55], [1.0, 1.0, 0.82, 0.14]]},
	"naked": {"tip": 0.7,
		"rider": [[0.0, 0.15, -0.2, 0.55], [0.15, 0.0, -0.3, 0.85], [0.45, 0.02, -0.3, 0.9], [0.58, 0.2, -0.15, 0.7]],
		"pillion": [[0.64, 0.5, 0.25, 0.55], [0.86, 0.6, 0.36, 0.45]],
		"cowl": [[0.4, -0.2, -0.55, 0.75], [0.62, 0.28, -0.25, 0.65], [0.86, 0.42, 0.08, 0.48], [1.0, 0.52, 0.36, 0.2]]},
	"classic": {"tip": -0.2,
		"rider": [[0.0, 0.12, -0.2, 0.55], [0.14, 0.0, -0.3, 0.8], [0.45, 0.03, -0.27, 0.85], [0.84, 0.14, -0.16, 0.7]],
		"cowl": [[0.74, -0.12, -0.45, 0.68], [0.86, 0.22, -0.2, 0.72], [1.0, 0.32, 0.1, 0.35]]},
	"cruiser": {"tip": 1.2, "fender": true,
		"rider": [[0.0, 0.25, -0.05, 0.4], [0.25, 0.0, -0.3, 0.8], [0.7, -0.02, -0.3, 1.15], [1.0, 0.55, 0.15, 0.8]]},
	"utility": {"tip": 0.4,
		"rider": [[0.0, 0.3, -0.1, 0.7], [0.2, 0.0, -0.35, 1.35], [0.75, 0.0, -0.35, 1.45], [1.0, 0.1, -0.2, 1.2]]},
}


# The tank's shell in its parent's space, and its paint.
static func tank_box(tank: Node3D) -> AABB:
	var shell := tank.get_node("TankShell") as MeshInstance3D
	return tank.transform * (shell.transform * shell.get_aabb())


static func tank_paint(tank: Node3D) -> Material:
	var shell := tank.get_node("TankShell") as MeshInstance3D
	return shell.material_override if shell.material_override != null else shell.get_active_material(0)


# The STYLES name in an EngineSpec.seat_style value ("sport_tail" is "sport"): the panel's values have to be unique.
static func chosen_style(value: String) -> String:
	return value.get_slice("_", 0)


# Where the seat goes: {"style", "front" z, "tip" z, "y" the rider's seat top}.
static func plan(id: String, chosen: String, tank: AABB, airbox: AABB, rear: Vector3, tyre_radius: float) -> Dictionary:
	var row: Array = BIKES.get(id, ["sport", 800])
	var style: Dictionary = STYLES[chosen_style(chosen) if STYLES.has(chosen_style(chosen)) else row[0]]
	var front := tank.position.z + 0.3
	if airbox.has_volume():
		front = minf(front, airbox.position.z + 0.1)
	# the published height, held under the tank's crown (this model's tank can sit lower than the real one) and above the tyre
	var y := minf(Ground.Y + float(row[1]) * 0.01, tank.end.y - 0.3)
	y = maxf(maxf(y, tank.position.y + 0.2), rear.y + tyre_radius + 0.55)
	return {"style": style, "front": front, "tip": minf(rear.z + float(style.tip), front - 2.4), "y": y}


# A point under the seat, `along` it from the tank to the tip.
static func under(seat: Dictionary, along: float, drop: float, half: float) -> Vector3:
	return Vector3(half, seat.y + drop, lerpf(seat.front, seat.tip, along))


# The underside of the seat and tail at `along`, from the rider's seat height: where the subframe rails meet it.
static func bottom(seat: Dictionary, along: float) -> float:
	var low := INF
	for key: String in ["rider", "pillion", "cowl"]:
		var rows: Array = seat.style.get(key, [])
		for i in rows.size() - 1:
			if along >= rows[i][0] and along <= rows[i + 1][0]:
				low = minf(low, lerpf(rows[i][2], rows[i + 1][2], inverse_lerp(rows[i][0], rows[i + 1][0], along)))
	return low if low < INF else 0.0


# The authored body's underside at x and z (body space, origin at the tank outlet): Vector2(x, y). x moves in to the body's
# edge where the body is narrower than x; y is INF where the body has no vertices. shortcut: vertices within 10 mm of x and
# 15 mm of z, not a ray cast; upgrade to a ray cast if a rail end floats.
static func body_mount(body_scene: PackedScene, x: float, z: float) -> Vector2:
	var inst := body_scene.instantiate() as Node3D
	var band := PackedVector3Array()
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := mi.transform
		var n := mi.get_parent() as Node3D
		while n != null and n != inst:
			t = n.transform * t
			n = n.get_parent() as Node3D
		for v in mi.mesh.get_faces():
			var p: Vector3 = t * v
			if absf(p.z - z) < 0.15:
				band.append(p)
	inst.free()
	var half := 0.0
	for p in band:
		half = maxf(half, absf(p.x))
	var at := minf(x, half - 0.05)
	var low := INF
	for p in band:
		if absf(p.x - at) < 0.1:
			low = minf(low, p.y)
	return Vector2(at, low) if low < INF else Vector2(INF, INF)


static func build(chassis: Node3D, seat: Dictionary, rear: Vector3, tyre_radius: float, cover: Material, paint: Material) -> void:
	var style: Dictionary = seat.style
	_loft(chassis, "Seat", seat, style.rider, cover)
	if style.has("pillion"):
		_loft(chassis, "PillionSeat", seat, style.pillion, cover)
	if style.has("cowl"):
		_loft(chassis, "TailCowl", seat, style.cowl, paint)
	if style.has("fender"):
		var rings := []
		for i in 13:
			var angle := lerpf(deg_to_rad(40.0), deg_to_rad(150.0), i / 12.0) # from ahead of the axle's top to behind it
			var out := Vector3(0.0, sin(angle), cos(angle))
			rings.append(_section(rear + out * (tyre_radius + 0.62), rear + out * (tyre_radius + 0.5), 0.95))
		_join(chassis, "RearFender", rings, paint)
		for side in [-1.0, 1.0]: # its stays, up to the subframe's ends
			BikeChassis.add_member(chassis, "FenderStay%d" % int(side), rear + Vector3(side * 0.6, tyre_radius + 0.56, 0.0),
				under(seat, 0.7, bottom(seat, 0.7), side * 0.42), 0.07, cover)


static func _loft(chassis: Node3D, part: String, seat: Dictionary, rows: Array, material: Material) -> void:
	var rings := []
	for i in rows.size() - 1:
		for k in 5 if i == rows.size() - 2 else 4:
			var row := []
			for j in 4:
				row.append(cubic_interpolate(float(rows[i][j]), rows[i + 1][j], rows[maxi(i - 1, 0)][j], rows[mini(i + 2, rows.size() - 1)][j], k / 4.0))
			var z := lerpf(seat.front, seat.tip, row[0])
			rings.append(_section(Vector3(0, seat.y + row[1], z), Vector3(0, seat.y + row[2], z), row[3]))
	_join(chassis, part, rings, material)


# A cross section with rounded shoulders between a top and a bottom point.
static func _section(top: Vector3, bottom: Vector3, half: float) -> Array:
	var down := bottom - top
	var x := Vector3(half, 0, 0)
	return [top + x * 0.55, top + x * 0.88 + down * 0.12, top + x + down * 0.4, bottom + x * 0.8, bottom - x * 0.8,
		top - x + down * 0.4, top - x * 0.88 + down * 0.12, top - x * 0.55]


static func _join(chassis: Node3D, part: String, rings: Array, material: Material) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var count: int = rings[0].size()
	for i in rings.size() - 1:
		for k in count:
			BikeSwingarm._add_quad(verts, normals, indices, rings[i][k], rings[i][(k + 1) % count], rings[i + 1][(k + 1) % count], rings[i + 1][k])
	for ring: Array in [rings[0], rings[-1]]:
		for k in 3:
			BikeSwingarm._add_quad(verts, normals, indices, ring[k], ring[k + 1], ring[6 - k], ring[7 - k])
	RearSuspension._mesh(chassis, part, verts, normals, indices, material)
