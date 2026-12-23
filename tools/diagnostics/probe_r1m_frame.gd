extends SceneTree

# Probe: does the R1M's deltabox frame get built, and where is it? Run:
#   godot --headless --path . -s res://tools/diagnostics/probe_r1m_frame.gd
# Builds the drivetrain the same way capture_config.gd does, then prints the Chassis node's children and the frame's bounds.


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
	var chassis := dt.find_child("Chassis", true, false)
	print("PROBE frame_style=%s chassis_found=%s" % [spec.frame_style, str(chassis != null)])
	if chassis == null:
		quit(1)
		return
	var aabb := AABB()
	var first := true
	var count := 0
	var visible_count := 0
	for child in chassis.get_children():
		count += 1
		if (child as Node3D).visible:
			visible_count += 1
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var box: AABB = (child as Node3D).transform * (child as MeshInstance3D).mesh.get_aabb()
			aabb = box if first else aabb.merge(box)
			first = false
	print("PROBE chassis_children=%d visible=%d mesh_bounds_pos=%s mesh_bounds_size=%s" % [count, visible_count, str(aabb.position), str(aabb.size)])
	quit(0)
