extends SceneTree

# Backfire trigger instrumentation probe (t_19310ef6). Measurement ONLY: no audio render (that is
# t_ff52f299's card), no physics change. Drives the sim directly through the same three scripted decel
# scenarios as tools/probe_backfire.gd and dumps the substep-resolved trigger log that engine_sim.gd
# now records (backfire_log / backfire_hc_log, gated by backfire_log_enabled):
#
#   lift      WOT to ~9000 rpm in 3rd, hot-soak, hard lift to 0 throttle, 3.0 s window
#   upshift   WOT to ~8000 rpm in 3rd, hot-soak, QS upshift to 4th at WOT, 1.5 s window
#   downshift WOT to ~7000 rpm in 3rd, hot-soak, clutch-in + blip + 2nd request, clutch out, 2.0 s window
#
# Per event: sim time, inter-event interval, trigger path, cylinder, rpm, energy J, HC charge mass and
# heat available at the trigger, gate state. Per unlit handoff (fired or not): HC mass available.
#
# Run: PROBE_TAG=instr godot --headless --path . --quit-after 100000 -s res://tools/probe_backfire_log.gd
# Env: PROBE_ONLY=lift|upshift|downshift, PROBE_PIPE=0 (live path only), PROBE_POP=1 (overrun_pop diagnostic).
# Writes reports/backfire/<tag>_<scenario>[_pipe]_trigger.csv + _hc.csv + _frames.csv + <tag>_trigger_summary.log.

const ENGINE_SIM := preload("res://scripts/sim/engine_sim.gd")
const ENGINE_SPEC := preload("res://scripts/sim/engine_spec.gd")
const PRESETS := preload("res://scripts/presets/presets.gd")

const DT := 1.0 / 60.0
const OUT_DIR := "res://reports/backfire/"
const BIKE := "honda_cbr1000rrr_sp"

var tag := "instr"
var log_lines: Array = []


func _init() -> void:
	tag = OS.get_environment("PROBE_TAG")
	if tag == "":
		tag = "instr"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	say("probe_backfire_log tag=%s bike=%s native=%s use_native=%s pop=%s" % [
		tag, BIKE, str(Cylinder.native_available), str(Cylinder.use_native), OS.get_environment("PROBE_POP")])
	var only := OS.get_environment("PROBE_ONLY")
	var pipe_too := OS.get_environment("PROBE_PIPE") != "0"
	if only == "" or only == "lift":
		run_scenario("lift", 9000.0, 3.0)
		if pipe_too:
			run_scenario("lift", 9000.0, 3.0, true)
	if only == "" or only == "upshift":
		run_scenario("upshift", 8000.0, 1.5)
		if pipe_too:
			run_scenario("upshift", 8000.0, 1.5, true)
	if only == "" or only == "downshift":
		run_scenario("downshift", 7000.0, 2.0)
		if pipe_too:
			run_scenario("downshift", 7000.0, 2.0, true)
	var f := FileAccess.open(OUT_DIR + tag + "_trigger_summary.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	quit(0)


func say(s: String) -> void:
	print(s)
	log_lines.append(s)


func make_spec() -> EngineSpec:
	var spec := ENGINE_SPEC.new()
	var preset: Dictionary = PRESETS.PRESETS[BIKE]
	var props := {}
	for p in spec.get_property_list():
		props[p.name] = true
	for key in preset:
		if props.has(key):
			spec.set(key, preset[key])
	spec.launch_control = false
	if OS.get_environment("PROBE_POP") == "1":
		spec.overrun_pop = true # diagnostic: keep fuelling rich on the overrun (the model's decel-pop strategy)
	return spec


# Same spin-up as tools/probe_backfire.gd: start, idle, launch 1st, light-throttle walk to 3rd, WOT pull.
func spin_up(spec: EngineSpec, sim: EngineSim, rpm_target: float) -> bool:
	var t := 0.0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.2) and t < 12.0:
		sim.step(DT, spec, 0.0, true, true, true, false, 1.0)
		t += DT
	if not sim.running:
		say("  engine did not start")
		return false
	for i in int(0.35 / DT):
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
	sim.gear.gear = 1
	for i in int(0.9 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	if not sim.running:
		say("  stalled at launch, rpm %.0f" % sim.rpm)
		return false
	say("  launch ok: rpm %.0f speed %.2f" % [sim.rpm, sim.speed])
	var shift_rpm := 0.45 * spec.redline_rpm
	for g in range(2, 4):
		t = 0.0
		while sim.rpm < shift_rpm and t < 25.0:
			sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
			t += DT
			if not sim.running:
				say("  STALLED in gear %d pull at rpm %.0f" % [g - 1, sim.rpm])
				return false
		for i in 6:
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		sim.gear.gear = g
		for i in 12:
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		if sim.gear.gear != g:
			say("  upshift to %d refused" % g)
			return false
		say("  gear %d engaged: rpm %.0f speed %.2f running %s" % [g, sim.rpm, sim.speed, str(sim.running)])
	t = 0.0
	var last_log := 0.0
	while sim.rpm < rpm_target and t < 60.0:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		t += DT
		if t - last_log >= 2.0:
			last_log = t
			say("  pull t=%.1f rpm %.0f speed %.2f running %s" % [t, sim.rpm, sim.speed, str(sim.running)])
		if not sim.running:
			say("  STALLED during pull at t=%.1f rpm %.0f speed %.2f" % [t, sim.rpm, sim.speed])
			break
	# hot-soak: 2 s WOT so the port walls are as hot as this engine gets
	for i in int(2.0 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	if sim.rpm < rpm_target * 0.97:
		say("  pull short: rpm %.0f / %.0f after %.1f s, speed %.1f m/s, gear %d, running %s" % [
			sim.rpm, rpm_target, t, sim.speed, sim.gear.gear, str(sim.running)])
	return sim.rpm >= rpm_target * 0.97


func run_scenario(name: String, rpm_target: float, window: float, pipe := false) -> void:
	var label := tag + "_" + name + ("_pipe" if pipe else "")
	say("== %s (target %.0f rpm, window %.1f s, %s path) ==" % [label, rpm_target, window, "pipe-solver" if pipe else "live"])
	var spec := make_spec()
	var sim := ENGINE_SIM.new()
	sim.audio_enabled = false
	sim.backfire_log_enabled = true # instrumentation on: records only, feeds nothing back
	if pipe:
		sim.exhaust_solver = true
		sim.physics_dt = 1.0 / 3600.0
	sim.fuel.set_kind(spec.fuel)
	if not spin_up(spec, sim, rpm_target):
		say("  SPIN-UP FAILED")
		return
	var port_heat := 0.0
	for c in sim.cylinders:
		port_heat = maxf(port_heat, c._port_heat)
	say("  pre-window: rpm %.0f, speed %.1f m/s, gear %d, port_heat %.0f K (gate %.0f K), film %s kg/cyl" % [
		sim.rpm, sim.speed, sim.gear.gear, port_heat, Cylinder.AUTO_IGNITE_K, sci(sim.cylinders[0].film_kg)])

	# window start: drop the spin-up records, rebase the clock, snapshot the cumulative counters
	sim.backfire_log_clear()
	var t_base := sim.backfire_log_t
	var unlit_kg0 := sim.unlit_kg_total
	var unlit_j0 := sim.unlit_j_total
	var count0 := sim.backfire_count

	var frames_csv := FileAccess.open(OUT_DIR + label + "_frames.csv", FileAccess.WRITE)
	frames_csv.store_string("t,rpm,throttle,gear,clutch,overrun,backfire_count,unlit_kg_total,unlit_j_total,film_kg_sum,port_heat_max\n")

	# scenario action (identical to tools/probe_backfire.gd)
	var throttle := 0.0
	var clutch := false
	if name == "upshift":
		throttle = 1.0
		sim.ecu.trigger_quickshifter(spec)
		sim.gear.gear = 4
	elif name == "downshift":
		clutch = true
		sim.ecu.trigger_quickshifter_downshift(spec)
		sim.gear.gear = 2

	var t := 0.0
	var rpm_min := sim.rpm
	var rpm_max := sim.rpm
	while t < window:
		if name == "downshift" and t > 0.35:
			clutch = false
		sim.step(DT, spec, throttle, true, false, clutch, false, 1.0)
		t += DT
		rpm_min = minf(rpm_min, sim.rpm)
		rpm_max = maxf(rpm_max, sim.rpm)
		var film_sum := 0.0
		var ph := 0.0
		for c in sim.cylinders:
			film_sum += c.film_kg
			ph = maxf(ph, c._port_heat)
		frames_csv.store_string("%.4f,%.1f,%.2f,%d,%.3f,%d,%d,%s,%.2f,%s,%.0f\n" % [
			t, sim.rpm, throttle, sim.gear.gear, sim.clutch_engage, int(sim.ecu.overrun()),
			sim.backfire_count, sci(sim.unlit_kg_total), sim.unlit_j_total, sci(film_sum), ph])
	frames_csv.close()

	# per-event trigger log (substep resolution)
	var ev_csv := FileAccess.open(OUT_DIR + label + "_trigger.csv", FileAccess.WRITE)
	ev_csv.store_string("t,gap_s,path,cyl,rpm,energy_j,hc_charge_kg,hc_heat_j,port_heat_k,gate_k,mix_k,charge_temp_k,exhaust_temp_k,lambda,overrun,spark_cut,fuel_cut,unlit_kg_total,unlit_j_total,t_end\n")
	var energies: Array = []
	var gaps: Array = []
	var e_total := 0.0
	for e in sim.backfire_log:
		var t_end: float = e.get("t_end", e.t)
		ev_csv.store_string("%.6f,%.6f,%s,%d,%.0f,%.3f,%s,%.3f,%.1f,%.1f,%.1f,%.1f,%.1f,%.3f,%d,%d,%d,%s,%.2f,%.6f\n" % [
			e.t - t_base, e.gap_s, e.path, e.cyl, e.rpm, e.energy_j, sci(e.hc_charge_kg), e.hc_heat_j,
			e.get("port_heat_k", 0.0), e.get("gate_k", 0.0), e.get("mix_k", 0.0), e.get("charge_temp_k", 0.0), e.get("exhaust_temp_k", 0.0),
			e.get("lambda", 0.0),
			int(e.get("overrun", false)), int(e.get("spark_cut", false)), int(e.get("fuel_cut", false)),
			sci(e.unlit_kg_total), e.unlit_j_total, t_end - t_base])
		energies.append(e.energy_j)
		e_total += e.energy_j
		if e.gap_s >= 0.0:
			gaps.append(e.gap_s)
	ev_csv.close()

	# per-cycle HC handoffs (available mass, fired or not)
	var hc_csv := FileAccess.open(OUT_DIR + label + "_hc.csv", FileAccess.WRITE)
	hc_csv.store_string("t,cyl,rpm,hc_charge_kg,hc_heat_j,ignited,port_heat_k,gate_k,mix_k,charge_temp_k,exhaust_temp_k,lambda,overrun,spark_cut,fuel_cut\n")
	var hc_kg_sum := 0.0
	var hc_j_sum := 0.0
	var hc_n := 0
	var hc_ignited := 0
	var ph_min := 1.0e9
	var ph_max := 0.0
	for h in sim.backfire_hc_log:
		hc_csv.store_string("%.6f,%d,%.0f,%s,%.3f,%d,%.1f,%.1f,%.1f,%.1f,%.1f,%.3f,%d,%d,%d\n" % [
			h.t - t_base, h.cyl, h.rpm, sci(h.hc_charge_kg), h.hc_heat_j, int(h.ignited),
			h.port_heat_k, h.gate_k, h.get("mix_k", 0.0), h.get("charge_temp_k", 0.0), h.get("exhaust_temp_k", 0.0),
			h.lambda, int(h.overrun), int(h.spark_cut), int(h.fuel_cut)])
		hc_kg_sum += h.hc_charge_kg
		hc_j_sum += h.hc_heat_j
		hc_n += 1
		hc_ignited += int(h.ignited)
		ph_min = minf(ph_min, h.port_heat_k)
		ph_max = maxf(ph_max, h.port_heat_k)
	hc_csv.close()

	say("  events %d (count delta %d) | E total %.1f J, range %s | gaps %s | rpm %.0f..%.0f" % [
		sim.backfire_log.size(), sim.backfire_count - count0, e_total, range_str(energies), gap_str(gaps), rpm_min, rpm_max])
	say("  HC handoffs %d (%d ignited): charge %s kg, heat %.1f J | port wall at handoff %s | unlit dkg %s dJ %.1f" % [
		hc_n, hc_ignited, sci(hc_kg_sum), hc_j_sum,
		("%.0f..%.0f K" % [ph_min, ph_max]) if hc_n > 0 else "n/a",
		sci(sim.unlit_kg_total - unlit_kg0), sim.unlit_j_total - unlit_j0])


func range_str(a: Array) -> String:
	if a.is_empty():
		return "n/a"
	var lo: float = a[0]
	var hi: float = a[0]
	for v in a:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return "%.1f..%.1f J" % [lo, hi]


func gap_str(a: Array) -> String:
	if a.is_empty():
		return "n/a"
	var lo: float = a[0]
	var hi: float = a[0]
	var mean := 0.0
	for v in a:
		lo = minf(lo, v)
		hi = maxf(hi, v)
		mean += v
	mean /= a.size()
	return "%.1f..%.1f ms (mean %.1f, n=%d)" % [lo * 1000.0, hi * 1000.0, mean * 1000.0, a.size()]


func sci(x: float) -> String:
	return String.num_scientific(x)