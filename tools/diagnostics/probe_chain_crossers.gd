extends SceneTree

# Lists every drivetrain or chassis mesh whose origin sits near the R1M chain run, so the part that crosses the chain can be named.
# Run headless: godot --headless --path . -s res://tools/diagnostics/probe_chain_crossers.gd


func _init() -> void:
	var preset_id := "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset_id)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), Vector3.INF,
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	var chain := dt.find_child("ChainSlider", true, false) as Node3D
	var centre := chain.global_position
	print("PROBE centre %s" % str(centre))
	for node in dt.find_children("*", "MeshInstance3D", true, false):
		var n := node as MeshInstance3D
		var d := n.global_position.distance_to(centre)
		if d < 2.5:
			var size := n.mesh.get_aabb().size if n.mesh != null else Vector3.ZERO
			print("PROBE %s dist=%.2f pos=%s size=%s" % [n.get_path(), d, str(n.global_position), str(size)])
	quit(0)
