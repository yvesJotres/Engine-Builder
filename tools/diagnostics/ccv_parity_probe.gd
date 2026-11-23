extends SceneTree

# t_ad4aa02f round 2: find the FIRST field that diverges GD-vs-native on zx25r, per frame.
const FIELDS := ["phi", "mass", "temp", "pressure", "burn_energy_left", "burn_energy", "port_p", "runner_q",
	"exhaust_temp", "last_imep", "last_peak_pressure", "last_ca50", "last_burn_10_90", "last_fresh_kg",
	"last_ivc_temp", "last_residual_fraction", "last_lambda", "node_p", "_ccv_factor", "_ccv_sigma", "_ccv_state"]


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS["kawasaki_zx25r"]
	for key in p.keys():
		spec.set(key, p[key])
	var logs := []
	var gain := 0.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("gain="):
			gain = a.substr(5).to_float()
	for native in [false, true]:
		Cylinder.use_native = native
		var sim := EngineSim.new()
		var frames := []
		for i in 60:
			var starter := i < 90
			sim.step(1.0 / 60.0, spec, 0.0, true, starter, false, false, 1.0)
			if i == 0:
				for c in sim.cylinders:
					c.ccv_gain = gain # cylinders are built lazily on the first step
					c._cfg_dirty = true # native cfg caches gain; force repack
			var row := {"torque": sim.torque, "rpm": sim.rpm}
			for c in sim.cylinders:
				for f in FIELDS:
					row["c%d_%s" % [sim.cylinders.find(c), f]] = c.get(f)
			frames.append(row)
		logs.append(frames)
	Cylinder.use_native = true
	var first := {}
	for i in 60:
		for k in logs[0][i].keys():
			var a: float = logs[0][i][k]
			var b: float = logs[1][i][k]
			var tol := 1e-9 * maxf(1.0, maxf(absf(a), absf(b)))
			if absf(a - b) > tol and not first.has(k):
				first[k] = i
				print("frame %d %s: gd=%s native=%s diff=%s" % [i, k, str(a), str(b), str(a - b)])
	if first.is_empty():
		print("no divergence in 60 frames")
	quit(0)
