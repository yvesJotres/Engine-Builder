extends SceneTree
func _init() -> void:
	await process_frame
	for id in ["honda_cbr1000rrr_sp", "honda_cbr250rr", "ducati_panigale_v4"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var t := GearboxModel.primary_teeth(spec)
		print("%s: inner %.3f outer %.3f reach %.3f main tip %.3f | by module %.3f, distance %.3f, primary module %.4f, teeth %s" % [id,
			EngineModel.crankcase_inner_radius(spec), EngineModel.crankcase_radius(spec), EngineModel.crankcase_reach(spec), GearboxModel.main_tip_radius(spec),
			GearboxModel.MODULE * (t.x + t.y) * 0.5, GearboxModel.primary_distance(spec), GearboxModel.primary_module(spec), str(t)])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		print("   engine transform origin %s, crank_position %s, slant %.1f" % [str(engine.transform.origin), str(engine.crank_position()), spec.slant_deg])
		engine.free()
	quit()
