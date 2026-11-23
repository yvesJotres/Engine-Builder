extends SceneTree

# throwaway probe: where exactly does the single-sided Panigale swingarm touch the sprocket carrier?
var _fails := 0


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["ducati_panigale_v4"].keys():
		spec.set(key, Presets.PRESETS["ducati_panigale_v4"][key])
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.build(Ground.Y, Vector3(0.0, 0.9, -0.5), Vector3(0.0, 4.0, -1.0), 1.1, true, AABB(), spec, "ducati_panigale_v4")
	await process_frame
	print("chain_x %.3f rear_half %.3f axle %.3s" % [dt._chain_x, dt._rear_half, str(dt.rear_axle)])
	var gate := ["Swingarm-1", "Swingarm1", "AxleHousing", "AxlePlate", "AxleAdjuster", "ChainSlider", "SwingarmBrace"]
	var allowed := ["AxleRear", "Axles/", "Chain", "SwingarmPivot", "SwingarmBoss", "Swingarm-", "Swingarm1"]
	var zones := []
	zones.append({"at": dt.rear_axle, "radius": 0.85, "of": ["AxleNut", "BrakeRotor"]})
	for v in BikeClearance.violations(dt, gate, allowed, zones):
		print("%s inside %s at (%.2f, %.2f, %.2f) depth %.4f" % [v["part"], v["inside"], v["at"].x, v["at"].y, v["at"].z, v["depth"]])
	for n in ["Chassis/AxlePlate-1", "Chassis/AxleHousing-1", "RearWheel/Sprocket45/WheelCarrier/CarrierArm0"]:
		var node := dt.get_node_or_null(NodePath(n)) as Node3D
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			print("%s global_aabb %s" % [n, str(mi.global_transform * mi.mesh.get_aabb())])
		elif node != null:
			print("%s position %s" % [n, str(node.global_position)])
		else:
			print("%s MISSING" % n)
	for mi in dt.find_children("CarrierArm*", "MeshInstance3D", true, false):
		print("carrier arm %s aabb %s" % [str(dt.get_path_to(mi)), str(mi.global_transform * mi.mesh.get_aabb())])
	quit(0)
