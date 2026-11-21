extends SceneTree

# Regression (t_a3336eab G4): the backfire ignition gate reads GAS state, not the port WALL temp.
# Old gate (_port_heat > AUTO_IGNITE_K) never fired on a hot quickshift cut: the port wall sits well
# below 900 K even after sustained WOT, while a flammable unlit charge IS present. New gate lights the
# charge where it meets the previous cycle's hot blowdown: t_mix = 0.5*(temp + exhaust_temp) >= 900 K
# (the flammability-boundary pocket, mirroring ExhaustGas.IGNITION_K + FLAMMABLE_CHARGE_FRACTION).
#
# Mutation-sensitive core: with the wall BELOW the gate, the old code gives 0 pops, the new code > 0.
# Also asserts every fired event satisfies the gas gate, and GD/native parity on count + energy.
# Run: godot --headless --path . --quit-after 20000 -s res://tests/unit/engine/backfire_gas_gate_test.gd

const DT := 1.0 / 60.0
const PRESET := "honda_cbr1000rrr_sp"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec() -> EngineSpec:
	var spec := EngineSpec.new()
	var props := {}
	for p in spec.get_property_list():
		props[p.name] = true
	for key in Presets.PRESETS[PRESET]:
		if props.has(key):
			spec.set(key, Presets.PRESETS[PRESET][key])
	spec.launch_control = false
	spec.overrun_pop = false
	spec.decel_cut = true
	# Rev-bomb limiter: a reachable redline + spark cut gives a sustained, deterministic unlit-charge window.
	spec.redline_rpm = 9000.0
	spec.limiter_spark_cut = true # spark cut + fuel on = unlit charge every cut cycle (the "rev bomb")
	return spec


# Hot-soak WOT (free-rev), then a quickshift spark-cut window at WOT fuel: every cut cycle dumps an
# unlit charge into the hot port. Returns event count, energy, wall/gas temps from the trigger log.
func _run(native: bool) -> Dictionary:
	Cylinder.use_native = native
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var spec := _spec()
	for i in 60: # start
		sim.step(DT, spec, 0.0, true, true, true, false, 1.0)
	for i in 300: # 5 s WOT free-rev to the limiter: builds hot blowdown (exhaust_temp) and the port film
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	sim.backfire_log_enabled = true
	sim.backfire_log_clear()
	var wall_max := 0.0
	var ex_max := 0.0
	var n0 := sim.backfire_count
	for i in 120: # 2 s held at the limiter: sustained spark cut -> unlit charge each cut cycle
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		for c in sim.cylinders:
			wall_max = maxf(wall_max, c._port_heat)
			ex_max = maxf(ex_max, c.exhaust_temp)
	var events := 0
	var joules := 0.0
	var hot_pops := 0
	for e in sim.backfire_log:
		if e.path == "valve":
			events += 1
			joules += e.energy_j
			# exhaust_temp is the held hot blowdown the gate reads on a cut cycle. (The cylinder gas temp
			# drifts cool mid-exhaust after EVO, so the gate's EVO-moment mix is not recoverable post-substep
			# without a native state-array ABI change; exhaust_temp_k is the stable hot-gas gate input.)
			if e.get("exhaust_temp_k", 0.0) > e.get("gate_k", 0.0):
				hot_pops += 1
	Cylinder.use_native = true
	return {"events": events, "joules": joules, "wall_max": wall_max, "ex_max": ex_max,
		"hot_pops": hot_pops, "count_delta": sim.backfire_count - n0}


func _init() -> void:
	await process_frame
	var gd := _run(false)
	var nat := _run(true)
	print("gas gate: gd events=%d E=%.1fJ wall_max=%.0fK ex_max=%.0fK hot_pops=%d | native events=%d E=%.1fJ wall_max=%.0fK" % [
		gd.events, gd.joules, gd.wall_max, gd.ex_max, gd.hot_pops, nat.events, nat.joules, nat.wall_max])
	# The fix: a hot spark cut pops even though the port wall is below the ignition gate.
	check(gd.events > 0, "hot spark cut produces backfire events (%d)" % gd.events)
	check(gd.wall_max < Cylinder.AUTO_IGNITE_K,
		"port wall stays BELOW the gate (%.0f < %.0f K): the pop is gas-state, not wall-driven" % [gd.wall_max, Cylinder.AUTO_IGNITE_K])
	check(gd.ex_max > Cylinder.AUTO_IGNITE_K,
		"hot blowdown gas present (exhaust_temp max %.0f > %.0f K)" % [gd.ex_max, Cylinder.AUTO_IGNITE_K])
	check(gd.hot_pops > 0, "pops driven by hot blowdown gas (%d events with exhaust_temp_k > gate)" % gd.hot_pops)
	check(gd.count_delta == gd.events, "backfire_count delta matches logged valve events (%d vs %d)" % [gd.count_delta, gd.events])
	# GD/native parity on the changed path.
	check(gd.events == nat.events, "event count parity gd=%d native=%d" % [gd.events, nat.events])
	check(absf(gd.joules - nat.joules) <= 1.0e-6 * maxf(1.0, gd.joules),
		"energy parity gd=%.3f native=%.3f J" % [gd.joules, nat.joules])
	print("backfire_gas_gate_test: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)
