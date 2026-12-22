extends SceneTree

# Probe F (t_ab4b80a6): does the cost of ONE pumped main._process(1/60) frame grow with the crank speed, the way
# the exhaust-flow bin loop in gdextension/src/cylinder.cpp:346-350 predicts?
#
#   int first_bin = int(std::floor(p0 * EXHAUST_FLOW_BINS / 720.0f));
#   int last_bin  = int(std::floor(p1 * EXHAUST_FLOW_BINS / 720.0f));
#   for (int bin_index = first_bin; bin_index <= last_bin; bin_index++)   // trip count = (degrees advanced in the
#                                                                          # substep) / 8, per cylinder, per substep
#
# The degrees advanced per substep is sd = rpm * 6 * physics_dt, so the trip count is proportional to rpm with no
# clamp anywhere. This probe walks rpm up by orders of magnitude and prints the wall cost of each single frame, so
# the ramp is measured instead of argued. It prints the rpm BEFORE pumping: if a frame never returns, the last
# printed line names the rpm that killed it.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_bin_cost_t_ab4b80a6.gd

const MAIN := preload("res://scenes/main.tscn")

var _main: Node


func _init() -> void:
	_main = MAIN.instantiate()
	root.add_child(_main)
	for i in 10:
		await process_frame
	var sim = _main._sim
	print("boot: rpm=%s gear=%s cyl=%s pdt=%s" % [sim.rpm, sim.gear.gear, sim.cylinders.size(), sim.physics_dt])
	# light the engine and let it idle so the cylinder cycle code is in its normal teaching state, then force omega
	_main._ignition = true
	_main._touch_starter = true
	for i in 900:
		_main._process(1.0 / 60.0)
	_main._touch_starter = false
	print("cranked idle: rpm=%s running=%s" % [sim.rpm, sim.running])
	for rpm_target in [1.0e3, 1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, 1.0e10]:
		sim.rpm = rpm_target
		sim.omega = rpm_target * TAU / 60.0
		var sd: float = rpm_target * 6.0 * sim.physics_dt # crank degrees advanced per physics substep
		print("-> pump one frame: rpm=%s sd_deg_per_substep=%s bin_loop_trips_per_cyl_substep=%s" % [rpm_target, sd, sd / 8.0])
		var t0 := Time.get_ticks_msec()
		_main._process(1.0 / 60.0)
		var cost := Time.get_ticks_msec() - t0
		print("<- frame cost %s ms; rpm after=%s running=%s" % [cost, sim.rpm, sim.running])
	print("PROBE F2 DONE")
	quit(0)
