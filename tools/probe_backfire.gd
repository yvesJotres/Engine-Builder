extends SceneTree

# Backfire realism measurement probe (t_a3336eab). Drives the SIM directly (no app layer), three scripted
# decel scenarios on the Fireblade, logging every backfire event and rendering the audio the LIVE app
# synthesizes (mean-path blowdown + EngineSound.backfire pop overlay; exhaust_solver=false is the live
# four-stroke default). A fourth run renders the lift-off through the 1D pipe solver (exhaust_solver=true,
# the offline AudioRenderer path) so both audio paths are measured.
#
#   lift      WOT to ~9000 rpm in 3rd, hot-soak, hard lift to 0 throttle, 3.0 s window
#   upshift   WOT to ~8000 rpm in 3rd, hot-soak, QS upshift to 4th at WOT, 1.5 s window
#   downshift WOT to ~7000 rpm in 3rd, hot-soak, clutch-in + blip + 2nd request, clutch out, 2.0 s window
#
# Run: PROBE_TAG=before godot --headless --path . --quit-after 100000 -s res://tools/probe_backfire.gd
# Writes reports/backfire/<tag>_<scenario>.wav + _events.csv + _frames.csv, prints a summary table.

const ENGINE_SIM := preload("res://scripts/sim/engine_sim.gd")
const ENGINE_SPEC := preload("res://scripts/sim/engine_spec.gd")
const PRESETS := preload("res://scripts/presets/presets.gd")
const WAV_WRITER := preload("res://scripts/audio/wav_writer.gd")

const DT := 1.0 / 60.0
const RATE := 44100.0
const OUT_DIR := "res://reports/backfire/"
const BIKE := "honda_cbr1000rrr_sp"

var tag := "before"
var bike := BIKE
var log_lines: Array = []


func _init() -> void:
	tag = OS.get_environment("PROBE_TAG")
	if tag == "":
		tag = "before"
	if OS.get_environment("PROBE_BIKE") != "":
		bike = OS.get_environment("PROBE_BIKE")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	say("probe_backfire tag=%s bike=%s native=%s use_native=%s" % [tag, bike, str(Cylinder.native_available), str(Cylinder.use_native)])
	var only := OS.get_environment("PROBE_ONLY")
	if only == "" or only == "lift":
		run_scenario("lift", 9000.0, 3.0)
	if only == "" or only == "upshift":
		run_scenario("upshift", 8000.0, 1.5)
	if only == "" or only == "downshift":
		run_scenario("downshift", 7000.0, 2.0)
	if OS.get_environment("PROBE_PIPE") != "0":
		if only == "" or only == "lift":
			run_scenario("lift", 9000.0, 3.0, true)
		if only == "" or only == "upshift":
			run_scenario("upshift", 8000.0, 1.5, true)
		if only == "" or only == "downshift":
			run_scenario("downshift", 7000.0, 2.0, true)
	var f := FileAccess.open(OUT_DIR + tag + "_summary.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	quit(0)


func say(s: String) -> void:
	print(s)
	log_lines.append(s)


func make_spec() -> EngineSpec:
	var spec := ENGINE_SPEC.new()
	var preset: Dictionary = PRESETS.PRESETS[bike]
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


# Same spin-up as the dog-ring probe: start, idle, launch 1st, light-throttle walk to 3rd, WOT pull to target.
func spin_up(spec: EngineSpec, sim: EngineSim, rpm_target: float) -> bool:
	var t := 0.0
	# idle in neutral with the clutch IN, rev to ~4k, then ease the lever out over CLUTCH_ENGAGE_TIME (0.6 s
	# of slip): dropping a locked clutch on a stationary wheel lugs the Fireblade to a stall, as it should.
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
	# WOT walk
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
	# hot-soak: 2 s WOT so the port walls are glowing (the unlit charge catches above AUTO_IGNITE_K)
	for i in int(2.0 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	if sim.rpm < rpm_target * 0.97:
		say("  pull short: rpm %.0f / %.0f after %.1f s, speed %.1f m/s, gear %d, running %s" % [sim.rpm, rpm_target, t, sim.speed, sim.gear.gear, str(sim.running)])
	return sim.rpm >= rpm_target * 0.97


func run_scenario(name: String, rpm_target: float, window: float, pipe := false) -> void:
	var label := tag + "_" + name + ("_pipe" if pipe else "")
	say("== %s (target %.0f rpm, window %.1f s, %s path) ==" % [label, rpm_target, window, "pipe-solver" if pipe else "live"])
	var spec := make_spec()
	var sim := ENGINE_SIM.new()
	if pipe:
		sim.exhaust_solver = true
		sim.physics_dt = 1.0 / 3600.0
	sim.fuel.set_kind(spec.fuel)
	sim.backfire_log_enabled = true # substep per-event trigger log (true timing/energy, not frame-coalesced)
	if not spin_up(spec, sim, rpm_target):
		say("  SPIN-UP FAILED")
		return
	var port_heat := 0.0
	for c in sim.cylinders:
		port_heat = maxf(port_heat, c._port_heat)
	say("  pre-window: rpm %.0f, speed %.1f m/s, gear %d, port_heat %.0f K (ignite gate %.0f K), film %s kg/cyl" % [
		sim.rpm, sim.speed, sim.gear.gear, port_heat, Cylinder.AUTO_IGNITE_K, sci(sim.cylinders[0].film_kg)])

	var sound := EngineSound.new()
	sound.setup(spec, ExhaustLayout.build(spec))
	sound.audio_enabled = true
	var writer := WAV_WRITER.new()
	var wav_path := OUT_DIR + label + ".wav"
	var err := writer.open(wav_path, int(RATE), 2, 16)
	if err != "":
		say("  WAV open failed: " + err)
		return
	writer.write_header()

	var frames_csv := FileAccess.open(OUT_DIR + label + "_frames.csv", FileAccess.WRITE)
	frames_csv.store_string("t,rpm,throttle,gear,clutch,overrun,backfire_count,last_backfire_j,unlit_kg_total,unlit_j_total,film_kg_sum,port_heat_max,burned_j\n")
	var events_csv := FileAccess.open(OUT_DIR + label + "_events.csv", FileAccess.WRITE)
	events_csv.store_string("t,rpm,energy_j,gap_s,unlit_kg_total,unlit_j_total\n")

	# pre-roll: feed the sound 0.5 s of the hot state so the leveller sits where the app's would, not written
	var heard := sim.backfire_count
	var t := 0.0
	for i in int(0.5 / DT):
		feed(sim, spec, sound, 1.0, pipe)
		if sim.backfire_count != heard:
			heard = sim.backfire_count
			if not pipe:
				sound.backfire(sim.last_backfire_j)
		sound.render(int(RATE * DT))
		t += DT

	# scenario action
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

	var t0 := t
	var last_event_t := -1.0
	var n_events := 0
	var peak := 0.0
	var dc := 0.0
	var n_samples := 0
	var rpm_min := sim.rpm
	var rpm_max := sim.rpm
	var gaps: Array = []
	var energies: Array = []
	var unlit_at_window_start := sim.unlit_kg_total
	while t - t0 < window:
		if name == "downshift" and t - t0 > 0.35:
			clutch = false
		sim.step(DT, spec, throttle, true, false, clutch, false, 1.0)
		t += DT
		feed(sim, spec, sound, throttle, pipe)
		if sim.backfire_count != heard:
			var new_events := sim.backfire_count - heard
			heard = sim.backfire_count
			for k in new_events:
				n_events += 1
				var gap := -1.0 if last_event_t < 0.0 else t - last_event_t
				if gap >= 0.0:
					gaps.append(gap)
				energies.append(sim.last_backfire_j)
				events_csv.store_string("%.4f,%.0f,%.2f,%.4f,%s,%.2f\n" % [t - t0, sim.rpm, sim.last_backfire_j, gap, sci(sim.unlit_kg_total), sim.unlit_j_total])
				last_event_t = t
			if not pipe:
				sound.backfire(sim.last_backfire_j)
		var frames := sound.render(int(RATE * DT))
		writer.store_samples(frames)
		for f in frames:
			peak = maxf(peak, absf(f.x))
			dc += f.x
			n_samples += 1
		rpm_min = minf(rpm_min, sim.rpm)
		rpm_max = maxf(rpm_max, sim.rpm)
		var film_sum := 0.0
		var ph := 0.0
		for c in sim.cylinders:
			film_sum += c.film_kg
			ph = maxf(ph, c._port_heat)
		var burned: float = sim.exhaust.burned_j() if sim.exhaust != null else 0.0
		frames_csv.store_string("%.4f,%.1f,%.2f,%d,%.3f,%d,%d,%.2f,%s,%.2f,%s,%.0f,%.2f\n" % [
			t - t0, sim.rpm, throttle, sim.gear.gear, sim.clutch_engage, int(sim.ecu.overrun()),
			sim.backfire_count, sim.last_backfire_j, sci(sim.unlit_kg_total), sim.unlit_j_total, sci(film_sum), ph, burned])
	writer.finish()
	frames_csv.close()
	events_csv.close()
	# Substep trigger log: one row per backfire event with its own energy + gate inputs (true cycle timing).
	var trig_csv := FileAccess.open(OUT_DIR + label + "_trigger.csv", FileAccess.WRITE)
	trig_csv.store_string("t,path,cyl,rpm,energy_j,hc_charge_kg,mix_k,charge_temp_k,exhaust_temp_k,port_heat_k,gate_k,lambda,overrun,spark_cut,fuel_cut\n")
	for e in sim.backfire_log:
		trig_csv.store_string("%.5f,%s,%d,%.0f,%.2f,%s,%.1f,%.1f,%.1f,%.1f,%.1f,%.3f,%d,%d,%d\n" % [
			e.get("t", 0.0), e.get("path", ""), e.get("cyl", -1), e.get("rpm", 0.0), e.get("energy_j", 0.0),
			sci(e.get("hc_charge_kg", 0.0)), e.get("mix_k", 0.0), e.get("charge_temp_k", 0.0),
			e.get("exhaust_temp_k", 0.0), e.get("port_heat_k", 0.0), e.get("gate_k", 0.0),
			e.get("lambda", 0.0), int(e.get("overrun", false)), int(e.get("spark_cut", false)), int(e.get("fuel_cut", false))])
	trig_csv.close()
	sound.free()
	dc /= maxf(n_samples, 1)
	var gap_min := 0.0
	var gap_max := 0.0
	var gap_mean := 0.0
	if not gaps.is_empty():
		gap_min = gaps[0]
		gap_max = gaps[0]
		for g in gaps:
			gap_min = minf(gap_min, g)
			gap_max = maxf(gap_max, g)
			gap_mean += g
		gap_mean /= gaps.size()
	var e_min := 0.0
	var e_max := 0.0
	if not energies.is_empty():
		e_min = energies[0]
		e_max = energies[0]
		for e in energies:
			e_min = minf(e_min, e)
			e_max = maxf(e_max, e)
	say("  events %d in %.1f s | J range %.1f..%.1f | gaps %.0f..%.0f ms (mean %.0f) | rpm %.0f..%.0f | unlit dkg %s dJ %.1f | peak %.4f (%.1f dBFS) dc %s" % [
		n_events, window, e_min, e_max, gap_min * 1000.0, gap_max * 1000.0, gap_mean * 1000.0,
		rpm_min, rpm_max, sci(sim.unlit_kg_total - unlit_at_window_start), sim.unlit_j_total,
		peak, 20.0 * log(maxf(peak, 1.0e-12)) / log(10.0), sci(dc)])


func sci(x: float) -> String:
	return String.num_scientific(x)


# The live app's per-frame audio feed (main.gd): conditions, flow, intake, drive context.
func feed(sim: EngineSim, spec: EngineSpec, sound: EngineSound, throttle: float, pipe: bool) -> void:
	sound.rpm = sim.rpm
	sound.drive.update_from(sim, spec, throttle)
	sound.set_conditions(sim.o2_lambda(), sim.exhaust_temp_c(), sim.backpressure_pa())
	if pipe and sim.exhaust != null:
		sound.push_flow(sim.exhaust.take_flow())
	else:
		sound.push_flow(sim.take_blowdown())
	sound.push_intake_flow(sim.take_intake_flow())
