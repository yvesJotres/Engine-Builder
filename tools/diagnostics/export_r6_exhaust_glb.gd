extends SceneTree

# Export the current procedural R6 exhaust as a GLB, for Blender authoring/refinement against the KFM, Upgarage
# and 2017-press references. This is an export of the game geometry, not a replacement asset.
#   godot --headless --path . -s res://tools/diagnostics/export_r6_exhaust_glb.gd

const PRESET := "yamaha_yzf_r6"
const OUT := "res://tools/blender/out/r6_exhaust_current.glb"


func _init() -> void:
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[PRESET]
	for key in preset.keys():
		spec.set(key, preset[key])

	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, PRESET)
	get_root().add_child(Ground.new())
	var tank := FuelTankModel.new()
	get_root().add_child(tank)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, PRESET)

	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle)
	var exhaust := Exhaust.new()
	get_root().add_child(exhaust)
	exhaust.build(layout, null)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(exhaust, state)
	if err != OK:
		printerr("GLB append failed: %s" % error_string(err))
		quit(1)
		return
	err = doc.write_to_filesystem(state, OUT)
	if err != OK:
		printerr("GLB write failed: %s" % error_string(err))
		quit(1)
		return
	print("wrote res://%s (%d meshes)" % [OUT.trim_prefix("res://"), exhaust.find_children("*", "MeshInstance3D", true, false).size()])
	quit(0)
