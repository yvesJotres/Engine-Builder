extends SceneTree

# Regression (t_a3336eab G1): the port-wall fuel film must evaporate THROUGH a fuel cut, not freeze.
# Aquino x-tau: evaporation is driven by port conditions, not by the injector pulse. The old _fuel_charge
# early-returned on limiter_cut, so a wet manifold stayed wet forever on decel and contributed zero HC.
# On the old code film_sum_after ~= film_sum_before (frozen) -> the drain assertion fails. Also checks GD/native parity.
# Run: godot --headless --path . --quit-after 6000 -s res://tests/unit/engine/film_cut_drain_test.gd

const DT := 1.0 / 60.0
const PRESET := "honda_cbr150r"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec() -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[PRESET].keys():
		spec.set(key, Presets.PRESETS[PRESET][key])
	spec.decel_cut = true # stock closed-throttle fuel cut
	spec.overrun_pop = false
	spec.launch_control = false
	return spec


func _film_sum(sim: EngineSim) -> float:
	var s := 0.0
	for c in sim.cylinders:
		s += c.film_kg
	return s


# Returns [film_after_WOT, film_after_cut].
func _run(native: bool) -> Array:
	Cylinder.use_native = native
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var spec := _spec()
	for i in 60: # start
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
	for i in 150: # wide open: spray builds the port film
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	var wet := _film_sum(sim)
	for i in 90: # snap shut: fuel cut, film must evaporate away
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	var dry := _film_sum(sim)
	Cylinder.use_native = true
	return [wet, dry]


func _init() -> void:
	await process_frame
	var gd := _run(false)
	var nat := _run(true)
	print("film WOT->cut: gd wet=%s dry=%s | native wet=%s dry=%s" % [str(gd[0]), str(gd[1]), str(nat[0]), str(nat[1])])
	check(gd[0] > 1.0e-6, "WOT builds a port film (%s kg)" % str(gd[0]))
	check(gd[1] < gd[0] * 0.5, "the film drains through the fuel cut instead of freezing (%s -> %s kg)" % [str(gd[0]), str(gd[1])])
	check(gd[1] >= 0.0, "film never goes negative (%s kg)" % str(gd[1]))
	# GD/native parity on the changed path
	check(absf(gd[0] - nat[0]) <= 1.0e-9 * maxf(1.0, gd[0]), "wet film parity gd=%s native=%s" % [str(gd[0]), str(nat[0])])
	check(absf(gd[1] - nat[1]) <= 1.0e-9 * maxf(1.0, gd[1]), "drained film parity gd=%s native=%s" % [str(gd[1]), str(nat[1])])
	print("film_cut_drain_test: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)