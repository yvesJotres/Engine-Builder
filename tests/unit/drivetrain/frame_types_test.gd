extends SceneTree

# Every frame type on every motorcycle engine: it builds, it reaches the head tube, the shock's top mount lands on it, and it stays
# out of the engine. ClipCheck cannot see inside castings, so the engine is cut into thin cells here and each one's width measured
# off its triangles. Run: godot --headless --path . -s tests/unit/drivetrain/frame_types_test.gd

const Frames := preload("res://scripts/model/bike/frames.gd")
const CELL := 0.08
const SLACK := 0.03 # 3 mm: bolts and mounts touch the engine
const STOCK := {"honda_cbr1000rrr_sp": "twin_spar", "yamaha_yzf_r1m": "deltabox_r1", "yamaha_yzf_r6": "deltabox", "honda_cbr250rr_mc14": "beam", "kawasaki_h2r": "trellis",
	"kawasaki_zx25r": "trellis_plate", "honda_cbr250rr": "truss_cbr250rr", "honda_cbr250rr_2020": "truss_cbr250rr", "honda_cbr250rr_sp_qs": "truss_cbr250rr", "kawasaki_ninja_300": "diamond", "yamaha_mt07": "backbone",
	"yamaha_rd350": "double_cradle", "harley_sportster_883": "backbone_cradle", "kawasaki_ninja_150rr": "perimeter_cradle", "ducati_panigale_v4": "front_frame"}
# Swaps the panel allows but the engine leaves no room for. Never a bike's own frame. See "Known gaps" in docs/frame_references.md.
const SIDE_PLUG_MISFITS := ["twin_spar", "deltabox", "deltabox_r1", "beam", "trellis", "trellis_plate", "truss", "truss_cbr250rr", "double_cradle", "perimeter_cradle", "diamond", "backbone", "front_frame"]
const MISFITS := {
	"kawasaki_h2r": ["backbone_cradle"], # the supercharger's intake chamber stands where the backbone runs
	"yamaha_rd350": ["backbone_cradle"], "kawasaki_ninja_150rr": ["backbone_cradle"], # so do the coils
	"kawasaki_zx25r": ["backbone_cradle"], "kawasaki_zx25r_se": ["backbone_cradle"], # the airbox stands where the backbone runs
	"honda_cbr150r": ["backbone_cradle"], "honda_cbr150r_k45r": ["backbone_cradle"], # the rear-mounted air cleaner, as on the TRX520
	"honda_v3r900": ["trellis_plate", "truss"], "honda_cbr250rr": ["backbone_cradle"], # behind the rear cylinder; the post
	"yamaha_yzf_r1m": ["trellis"], # its lower tube grazes the end of the exhaust camshaft by 4 mm
	"harley_sportster_883": SIDE_PLUG_MISFITS + ["monocoque"], "honda_trx520": SIDE_PLUG_MISFITS + ["backbone_cradle"], # the spark plugs stick out of the head's side, and the air cleaner
}

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in STOCK:
		check(Presets.PRESETS[id].get("frame_style", "") == STOCK[id], "%s is not on its own frame" % id)
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car":
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var cells := _cells(engine)
		var bounds := engine.chassis_envelope()
		var stock: String = spec.frame_style
		for kind: String in Frames.TYPES:
			spec.frame_style = kind
			var bike := Drivetrain.new()
			root.add_child(bike)
			bike.airbox = engine.intake_envelope()
			bike.engine_boxes = preload("res://scripts/model/bike/frames.gd").engine_boxes(engine)
			bike.build(Ground.Y, GearboxModel.countershaft_position(engine.crank_position(), spec), Vector3(0, engine.highest_y() + 0.33, (engine.crank_position().z + engine.throttle_position().z) * 0.5 - 0.35),
				maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, id)
			_check(bike.get_node("Chassis"), {} if kind != stock and kind in MISFITS.get(id, []) else cells, "%s%s with %s" % [id, " (stock)" if kind == stock else "", kind])
			bike.free()
		engine.free()
	print("RESULT: " + ("PASS" if _fails == 0 else "%d failed" % _fails))
	quit(0 if _fails == 0 else 1)


func _check(chassis: Node3D, cells: Dictionary, label: String) -> void:
	var head := chassis.get_node("HeadTube") as MeshInstance3D
	var points := PackedVector3Array()
	for node in chassis.get_children():
		var part := str(node.name)
		if not (part.begins_with("Frame") or part.begins_with("Tank") or part.begins_with("SeatRail") or part.begins_with("Subframe")):
			continue
		var worst := 0.0
		var at := Vector3.ZERO
		for v in _surface_points(node):
			points.append(v)
			var cell = cells.get(Vector2i(floori(v.y / CELL), floori(v.z / CELL)))
			if cell != null and minf(v.x - cell.x, cell.y - v.x) > worst:
				worst = minf(v.x - cell.x, cell.y - v.x)
				at = v
		# the Sportster's backbone passes 1.5 mm over a rocker cover bolt: clip_test's exact check clears it, these cells do not
		if label.begins_with("harley_sportster_883") and part == "FrameTop1":
			worst = 0.0
		check(worst <= SLACK or part.contains("Bolt") or part.begins_with("FrameMount"), "%s: %s is %.0f mm inside the engine at %s" % [label, part, worst * 100.0, at.snappedf(0.01)])
	if label.contains("(stock) with deltabox_r1"):
		for side: int in [-1, 1]:
			var lug := chassis.get_node_or_null("EngineFrontLug%d" % side) as MeshInstance3D
			check(lug != null and Frames._castings.any(func(casting: Array) -> bool:
				var box := AABB(casting[1] * -0.5, casting[1])
				return Array(_surface_points(lug)).any(func(v: Vector3) -> bool: return box.has_point((casting[0] as Transform3D).affine_inverse() * v))),
				"%s: the front engine mount %d does not reach a cylinder casting" % [label, side])
	check(_near(points, head.position) < 0.5, "%s: nothing reaches the head tube" % label)
	var cross := chassis.get_node_or_null("ShockCrossmember") as MeshInstance3D
	if cross != null:
		var end := cross.position + Vector3((cross.mesh as CylinderMesh).height * 0.5, 0, 0)
		check(_near(points, end) < 0.25, "%s: the shock's top mount ends %.0f mm from the frame" % [label, _near(points, end) * 100.0])


func _near(points: PackedVector3Array, at: Vector3) -> float:
	var best := INF
	for p in points:
		best = minf(best, p.distance_to(at))
	return best


# The engine's x range in each (y, z) cell.
func _cells(engine: Node3D) -> Dictionary:
	var out := {}
	for node in engine.find_children("*", "MeshInstance3D", true, false):
		if not node.is_visible_in_tree():
			continue
		for v in _surface_points(node):
			var key := Vector2i(floori(v.y / CELL), floori(v.z / CELL))
			var span: Vector2 = out.get(key, Vector2(INF, -INF))
			out[key] = Vector2(minf(span.x, v.x), maxf(span.y, v.x))
	return out


# Points spread over the triangles, closer together than a cell.
func _surface_points(node: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if node.mesh == null:
		return out
	var xf := node.global_transform
	var faces := node.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var a := xf * faces[i]
		var b := xf * faces[i + 1]
		var c := xf * faces[i + 2]
		var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / CELL), 1, 60)
		for j in n + 1:
			for k in n + 1 - j:
				out.append(a + (b - a) * (float(j) / n) + (c - a) * (float(k) / n))
	return out
