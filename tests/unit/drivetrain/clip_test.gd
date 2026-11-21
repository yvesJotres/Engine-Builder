extends SceneTree

# No part of the bike may pass through a part of another assembly. Every mesh is sampled at its vertices and tested against
# the solid each other assembly's parts are drawn with; parts inside one assembly are skipped, because a piston sits in
# its bore and a flame fills its chamber by design.
#
# The check runs as a ratchet against tests/fixtures/clip_baseline.json: a clip that is in the baseline is a known debt, a
# clip that is NOT in it fails the build, and a baseline entry that no longer reproduces is reported so the file can shrink.
# Regenerate the baseline only after fixing clips, never to make a new one pass:
#   godot --headless --path . -s res://tools/diagnostics/clip_scan.gd -- --write-baseline
#
# Run: godot --headless --path . -s tests/unit/drivetrain/clip_test.gd

const BASELINE := "res://tests/fixtures/clip_baseline.json"
const PRESET := "honda_cbr1000rrr_sp"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[PRESET].keys():
		spec.set(key, Presets.PRESETS[PRESET][key])

	var model := EngineModel.new()
	model.name = "Engine"
	root.add_child(model)
	model.build(spec)
	var tank := FuelTankModel.new()
	tank.name = "Tank"
	root.add_child(tank)
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	dt.name = "Bike"
	root.add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, PRESET)
	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle, model.exhaust_port_directions(), dt._rear_axle_span)
	var exhaust := Exhaust.new()
	exhaust.name = "Exhaust"
	root.add_child(exhaust)
	exhaust.build(layout, null)
	await process_frame

	var result := ClipCheck.scan([model, dt, exhaust, tank])
	var pairs: Array = result["pairs"]
	var known := {}
	var file := FileAccess.get_file_as_string(BASELINE)
	var data: Dictionary = JSON.parse_string(file) if file != "" else {}
	for key in data.get("pairs", []):
		known[str(key)] = true

	var fresh := []
	var fixed := 0
	var seen := {}
	for pair in pairs:
		var key := "%s|%s" % [pair["a"], pair["b"]]
		seen[key] = true
		if not known.has(key):
			fresh.append(pair)
	for key in known.keys():
		if not seen.has(key):
			fixed += 1

	for pair in fresh:
		print("FAIL new clip %.0f mm: %s inside %s (%d vertices)" % [float(pair["worst"]) * 100.0,
			str(pair["a"]).replace("/root/", ""), str(pair["b"]).replace("/root/", ""), int(pair["count"])])
	check(fresh.is_empty(), "%d clips that are not in the baseline" % fresh.size())
	check(int(result["checked"]) > 50000, "the scan should sample the whole bike (only %d samples)" % int(result["checked"]))

	print("%d samples, %d clipped pairs (%d known, %d new, %d now fixed)" % [int(result["checked"]), pairs.size(),
		known.size(), fresh.size(), fixed])
	if fixed > 0:
		print("  %d baseline entries no longer reproduce: prune them by regenerating the baseline" % fixed)
	print("RESULT: " + ("PASS" if _fails == 0 else "%d failed" % _fails))
	quit(0 if _fails == 0 else 1)
