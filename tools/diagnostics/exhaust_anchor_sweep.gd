extends SceneTree

# Exhaust anchor placement sweep (t_05f22338, scope item 4). For the V4 (4-2-1 test bed) and one parallel twin
# (CBR250RR MC14), runs the gate dyno protocol at EVERY reference point for four placements each:
#   auto      — no anchors (the shipped automatic layout, the before baseline)
#   sane      — a plausible custom collector + muffler placement
#   extreme   — collector under the floor, muffler above/ahead into the engine (must fail named legs, no teleport)
#   long_high — muffler only, deliberately outboard/high/behind (the directional backpressure/power probe)
# Emits reports/exhaust_anchors/sweep.json (machine) + sweep.md (human): per-rpm wheel-hp table vs auto, total routed
# length, mean gauge backpressure at a fixed flow/temperature, and the per-leg clearance/bend report.
# Dyno protocol identical to tests/integration/dyno/dyno_regression_test.gd: dt=1/2400, 16 held revs/point,
# cycle_brake_torque, wheel hp = crank hp x DRIVE_EFFICIENCY, fresh sim per curve, points in reference order.
# Run: godot --headless --path . -s tools/diagnostics/exhaust_anchor_sweep.gd

const OUT_DIR := "res://reports/exhaust_anchors"
const MDOT := 0.05   # kg/s, litre-class near peak-power exhaust flow order of magnitude
const TEMP := 900.0  # K, hot exhaust order of magnitude
const PRESETS := ["ducati_panigale_v4", "honda_cbr250rr_2020"]
const PLACEMENTS := {
	"ducati_panigale_v4": {
		"sane": {
			"collector": {"position_m": [-0.06, -0.22, -0.16], "outlet_axis": [0.0, 0.0, -1.0], "part": "stock"},
			"muffler": {"position_m": [-0.23, -0.16, -0.50], "axis": [0.0, 0.14, -1.0], "part": "stock"},
		},
		"extreme": {
			"collector": {"position_m": [0.0, -0.45, -0.30], "outlet_axis": [0.0, 0.0, -1.0]},
			"muffler": {"position_m": [-0.05, 0.50, 0.20], "axis": [0.0, 0.0, -1.0]},
		},
		"long_high": {
			"muffler": {"position_m": [-0.28, 0.10, -0.80], "axis": [0.0, 0.14, -1.0]},
		},
	},
	"honda_cbr250rr_2020": {
		"sane": {
			"collector": {"position_m": [-0.05, -0.21, -0.14], "outlet_axis": [0.0, 0.0, -1.0]},
			"muffler": {"position_m": [-0.21, -0.15, -0.48], "axis": [0.0, 0.14, -1.0]},
		},
		"extreme": {
			"collector": {"position_m": [0.0, -0.45, -0.30], "outlet_axis": [0.0, 0.0, -1.0]},
			"muffler": {"position_m": [-0.05, 0.50, 0.20], "axis": [0.0, 0.0, -1.0]},
		},
		"long_high": {
			"muffler": {"position_m": [-0.26, 0.08, -0.75], "axis": [0.0, 0.14, -1.0]},
		},
	},
}


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


func dyno_build(spec: EngineSpec) -> ExhaustLayout:
	return ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))


# Full reference curve under the gate protocol. Returns {rpm_string: wheel_hp}.
func dyno_curve(spec: EngineSpec, layout: ExhaustLayout, points: Array) -> Dictionary:
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = 1.0 / 2400.0
	sim.set_audio_layout(layout, spec.cylinders)
	var out := {}
	for pt in points:
		var rpm: float = pt[0]
		var revs := 0.0
		sim.running = true
		while revs < 16.0:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
			revs += rpm * sim.physics_dt / 60.0
		var crank_kw := Units.power_kw(sim.cycle_brake_torque, rpm)
		out["%.0f" % rpm] = crank_kw / 0.7457 * EngineSim.DRIVE_EFFICIENCY
	return out


func geometry(layout: ExhaustLayout) -> Dictionary:
	var pipes := {}
	for p in layout.pipes:
		pipes[p.name] = {"kind": p.kind, "length_m": p.length_m(), "loss": p.loss}
	return {"total_length_m": layout.total_length_m(), "pipes": pipes}


func _init() -> void:
	await process_frame
	var dir := DirAccess.open("res://")
	dir.make_dir_recursive(OUT_DIR.trim_prefix("res://"))
	var result := {}
	var md := "# Exhaust anchor placement sweep (t_05f22338)\n\n"
	md += "Gate dyno protocol: dt=1/2400, 16 held revs/point, wheel hp = crank hp x DRIVE_EFFICIENCY, fresh sim per curve.\n"
	md += "Backpressure: Backpressure.mean_gauge_pa at mdot=%.2f kg/s, T=%.0f K (Darcy-Weisbach + Borda-Carnot on routed lengths).\n" % [MDOT, TEMP]
	md += "Placements: auto (no anchors) / sane / extreme / long_high. extreme is expected to FAIL named legs (no teleport).\n\n"
	for id in PRESETS:
		var base := spec_of(id)
		# Reference curve is optional: the V4 is the topology test bed but has no measured dyno sheet (not a gate bike).
		# The placement comparison is auto-vs-placement either way; ref hp only adds a measured column when it exists.
		var points := []
		var dyno_path := "res://assets/dyno/%s.json" % id
		var data: Dictionary = {}
		if FileAccess.file_exists(dyno_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dyno_path))
			if parsed is Dictionary:
				data = parsed
		if data.has("power_samples"):
			for s in data["power_samples"]:
				var rpm := float(s[0])
				var measured := float(s[1])
				if rpm <= 3000.0 or measured <= 3.0 or rpm >= base.redline_rpm * 0.99:
					continue
				points.append([rpm, measured])
		else:
			var rpm := 4000.0
			while rpm < base.redline_rpm * 0.95:
				points.append([rpm, -1.0]) # -1 sentinel: no measured reference for this preset
				rpm += 1000.0
		var auto_layout := dyno_build(base)
		var auto_curve := dyno_curve(base, auto_layout, points)
		var entry := {"auto": {
			"geometry": geometry(auto_layout),
			"backpressure_pa": Backpressure.mean_gauge_pa(auto_layout, MDOT, TEMP),
			"anchor_report": auto_layout.anchor_report,
			"wheel_hp": auto_curve,
		}}
		for pname in PLACEMENTS[id]:
			var spec := base.duplicate()
			spec.exhaust_anchors = PLACEMENTS[id][pname]
			var layout := dyno_build(spec)
			var curve := dyno_curve(spec, layout, points)
			var deltas := {}
			for k in auto_curve:
				deltas[k] = curve[k] - auto_curve[k]
			entry[pname] = {
				"anchors": PLACEMENTS[id][pname],
				"geometry": geometry(layout),
				"backpressure_pa": Backpressure.mean_gauge_pa(layout, MDOT, TEMP),
				"anchor_report": layout.anchor_report,
				"wheel_hp": curve,
				"delta_hp_vs_auto": deltas,
			}
		result[id] = entry
		md += _preset_md(id, entry, points)
		print("swept %s: %d points x %d placements" % [id, points.size(), entry.size()])
	var jf := FileAccess.open(OUT_DIR + "/sweep.json", FileAccess.WRITE)
	jf.store_string(JSON.stringify(result, "  "))
	jf.close()
	var mf := FileAccess.open(OUT_DIR + "/sweep.md", FileAccess.WRITE)
	mf.store_string(md)
	mf.close()
	print("wrote %s/sweep.json + sweep.md" % OUT_DIR)
	quit(0)


func _preset_md(id: String, entry: Dictionary, points: Array) -> String:
	var s := "## %s\n\n" % id
	var names := ["auto", "sane", "extreme", "long_high"]
	s += "| placement | total length m | backpressure Pa | report ok | failed legs |\n"
	s += "|---|---|---|---|---|\n"
	for n in names:
		var e: Dictionary = entry[n]
		var rep: Dictionary = e["anchor_report"]
		var ok: bool = rep.get("ok", true)
		var failed: Array = []
		for leg in rep.get("legs", {}):
			var lr: Dictionary = rep["legs"][leg]
			for chk in lr:
				if not lr[chk].get("ok", true):
					failed.append("%s.%s" % [leg, chk])
		var errs: Array = rep.get("errors", [])
		s += "| %s | %.3f | %.0f | %s | %s |\n" % [n, e["geometry"]["total_length_m"], e["backpressure_pa"],
			str(ok), ", ".join(failed) if failed.size() > 0 else ("; ".join(errs) if errs.size() > 0 else "—")]
	s += "\nWheel hp vs rpm (delta vs auto in parentheses):\n\n"
	s += "| rpm | ref hp | auto | sane | extreme | long_high |\n|---|---|---|---|---|---|\n"
	for pt in points:
		var k := "%.0f" % float(pt[0])
		var ref := float(pt[1])
		var ref_s := "%.1f" % ref if ref >= 0.0 else "—"
		var row := "| %s | %s | %.1f |" % [k, ref_s, entry["auto"]["wheel_hp"][k]]
		for n in ["sane", "extreme", "long_high"]:
			var hp: float = entry[n]["wheel_hp"][k]
			var d: float = entry[n]["delta_hp_vs_auto"][k]
			row += " %.1f (%+.1f) |" % [hp, d]
		s += row + "\n"
	# directional summary at the top reference point
	var top := "%.0f" % float(points[points.size() - 1][0])
	var lh: Dictionary = entry["long_high"]
	s += "\nDirectional (long_high vs auto): length %.3f -> %.3f m, backpressure %.0f -> %.0f Pa (%+.1f%%), top-rpm wheel hp %.1f -> %.1f (%+.1f hp).\n\n" % [
		entry["auto"]["geometry"]["total_length_m"], lh["geometry"]["total_length_m"],
		entry["auto"]["backpressure_pa"], lh["backpressure_pa"],
		(lh["backpressure_pa"] / entry["auto"]["backpressure_pa"] - 1.0) * 100.0,
		entry["auto"]["wheel_hp"][top], lh["wheel_hp"][top], lh["delta_hp_vs_auto"][top]]
	return s
