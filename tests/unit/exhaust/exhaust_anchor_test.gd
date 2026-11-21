extends SceneTree

# Exhaust placement anchors gate (t_05f22338). The user places the collector and/or the muffler; the pipes route to
# them; the physics reads the routed geometry. This test pins:
#   1. byte-identity: every shipped preset, anchor-free, fingerprints exactly to the pre-edit fixture
#   2. anchored V4 keeps its 4-2-1 bank pairing and lands the parts WHERE the anchor says (no teleport)
#   3. anchored parallel twin (CBR250RR MC14) routes and reports ok on a sane placement
#   4. an extreme placement fails named legs in anchor_report — and the parts still sit at the anchor
#   5. malformed anchors record errors and keep the automatic geometry (never a guessed position)
#   6. part identity picks the can dimensions; an unknown part is an error, not a silent substitution
#   7. GD/native parity on the ANCHORED layouts (the native solver consumes the same pipe list)
#   8. directional physics: a deliberately long, high muffler route raises mean backpressure (not fitted)
# Run: godot --headless --path . -s tests/unit/exhaust/exhaust_anchor_test.gd

const FIXTURE := "res://tests/unit/exhaust/fixtures/default_layout_hashes.json"
const DT := 1.0 / 3600.0
const PARITY_STEPS := 900
const REL_TOL := 1.0e-5
const ABS_FLOOR := 1.0e-6
const CYCLE_S := 0.04
const MDOT_PEAK := 0.02
const POWER_PER_MDOT := 6.0e5
# engine-local metres, origin at the crank centre, axes parallel to the scene axes (+y up, +z forward).
# Dyno-arg frame: crank (0, 2, 0), Ground.Y = -2, axle (0, 3, -5.95). Auto V4 collector ~ (-0.035, -0.208, -0.11) m,
# auto muffler inlet ~ (-0.193, -0.178, -0.455) m — the sane anchors sit close to those, the extreme ones do not.
const V4_SANE := {
	"collector": {"position_m": [-0.06, -0.22, -0.16], "outlet_axis": [0.0, 0.0, -1.0], "part": "stock"},
	"muffler": {"position_m": [-0.23, -0.16, -0.50], "axis": [0.0, 0.14, -1.0], "part": "stock"},
}
const TWIN_SANE := {
	"collector": {"position_m": [-0.05, -0.21, -0.14], "outlet_axis": [0.0, 0.0, -1.0]},
	"muffler": {"position_m": [-0.21, -0.15, -0.48], "axis": [0.0, 0.14, -1.0]},
}
const V4_EXTREME := {
	# collector 45 cm below the crank -> under the floor; muffler 50 cm above and 20 cm AHEAD of the crank -> into the engine
	"collector": {"position_m": [0.0, -0.45, -0.30], "outlet_axis": [0.0, 0.0, -1.0]},
	"muffler": {"position_m": [-0.05, 0.50, 0.20], "axis": [0.0, 0.0, -1.0]},
}
const V4_LONG_HIGH := {
	# muffler only: 28 cm outboard, 28 cm above and 30 cm behind the auto can — a deliberately long, high route
	"muffler": {"position_m": [-0.28, 0.10, -0.80], "axis": [0.0, 0.14, -1.0]},
}

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


func dyno_build(spec: EngineSpec) -> ExhaustLayout:
	return ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))


# identical serializer to tools/diagnostics/exhaust_layout_dump.gd — the fixture was captured with it pre-edit
func _serialize(layout: ExhaustLayout) -> Array:
	var pipes := []
	for p in layout.pipes:
		var pts := []
		for v in p.pts:
			pts.append(["%.17f" % v.x, "%.17f" % v.y, "%.17f" % v.z])
		var radii := []
		for r in p.radii:
			radii.append("%.17f" % r)
		pipes.append({"name": p.name, "kind": p.kind, "cyl": p.cyl, "feeders": p.feeders,
			"loss": "%.17f" % p.loss, "pts": pts, "radii": radii})
	return pipes


func _fingerprint(layout: ExhaustLayout) -> String:
	return JSON.stringify(_serialize(layout)).sha256_text()


func census(layout: ExhaustLayout) -> Dictionary:
	var prim := 0
	var sec := 0
	var col := 0
	var sec_cyls: Array = []
	for pipe in layout.pipes:
		match pipe.kind:
			"primary":
				prim += 1
			"secondary":
				sec += 1
				var cyls: Array = []
				for f in pipe.feeders:
					cyls.append(layout.pipes[f].cyl)
				cyls.sort()
				sec_cyls.append(cyls)
			"collector":
				col += 1
	return {"prim": prim, "sec": sec, "col": col, "sec_cyls": sec_cyls}


func pipe_of(layout: ExhaustLayout, kind: String) -> ExhaustLayout.Pipe:
	for p in layout.pipes:
		if p.kind == kind:
			return p
	return null


func _close(a: float, b: float) -> bool:
	return absf(a - b) <= ABS_FLOOR + REL_TOL * maxf(absf(a), absf(b))


func _init() -> void:
	await process_frame

	# 1. byte-identity: anchor-free builds match the pre-edit fixture for every preset, both argument sets
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var ids := Presets.names()
	ids.sort()
	for id in ids:
		var spec := spec_of(id)
		check(_fingerprint(ExhaustLayout.build(spec)) == fixture[id]["default"],
			"%s: default layout drifted from the pre-edit fixture" % id)
		check(_fingerprint(dyno_build(spec)) == fixture[id]["dyno_args"],
			"%s: dyno-arg layout drifted from the pre-edit fixture" % id)
		check(ExhaustLayout.build(spec).anchor_report.is_empty(), "%s: auto layout must carry no anchor report" % id)
	print("byte-identity: %d presets x 2 variants vs fixture" % ids.size())

	# 2. anchored V4: topology intact, parts exactly at the anchor, report ok
	var v4 := spec_of("ducati_panigale_v4")
	v4.exhaust_anchors = V4_SANE
	var v4l := dyno_build(v4)
	var c := census(v4l)
	check(c["prim"] == 4 and c["sec"] == 2 and c["col"] == 1, "anchored V4 must stay 4-2-1, got %s" % str(c))
	check(c["sec_cyls"] == [[0, 2], [1, 3]], "anchored V4 bank pairing must stay {0,2}/{1,3}, got %s" % str(c["sec_cyls"]))
	var crank := Vector3(0.0, 2.0, 0.0)
	var col_pipe := pipe_of(v4l, "collector")
	var can_pipe := pipe_of(v4l, "muffler")
	var col_want: Vector3 = crank + Vector3(-0.06, -0.22, -0.16) * ExhaustLayout.M
	var can_want: Vector3 = crank + Vector3(-0.23, -0.16, -0.50) * ExhaustLayout.M
	check(col_pipe.pts[0].is_equal_approx(col_want), "V4 collector must sit at the anchor, got %s want %s" % [str(col_pipe.pts[0]), str(col_want)])
	check(can_pipe.pts[0].is_equal_approx(can_want), "V4 muffler inlet must sit at the anchor, got %s want %s" % [str(can_pipe.pts[0]), str(can_want)])
	var col_axis := (col_pipe.pts[1] - col_pipe.pts[0]).normalized()
	check(col_axis.is_equal_approx(Vector3(0, 0, -1)), "V4 collector outlet axis must follow the anchor, got %s" % str(col_axis))
	var can_axis := (can_pipe.pts[-1] - can_pipe.pts[0]).normalized()
	check(can_axis.is_equal_approx(Vector3(0.0, 0.14, -1.0).normalized()), "V4 muffler axis must follow the anchor, got %s" % str(can_axis))
	check(not v4l.anchor_report.is_empty() and v4l.anchor_report["ok"], "sane V4 anchors must report ok: %s" % str(v4l.anchor_report.get("errors", [])))
	# every primary still ends at its secondary merge, every secondary at the collector start
	for p in v4l.pipes:
		if p.kind == "secondary":
			check(p.pts[-1].is_equal_approx(col_pipe.pts[0]), "secondary must land on the placed collector")

	# 3. anchored parallel twin
	var twin := spec_of("honda_cbr250rr_2020")
	twin.exhaust_anchors = TWIN_SANE
	var tl := dyno_build(twin)
	var tc := census(tl)
	check(tc["prim"] == 2 and tc["col"] == 1, "anchored twin must stay 2-1, got %s" % str(tc))
	var tcol := pipe_of(tl, "collector")
	check(tcol.pts[0].is_equal_approx(crank + Vector3(-0.05, -0.21, -0.14) * ExhaustLayout.M), "twin collector must sit at the anchor")
	check(not tl.anchor_report.is_empty() and tl.anchor_report["ok"], "sane twin anchors must report ok: %s" % str(tl.anchor_report.get("errors", [])))

	# 3b. position-only anchor keeps the default axis; muffler-only anchor leaves the collector automatic
	var pos_only := spec_of("ducati_panigale_v4")
	pos_only.exhaust_anchors = {"muffler": {"position_m": [-0.23, -0.16, -0.50]}}
	var pl := dyno_build(pos_only)
	var pl_can := pipe_of(pl, "muffler")
	check(pl_can.pts[0].is_equal_approx(crank + Vector3(-0.23, -0.16, -0.50) * ExhaustLayout.M), "position-only muffler anchor must place the can")
	var pl_axis := (pl_can.pts[-1] - pl_can.pts[0]).normalized()
	check(pl_axis.is_equal_approx(Vector3(0.0, ExhaustLayout.MUFFLER_RISE, -1.0).normalized()), "omitted axis must keep the default direction")
	var auto_col := pipe_of(dyno_build(spec_of("ducati_panigale_v4")), "collector")
	check(pipe_of(pl, "collector").pts[0].is_equal_approx(auto_col.pts[0]), "muffler-only anchor must leave the collector automatic")

	# 4. extreme placement: named leg failures, parts NOT teleported back to safety
	var vx := spec_of("ducati_panigale_v4")
	vx.exhaust_anchors = V4_EXTREME
	var xl := dyno_build(vx)
	check(not xl.anchor_report.is_empty() and not xl.anchor_report["ok"], "extreme anchors must NOT report ok")
	var legs: Dictionary = xl.anchor_report["legs"]
	var failed: Array = []
	for leg_name in legs:
		var leg: Dictionary = legs[leg_name]
		if not (leg["bend"]["ok"] and leg["ground"]["ok"] and leg["rear_tyre"]["ok"]):
			failed.append(leg_name)
	check(not failed.is_empty(), "extreme anchors must name at least one failed leg")
	var ground_failed := false
	for leg_name in legs:
		if not legs[leg_name]["ground"]["ok"]:
			ground_failed = true
	check(ground_failed, "collector 45 cm under the crank must fail the ground check on some leg")
	check(pipe_of(xl, "collector").pts[0].is_equal_approx(crank + Vector3(0.0, -0.45, -0.30) * ExhaustLayout.M),
		"failed routing must NOT teleport the collector — it stays where the user put it")
	check(pipe_of(xl, "muffler").pts[0].is_equal_approx(crank + Vector3(-0.05, 0.50, 0.20) * ExhaustLayout.M),
		"failed routing must NOT teleport the muffler")
	print("extreme V4: failed legs = %s" % str(failed))

	# 5. malformed anchors: errors recorded, geometry identical to the automatic build
	var bad := spec_of("ducati_panigale_v4")
	bad.exhaust_anchors = {"collector": {"position_m": [0.0, 0.0]}, "muffler": "not an object"}
	var bl := dyno_build(bad)
	check(bl.anchor_report["errors"].size() >= 2, "malformed anchors must record errors, got %s" % str(bl.anchor_report["errors"]))
	check(_fingerprint(bl) == _fingerprint(dyno_build(spec_of("ducati_panigale_v4"))),
		"malformed anchors must keep the automatic geometry byte-identical")

	# 6. part identity: 'short' can is shorter than 'stock'; unknown part is an error with stock dimensions
	var short_spec := spec_of("ducati_panigale_v4")
	short_spec.exhaust_anchors = {"muffler": {"position_m": [-0.23, -0.16, -0.50], "part": "short"}}
	var short_can := pipe_of(dyno_build(short_spec), "muffler")
	var stock_can := pipe_of(dyno_build(spec_of("ducati_panigale_v4")), "muffler")
	check(short_can.length_m() < stock_can.length_m(), "part 'short' must give a shorter can than stock")
	var unk := spec_of("ducati_panigale_v4")
	unk.exhaust_anchors = {"muffler": {"position_m": [-0.23, -0.16, -0.50], "part": "titanium_race"}}
	var ul := dyno_build(unk)
	check(not ul.anchor_report["ok"] and ul.anchor_report["errors"].size() >= 1, "unknown part must be an explicit error")
	check(is_equal_approx(pipe_of(ul, "muffler").length_m(), stock_can.length_m()), "unknown part must keep stock dimensions, not guess")

	# 7. GD/native parity on the anchored layouts — the native solver takes the same pipe list, step for step
	if ClassDB.class_exists("ExhaustNative"):
		_parity(v4l, 4, "anchored V4")
		_parity(tl, 2, "anchored twin")
	else:
		print("SKIP: ExhaustNative not loaded — parity not checked")

	# 8. directional: the long, high muffler route raises mean backpressure at the same flow and temperature.
	# Not fitted: Backpressure is Darcy-Weisbach + Borda-Carnot on the routed lengths, so a longer path must cost more.
	var auto_v4 := dyno_build(spec_of("ducati_panigale_v4"))
	var lh := spec_of("ducati_panigale_v4")
	lh.exhaust_anchors = V4_LONG_HIGH
	var lhl := dyno_build(lh)
	var mdot := 0.05 # kg/s, a litre V4 near peak power order of magnitude
	var temp := 900.0 # K, hot exhaust order of magnitude
	var bp_auto := Backpressure.mean_gauge_pa(auto_v4, mdot, temp)
	var bp_long := Backpressure.mean_gauge_pa(lhl, mdot, temp)
	check(lhl.total_length_m() > auto_v4.total_length_m(), "long/high route must actually be longer")
	check(bp_long > bp_auto, "long/high route must raise backpressure: auto %.0f Pa vs long %.0f Pa" % [bp_auto, bp_long])
	print("directional: auto %.0f Pa (%.3f m) -> long/high %.0f Pa (%.3f m), +%.1f%%" % [
		bp_auto, auto_v4.total_length_m(), bp_long, lhl.total_length_m(), (bp_long / bp_auto - 1.0) * 100.0])

	print("RESULT: " + ("PASS" if _fails == 0 else "%d failed" % _fails))
	quit(0 if _fails == 0 else 1)


func _parity(layout: ExhaustLayout, n: int, label: String) -> void:
	var gd := ExhaustGas.new()
	gd.build(layout)
	var nat: Object = ClassDB.instantiate("ExhaustNative")
	nat.build(layout.to_native_dict())
	var taken := 0
	for s in PARITY_STEPS:
		var t := s * DT
		for cc in n:
			var ph := fposmod(t / CYCLE_S - float(cc) / n, 1.0)
			var mdot := MDOT_PEAK * sin(ph / 0.25 * PI) if ph < 0.25 else 0.0
			gd.apply_valve(cc, mdot, mdot * POWER_PER_MDOT)
			nat.apply_valve(cc, mdot, mdot * POWER_PER_MDOT)
		gd.advance(DT)
		nat.advance(DT)
		if not _close(gd.tail_volume_flow(), nat.tail_volume_flow()):
			check(false, "%s parity step %d: tail_volume_flow gd=%f native=%f" % [label, s, gd.tail_volume_flow(), nat.tail_volume_flow()])
			return
		for cc in n:
			if not _close(gd.port_pressure(cc), nat.port_pressure(cc)):
				check(false, "%s parity step %d: port_pressure[%d]" % [label, s, cc])
				return
		var a := gd.take_flow()
		var b: PackedFloat32Array = nat.take_flow()
		if a.size() != b.size():
			check(false, "%s parity step %d: take_flow size" % [label, s])
			return
		for i in a.size():
			taken += 1
			if not _close(a[i], b[i]):
				check(false, "%s parity step %d: take_flow[%d] gd=%f native=%f" % [label, s, i, a[i], b[i]])
				return
	print("%s parity: %d steps, %d samples compared" % [label, PARITY_STEPS, taken])
