extends SceneTree

# Pipe-to-pipe clearance of one preset's exhaust: for every pair of pipes that do not feed each other, the smallest gap
# between their walls (centreline distance minus both radii, scene units; negative = the pipes pass through each other).
#   godot --headless --path . -s res://tools/diagnostics/pipe_clearance.gd -- <preset_id>



func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset_id := str(args[0])

	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])

	# build the bike the way main.gd does, so the layout's routing matches the one in game
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec)
	var tank := FuelTankModel.new()
	get_root().add_child(tank)
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle)
	var exhaust := Exhaust.new()
	get_root().add_child(exhaust)
	exhaust.build(layout, null)

	var worst := 1e9
	var who := ""
	for i in layout.pipes.size():
		for j in range(i + 1, layout.pipes.size()):
			var a: ExhaustLayout.Pipe = layout.pipes[i]
			var b: ExhaustLayout.Pipe = layout.pipes[j]
			if a.feeders.has(j) or b.feeders.has(i):
				continue
			# pipes that merge into the same junction touch there by design, so only the upstream 70% of two such pipes counts
			var share := a.pts[-1].distance_to(b.pts[-1]) < 0.05
			var na := int(a.pts.size() * 0.7) if share else a.pts.size()
			var nb := int(b.pts.size() * 0.7) if share else b.pts.size()
			for ka in na:
				for kb in nb:
					var gap := a.pts[ka].distance_to(b.pts[kb]) - a.outer_radii()[ka] - b.outer_radii()[kb]
					if gap < worst:
						worst = gap
						who = "%s / %s at a=%s b=%s ka=%d/%d" % [a.name, b.name, a.pts[ka], b.pts[kb], ka, a.pts.size()]
	print("CLEARANCE %s %.3f %s" % [preset_id, worst, who])
	quit(0)
