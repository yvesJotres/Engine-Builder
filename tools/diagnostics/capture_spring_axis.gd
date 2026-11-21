extends SceneTree

# t_8df973b9 evidence capture: per-bank closeups of the valve springs vs their stems,
# at top-of-lift and at closed, 16:9. Run WINDOWED (headless has no framebuffer):
#   godot --path . -s res://tools/diagnostics/capture_spring_axis.gd -- <preset>
# One shot per bank group (cylinders whose bank leans +alpha vs -alpha; upright
# engines give one group). Also logs a world-axis angle, axis-line offset and
# radial-band check for every spring at both states; exits non-zero on any skew.
# Output: tools/diagnostics/out/spring_<preset>_<state>_<group>.png

const OUT_DIR := "res://tools/diagnostics/out"

var _fails := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id := "honda_cbr1000rrr_sp"
	if args.size() > 0 and Presets.PRESETS.has(str(args[0])):
		id = str(args[0])
	root.size = Vector2i(1280, 720)
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		if key == "id":
			continue
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	model.name = "Engine"
	root.add_child(model)
	model.build(spec, id)
	await process_frame
	model.set_assembled_view(false) # inspection view: covers translucent, valvetrain readable
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.75, 0.82)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.current = true
	for item in [[Vector3(-32, 42, 0), 1.9], [Vector3(24, -135, 10), 0.8], [Vector3(70, 8, -20), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		root.add_child(lamp)
	var sprung := false
	for v in model._valves:
		if not v.springs.is_empty():
			sprung = true
	if not sprung:
		print("CAPTURE %s: no coil springs (desmo or two-stroke path), skipped" % id)
		quit(0)
		return
	# group cylinders by the sign of their bank lean; one shot per group per state
	var groups := {} # group name -> cyl index
	for i in model._banks.size():
		var a := model._banks[i].rotation.x
		var g := "upright" if absf(a) < 0.001 else ("bankA" if a > 0.0 else "bankB")
		if not groups.has(g):
			groups[g] = i
	var gnames: Array = groups.keys()
	gnames.sort()
	for g in gnames:
		var cyl: int = groups[g]
		var bank: Node3D = model._banks[cyl]
		var peak_phi := 0.0
		var lift_best := -INF
		for v in model._valves:
			if v.cyl != cyl or not v.intake:
				continue
			var prof: Dictionary = model._cam_profiles[v.profile]
			var ns := float(prof.ride_lift.size() - 1)
			for i in int(ns):
				if prof.ride_lift[i] > lift_best:
					lift_best = prof.ride_lift[i]
					peak_phi = 720.0 * float(i) / ns
		var centre := Vector3.ZERO
		var m := 0
		for v in model._valves:
			if v.cyl != cyl:
				continue
			for sp in v.springs:
				centre += sp.node.global_position
				m += 1
		centre /= float(m)
		var eye := centre + (bank.global_transform.basis * Vector3(0.6, 1.0, 1.25)).normalized() * 1.45
		for pair in [["closed", fposmod(300.0 - model._pin_phase[cyl], 720.0)], ["lift", fposmod(peak_phi - model._pin_phase[cyl], 720.0)]]:
			model.update_crank(pair[1])
			await _shoot(cam, eye, centre, "%s/spring_%s_%s_%s.png" % [OUT_DIR, id, pair[0], g])
	# numeric log: axis angle, axis-line offset and radial band for every spring, both states
	for v in model._valves:
		var prof2: Dictionary = model._cam_profiles[v.profile]
		var peak_crank := 0.0
		var best := -INF
		for i in prof2.ride_lift.size():
			if prof2.ride_lift[i] > best:
				best = prof2.ride_lift[i]
				peak_crank = fposmod(720.0 * float(i) / float(prof2.ride_lift.size() - 1) - model._pin_phase[v.cyl], 720.0)
		for pair in [["closed", fposmod(300.0 - model._pin_phase[v.cyl], 720.0)], ["lift", peak_crank]]:
			model.update_crank(pair[1])
			var xf: Transform3D = v.node.global_transform
			var va: Vector3 = xf.basis.y.normalized()
			var origin: Vector3 = xf.origin
			for sp in v.springs:
				var sa: Vector3 = sp.node.global_transform.basis.x.normalized()
				var ang := rad_to_deg(va.angle_to(sa))
				if ang > 90.0:
					ang = 180.0 - ang
				var dvec: Vector3 = sp.node.global_position - origin
				var off: float = (dvec - va * dvec.dot(va)).length()
				var sxf: Transform3D = sp.node.global_transform
				var band_lo := INF
				var band_hi := -INF
				for surf in sp.node.mesh.get_surface_count():
					var varr: PackedVector3Array = sp.node.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]
					for p in varr:
						var d: Vector3 = sxf * p - origin
						var rad := (d - va * d.dot(va)).length()
						band_lo = minf(band_lo, rad)
						band_hi = maxf(band_hi, rad)
				var want_r: float = float(sp.node.scale.y) * 0.03
				var wire: float = float(sp.node.scale.y) * 0.004
				var out: float = maxf(band_hi - (want_r + wire), (want_r - wire) - band_lo)
				print("SPRING %s %s %s crank=%.0f ang=%.4f deg off=%.6f m band_outside=%.6f m" % [id, pair[0], String(sp.node.name), pair[1], ang, off, out])
				if ang > 0.01 or off > 0.0001 or out > 0.0005:
					_fails += 1
	print("AXIS-CHECK %s: %s (%d fails)" % [id, "PASS" if _fails == 0 else "FAIL", _fails])
	if _fails > 0:
		quit(1)
	else:
		quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 8:
		await process_frame
	var image := root.get_texture().get_image()
	var result := image.save_png(ProjectSettings.globalize_path(path))
	print("CAPTURE %s size=%dx%d status=%d" % [path, image.get_width(), image.get_height(), result])
