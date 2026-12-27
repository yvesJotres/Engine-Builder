extends SceneTree

const HOT_FLOW := 0.050 # kg/s, held constant for the controlled thermal tests
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		push_error(msg)


func _hold(exhaust: Exhaust, gas_c: float, flow: float, seconds: float) -> void:
	for i in int(seconds * 60.0):
		exhaust.update_heat(gas_c, 1.0 / 60.0, flow)


func _init() -> void:
	await process_frame
	var steel := ExhaustHeat.new()
	var stainless := ExhaustHeat.new("stainless")
	var shielded := ExhaustHeat.new("shielded")
	steel.wall_c = 520.0
	check(steel.glow_strength() == 0.0, "520 C steel stays dark")
	steel.wall_c = 551.0
	check(steel.glow_strength() > 0.0 and steel.glow_strength() < 0.001, "onset is faint and continuous")
	steel.wall_c = 800.0
	stainless.wall_c = steel.wall_c
	shielded.wall_c = steel.wall_c
	check(steel.glow_strength() > stainless.glow_strength(), "the same wall temperature shows less glow on stainless")
	check(shielded.glow_strength() == 0.0, "shielded surfaces have no visible emission")

	var layout := ExhaustLayout.build(DynoRunner.spec_for("kawasaki_zx25r_se"))
	var exhaust := Exhaust.new()
	root.add_child(exhaust)
	exhaust.build(layout)
	check(exhaust.part_count() == layout.pipes.size(), "all routed sections have a thermal state")
	var header: MeshInstance3D = exhaust._heat[0].meshes[0]
	var shell := header.mesh.surface_get_arrays(0)
	var path: PackedVector3Array = exhaust.drawn[layout.pipes[0]][0] if exhaust.drawn.has(layout.pipes[0]) else layout.pipes[0].pts
	var sizes: PackedFloat32Array = exhaust.drawn[layout.pipes[0]][1] if exhaust.drawn.has(layout.pipes[0]) else layout.pipes[0].outer_radii()
	var original := Exhaust._tube(path, sizes, false, Exhaust.WALL).surface_get_arrays(0)
	check(shell[Mesh.ARRAY_VERTEX] == original[Mesh.ARRAY_VERTEX] and shell[Mesh.ARRAY_INDEX] == original[Mesh.ARRAY_INDEX],
		"heat coordinates preserve the pipe geometry")
	var uv: PackedVector2Array = shell[Mesh.ARRAY_TEX_UV2]
	check(not uv.is_empty() and uv[0].x < 0.05 and Array(uv).any(func(p: Vector2): return p.x > 0.95),
		"the shell maps the inlet and outlet to distinct heat coordinates")

	_hold(exhaust, 950.0, 0.0, 60.0)
	check(exhaust.part_wall_c(0) == ExhaustHeat.AMBIENT_C, "stale hot gas readings cannot heat the pipe with the engine stopped")
	_hold(exhaust, 950.0, 0.001, 60.0)
	check(exhaust.part_glow(0) == 0.0, "very low flow cannot sustain a glowing wall")
	_hold(exhaust, 950.0, HOT_FLOW, 1.0)
	check(header.material_overlay == null, "a brief hot pulse leaves the pipe dark")

	var time_to_glow := 0
	while header.material_overlay == null and time_to_glow < 100:
		_hold(exhaust, 1000.0, HOT_FLOW, 1.0)
		time_to_glow += 1
	check(header.material_overlay != null, "sustained hot gas lights the exposed header")
	check(exhaust.part_wall_c(0, true) < ExhaustHeat.VISIBLE_ONSET_C, "first visible heat stays near the engine outlet")
	_hold(exhaust, 1000.0, HOT_FLOW, 90.0)
	check(exhaust.part_wall_c(0, true) > ExhaustHeat.VISIBLE_ONSET_C, "the glow creeps along the same header as its outlet heats")
	for i in layout.pipes.size():
		if layout.pipes[i].kind in ["catalyst", "muffler", "tail"]:
			check(exhaust.part_glow(i) == 0.0 and exhaust._heat[i].meshes.is_empty(),
				"shielded canisters and tail trim never receive glow overlays")
	print("Exhaust heat: first glow after %d s, settled header inlet %.0f C, outlet %.0f C"
		% [time_to_glow + 1, exhaust.part_wall_c(0), exhaust.part_wall_c(0, true)])
	_hold(exhaust, 950.0, 0.0, 120.0)
	check(header.material_overlay == null, "shutdown removes the overlay when the wall cools")
	exhaust.build(layout)
	check(exhaust.part_glow(0) == 0.0, "rebuilding clears the previous exhaust's heat")

	if _fails == 0:
		print("exhaust_heat_test: PASS")
	quit(0 if _fails == 0 else 1)
