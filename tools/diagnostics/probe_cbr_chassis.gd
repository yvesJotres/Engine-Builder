extends SceneTree

# Print the built CBR250RR chassis anchors so the 595 mm swingarm and frame positions can be compared with the model.

const Seat := preload("res://scripts/model/bike/seat.gd")
const Frames := preload("res://scripts/model/bike/frames.gd")


func _init() -> void:
	await process_frame
	for id in ["honda_cbr250rr", "honda_cbr250rr_2020", "honda_cbr250rr_sp_qs"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		spec.final_drive_chain_links = 112
		spec.pivot_back_mm = 7.2
		var m := EngineModel.new()
		root.add_child(m)
		m.build(spec, id)
		var tank := FuelTankModel.new()
		root.add_child(tank)
		tank.set_capacity(spec.fuel_capacity_l)
		tank.place(m.highest_y() + 0.4, (m.crank_position().z + m.throttle_position().z) * 0.5, spec.tank_back_mm)
		var b: AABB = m.chassis_envelope()
		var dt := Drivetrain.new()
		root.add_child(dt)
		dt.airbox = m.intake_envelope()
		dt.tank_box = Seat.tank_box(tank)
		dt.tank_paint = Seat.tank_paint(tank)
		dt.engine_boxes = Frames.engine_boxes(m)
		tank.fit_zx25r(m.intake_envelope())
		dt.build(Ground.Y, GearboxModel.countershaft_position(m.crank_position(), spec), tank.outlet_position(),
			maxf(0.85, maxf(absf(b.position.x), absf(b.end.x)) + 0.25), spec.abs_hardware(), b, spec, id)
		var pivot_node := dt.get_node_or_null("Chassis/SwingarmPivot") as Node3D
		var pivot: Vector3 = pivot_node.global_position if pivot_node != null else Vector3.INF
		var head := BikeForks.steer_point(dt, -0.24)
		print("CBRPROBE %s chain_links=%d wheelbase=%.1f rear_z=%.4f front_z=%.4f pivot_z=%.4f arm=%.1f pivot_y=%.4f rear_y=%.4f head_y=%.4f head_z=%.4f head_pivot=%.1f" % [
			id, dt._chain_links, spec.wheelbase_mm, dt.rear_axle.z, dt.front_axle.z, pivot.z, (dt.rear_axle.z - pivot.z) * 100.0,
			pivot.y, dt.rear_axle.y, head.y, head.z, Vector3(pivot.x - head.x, pivot.y - head.y, pivot.z - head.z).length() * 100.0])
		print("CBRPROBE %s crank_z=%.4f countershaft_z=%.4f engine_bounds_z=%.4f pivot_rise=%.1f pivot_back=%.1f chain_dims=%s" % [
			id, m.crank_position().z, GearboxModel.countershaft_position(m.crank_position(), spec).z, b.position.z, spec.pivot_rise_mm, spec.pivot_back_mm, str(dt._dims)])
		print("CBRPROBE %s sprockets front=%d rear=%d pitch=%.5f chain_links_spec=%d chain_size=%d" % [
			id, dt._front_teeth, dt._rear_teeth, dt._dims.pitch, spec.final_drive_chain_links, spec.final_drive_chain_size])
		var arm := dt.get_node_or_null("Chassis/Swingarm-1") as MeshInstance3D
		print("CBRPROBE %s swingarm_style=%s gull=%s arm_material=%s" % [id, spec.swingarm_style, str(dt._running_gear.gull_swingarm),
			(arm.material_override.resource_name if arm != null and arm.material_override != null else "none")])
		m.free()
		tank.free()
		dt.free()
	quit()
