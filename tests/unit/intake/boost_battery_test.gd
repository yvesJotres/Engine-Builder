extends SceneTree

# Only a motor-driven compressor has a battery. A turbo or a crank-driven blower draws nothing from one, so its boost must not
# fade with a charge. The map-less boost model used to run the battery arithmetic for every engine and gate the boost with it: the
# Kawasaki H2R's crank-driven blower (10 kW of "draw", no charging) lost all its boost in two seconds, and a turbo with the spec's
# default battery (40 Wh, 2 kW draw, 1 kW charge) would lose it after about 144 s of full throttle.
# Checked on the script's EngineAir and the native IntakeNative (the one the game runs), full throttle held for a long time:
#   H2R (blower), AMG W17 and Bugatti (turbos with the default battery) hold their boost; the V3R, whose electric compressor does
#   have a battery, is still limited by it (its draw falls as the charge does and settles at about half boost).
# Exits 1 on any failure. Run: godot --headless --path . -s res://tests/unit/intake/boost_battery_test.gd

const DT := 1.0 / 600.0
const RPM := 4000.0
const H2R_RPM := 14000.0 # its blower is geared to the crank, so it makes its full boost only at the rated speed
const SPEC_KEYS := ["electric_compressor", "mechanical_blower", "supercharger_drive_ratio", "supercharger_rated_rpm", "compressor_map_id", "max_boost_ratio", "compressor_battery_wh", "compressor_power_w",
	"compressor_charge_w", "boost_spool_time", "compressor_inertia_kgm2", "wastegate_type", "wastegate_pressure_ratio",
	"turbine_efficiency", "intake_area_scale", "throttle_bore_mm", "throttle_count", "manifold_volume_scale",
	"compressor_exducer_mm", "compressor_exit_blade_height_mm", "compressor_backsweep_deg", "compressor_slip_factor",
	"compressor_efficiency", "compressor_inducer_area_mm2", "compressor_count", "intercooler_effectiveness", "intercooler_pressure_drop"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# boost_ratio of both implementations after `seconds` of full throttle, sampled at the given times
func _run(preset: String, times: Array) -> Dictionary:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[preset]
	for key in p.keys():
		spec.set(key, p[key])
	var air := EngineAir.new()
	air.setup(spec)
	var spec_dict := {}
	for k in SPEC_KEYS:
		spec_dict[k] = spec.get(k)
	var nat := IntakeNative.new()
	nat.setup(spec_dict, {})
	var out := {"max": spec.max_boost_ratio}
	var rpm := H2R_RPM if spec.mechanical_blower else RPM
	var steps := roundi(float(times.back()) / DT)
	var next := 0
	for i in steps:
		var drawn := 0.02 * (rpm / 6000.0) * air.pressure / EngineAir.P0
		air.manifold_update(DT, 1.0, drawn, spec, rpm, true, 0.0)
		nat.manifold_update(DT, 1.0, drawn, rpm, true, 0.0)
		if next < times.size() and float(i + 1) * DT >= float(times[next]) - DT * 0.5:
			out[times[next]] = [air.boost_ratio, nat.get_boost_ratio()]
			next += 1
	return out


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("IntakeNative"):
		print("SKIP: IntakeNative is not registered")
		quit(2)
		return
	# a turbo or blower holds its boost for as long as the throttle is open
	for case in [["kawasaki_h2r", 10.0], ["amg_v6_w17", 200.0], ["bugatti_centodieci", 200.0], ["amg_m276_v6", 200.0]]:
		var r := _run(case[0], [2.0, case[1]])
		var top: float = r["max"]
		for which in 2:
			var name := "script" if which == 0 else "native"
			check(r[2.0][which] > 1.0 + 0.8 * (top - 1.0), "%s (%s): boost after 2 s is %.3f, below its %.2f" % [case[0], name, r[2.0][which], top])
			check(absf(r[case[1]][which] - top) < 0.005, "%s (%s): boost after %.0f s is %.3f, not the %.2f it holds" % [case[0], name, case[1], r[case[1]][which], top])
	# an electric compressor does have a battery: the V3R's drains under full load and its boost then goes
	var v := _run("honda_v3r900", [60.0, 200.0])
	for which in 2:
		var name := "script" if which == 0 else "native"
		check(absf(v[60.0][which] - v["max"]) < 0.005, "honda_v3r900 (%s): boost at 60 s is %.3f, not its %.2f" % [name, v[60.0][which], v["max"]])
		# its 2 kW draw against 1 kW of charging settles where the draw halves: the battery is what limits it, to about half boost
		check(v[200.0][which] < v["max"] - 0.05 and v[200.0][which] > 1.0, "honda_v3r900 (%s): boost at 200 s is %.3f; its battery should have cut it below its %.2f" % [name, v[200.0][which], v["max"]])
	print("boost_battery_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
