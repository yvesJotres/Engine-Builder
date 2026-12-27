extends SceneTree

# Every preset: plug tip at the chamber roof, a coil or cap on the plug, leads for lead coils, and the trigger air gap.
const Ignition := preload("res://scripts/model/engine/ignition_hardware.gd")
const Wiring := preload("res://scripts/model/electrical/ignition_wiring.gd")
var _failed := 0


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		await process_frame
		for i in model._banks.size():
			var plug := model._banks[i].get_node("SparkPlug%d" % i) as Node3D
			var tip := plug.position - plug.basis.y * Ignition.plug_size(spec, id).y
			if spec.stroke_type != "two_stroke":
				var chamber: Dictionary = model._chambers[i]
				check(tip.distance_to(Vector3(chamber.x, chamber.roof, Ignition.plug_offset(model).z)) < 0.02, id, "plug %d tip at the chamber roof" % i)
			if Presets.oe_parts(id).has("lead_coils"):
				var cap := model.get_node_or_null("Ignition/PlugCap%d" % i)
				check(cap != null and model.has_node("Ignition/Lead%d" % i), id, "cap and lead on plug %d" % i)
			else:
				check(plug.has_node("StickCoil%d/Boot" % i), id, "stick coil on plug %d" % i)
		var rotor := model._crank_node.get_node_or_null("TriggerRotor") as Node3D
		check((rotor != null) == (Presets.oe_parts(id).has("trigger_teeth") or Presets.oe_parts(id).has("generator_trigger_teeth")), id, "trigger rotor where sourced")
		if rotor != null:
			var pickup := model.get_node("Ignition/PickupCoil") as MeshInstance3D
			var gap: float = pickup.position.z - (pickup.mesh as BoxMesh).size.z * 0.5 - float(pickup.get_meta("rotor_radius"))
			check(gap > 0.005 and gap < 0.015 and is_equal_approx(rotor.position.x, pickup.position.x), id, "pickup air gap %.3f" % gap)
		var ecu := model.get_node_or_null("Ignition/Ecu") as Node3D
		check((ecu != null) == (Presets.oe_parts(id).has("ecu_mount")), id, "ECU where sourced")
		if ecu != null:
			var lid := 0.0
			for p in model._high_points:
				lid = maxf(lid, p.y)
			check(ecu.position.y - Wiring.ECU_SIZE.y * 0.5 > lid, id, "ECU clears the intake")
			for i in model._banks.size():
				check(model.has_node("Ignition/CoilWire%d" % i), id, "ECU wire to coil %d" % i)
			check(model.has_node("Ignition/PickupLoom"), id, "pickup wired to the ECU")
		model.free()
	print("ignition_geometry_test RESULT: %s" % ("PASS" if _failed == 0 else "FAIL %d" % _failed))
	quit(1 if _failed > 0 else 0)


func check(ok: bool, id: String, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL %s: %s" % [id, what])
