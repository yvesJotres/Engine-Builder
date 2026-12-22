extends SceneTree

# Fireblade SC82 round-3 ESTIMATE regression (t_09aa4923). Locks the factory-derived estimates
# to their documented anchors - NOT to the dyno curve. G2/G3/G4 are shipped; G1 (HRC-2024 cam
# card) is derived and verified on a local spec but HELD out of the shipped preset because it
# stalls closed-throttle idle in the mean-backpressure model. Every expected number below comes
# from the derivation in assets/engines/honda_cbr1000rrr_sp.json metadata.estimates and the
# sources cited there (HRC-2024 cam card via brief E1, JP7644841B2 + JDM 7250 rpm noise test,
# E10 exhaust deltas, E22 funnel delta). If a future edit moves a value off its anchor, this test fails.
# Run: godot --headless --path . -s res://tests/unit/exhaust/fireblade_estimate_test.gd

const ID := "honda_cbr1000rrr_sp"
const OTHER_BIKES := ["honda_cbr250rr_2020", "honda_cbr250rr_sp_qs", "kawasaki_ninja_300", "yamaha_yzf_r1m"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


func _kind_count(layout: ExhaustLayout, kind: String) -> int:
	var n := 0
	for pipe in layout.pipes:
		if pipe.kind == kind:
			n += 1
	return n


func _pipe_of(layout: ExhaustLayout, kind: String) -> ExhaustLayout.Pipe:
	for pipe in layout.pipes:
		if pipe.kind == kind:
			return pipe
	return null


# First angle at or after `from` where lift crosses `target` upward (0.1 deg scan).
func _cross_up(spec: EngineSpec, intake: bool, from: float, target: float) -> float:
	var a := from
	while a < from + 360.0:
		if Cylinder.valve_lift(spec, intake, a) >= target:
			return a
		a += 0.1
	return -1.0


# First angle at or after `from` where lift falls below `target` (start above it).
func _cross_down(spec: EngineSpec, intake: bool, from: float, target: float) -> float:
	var a := from
	while a < from + 360.0:
		if Cylinder.valve_lift(spec, intake, a) < target:
			return a
		a += 0.1
	return -1.0


func _init() -> void:
	var spec := _spec(ID)

	# ---- G1: HRC-2024 card fit verified on a LOCAL spec (events at 1.00 mm ACTUAL lift, brief E1).
	# The fit is NOT shipped: 52.9 deg seat overlap stalls closed-throttle idle in the mean-
	# backpressure model (round3/idle_ablation.log). The shipped preset HOLDS the provisional
	# street cam; the hold + stall evidence must stay documented in metadata.estimates.G1_cam_card.
	var hrc := EngineSpec.new()
	hrc.intake_lift_mm = 10.0
	hrc.exhaust_lift_mm = 10.0
	hrc.intake_centre_deg = 465.0
	hrc.intake_duration_deg = 272.4
	hrc.intake_duration_050_deg = 238.95
	hrc.exhaust_centre_deg = 250.5
	hrc.exhaust_duration_deg = 262.44
	hrc.exhaust_duration_050_deg = 230.21
	# IN 18 BTDC / 48 ABDC -> 342 / 588 deg; EX 48 BBDC / 9 ATDC -> 132 / 369 deg.
	for phi in [342.0, 588.0]:
		var lift := Cylinder.valve_lift(hrc, true, phi)
		check(absf(lift - 0.001) < 0.00002, "G1 fit: intake lift at card angle %.0f = %.4f mm, want 1.00" % [phi, lift * 1000.0])
	for phi in [132.0, 369.0]:
		var lift := Cylinder.valve_lift(hrc, false, phi)
		check(absf(lift - 0.001) < 0.00002, "G1 fit: exhaust lift at card angle %.0f = %.4f mm, want 1.00" % [phi, lift * 1000.0])
	# model check height is 1.27 mm (0.050 in): events there are the fitted 345.5/584.5 and 135.4/365.6
	var io := _cross_up(hrc, true, 330.0, 0.00127)
	var ic := _cross_down(hrc, true, 570.0, 0.00127)
	var eo := _cross_up(hrc, false, 120.0, 0.00127)
	var ec := _cross_down(hrc, false, 350.0, 0.00127)
	check(absf(io - 345.5) < 0.6, "G1 fit: intake 1.27 mm open %.1f, want 345.5" % io)
	check(absf(ic - 584.5) < 0.6, "G1 fit: intake 1.27 mm close %.1f, want 584.5" % ic)
	check(absf(eo - 135.4) < 0.6, "G1 fit: exhaust 1.27 mm open %.1f, want 135.4" % eo)
	check(absf(ec - 365.6) < 0.6, "G1 fit: exhaust 1.27 mm close %.1f, want 365.6" % ec)
	# peak lift 10 mm ESTIMATE (L/D 0.308) at the card centres 465 / 250.5
	check(absf(Cylinder.valve_lift(hrc, true, 465.0) - 0.010) < 0.0001, "G1 fit: intake peak 10 mm at centre 465")
	check(absf(Cylinder.valve_lift(hrc, false, 250.5) - 0.010) < 0.0001, "G1 fit: exhaust peak 10 mm at centre 250.5")
	# shipped preset holds the provisional street cam (idle-safe), NOT the HRC fit
	check(absf(spec.intake_centre_deg - 470.0) < 0.01 and absf(spec.intake_duration_deg - 256.5) < 0.01, "G1 hold: shipped intake cam 470/256.5")
	check(absf(spec.exhaust_centre_deg - 250.0) < 0.01 and absf(spec.exhaust_duration_deg - 256.5) < 0.01, "G1 hold: shipped exhaust cam 250/256.5")
	check(spec.intake_duration_050_deg <= 0.0 and spec.exhaust_duration_050_deg <= 0.0, "G1 hold: no HRC 050 keys shipped")

	# ---- G2: stopper-valve schedule (patent JP7644841B2; 7250 rpm JDM noise test; 4830 rpm load obs) ----
	check(ExhaustValve.open_fraction(7250.0, 0.0) == 0.0, "G2: closed at the 7250 rpm no-load noise test")
	check(ExhaustValve.open_fraction(1200.0, 0.0) == 0.0, "G2: closed at idle")
	check(ExhaustValve.open_fraction(14500.0, 0.0) == 0.0, "G2: no-load branch stays closed at redline (patent stopper)")
	check(ExhaustValve.open_fraction(3000.0, 1.0) == 0.0, "G2: closed at low rpm even at WOT")
	check(ExhaustValve.open_fraction(14500.0, 1.0) == 1.0, "G2: fully open at top end under load")
	check(ExhaustValve.open_fraction(4830.0, 0.6) > 0.9, "G2: open at the observed 4830 rpm / part load")
	check(absf(ExhaustValve.open_fraction(4500.0, 1.0) - 0.5) < 0.05, "G2: high-load branch centred on 4500 rpm")
	# closed-area sizing: continuity at threshold flow gives the assumed 20 kPa mean drop
	var mdot_th := ExhaustValve.threshold_mdot(spec)
	var dp_closed := ExhaustValve.delta_p_pa(spec, 7250.0, 0.0, mdot_th, ExhaustValve.T_EX_K)
	check(absf(dp_closed - 20000.0) < 100.0, "G2: closed drop at threshold flow = %.0f Pa, want 20000" % dp_closed)
	var a_closed := ExhaustValve.closed_area_m2(spec)
	var a_open := ExhaustValve.can_inlet_area_m2(spec)
	check(a_closed < a_open, "G2: closed area smaller than the can inlet")
	var d_closed := 2.0 * sqrt(a_closed / PI) * 1000.0
	check(absf(d_closed - 29.5) < 2.0, "G2: closed equivalent bore %.1f mm, want ~29.5" % d_closed)
	# zero when open / disabled / no flow; small at idle so the t_ca171b48 idle fix is not disturbed
	check(ExhaustValve.delta_p_pa(spec, 14500.0, 1.0, mdot_th, 1000.0) == 0.0, "G2: no added drop when fully open")
	var spec_off := _spec(ID)
	spec_off.exhaust_valve = false
	check(ExhaustValve.delta_p_pa(spec_off, 3000.0, 1.0, mdot_th, 1000.0) == 0.0, "G2: flag off adds nothing")
	check(ExhaustValve.delta_p_pa(spec, 3000.0, 1.0, 0.0, 1000.0) == 0.0, "G2: no flow, no drop")
	var dp_idle := ExhaustValve.delta_p_pa(spec, 1200.0, 0.02, 0.005, 900.0)
	check(dp_idle < 500.0, "G2: idle drop %.0f Pa stays under 500 (idle fix protected)" % dp_idle)
	# drop falls as the valve opens through the high-load branch
	var dp_4000 := ExhaustValve.delta_p_pa(spec, 4000.0, 1.0, mdot_th * 4000.0 / 7250.0, 1000.0)
	var dp_4600 := ExhaustValve.delta_p_pa(spec, 4600.0, 1.0, mdot_th * 4600.0 / 7250.0, 1000.0)
	check(dp_4600 < dp_4000, "G2: drop decreases across the opening branch")

	# ---- G3: 4-2-1 + cat +10 mm + can -38% volume (press E10) ----
	var layout := ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))
	check(_kind_count(layout, "secondary") == 2, "G3: 4-2-1 has two secondaries")
	check(_kind_count(layout, "collector") == 1 and _kind_count(layout, "catalyst") == 1, "G3: one collector, one catalyst")
	var cat := _pipe_of(layout, "catalyst")
	check(absf(cat.length_m() - 0.165) < 0.001, "G3: catalyst length %.4f m, want 0.165 (155+10 mm)" % cat.length_m())
	var muff := _pipe_of(layout, "muffler")
	var r_max := 0.0
	for r in muff.outer_radii():
		r_max = maxf(r_max, r)
	check(absf(r_max - 0.433) < 0.002, "G3: can radius %.3f scene, want 0.433 (86.6 mm dia)" % r_max)
	check(absf(muff.length_m() - 0.38) < 0.002, "G3: can length %.4f m, want 0.38" % muff.length_m())
	# scene unit = 0.1 m; length_m() already returns metres
	var v82 := PI * pow(r_max * 0.1, 2) * muff.length_m()
	var v_stock := PI * pow(ExhaustLayout.MUFFLER_R * 0.1, 2) * 0.38
	check(absf(v82 / v_stock - 0.62) < 0.01, "G3: can volume ratio %.3f, want 0.62 (-38%%)" % (v82 / v_stock))
	# other bikes keep the generic can and cat (overrides default to 0)
	for id in OTHER_BIKES:
		var other := _spec(id)
		check(not other.exhaust_valve and other.catalyst_length_mm == 0.0 and other.muffler_diameter_mm == 0.0 and other.muffler_length_mm == 0.0, "G3: %s carries no SC82 overrides" % id)
		var ol := ExhaustLayout.build(other)
		var om := _pipe_of(ol, "muffler")
		var or_max := 0.0
		for r in om.outer_radii():
			or_max = maxf(or_max, r)
		check(absf(or_max - ExhaustLayout.MUFFLER_R) < 0.001, "G3: %s muffler stays generic" % id)

	# ---- G4: runner 0.132 m = 0.117 + 15 mm funnel revert (E22); port-volume consistency (E6) ----
	check(absf(spec.runner_length_m - 0.132) < 0.0005, "G4: runner length %.3f m, want 0.132" % spec.runner_length_m)
	var ratio := pow(52.0 / 48.0, 2) * (0.117 / 0.158)
	check(absf(ratio - 0.87) < 0.005, "G4: implied port-volume ratio %.3f, want 0.87 (-13%%)" % ratio)

	# ---- metadata: G2-G4 labelled ESTIMATE with a derivation; G1 documents the derived-but-held
	# cam card and the idle-stall evidence. No curve-fitting language anywhere. ----
	var f := FileAccess.open("res://assets/engines/%s.json" % ID, FileAccess.READ)
	check(f != null, "metadata: preset file opens")
	if f != null:
		var data: Dictionary = JSON.parse_string(f.get_as_text())
		var est: Dictionary = data.get("metadata", {}).get("estimates", {})
		check(int(data.get("metadata", {}).get("revision", 0)) >= 2, "metadata: revision is at least 2")
		for gap in ["G2_exhaust_valve", "G3_exhaust_geometry", "G4_runner_length"]:
			var text := str(est.get(gap, ""))
			check(text.begins_with("ESTIMATE"), "metadata: %s labelled ESTIMATE" % gap)
			check(not text.contains("to match"), "metadata: %s has no curve-fitting language" % gap)
		var g1 := str(est.get("G1_cam_card", ""))
		check(g1.begins_with("MODELLING GAP"), "metadata: G1 labelled MODELLING GAP (derived, not shipped)")
		check(g1.contains("HRC-2024") and g1.contains("STALLS") and g1.contains("28.5"), "metadata: G1 documents derivation + idle stall + SC77 street overlap")
		check(not g1.contains("to match"), "metadata: G1 has no curve-fitting language")

	print("fireblade_estimate_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
