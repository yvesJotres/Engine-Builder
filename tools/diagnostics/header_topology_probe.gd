extends SceneTree

# Header-topology probe for t_6a7eb181 (physics). Three modes:
#   mode=topology  per-preset pipe census of ExhaustLayout.build on the dyno path (generic ports),
#                  plus the V4 on REAL model ports: bank signs, merge points, stock-vs-4-2-1 identity.
#   mode=trace     per-preset golden-trace comparison with NO early break (the test breaks at 20 fails,
#                  which hides every preset after the first red one). Prints mismatch counts per preset.
#   mode=regen ids=a,b   rewrite ONLY the named presets' rows in tests/fixtures/sim_golden_trace.json,
#                  leaving every other row byte-identical (attribution: who changed what).
# Run: godot --headless --path . -s res://tools/diagnostics/header_topology_probe.gd -- mode=topology

const ExhaustLayout := preload("res://scripts/exhaust/exhaust_layout.gd")
const EngineModel := preload("res://scripts/model/engine/engine_model.gd")
const FIXTURE := "res://tests/fixtures/sim_golden_trace.json"
const FIELDS := ["rpm", "torque", "speed", "fuel", "clutch", "intake_pa", "coolant_c", "oil_c"]


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2:
			out[parts[0]] = parts[1]
	return out


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id].keys():
		spec.set(key, Presets.PRESETS[id][key])
	return spec


func census(layout: ExhaustLayout) -> Dictionary:
	var c := {"primary": 0, "secondary": 0, "collector": 0}
	var sec_start: Array = []
	var col_start: Vector3 = Vector3.INF
	for p in layout.pipes:
		if c.has(p.kind):
			c[p.kind] += 1
		if p.kind == "secondary":
			sec_start.append(p.pts[0])
		if p.kind == "collector":
			col_start = p.pts[0]
	# feeder structure: which primaries end where each secondary starts, and what feeds the collector
	var feeds := []
	for s in sec_start:
		var n := 0
		for p in layout.pipes:
			if p.kind == "primary" and p.pts[-1].is_equal_approx(s):
				n += 1
		feeds.append(n)
	var col_feed := 0
	for p in layout.pipes:
		if p.kind == "secondary" and p.pts[-1].is_equal_approx(col_start):
			col_feed += 1
	return {"counts": c, "sec_feeds": feeds, "col_feed": col_feed, "sec_start": sec_start}


func topology() -> void:
	for id in Presets.PRESETS.keys():
		var spec := spec_of(id)
		if spec.cylinders > 6:
			continue # cars route through CarExhaust, which never reads spec.header
		var layout := ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))
		var c := census(layout)
		var expect_sec := 0
		var hdr: String = spec.header
		if hdr == "4-2-1" or (hdr == "stock" and spec.cylinders >= 4):
			expect_sec = 2
		var ok: bool = c["counts"]["secondary"] == expect_sec
		if expect_sec == 2:
			var half := ceili(spec.cylinders / 2.0)
			var want_feeds := [half, spec.cylinders - half]
			if spec.layout == "V" and spec.cylinders == 4:
				want_feeds = [2, 2] # bank pairing, not adjacent indices
			ok = ok and c["sec_feeds"] == want_feeds and c["col_feed"] == 2
		print("%s %-26s n=%d layout=%-6s header=%-6s -> prim=%d sec=%d col=%d feeds=%s col_feed=%d %s" % [
			"OK  " if ok else "FAIL", id, spec.cylinders, spec.layout, hdr,
			c["counts"]["primary"], c["counts"]["secondary"], c["counts"]["collector"],
			str(c["sec_feeds"]), c["col_feed"], ""])
	# V4 on real model ports: bank geometry + merge separation + stock/explicit identity
	var id := "ducati_panigale_v4"
	var spec := spec_of(id)
	var model := EngineModel.new()
	root.add_child(model) # build() bakes valvetrain ride via global transforms: needs the tree
	model.build(spec, id)
	var ports: Array = model.exhaust_ports()
	var crank: Vector3 = model.crank_position()
	var exit := Vector3(0.0, 3.0, -5.95) # same generic axle as capture_header / the dyno probes
	model.free()
	print("V4 real ports (index: z relative to crank, bank side):")
	for i in ports.size():
		print("  cyl%d z%+.3f %s" % [i + 1, ports[i].z - crank.z, "FRONT" if ports[i].z > crank.z else "REAR"])
	var real := ExhaustLayout.build(spec, ports, crank, Ground.Y, exit)
	var c := census(real)
	print("V4 real-port census: %s feeds=%s col_feed=%d" % [str(c["counts"]), str(c["sec_feeds"]), c["col_feed"]])
	for i in c["sec_start"].size():
		print("  secondary%d merge at %s" % [i, str(c["sec_start"][i])])
	if c["sec_start"].size() == 2:
		var d: float = c["sec_start"][0].distance_to(c["sec_start"][1])
		print("  merge separation %.3f scene units %s" % [d, "(COINCIDENT - secondaries would overlap)" if d < 0.3 else ""])
		# closest approach of the two secondary polylines (control-point level)
		var s0: Array = []
		var s1: Array = []
		for p in real.pipes:
			if p.kind == "secondary":
				if s0.is_empty():
					s0 = p.pts
				else:
					s1 = p.pts
		var worst := 1e9
		for a in s0:
			for b in s1:
				worst = minf(worst, a.distance_to(b))
		print("  min secondary-polyline control-point distance %.3f" % worst)
	var explicit := spec.duplicate()
	explicit.header = "4-2-1"
	var real2 := ExhaustLayout.build(explicit, ports, crank, Ground.Y, exit)
	var same := real.pipes.size() == real2.pipes.size()
	if same:
		for i in real.pipes.size():
			if real.pipes[i].kind != real2.pipes[i].kind or real.pipes[i].radii != real2.pipes[i].radii:
				same = false
				break
			for j in real.pipes[i].pts.size():
				if not real.pipes[i].pts[j].is_equal_approx(real2.pipes[i].pts[j]):
					same = false
					break
			if not same:
				break
	print("V4 stock vs explicit 4-2-1 geometry identical: %s" % same)


func trace(id: String) -> Array:
	var spec := spec_of(id)
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 1200.0
	var rows := []
	for i in 240:
		sim.step(1.0 / 60.0, spec, 0.0, true, true, true, false, 1.0)
	for i in 108:
		sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
	for i in 72:
		sim.step(1.0 / 60.0, spec, 1.0, true, false, true, false, 1.0)
	for i in 36:
		sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
		rows.append({
			"i": i, "rpm": sim.rpm, "torque": sim.torque, "speed": sim.speed,
			"fuel": sim.fuel_flow, "running": sim.running, "clutch": sim.clutch_engage,
			"intake_pa": sim.intake.pressure, "coolant_c": sim.coolant_c, "oil_c": sim.oil_c,
		})
	return rows


func close(a: float, b: float) -> bool:
	return absf(a - b) <= 1e-6 * maxf(1.0, maxf(absf(a), absf(b)))


func trace_mode(regen_ids: Array) -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var fresh := {}
	for id in expected.keys():
		var got := trace(id)
		fresh[id] = got
		var want: Array = expected[id]
		var bad := 0
		var worst := 0.0
		var worst_msg := ""
		for i in mini(got.size(), want.size()):
			for field in FIELDS:
				if not close(float(got[i][field]), float(want[i][field])):
					bad += 1
					var rel: float = absf(float(got[i][field]) - float(want[i][field])) / maxf(1.0, absf(float(want[i][field])))
					if rel > worst:
						worst = rel
						worst_msg = "row %d %s: %.6f vs %.6f" % [i, field, got[i][field], want[i][field]]
			if bool(got[i]["running"]) != bool(want[i]["running"]):
				bad += 1
		print("%s: %d field mismatches, worst rel %.6f (%s)" % [id, bad, worst, worst_msg])
	if regen_ids.is_empty():
		return
	for id in regen_ids:
		if not fresh.has(id):
			print("regen: no fixture row for " + id)
			continue
		expected[id] = fresh[id]
		print("regen: replaced rows for " + id)
	var f := FileAccess.open(FIXTURE, FileAccess.WRITE)
	f.store_string(JSON.stringify(expected, "\t"))
	f.close()
	print("regen: wrote " + FIXTURE)


func _init() -> void:
	await process_frame
	var o := _args()
	match o.get("mode", "topology"):
		"topology":
			topology()
		"trace":
			trace_mode([])
		"regen":
			trace_mode(o.get("ids", "").split(",", false))
		_:
			printerr("unknown mode")
	quit(0)
