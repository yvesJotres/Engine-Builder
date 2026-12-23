extends SceneTree


func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	Cylinder.use_native = not ("gd" in a)
	var spec := DynoRunner.spec_for(a[0])
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = false
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var d := DynoTest.new()
	d.start(spec, sim)
	var last := ""
	for i in 176:
		if not d.active():
			break
		d.advance(1.0 / 60.0, sim, spec, 1.0, true)
		var s := str(d.get("state")) + str(d.get("status"))
		if (i >= 60 and i < 175 and i % 3 == 0) or s != last:
			print("%.1f s state %s rpm %.0f lambda %s map %.0f" % [i / 60.0, s + " thr %.2f pull %.2f eng %.2f run %s trq %.1f byp %s" % [d._sent_throttle, d._sent_clutch, sim.clutch_engage, sim.running, float(sim.get("torque") if sim.get("torque") != null else 0.0), str(sim.ecu.get("bypass"))], sim.rpm, str(sim.get("lambda_value")), sim.get("map_pa") if sim.get("map_pa") != null else -1.0])
		last = s
	print(d.result().keys(), d.result().get("error"), d.result().get("status"), d.result().get("message"))
	quit()
